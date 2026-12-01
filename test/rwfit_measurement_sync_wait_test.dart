import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota_catalog.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/main.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:shared_preferences/shared_preferences.dart';

import 'picnique_accessible_flow_test.dart' show capture, loadFonts;

const _rpc = MethodChannel('rwfit_ble/methods');
const _events = MethodChannel('rwfit_ble/events');
const _ring = BleDevice(
  name: 'Test ring',
  mac: '',
  uuid: 'mock-ring-1',
  rssi: -40,
);
final _measure = find.text('측정하기');
final _waiting = find.byKey(
  const ValueKey('manual-measurement-waiting-for-sync'),
);
final _measuring = find.byKey(const ValueKey('manual-measurement-active'));

class _EmptyOtaJournal implements OtaJournal {
  @override
  Future<OtaPending?> read() async => null;
  @override
  Future<void> write(OtaPending value) async {}
  @override
  Future<void> clear() async {}
}

class _App {
  _App(this.t);
  final WidgetTester t;
  final methods = <MethodCall>[];
  final replies = <String, Completer<Map<String, Object>>>{};
  late final AppDatabase db;
  late final RwfitSession session;
  late final PicniqueLanguage language;

  Iterable<MethodCall> called(String name) =>
      methods.where((method) => method.method == name);
  Iterable<MethodCall> get starts => called(
    'controlHealthData',
  ).where((call) => (call.arguments as Map)['state'] == 1);

