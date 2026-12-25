import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/monitoring_setting_screen.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'picnique_accessible_flow_test.dart' show capture, loadFonts;

void main() {
  testWidgets(
    'reads without writes, retries unknown settings, and confirms explicit selection',
    (tester) async {
      await tester.runAsync(loadFonts);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = const [Locale('ko')];
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(() {
        tester.view.reset();
        dispatcher.clearAllTestValues();
      });
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final session = RwfitSession(store: RwfitHistoryStore(db));
      RingBackend.rwfit = session;
      addTearDown(() async {
        RingBackend.rwfit = null;
        session.dispose();
        await db.close();
      });
      final messenger = tester.binding.defaultBinaryMessenger;
      const events = MethodChannel('rwfit_ble/events');
      const commands = MethodChannel('rwfit_ble/methods');
      const codec = StandardMethodCodec();
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final configs = <String, TimedConfig>{
        'HeartRate': const TimedConfig(
          isOpen: true,
          duration: 30,
          startHour: 7,
        ),
        'BloodOxygen': const TimedConfig(
          isOpen: false,
          duration: 5,
          endHour: 21,
        ),
        'Stress': const TimedConfig(isOpen: true, duration: 10, startMin: 12),
      };
      final writes = <String>[];
      var rejectHeartWrite = false;
      var incompleteStressReply = true;
      messenger.setMockMethodCallHandler(commands, (call) async {
        if (call.method == 'getTimedStress' && incompleteStressReply) {
          return {'code': 0, 'duration': 10}; // A malformed OK is not an OFF.
        }
        if (call.method.startsWith('getTimed')) {
          return {'code': 0, ...configs[call.method.substring(8)]!.toMap()};
        }
        if (call.method.startsWith('setTimed')) {
          final kind = call.method.substring(8);
          writes.add(kind);
          if (!(kind == 'HeartRate' && rejectHeartWrite)) {
            configs[kind] = TimedConfig.fromMap(call.arguments as Map);
          }
        }
        return {'code': 0, 'connected': false, 'power': 80};
      });
      const device = BleDevice(name: 'test', mac: 'test-address', rssi: -60);
      final paired = session.connect(device);
      await tester.pump();
      await messenger.handlePlatformMessage(
        events.name,
        codec.encodeSuccessEnvelope({
          'event': 'rwfit:functionMenu',
          'name': device.name,
          'mac': device.mac,
        }),
        (_) {},
      );
      await tester.pump();
      await paired;

      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview-boundary'),
          child: sh.ShadcnApp(
            debugShowCheckedModeBanner: false,
            theme: picniqueTheme,
            home: const MonitoringSettingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      expect(configs.values.map((c) => c.duration), [30, 5, 10]);
      expect(find.byKey(const Key('rwfit-monitoring-unknown-pressure')), findsOneWidget);
      expect(find.byKey(const Key('rwfit-monitoring-unknown-hr')), findsNothing);
      incompleteStressReply = false;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rwfit-monitoring-unknown-pressure')), findsNothing);
      expect(writes, isEmpty);
      expect(configs['HeartRate']!.startHour, 7);
      expect(configs['BloodOxygen']!.endHour, 21);
      expect(configs['BloodOxygen']!.isOpen, isFalse);
      expect(configs['Stress']!.startMin, 12);
      expect(find.text('걸음수 · 수면 · 활동'), findsNothing);
      expect(find.textContaining('켜기/끄기 설정 명세'), findsNothing);
      expect(find.text('장치 설정 다시 읽기'), findsNothing);

      final halfHour = find.byKey(const Key('rwfit-interval-30'));
      final hour = find.byKey(const Key('rwfit-interval-60'));
      expect(tester.widget<PicAction>(halfHour).primary, isTrue);
      final row = find.byKey(const Key('rwfit-interval-controls'));
      void expectCentered() {
        final first = tester.getRect(halfHour);
        final second = tester.getRect(hour);
        final bounds = tester.getRect(row);
        expect(first.width, closeTo(second.width, .5));
        expect(first.center.dy, closeTo(second.center.dy, .5));
        expect(
          first.expandToInclude(second).center.dx,
          closeTo(bounds.center.dx, .5),
        );
        for (final (button, title) in [(halfHour, '30분'), (hour, '60분')]) {
          final label = find.descendant(of: button, matching: find.text(title));
          final center = tester.getCenter(button);
          expect(tester.getCenter(label).dx, closeTo(center.dx, .5));
          expect(tester.getCenter(label).dy, closeTo(center.dy, .5));
        }
      }

      expectCentered();
      await capture(tester, 'picnique-monitoring-interval-centered');
      tester.view.physicalSize = const Size(320, 780);
      dispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      await tester.ensureVisible(halfHour);
      await tester.pumpAndSettle();
      expectCentered();
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(390, 844);
      dispatcher.clearTextScaleFactorTestValue();
      await tester.pumpAndSettle();
      await tester.ensureVisible(hour);
      await tester.tap(hour);
      await tester.pumpAndSettle();
      expect(tester.widget<PicAction>(hour).primary, isTrue);
      expect(configs['HeartRate']!.duration, 60);
      expect(configs['HeartRate']!.isOpen, isTrue);
      expect(configs['BloodOxygen']!.duration, 5);
      expect(configs['Stress']!.duration, 10);
      expect(writes, ['HeartRate']);

      // The phone remembers 60 from the explicit choice, but another phone
      // set the ring to 30. A toggle must preserve the ring's readback.
      configs['HeartRate'] = configs['HeartRate']!.copyWith(duration: 30);
      expect((await session.setMonitoring('hr', false)).duration, 30);
      expect((await session.setMonitoring('hr', true)).duration, 30);
      configs['HeartRate'] = configs['HeartRate']!.copyWith(duration: 60);
      final before = writes.length;
      expect((await session.readMonitoring())['hr']!.duration, 60);
      expect(writes.length, before); // reload keeps the confirmed choice
      expect(
        () => session.setHeartRateMonitoringInterval(5),
        throwsArgumentError,
      );
      rejectHeartWrite = true;
      await expectLater(
        session.setHeartRateMonitoringInterval(30),
        throwsStateError,
      );
      expect((await session.readMonitoring())['hr']!.duration, 60);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
