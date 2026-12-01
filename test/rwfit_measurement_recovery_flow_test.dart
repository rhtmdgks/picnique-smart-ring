import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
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
final _waiting = find.byKey(const ValueKey('manual-measurement-preparing'));
final _waitingForSync = find.byKey(
  const ValueKey('manual-measurement-waiting-for-sync'),
);
final _measuring = find.byKey(const ValueKey('manual-measurement-active'));

class _App {
  _App(this.t);
  final WidgetTester t;
  final methods = <MethodCall>[];
  final replies = <String, Completer<Map<String, Object>>>{};
  late final AppDatabase db;
  late final RwfitSession session;
  late final PicniqueLanguage language;
  bool nativeConnected = false;

  Iterable<MethodCall> called(String name) =>
      methods.where((method) => method.method == name);
  Iterable<MethodCall> get starts => called(
    'controlHealthData',
  ).where((call) => (call.arguments as Map)['state'] == 1);

  Future<void> start() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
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
    session = RwfitSession(store: RwfitHistoryStore(db));
    RingBackend.rwfit = session;
    SharedPreferences.setMockInitialValues({});
    language = PicniqueLanguage(await SharedPreferences.getInstance());
    final messenger = t.binding.defaultBinaryMessenger;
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
      return {'code': 0, 'connected': nativeConnected, 'power': 80};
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
    final pairing = session.connect(_ring);
    await t.pump();
    // Explicit app pairing can legitimately receive the menu before connected.
    await menu();
    await pairing;
    expect(session.ready, isTrue);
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
  for (final (title, key, type, value) in [
    ('심박수', 'JL_HR_DATA_TRANSFER_KEY', 1, 74),
    ('혈중산소포화도', 'JL_BO_DATA_TRANSFER_KEY', 3, 97),
    ('스트레스', 'JL_PRESSURE_DATA_TRANSFER_KEY', 8, 43),
  ]) {
    testWidgets(
      '$title waits for history, sends one start, and waits for its SDK reply',
      (t) async {
        final app = _App(t);
        await app.start();
        await app.openMetric(title);
        expect(app.session.syncing, isTrue);
        final ack = app.replies['start'] = Completer();
        await app.tap(_measure);
        expect(app.starts, isEmpty);
        expect(_waitingForSync, findsOneWidget);
        expect(_measuring, findsNothing);
        expect(find.bySemanticsLabel('$title, 동기화 대기 중'), findsOneWidget);

        await app.emit('syncFinish');
        await t.pumpAndSettle();
        expect(app.starts, hasLength(1));
        expect((app.starts.single.arguments as Map)['key'], key);
        expect(_waiting, findsOneWidget);
        expect(_measuring, findsNothing);
        if (type == 1) await capture(t, 'recovery-measure-preparing-ko');
        ack.complete({'code': 0});
        await t.pumpAndSettle();
        expect(_waiting, findsNothing);
        expect(_measuring, findsOneWidget);
        if (type == 1) await capture(t, 'recovery-measuring-ko');

        await app.finish(type, value);
        expect(app.starts, hasLength(1));
        expect(_measure, findsOneWidget);
        expect(_measuring, findsNothing);
        await app.disposeApp();
      },
    );
  }