  Future<void> start({
    TargetPlatform platform = TargetPlatform.iOS,
    BleDevice? saved,
    bool explicitlyDisconnected = false,
    bool withoutPairing = false,
  }) async {
    debugDefaultTargetPlatformOverride = platform;
    await t.runAsync(loadFonts);
    final dispatcher = t.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('ko')];
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    DbManager.I.setForTesting(db);
    session = RwfitSession(
      store: RwfitHistoryStore(db),
      otaJournal: _EmptyOtaJournal(),
    );
    RingBackend.rwfit = session;
    SharedPreferences.setMockInitialValues({
      if (saved != null) 'rwfit.binding.v1': jsonEncode(saved.toMap()),
      if (explicitlyDisconnected)
        'rwfit.binding.manually-disconnected.v1': true,
    });
    language = PicniqueLanguage(await SharedPreferences.getInstance());
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('picnique/backend'),
      (call) async => call.method == 'rwfitBluetoothState' ? 'on' : null,
    );
    messenger.setMockMethodCallHandler(_events, (_) async => null);
    messenger.setMockStreamHandler(
      const EventChannel('picnique/accessibility/transparency'),
      MockStreamHandler.inline(onListen: (_, sink) => sink.success(false)),
    );
    messenger.setMockMethodCallHandler(_rpc, (call) async {
      methods.add(call);
      final key = call.method == 'controlHealthData'
          ? ((call.arguments as Map)['state'] == 1 ? 'start' : 'stop')
          : call.method;
      final reply = replies[key];
      if (reply != null) return await reply.future;
      return {'code': 0, 'connected': saved != null, 'power': 80};
    });
    addTearDown(() async {
      session.dispose();
      RingBackend.rwfit = null;
      await DbManager.I.close();
      language.dispose();
      t.view.reset();
      dispatcher.clearAllTestValues();
      debugDefaultTargetPlatformOverride = null;
    });
    if (saved == null && !withoutPairing) {
      final pairing = session.connect(_ring);
      await t.pump();
      // Explicit app pairing can legitimately receive the menu before connected.
      await menu();
      await pairing;
      expect(session.ready, isTrue);
    } else {
      await session.restoreBinding();
    }
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('preview-boundary'),
        child: PicniqueApp(language: language),
      ),
    );
    await t.pump();
    await emit('syncFinish');
    await t.pumpAndSettle();
  }

  Future<void> emit(
    String event, [
    Map<String, Object?> values = const {},
  ]) async {
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      _events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': 'rwfit:$event',
        ...values,
      }),
      (_) {},
    );
    await t.pump();
  }

  Future<void> link(String state, {BleDevice device = _ring}) =>
      emit('connectState', {'state': state, ...device.toMap()});
  Future<void> menu([BleDevice device = _ring]) =>
      emit('functionMenu', device.toMap());

  Future<void> tap(Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> back() => tap(
    find.descendant(
      of: find.byType(PicHeading),
      matching: find.byType(sh.GhostButton),
    ),
  );

  Future<void> openMetric(String name) async {
    await tap(find.byKey(const ValueKey('main-tab-1')));
    await tap(find.text(name));
  }

  Future<void> sample(int type, int value) => emit('healthData', {
    'dataType': type,
    'dataValue': value,
    'time': DateTime.now().millisecondsSinceEpoch ~/ 1000,
  });

  Future<void> finish(int type, int value) async {
    await sample(type, value);
    await emit('realtimeMeasureComplete');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
  }

  Future<void> disposeApp() async {
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform cold app startup reconnects the saved ring without scanning',
      (t) async {
        final saved = platform == TargetPlatform.iOS
            ? _ring
            : const BleDevice(
                name: 'Test ring',
                mac: 'A0:B1:C2:D3:E4:F5',
                rssi: -40,
              );
        final app = _App(t);
        await app.start(platform: platform, saved: saved);
        final initial = app.called('reconnectDevice').single;
        expect((initial.arguments as Map)['mac'], saved.mac);
        expect((initial.arguments as Map)['uuid'], saved.uuid);
        expect(app.called('startScan'), isEmpty);
        expect(app.called('isBleConnected'), isEmpty);
        expect(app.called('disconnect'), isEmpty);
        expect(
          app.called('iOSSetBindedStatus'),
          hasLength(platform == TargetPlatform.iOS ? 1 : 0),
        );

        await app.tap(find.byKey(const ValueKey('main-tab-2')));
        expect(find.text('Test ring (재연결 중…)'), findsOneWidget);
        await app.link('connected', device: saved);
        expect(app.session.ready, isFalse);
        expect(find.text('Test ring (재연결 중…)'), findsOneWidget);
        if (platform == TargetPlatform.iOS) {
          await capture(t, 'ring-cold-launch-reconnecting-ios-ko');
        }
        await app.menu(
          const BleDevice(
            name: 'Other ring',
            mac: '11:22:33:44:55:66',
            uuid: 'other-ring',
            rssi: -60,
          ),
        );
        expect(app.session.ready, isFalse);
        await app.menu(saved);
        await t.pumpAndSettle();
        expect(app.session.isReadyFor(saved), isTrue);
        expect(
          find.byKey(const ValueKey('connected-ring-battery-value')),
          findsOneWidget,
        );
        await capture(t, 'ring-cold-launch-restored-${platform.name}-ko');
        await app.emit('syncFinish');

        expect(app.called('reconnectDevice'), hasLength(1));
        await app.session.disconnect();
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'rwfit.binding.manually-disconnected.v1',
          ),
          isTrue,
        );
        await app.disposeApp();
      },
    );
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform recent ring waits once for real disconnect', (
      t,
    ) async {
      final app = _App(t);
      await app.start(platform: platform);
      final originalConnects = app.called('connectDevice').length;
      final originalDisconnects = app.called('disconnect').length;
      await app.link('connected');
      await app.session.disconnect();
      expect(app.called('disconnect').last.arguments, {
        'suppressAutoReconnect': true,
      });
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      await app.tap(find.text('연결하기'));
      await app.emit('scanResult', _ring.toMap());
      final ring = find.text(_ring.name);
      expect(ring, findsOneWidget);
      await t.tap(ring);
      await t.pump();
      expect(find.text('연결 준비 중'), findsOneWidget);
      expect(find.text('이전 연결 정리가 끝나면 자동으로 연결해요.'), findsOneWidget);
      expect(app.called('reconnectDevice'), isEmpty);
      expect(app.called('connectDevice'), hasLength(originalConnects));
      await capture(t, 'recent-ring-preparing-${platform.name}-ko');
      // A different peripheral's event must not release the request.
      const other = BleDevice(
        name: 'Other',
        mac: '',
        uuid: 'wrong-peer',
        rssi: -50,
      );
      await app.link('disconnected', device: other);
      expect(find.text('연결 준비 중'), findsOneWidget);
      expect(app.called('connectDevice'), hasLength(1));
      await app.link('disconnected');
      await t.pump();
      expect(app.called('connectDevice'), hasLength(originalConnects + 1));
      expect(app.called('reconnectDevice'), isEmpty);
      expect(app.called('disconnect'), hasLength(originalDisconnects + 1));
      expect(find.text('연결 준비 중'), findsNothing);
      expect(find.text('스마트링 연결 중'), findsOneWidget);
      await app.menu();
      await t.pumpAndSettle();
      expect(app.session.ready, isTrue);
      expect(find.text('스마트링 연결'), findsNothing);
      await app.disposeApp();
    });
  }

  testWidgets(
    'recent ring preparation reports timeout and never connects late',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.link('connected');
      await app.session.disconnect();
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      await app.tap(find.text('연결하기'));
      await app.emit('scanResult', _ring.toMap());
      await t.tap(find.text(_ring.name));
      await t.pump();
      await t.pump(const Duration(seconds: 9));
      await t.pump();
      expect(find.text('이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(app.called('reconnectDevice'), isEmpty);
      await app.link('disconnected');
      await t.pump();
      expect(app.called('connectDevice'), hasLength(1));
      await app.disposeApp();
    },
  );

  testWidgets(
    'new search shows every SDK result once and marks the recent ring',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.link('connected');
      await app.session.disconnect();
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      await app.tap(find.text('연결하기'));
      const second = BleDevice(
        name: 'Second ring',
        mac: '',
        uuid: 'mock-ring-2',
        rssi: -55,
      );
      expect(find.text(_ring.name), findsNothing);
      expect(find.text('최근 연결한 기기'), findsNothing);
      await app.emit('scanResult', second.toMap());
      expect(find.text(_ring.name), findsNothing);
      expect(find.text(second.name), findsOneWidget);
      await app.emit('scanFinish');
      await t.pumpAndSettle();
      await capture(t, 'scan-only-recent-not-found-ko');
      await app.tap(find.byKey(const ValueKey('rwfit-rescan-action')));
      expect(find.text(second.name), findsNothing);
      expect(find.text(_ring.name), findsNothing);
      await app.emit('scanResult', _ring.toMap());
      await app.emit('scanResult', second.toMap());
      expect(find.text(_ring.name), findsOneWidget);
      expect(find.text(second.name), findsOneWidget);
      expect(find.text('최근 연결한 기기'), findsOneWidget);
      await capture(t, 'recent-ring-search-results-ko');
      final tapTarget = find.byKey(
        const ValueKey('rwfit-scan-device-mock-ring-2'),
      );
      await t.ensureVisible(tapTarget);
      await t.tap(tapTarget);
      await t.pump();
      await t.pump();
      expect(find.text('연결 준비 중'), findsNothing);
      expect(app.called('connectDevice'), hasLength(2));
      expect(app.called('reconnectDevice'), isEmpty);
      await app.menu(second);
      await t.pumpAndSettle();
      expect(app.session.isReadyFor(second), isTrue);
      await app.disposeApp();
    },
  );

  testWidgets('first scan never pairs until a ring is selected and ready', (
    t,
  ) async {
    final app = _App(t);
    await app.start(withoutPairing: true);
    await app.tap(find.byKey(const ValueKey('main-tab-2')));
    await app.tap(find.text('연결하기'));
    await app.emit('scanResult', _ring.toMap());
    await app.emit('scanFinish');
    await t.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(app.called('initSDK').single.arguments, {
      'suppressAutoReconnect': true,
    });
    expect(app.called('connectDevice'), isEmpty);
    expect(app.called('reconnectDevice'), isEmpty);
    expect(app.called('iOSSetBindedStatus'), isEmpty);
    expect(prefs.getString('rwfit.binding.v1'), isNull);
    await t.tap(find.text(_ring.name));
    await t.pump();
    expect(app.called('connectDevice'), hasLength(1));
    expect(app.called('iOSSetBindedStatus'), isEmpty);
    expect(prefs.getString('rwfit.binding.v1'), isNull);
    await app.menu();
    await t.pumpAndSettle();
    expect(app.called('iOSSetBindedStatus').single.arguments, {
      'isBinded': true,
    });
    expect(prefs.getString('rwfit.binding.v1'), isNotNull);
    expect(prefs.getBool('rwfit.binding.manually-disconnected.v1'), isNull);
    expect(app.session.ready, isTrue);
    await app.emit('syncFinish');
    await t.pumpAndSettle();
    await app.disposeApp();
  });

  testWidgets('an explicit disconnect survives a cold launch', (t) async {
    final app = _App(t);
    await app.start(saved: _ring, explicitlyDisconnected: true);
    await app.tap(find.byKey(const ValueKey('main-tab-2')));
    expect(app.session.userDisconnected, isTrue);
    expect(app.called('reconnectDevice'), isEmpty);
    expect(find.text('연결된 스마트링 없음'), findsOneWidget);
    await app.tap(find.text('연결하기'));
    expect(app.called('initSDK').single.arguments, {
      'suppressAutoReconnect': true,
    });
    await app.emit('scanResult', _ring.toMap());
    await app.emit('scanFinish');
    await t.pumpAndSettle();
    expect(find.text(_ring.name), findsOneWidget);
    expect(app.called('reconnectDevice'), isEmpty);
    expect(app.called('connectDevice'), isEmpty);
    expect(app.called('iOSSetBindedStatus'), isEmpty);
    await capture(t, 'picnique-passive-scan-ko');
    await app.disposeApp();
  });

  testWidgets(
    'cold launch without a ready callback ends once, keeps the saved ring and ignores stale replies',
    (t) async {
      final app = _App(t);
      await app.start(saved: _ring);
      await t.pump(const Duration(seconds: 16));
      expect(app.session.ready, isFalse);
      expect(app.session.connecting, isFalse);
      expect(app.session.savedDevice?.uuid, _ring.uuid);
      await app.link('connected');
      await app.menu();
      expect(app.session.ready, isFalse);
      expect(app.session.connected, isFalse);
      expect(app.called('reconnectDevice'), hasLength(1));
      expect(app.called('disconnect'), isEmpty);
      await app.session.disconnect(rememberUserChoice: false);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'rwfit.binding.manually-disconnected.v1',
        ),
        isNull,
      );
      await app.disposeApp();
    },
  );

  testWidgets(
    'settings refresh battery on resume and keep the last good value',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      final value = find.byKey(const ValueKey('connected-ring-battery-value'));
      String? displayed() => t.widget<Text>(value).data;
      expect(displayed(), '80%');
      final initial = app.called('getPower').length;

      Future<void> foreground() async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump(const Duration(milliseconds: 600));
      }

      final failed = Completer<Map<String, Object>>();
      app.replies['getPower'] = failed;
      await foreground();
      expect(app.called('getPower'), hasLength(initial + 1));
      failed.completeError(PlatformException(code: 'TRANSIENT'));
      await t.pumpAndSettle();
      expect(displayed(), '80%');

      final recovered = Completer<Map<String, Object>>();
      app.replies['getPower'] = recovered;
      await foreground();
      recovered.complete({'code': 0, 'power': 64});
      await t.pumpAndSettle();
      expect(displayed(), '64%');
      await capture(t, 'settings-battery-after-resume-ko');
      await app.disposeApp();
    },
  );

  testWidgets(
    'resume battery read defers to sync and cannot leak to another ring',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('혈중산소포화도');
      expect(app.session.syncing, isTrue);
      final initial = app.called('getPower').length;
      final oldPower = Completer<Map<String, Object>>();
      app.replies['getPower'] = oldPower;

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 600));
      expect(app.called('getPower'), hasLength(initial));
      await app.emit('syncFinish');
      await t.pump(const Duration(milliseconds: 600));
      expect(app.called('getPower'), hasLength(initial + 1));

      await t.tap(_measure);
      await t.pump();
      expect(_measuring, findsOneWidget);
      expect(app.starts, isEmpty);
      await app.link('disconnected');
      expect(app.session.battery, isNull);
      oldPower.complete({'code': 0, 'power': 53});
      await t.pumpAndSettle();
      expect(app.starts, isEmpty);
      expect(app.session.battery, isNull);
      await app.session.disconnect();
      app.replies.remove('getPower');
      const other = BleDevice(
        name: 'Other ring',
        mac: '',
        uuid: 'other-ring',
        rssi: -50,
      );
      final pairing = app.session.connect(other);
      await t.pump();
      await app.menu(other);
      await pairing;
      expect(app.session.battery, 80);
      await app.emit('syncFinish');
      await app.disposeApp();
    },
  );

  testWidgets(
    'a tap during battery refresh starts once even if power times out',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('심박수');
      await app.emit('syncFinish');
      await t.pumpAndSettle();
      final initial = app.called('getPower').length;
      final delayed = Completer<Map<String, Object>>();
      app.replies['getPower'] = delayed;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 600));
      expect(app.called('getPower'), hasLength(initial + 1));
      await t.tap(_measure);
      await t.pump();
      expect(_measuring, findsOneWidget);
      expect(app.starts, isEmpty);
      await t.pump(const Duration(seconds: 5));
      expect(app.starts, hasLength(1));
      expect(app.session.battery, 80);
      delayed.complete({'code': 0, 'power': 5});
      await t.pump();
      expect(app.session.battery, 80);
      await app.finish(1, 72);
      expect(app.starts, hasLength(1));
      await app.disposeApp();
    },
  );

  for (final (title, id) in [('혈중산소포화도', 'oxygen'), ('스트레스', 'stress')]) {
    testWidgets('$title centers the measure label in the real detail route', (
      t,
    ) async {
      final app = _App(t);
      await app.start();
      await app.openMetric(title);

      void checkAlignment() {
        final button = t.getRect(find.byKey(ValueKey('$id-measure-button')));
        final label = t.getRect(find.byKey(ValueKey('$id-measure-label')));
        expect(button.height, greaterThanOrEqualTo(52));
        expect((label.center.dx - button.center.dx).abs(), lessThan(1));
        expect((label.center.dy - button.center.dy).abs(), lessThan(1));
        expect(
          button.contains(label.topLeft) && button.contains(label.bottomRight),
          isTrue,
        );
      }

      checkAlignment();
      await capture(t, 'centered-measure-$id-ko');
      t.view.physicalSize = const Size(320, 700);
      t.binding.platformDispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      checkAlignment();
      expect(t.takeException(), isNull);
      await app.emit('syncFinish');
      await app.disposeApp();
    });
  }

  for (final (title, file, key, type, value) in [
    ('심박수', 'heart', 'JL_HR_DATA_TRANSFER_KEY', 1, 74),
    ('혈중산소포화도', 'oxygen', 'JL_BO_DATA_TRANSFER_KEY', 3, 97),
    ('스트레스', 'stress', 'JL_PRESSURE_DATA_TRANSFER_KEY', 8, 43),
  ]) {
    testWidgets(
      '$title waits once for history then measures without a second tap',
      (t) async {
        final app = _App(t);
        await app.start();
        await app.openMetric(title);
        expect(app.session.syncing, isTrue);
        await t.ensureVisible(_measure);
        await t.tap(_measure);
        await t.tap(_measure);
        await t.pumpAndSettle();
        expect(app.starts, isEmpty);
        expect(_waiting, findsOneWidget);
        expect(_measuring, findsNothing);
        expect(find.bySemanticsLabel('$title, 동기화 대기 중'), findsOneWidget);
        expect(find.text('동기화가 끝나면 자동으로 측정해요.'), findsOneWidget);
        await capture(t, 'sync-wait-$file-ko');

        final rejected = ValueNotifier(false);
        await expectLater(
          app.session.measureAfterCurrentHistory(
            RealtimeMetric.hrv,
            cancelled: rejected,
            isVisible: () => true,
            onStarting: () => fail('Reserved tap was replaced'),
          ),
          throwsA(isA<RwfitMeasurementHistoryBlocked>()),
        );
        rejected.dispose();
        expect(app.starts, isEmpty);
        await app.emit('syncFinish');
        await t.pumpAndSettle();
        expect(_waiting, findsNothing);
        expect(_measuring, findsOneWidget);
        expect(app.starts, hasLength(1));
        expect((app.starts.single.arguments as Map)['key'], key);
        await capture(t, 'sync-measure-$file-ko');
        await app.finish(type, value);
        expect(app.starts, hasLength(1));
        expect(_measure, findsOneWidget);
        expect(_measuring, findsNothing);
        await app.disposeApp();
      },
    );
  }

  testWidgets(
    'ready without history starts immediately with the approved measuring card',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('심박수');
      await app.emit('syncFinish');
      await app.tap(_measure);
      expect(_waiting, findsNothing);
      expect(_measuring, findsOneWidget);
      expect(app.starts, hasLength(1));
      await app.finish(1, 74);
      await app.disposeApp();
    },
  );

  testWidgets(
    'leaving a metric drops its reservation; the next metric gets only its own tap',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('심박수');
      await app.tap(_measure);
      expect(_waiting, findsOneWidget);
      await app.back();
      await app.openMetric('혈중산소포화도');
      await app.tap(_measure);
      expect(_waiting, findsOneWidget);
      expect(app.starts, isEmpty);
      await app.emit('syncFinish');
      expect(app.starts, hasLength(1));
      expect(
        (app.starts.single.arguments as Map)['key'],
        'JL_BO_DATA_TRANSFER_KEY',
      );
      await app.finish(3, 97);
      expect((await app.db.select(app.db.heartDetails).get()), isEmpty);
      expect(
        (await app.db.select(app.db.bloodOxygenDetails).get()),
        hasLength(1),
      );
      await app.disposeApp();
    },
  );

  for (final event in [
    'screen',
    'explicit disconnect',
    'background',
    'other peer',
    'sync failure',
    'time limit',
  ]) {
    testWidgets('no SDK start after queued tap ends on $event', (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('스트레스');
      await app.tap(_measure);
      expect(_waiting, findsOneWidget);
      expect(app.starts, isEmpty);
      switch (event) {
        case 'screen':
          await app.back();
        case 'background':
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await t.pump();
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await t.pump();
        case 'explicit disconnect':
          final stopScan = app.replies['stopScan'] = Completer();
          final disconnect = app.session.disconnect();
          await t.pump();
          expect(app.session.userDisconnected, isTrue);
          await app.emit('syncFinish');
          expect(app.starts, isEmpty);
          stopScan.complete({'code': 0});
          await disconnect;
        case 'other peer':
          const other = BleDevice(
            name: 'Other',
            mac: '',
            uuid: 'mock-ring-2',
            rssi: -40,
          );
          await app.link('connected', device: other);
        case 'sync failure':
          await app.emit('syncError', {'errCode': 9, 'msg': 'synthetic'});
          await t.pumpAndSettle();
          expect(app.session.syncError, '스마트링 기록을 가져오지 못했습니다.');
          expect(find.text('스마트링 기록을 가져오지 못했습니다.'), findsOneWidget);
        case 'time limit':
          await t.pump(const Duration(seconds: 25));
          expect(
            find.text('동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.'),
            findsOneWidget,
          );
      }
      await app.emit('syncFinish');
      await t.pumpAndSettle();
      expect(app.starts, isEmpty);
      expect(_waiting, findsNothing);
      await app.disposeApp();
    });
  }

  testWidgets('French sync card is fully inside a narrow 200% viewport', (
    t,
  ) async {
    final app = _App(t);
    await app.start();
    await app.openMetric('스트레스');
    await app.tap(_measure);
    t.view.physicalSize = const Size(320, 780);
    t.binding.platformDispatcher.textScaleFactorTestValue = 2;
    await app.language.select('fr');
    await t.pumpAndSettle();
    expect(find.text('Synchro en cours'), findsOneWidget);
    expect(t.getRect(_waiting).right, lessThan(320));
    expect(
      find.byKey(const ValueKey('measurement-indeterminate')),
      findsNothing,
    );
    expect(t.takeException(), isNull);
    await capture(t, 'sync-wait-stress-fr-200');
    await app.disposeApp();
    await app.emit('syncFinish');
    expect(app.starts, isEmpty);
  });
}
