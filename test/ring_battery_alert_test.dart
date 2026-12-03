import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/user_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/services/battery_notification_service.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/ring_battery_alert_row.dart';
import 'package:provider/provider.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  final messages = <MethodCall>[];
  var grant = true;
  var mutedChannel = false;
  var failPosting = false;
  void setup(WidgetTester t, TargetPlatform platform) {
    messages.clear();
    mutedChannel = false;
    grant = true;
    failPosting = false;
    debugDefaultTargetPlatformOverride = platform;
    if (platform == TargetPlatform.iOS) {
      IOSFlutterLocalNotificationsPlugin.registerWith();
    } else {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
    }
    // Old versions silently saved true; upgrading MUST still require opt-in.
    SharedPreferences.setMockInitialValues({
      'battery_low_alert_enabled': true,
      PicniqueLanguage.preferenceKey: 'ko',
    });
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(notifications, (
      call,
    ) async {
      messages.add(call);
      return switch (call.method) {
        'checkPermissions' => {'isEnabled': grant, 'isAlertEnabled': grant},
        'areNotificationsEnabled' ||
        'requestNotificationsPermission' ||
        'requestPermissions' => grant,
        'getNotificationChannels' => [
          if (mutedChannel)
            {
              'id': 'battery_low_alert',
              'name': 'Battery',
              'importance': 0,
              'showBadge': false,
              'bypassDnd': false,
              'playSound': false,
              'enableVibration': false,
              'enableLights': false,
              'ledColor': 0,
              'audioAttributesUsage': 5,
            },
        ],
        'initialize' => true,
        'show' when failPosting => throw PlatformException(code: 'unavailable'),
        _ => null,
      };
    });
    addTearDown(() {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        notifications,
        null,
      );
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform low episode: permission, hysteresis, restart, peer isolation and retry',
      (t) async {
        setup(t, platform);
        final settings = UserSetting();
        await settings.loadFromPrefs();
        expect(settings.isChargeAlarmOn, isFalse);
        Future<void> level(int? n, [String ring = 'fixture-ring']) =>
            BatteryNotificationService.onBatteryLevel(n, ring: ring);
        int shows() => messages.where((c) => c.method == 'show').length;
        await level(9);
        expect(shows(), 0);
        expect(messages.where((c) => c.method.startsWith('request')), isEmpty);
        grant = false;
        expect(await settings.setIsChargeAlarmOn(true), false);
        await level(7);
        expect(shows(), 0);
        grant = true;
        expect(await settings.setIsChargeAlarmOn(true), true);
        for (final n in [null, -1, 101, 21]) {
          await level(n);
        }
        await BatteryNotificationService.onBatteryLevel(
          10,
          ring: 'fixture-ring',
          stillConnected: () => false,
        );
        expect(shows(), 0);
        if (platform == TargetPlatform.android) {
          mutedChannel = true;
          await level(19);
          expect(shows(), 0);
          mutedChannel = false;
        }
        await Future.wait([level(20), level(20), level(18), level(1)]);
        expect(shows(), 1);
        final body =
            (messages.firstWhere((c) => c.method == 'show').arguments
                as Map)['body'];
        expect(body, contains('20%'));
        expect(body, isNot(contains('fixture-ring')));
        final p = await SharedPreferences.getInstance();
        // Simulate process restart by recreating the preferences store with only persisted values.
        final snapshot = {for (final key in p.getKeys()) key: p.get(key)!};
        SharedPreferences.setMockInitialValues(snapshot);
        await level(18);
        await level(24);
        await level(9);
        expect(shows(), 1);
        await level(20, 'second-fixture');
        expect(shows(), 2);
        await level(25);
        grant = false;
        await level(2);
        expect(shows(), 2);
        grant = true;
        failPosting = true;
        await level(2);
        expect(shows(), 3);
        failPosting = false;
        await level(0);
        expect(shows(), 4);
        await level(0);
        expect(shows(), 4);
        await settings.setIsChargeAlarmOn(false);
        await level(88);
        await level(16);
        expect(shows(), 4);
        expect(messages.where((m) => m.method == 'cancel'), isNotEmpty);
      },
    );
  }
  testWidgets(
    'Settings opt-in consumes attached RWFit sample; subsequent validated SDK callbacks notify once',
    (t) async {
      setup(t, TargetPlatform.iOS);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final session = RwfitSession(store: RwfitHistoryStore(db));
      RingBackend.rwfit = session;
      const ring = BleDevice(
        name: 'Fixture',
        mac: 'fake',
        uuid: 'test-only',
        rssi: -30,
      );
      final messenger = t.binding.defaultBinaryMessenger;
      const rpc = MethodChannel('rwfit_ble/methods');
      const events = MethodChannel('rwfit_ble/events');
      var power = 20;
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(
        rpc,
        (c) async => {'code': 0, 'connected': false, 'power': power},
      );
      Future<void> emit(
        String type, [
        Map<String, Object?> data = const {},
      ]) async {
        await messenger.handlePlatformMessage(
          events.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'event': 'rwfit:$type',
            ...data,
          }),
          (_) {},
        );
        await t.pump();
      }

      addTearDown(() async {
        session.dispose();
        RingBackend.rwfit = null;
        messenger.setMockMethodCallHandler(events, null);
        messenger.setMockMethodCallHandler(rpc, null);
        await db.close();
      });
      final connection = session.connect(ring);
      await t.pump();
      await emit('functionMenu', {
        'uuid': ring.uuid,
        'name': ring.name,
        'mac': ring.mac,
      });
      await connection;
      expect(session.ready, true);
      expect(session.battery, 20);
      final settings = UserSetting();
      await settings.loadFromPrefs();
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: sh.ShadcnApp(
            theme: picniqueTheme,
            home: const Center(child: RingBatteryAlertRow()),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(messages.where((c) => c.method == 'show'), isEmpty);
      await t.tap(find.text('링 배터리 부족 알림'));
      await t.pumpAndSettle();
      expect(settings.isChargeAlarmOn, true);
      expect(messages.where((c) => c.method == 'show').length, 1);
      Future<void> readBattery(int next) async {
        power = next;
        await emit('batteryChanged', {'power': next, 'charging': false});
        await t.pump(const Duration(milliseconds: 550));
        await t.pump();
      }

      await readBattery(31);
      expect(session.battery, 31);
      await readBattery(19);
      expect(session.battery, 19);
      expect(messages.where((c) => c.method == 'show').length, 2);
      await readBattery(12);
      expect(messages.where((c) => c.method == 'show').length, 2);
      await t.tap(find.text('링 배터리 부족 알림'));
      await t.pumpAndSettle();
      await readBattery(41);
      await readBattery(15);
      expect(messages.where((c) => c.method == 'show').length, 2);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    },
  );
}