  testWidgets(
    'oxygen CTA waits for the previous iOS stop drain and takes precedence over queued history',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('심박수');
      await app.emit('syncFinish');
      await app.tap(_measure);
      await app.sample(1, 74);
      await app.emit('realtimeMeasureComplete');
      final beforeSync = app.called('syncAllHealthData').length;
      expect(app.session.busy, isTrue);
      await app.back();
      await app.openMetric('혈중산소포화도');
      await app.tap(_measure);
      expect(_waiting, findsOneWidget);
      expect(app.starts, hasLength(1));
      await t.pump(const Duration(seconds: 3));
      expect(_measuring, findsOneWidget);
      expect(app.starts, hasLength(2));
      expect(app.called('syncAllHealthData'), hasLength(beforeSync));
      await app.finish(3, 97);
      await app.emit('syncFinish');
      expect(
        (await app.db.select(app.db.bloodOxygenDetails).get()),
        hasLength(1),
      );
      await app.disposeApp();
    },
  );

  for (final leave in [false, true]) {
    testWidgets(
      'queued Stress is cancelled on ${leave ? 'route exit' : 'explicit disconnect before SDK reply'}',
      (t) async {
        final app = _App(t);
        await app.start();
        await app.openMetric('스트레스');
        await app.tap(_measure);
        expect(_waitingForSync, findsOneWidget);
        expect(app.starts, isEmpty);
        if (leave) {
          await app.back();
          await app.emit('syncFinish');
        } else {
          final held = app.replies['stopScan'] = Completer();
          final unlink = app.session.disconnect();
          await t.pumpAndSettle();
          expect(app.session.ready, isFalse);
          expect(app.session.connected, isFalse);
          await app.tap(_measure);
          expect(app.starts, isEmpty);
          await app.link('connected');
          await app.menu();
          expect(app.session.ready, isFalse);
          expect(app.session.connected, isFalse);
          held.complete({'code': 0});
          await unlink;
          await app.link('connected');
          await app.menu();
        }
        await t.pump(const Duration(seconds: 30));
        expect(app.starts, isEmpty);
        expect(app.called('reconnectDevice'), isEmpty);
        await app.disposeApp();
      },
    );
  }

  testWidgets(
    'an unknown start reply is never retried, even after successful link repair',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('심박수');
      await app.emit('syncFinish');
      final ack = app.replies['start'] = Completer();
      await app.tap(_measure);
      expect(app.starts, hasLength(1));
      await t.pump(const Duration(seconds: 10));
      await t.pump(const Duration(seconds: 3));
      expect(app.session.ready, isFalse);
      expect(_measure, findsOneWidget);
      ack.complete({'code': 0});
      await t.pump(const Duration(seconds: 2));
      expect(app.called('reconnectDevice'), hasLength(1));
      await app.menu();
      expect(app.session.ready, isTrue);
      expect(app.starts, hasLength(1));
      expect((await app.db.select(app.db.heartDetails).get()), isEmpty);
      await app.disposeApp();
    },
  );

  testWidgets(
    'an iOS stop timeout repairs the same connected ring once without a second start',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.openMetric('스트레스');
      await app.emit('syncFinish');
      final stop = app.replies['stop'] = Completer();
      await app.tap(_measure);
      await app.sample(8, 43);
      await app.emit('realtimeMeasureComplete');
      app.nativeConnected = true;
      await t.pump(const Duration(seconds: 8));
      expect(app.session.ready, isFalse);
      expect(app.starts, hasLength(1));
      await t.pump(const Duration(seconds: 2));
      expect(app.called('disconnect'), hasLength(1));
      expect(
        (app.called('disconnect').single.arguments as Map)['uuid'],
        _ring.uuid,
      );
      expect(
        (app.called('disconnect').single.arguments as Map)['onlyDevice'],
        isTrue,
      );
      expect(app.called('reconnectDevice'), isEmpty);
      await app.menu(); // Old link menu cannot make the latched link ready.
      expect(app.session.ready, isFalse);
      app.nativeConnected = false;
      await app.link('disconnected');
      expect(app.called('reconnectDevice'), hasLength(1));
      expect(
        (app.called('reconnectDevice').single.arguments as Map)['boundOnly'],
        isTrue,
      );
      await app.menu();
      expect(app.session.ready, isTrue);
      stop.complete({'code': 0});
      await t.pump(const Duration(minutes: 1));
      expect(app.called('reconnectDevice'), hasLength(1));
      expect(app.starts, hasLength(1));
      expect((await app.db.select(app.db.stressDetails).get()), hasLength(1));
      await app.disposeApp();
    },
  );

  testWidgets(
    'one tap repairs a radio-connected ring missing its menu and then starts; Settings reflects phases',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      expect(find.text('연결됨'), findsOneWidget);
      app.nativeConnected = true;
      await app.link('connecting');
      await app.link('connected');
      expect(app.session.connected, isTrue);
      expect(app.session.ready, isFalse);
      expect(find.text('측정 준비 중'), findsOneWidget);
      await capture(t, 'recovery-settings-preparing-ko');
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('재연결 중'), findsOneWidget);
      await capture(t, 'recovery-settings-reconnecting-ko');
      await app.openMetric('스트레스');
      await app.tap(_measure);
      expect(_waiting, findsOneWidget);
      expect(app.starts, isEmpty);
      await capture(t, 'recovery-stress-reconnecting-ko');
      app.nativeConnected = false;
      await app.link('disconnected');
      await app.menu();
      expect(app.starts, hasLength(1));
      await app.finish(8, 43);
      await app.back();
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      expect(find.text('연결됨'), findsOneWidget);
      await capture(t, 'recovery-settings-ready-ko');
      await app.emit('syncFinish');
      await app.disposeApp();
    },
  );

  testWidgets(
    'passive matching menu during the probe preserves the new link; menu alone after loss does not',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.link('disconnected');
      await app.menu();
      expect(app.session.ready, isFalse);
      expect(app.session.connected, isFalse);
      final probe = app.replies['isBleConnected'] = Completer();
      final probesBefore = app.called('isBleConnected').length;
      await t.pump(const Duration(seconds: 2));
      expect(app.called('isBleConnected'), hasLength(probesBefore + 1));
      await app.link('connected');
      await app.menu();
      expect(app.session.ready, isTrue);
      probe.complete({'code': 0, 'connected': false});
      await t.pumpAndSettle();
      expect(app.session.ready, isTrue);
      expect(app.called('reconnectDevice'), isEmpty);
      expect(app.called('disconnect'), isEmpty);
      await app.disposeApp();
    },
  );

  testWidgets(
    'one failed recovery ignores late connected/menu events, also for a previous peer',
    (t) async {
      final app = _App(t);
      await app.start();
      await app.link('disconnected');
      await t.pump(const Duration(seconds: 2));
      expect(app.called('reconnectDevice'), hasLength(1));
      await app.link(
        'disconnected',
      ); // Transition before new-link confirmation.
      expect(app.session.recovering, isTrue);
      await app.link('failed');
      await t.pumpAndSettle();
      expect(app.session.recovering, isFalse);
      await app.link('connected');
      await app.menu();
      const other = BleDevice(
        name: 'Other',
        mac: '',
        uuid: 'mock-ring-2',
        rssi: -40,
      );
      await app.link('connected', device: other);
      await app.menu(other);
      await t.pump(const Duration(minutes: 1));
      expect(app.session.ready, isFalse);
      expect(app.session.connected, isFalse);
      expect(app.called('reconnectDevice'), hasLength(1));
      await app.disposeApp();
    },
  );

  for (final write in [false, true]) {
    testWidgets(
      'monitoring ${write ? 'SET' : 'GET'} timeout releases busy and a late response cannot continue an old operation',
      (t) async {
        final app = _App(t);
        await app.start();
        final key = write ? 'setTimedHeartRate' : 'getTimedHeartRate';
        final reply = app.replies[key] = Completer();
        final operation = write
            ? app.session.setHeartRateMonitoringInterval(30)
            : app.session.readMonitoring();
        final rejected = expectLater(
          operation,
          throwsA(isA<TimeoutException>()),
        );
        await t.pump();
        expect(app.session.busy, isTrue);
        await t.pump(const Duration(seconds: 8));
        await rejected;
        expect(app.session.busy, isFalse);
        expect(app.session.ready, isFalse);
        final gets = app.called('getTimedHeartRate').length;
        final sets = app.called('setTimedHeartRate').length;
        reply.complete({'code': 0, 'duration': 30});
        await t.pump(const Duration(seconds: 2));
        expect(app.called('getTimedHeartRate'), hasLength(gets));
        expect(app.called('setTimedHeartRate'), hasLength(sets));
        expect(app.called('reconnectDevice'), hasLength(1));
        await app.link('failed');
        await t.pumpAndSettle();
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt('rwfit.hr-interval.v1.${sessionKey(app)}'), isNull);
        await app.disposeApp();
      },
    );
  }
}

String sessionKey(_App app) => app.session.identity(_ring);
