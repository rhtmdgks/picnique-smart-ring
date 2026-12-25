import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/features/rosary_touch_controller.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_diagnostics.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestStore extends RwfitHistoryStore {
  _TestStore(super.db);
  final samples = <SyncResult>[];
  @override
  Future<void> save(String deviceId, SyncResult result) async {
    samples.add(result);
  }
}

class _PendingHistoryStore extends RwfitHistoryStore {
  _PendingHistoryStore(super.db);
  final writes = <Completer<void>>[];
  @override
  Future<void> save(String deviceId, SyncResult result) {
    final pending = Completer<void>();
    writes.add(pending);
    return pending.future;
  }
}

class _RecordingDiagnostics extends RingDiagnostics {
  final events = <(Observation, ManualFailureReason?, int?, bool?, String?)>[];
  @override
  bool get enabled => true;
  @override
  int? get generation => 1;
  @override
  void note(
    Observation event, {
    String? kind,
    int? records,
    int? items,
    int? inserted,
    int? duplicates,
    int? rejected,
    List<int>? times,
    bool? on,
    int? minutes,
    bool? ready,
    bool? linked,
    bool? manual,
    bool? timedOut,
    bool? foreground,
    ManualFailureReason? manualFailure,
    HistoryMetricOutcome? metricOutcome,
    int? sdkCode,
    bool? sdkSuccess,
    bool? typedMetric,
  }) {
    events.add((event, manualFailure, sdkCode, sdkSuccess, kind));
  }
}

void main() {
  testWidgets(
    'iOS completion, serialized metric switch, touch and link state',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final previousDiagnostics = RingDiagnostics.instance;
      final trace = _RecordingDiagnostics();
      RingDiagnostics.instance = trace;
      addTearDown(() => RingDiagnostics.instance = previousDiagnostics);
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final store = _TestStore(db);
      final session = RwfitSession(store: store);
      RingBackend.rwfit = session;
      final sync = RingSyncController();
      final controller = RosaryTouchController();
      addTearDown(() {
        controller.dispose();
        sync.dispose();
        session.dispose();
        RingBackend.rwfit = null;
        debugDefaultTargetPlatformOverride = null;
        return db.close();
      });
      final messenger = tester.binding.defaultBinaryMessenger;
      const rpc = MethodChannel('rwfit_ble/methods');
      const events = MethodChannel('rwfit_ble/events');
      const codec = StandardMethodCodec();
      final commands = <MethodCall>[];
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(const MethodChannel('picnique/backend'),
          (call) async => call.method == 'rwfitBluetoothState' ? 'on' : null);
      messenger.setMockMethodCallHandler(rpc, (call) async {
        commands.add(call);
        return {'code': 0, 'connected': false, 'power': 85};
      });
      Future<void> emit(
        String event, [
        Map<String, Object?> values = const {},
      ]) async {
        await messenger.handlePlatformMessage(
          events.name,
          codec.encodeSuccessEnvelope({'event': 'rwfit:$event', ...values}),
          (_) {},
        );
        await tester.pump();
      }

      const ring = BleDevice(
        name: 'test',
        mac: 'sample',
        uuid: 'sample-uuid',
        rssi: -55,
      );
      var paired = false;
      session.connect(ring).then((_) => paired = true);
      await tester.pump();
      await emit('functionMenu', {
        'uuid': ring.uuid,
        'name': ring.name,
        'mac': ring.mac,
      });
      expect(paired, isTrue);
      expect(session.connected, isTrue);

      var measured = false;
      session.measure(RealtimeMetric.pressure).then((_) => measured = true);
      await tester.pump();
      expect(sync.isSyncing, isFalse);
      await emit('realtimeMeasureComplete');
      await tester.pump(const Duration(seconds: 2));
      expect(measured, isFalse);
      await emit('healthData', {
        'dataType': HealthType.bloodOxy.value,
        'dataValue': 98,
        'time': 1795890000,
      });
      expect(store.samples, isEmpty);
      await emit('healthData', {
        'dataType': HealthType.pressure.value,
        'dataValue': 42,
        'time': 1795890000,
      });
      expect(store.samples.single.type, 'pressure');
      expect(session.busy, isTrue);
      await expectLater(
        session.measure(RealtimeMetric.bloodOxy),
        throwsStateError,
      );
      await tester.pump(const Duration(seconds: 3));
      expect(measured, isTrue);
      expect(session.busy, isFalse);

      // The log case: acknowledged iOS start and an untyped end, but no
      // valid HR value (an unrelated metric must not satisfy the operation).
      final noSample = expectLater(
        session.measure(RealtimeMetric.hr),
        throwsA(isA<StateError>().having(
          (error) => error.message, 'message', contains('측정값을 보내지 않았어요'),
        )),
      );
      await tester.pump();
      await emit('realtimeMeasureComplete');
      final untypedTerminal = trace.events.lastWhere((e) => e.$1 == Observation.manualSdkTerminal);
      expect(untypedTerminal.$3, isNull);
      expect(untypedTerminal.$4, isNull);
      await emit('realtimeMeasureComplete', {'dataType': HealthType.hr.value});
      final typedNoCode = trace.events.lastWhere((e) => e.$1 == Observation.manualSdkTerminal);
      expect(typedNoCode.$3, isNull);
      expect(typedNoCode.$4, isNull);
      await emit('healthData', {
        'dataType': HealthType.hr.value,
        'dataValue': 0,
        'time': 1795890000,
      });
      await tester.pump(const Duration(seconds: 11));
      expect(session.busy, isTrue);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      await noSample;
      expect(session.busy, isFalse);
      expect(store.samples, hasLength(1));

      Object? wearFailure;
      final notWorn = session.measure(RealtimeMetric.hr).then<void>((_) {},
        onError: (Object error) => wearFailure = error,
      );
      await tester.pump();
      await emit('realtimeMeasureComplete', {
        'dataType': HealthType.bloodOxy.value, 'isSuccess': false, 'notWorn': true,
      });
      expect(session.busy, isTrue);
      expect(commands.last.arguments['state'], 1);
      await emit('realtimeMeasureComplete', {
        'dataType': HealthType.hr.value, 'isSuccess': false, 'notWorn': true,
      });
      expect(commands.last.arguments['state'], 0);
      await tester.pump(const Duration(seconds: 3));
      await notWorn;
      expect(wearFailure, isA<StateError>().having(
        (error) => error.message, 'message', contains('착용되지 않은 것으로'),
      ));
      expect(store.samples, hasLength(1));

      // Reproduce the real log timing without claiming the real SDK code is
      // known. A typed SDK failure at 4s is not an app 4s timeout and must
      // not store a sample or silently switch measuring modes.
      final startedBefore = trace.events
          .where((e) => e.$1 == Observation.manualDeviceStarted)
          .length;
      Object? earlyFailure;
      final attempt = session
          .measure(RealtimeMetric.hr)
          .then<void>((_) {}, onError: (Object error) => earlyFailure = error);
      await tester.pump();
      expect(
        trace.events
            .where((e) => e.$1 == Observation.manualDeviceStarted)
            .length,
        startedBefore,
      );
      await emit('realtimeMeasureStarted', {'dataType': HealthType.hr.value});
      expect(
        trace.events
            .where((e) => e.$1 == Observation.manualDeviceStarted)
            .length,
        startedBefore + 1,
      );
      await tester.pump(const Duration(seconds: 4));
      // Another metric's terminal must not stop this measurement.
      await emit('realtimeMeasureComplete', {
        'dataType': HealthType.bloodOxy.value,
        'isSuccess': false,
        'errorCode': 4,
      });
      expect(commands.last.arguments['state'], 1);
      await emit('realtimeMeasureComplete', {
        'dataType': HealthType.hr.value,
        'isSuccess': false,
        'errorCode': 4,
      });
      expect(commands.last.arguments['state'], 0);
      await tester.pump(const Duration(seconds: 3));
      await attempt;
      expect(earlyFailure, isA<StateError>());
      expect(
        trace.events.lastWhere((e) => e.$1 == Observation.manualFailed).$2,
        ManualFailureReason.sdkTerminalFailure,
      );
      expect(
        trace.events.lastWhere((e) => e.$1 == Observation.manualFailed).$3,
        4,
      );
      expect(
        trace.events.lastWhere((e) => e.$1 == Observation.manualSdkTerminal).$4,
        isFalse,
      );
      expect(store.samples, hasLength(1));
      expect(session.busy, isFalse);
      // Next same-ring measurement can succeed after stop/drain; prior
      // status does not poison the next operation.
      final next = session.measure(RealtimeMetric.hr);
      await tester.pump();
      await emit('healthData', {
        'dataType': HealthType.hr.value,
        'dataValue': 65,
        'time': 1795890000,
      });
      await emit('realtimeMeasureComplete', {
        'dataType': HealthType.hr.value,
        'isSuccess': true,
        'errorCode': 0,
      });
      final explicitOk = trace.events.lastWhere((e) => e.$1 == Observation.manualSdkTerminal);
      expect(explicitOk.$3, 0);
      expect(explicitOk.$4, isTrue);
      await tester.pump(const Duration(seconds: 3));
      await next;
      expect(store.samples, hasLength(2));
      // SDK link unavailable is distinct from generic error 4. Only this
      // explicitly flagged status requests recovery, after releasing the lock.
      Object? linkFailure;
      final unready = session.measure(RealtimeMetric.hr).then<void>(
        (_) {}, onError: (Object error) => linkFailure=error,
      );
      await tester.pump();
      await emit('realtimeMeasureComplete',{
        'dataType':HealthType.hr.value,'isSuccess':false,'errorCode':2,
        'linkUnavailable':true,
      });
      expect(session.ready,isFalse);
      expect(session.busy,isTrue);
      expect(commands.where((c)=>c.method=='reconnectDevice'),isEmpty);
      await tester.pump(const Duration(seconds:3));
      await unready;
      expect(linkFailure,isA<StateError>());
      expect(trace.events.lastWhere((e)=>e.$1==Observation.manualFailed).$2,ManualFailureReason.linkChanged);
      await tester.pump(const Duration(seconds:2));
      expect(commands.where((c)=>c.method=='reconnectDevice'),hasLength(1));
      await emit('functionMenu',ring.toMap());
      expect(session.ready,isTrue);
      expect(store.samples,hasLength(2));
      var visible = true;
      await controller.start(acceptRingTap: () => visible);
      await emit('touchEvent', {'action': 'doubleTap'});
      expect(controller.tapCount, 0);
      await emit('touchEvent', {'action': 'singleTap'});
      await emit('touchEvent', {'action': 'singleTap'});
      expect(controller.tapCount, 1);
      visible = false;
      await emit('touchEvent', {'action': 'singleTap'});
      expect(controller.tapCount, 1);
      await controller.stop();

      session.enterPicker();
      await emit('connectState', {'state': 'disconnected', 'uuid': ring.uuid});
      await tester.pump(const Duration(seconds: 3));
      expect(
        commands.where((call) => call.method == 'reconnectDevice'),
        hasLength(1),
      );
      session.leavePicker();
      expect(session.connected, isFalse);
      // The preceding recovery was only briefly ready, so its retry budget
      // is retained. Second recovery uses the documented next 6s backoff.
      await tester.pump(const Duration(seconds: 6));
      expect(
        commands.where((call) => call.method == 'reconnectDevice'),
        hasLength(2),
      );
      await emit('functionMenu', {
        'uuid': ring.uuid,
        'name': ring.name,
        'mac': ring.mac,
      });
      expect(session.connected, isTrue);
      await session.disconnect();
      await emit('connectState', {'state': 'disconnected', 'uuid': ring.uuid});
      await tester.pump(const Duration(seconds: 3));
      expect(
        commands.where((call) => call.method == 'reconnectDevice'),
        hasLength(2),
      );
    },
  );
  testWidgets(
    'refresh joins an in-flight request and finishes only after storage',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final store = _PendingHistoryStore(db);
      final session = RwfitSession(store: store);
      RingBackend.rwfit = session;
      final sync = RingSyncController();
      addTearDown(() {
        sync.dispose();
        session.dispose();
        RingBackend.rwfit = null;
        return db.close();
      });
      final messenger = tester.binding.defaultBinaryMessenger;
      const rpc = MethodChannel('rwfit_ble/methods');
      const events = MethodChannel('rwfit_ble/events');
      const codec = StandardMethodCodec();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(rpc, (call) async {
        calls.add(call.method);
        return {'code': 0, 'connected': false, 'power': 85};
      });
      Future<void> emit(
        String event, [
        Map<String, Object?> values = const {},
      ]) async {
        await messenger.handlePlatformMessage(
          events.name,
          codec.encodeSuccessEnvelope({'event': 'rwfit:$event', ...values}),
          (_) {},
        );
        await tester.pump();
      }

      await expectLater(
        session.refreshHistory(userInitiated: true),
        throwsA(isA<RingHistoryRefreshUnavailable>()),
      );
      expect(sync.status, RingSyncStatus.idle);
      final pairing = session.connect(
        const BleDevice(
          name: 'test',
          mac: 'test-ring',
          uuid: 'test-uuid',
          rssi: -55,
        ),
      );
      await tester.pump();
      await emit('functionMenu', {
        'uuid': 'test-uuid',
        'name': 'test',
        'mac': 'test-ring',
      });
      await pairing;
      expect(sync.status, RingSyncStatus.idle);
      final first = session.refreshHistory(userInitiated: true);
      expect(session.refreshHistory(userInitiated: true), same(first));
      var complete = false;
      first.then((_) => complete = true);
      await emit('syncResult', {
        'type': 'hr',
        'data': [
          {'items': <Object>[]},
        ],
      });
      await emit('syncFinish');
      expect(store.writes, hasLength(1));
      expect(complete, isFalse);
      expect(sync.status, RingSyncStatus.syncing);
      store.writes.single.complete();
      await tester.pump();
      await first;
      expect(complete, isTrue);
      expect(sync.status, RingSyncStatus.done);
      expect(session.lastSyncHadVitalSamples, isFalse);
      expect(
        session.lastHistoryMetrics.values,
        everyElement(HistoryMetricOutcome.noSampleObserved),
      );
      expect(calls.where((name) => name == 'syncAllHealthData'), hasLength(1));
      await session.refreshHistory();
      expect(calls.where((name) => name == 'syncAllHealthData'), hasLength(1));

      final second = session.refreshHistory(userInitiated: true);
      final failure = expectLater(second, throwsStateError);
      await emit('syncResult', {
        'type': 'hr',
        'data': [
          {'items': <Object>[]},
        ],
      });
      await emit('syncFinish');
      expect(store.writes, hasLength(2));
      expect(sync.status, RingSyncStatus.syncing);
      store.writes.last.completeError(StateError('synthetic storage failure'));
      await tester.pump();
      await failure;
      expect(sync.status, RingSyncStatus.error);
      expect(calls.where((name) => name == 'syncAllHealthData'), hasLength(2));
      final third = session.refreshHistory(userInitiated: true);
      await emit('syncResult', {
        'type': 'hr',
        'data': [
          {
            'items': [
              {'time': 1795890000, 'hr': 65},
            ],
          },
        ],
      });
      await emit('syncFinish');
      expect(store.writes, hasLength(3));
      expect(session.lastSyncHadVitalSamples, isFalse);
      expect(session.lastHistoryMetrics, isEmpty);
      store.writes.last.complete();
      await tester.pump();
      await third;
      expect(session.lastSyncHadVitalSamples, isTrue);
      expect(session.lastHistoryMetrics, {
        'hr': HistoryMetricOutcome.persistedResponse,
        'bo': HistoryMetricOutcome.noSampleObserved,
        'pressure': HistoryMetricOutcome.noSampleObserved,
      });
    },
  );
  testWidgets('failed automatic sync retries after backoff and never while inactive', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final session = RwfitSession(store: _TestStore(db));
    RingBackend.rwfit = session;
    final controller = RingSyncController();
    final messenger = tester.binding.defaultBinaryMessenger;
    const rpc = MethodChannel('rwfit_ble/methods');
    const events = MethodChannel('rwfit_ble/events');
    const codec = StandardMethodCodec();
    var attempts = 0;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(rpc, (call) async {
      if (call.method == 'syncAllHealthData') attempts++;
      return {'code': 0, 'connected': false, 'power': 85};
    });
    addTearDown(() async {
      controller.dispose();
      session.dispose();
      RingBackend.rwfit = null;
      await db.close();
    });
    Future<void> emit(String event, [Map<String, Object?> fields = const {}]) async {
      await messenger.handlePlatformMessage(events.name,
          codec.encodeSuccessEnvelope({'event': 'rwfit:$event', ...fields}), (_) {});
      await tester.pump();
    }

    const ring = BleDevice(name: 'test', mac: 'sample-2', uuid: 'sample-uuid-2', rssi: -55);
    final pairing = session.connect(ring);
    await tester.pump();
    await emit('functionMenu', ring.toMap());
    await pairing;
    controller.requestStartupRefresh();
    await tester.pump();
    expect(attempts, 1);
    await emit('syncError', {'message': 'synthetic transport failure'});
    expect(controller.status, RingSyncStatus.error);
    controller.setForeground(false);
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 1);
    controller.setForeground(true);
    await tester.pump();
    expect(attempts, 2);
    await emit('syncFinish'); // A successful but empty retry does not count.
    await tester.pump(const Duration(seconds: 8));
    expect(attempts, 3);
    await emit('syncError', {'message': 'second transient failure'});
    await session.disconnect();
    await tester.pump(const Duration(seconds: 25));
    expect(attempts, 3);
  });

  testWidgets('tagged late history waits for save then acknowledges and rejects foreign ring', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final store = _PendingHistoryStore(db);
    final session = RwfitSession(store: store);
    final messenger = tester.binding.defaultBinaryMessenger;
    const rpc = MethodChannel('rwfit_ble/methods');
    const events = MethodChannel('rwfit_ble/events');
    const codec = StandardMethodCodec();
    final acks = <String>[];
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(rpc, (call) async {
      if (call.method == 'acknowledgeHistoryBatch') {
        acks.add((call.arguments as Map)['id'] as String);
      }
      return {'code': 0, 'power': 80, 'connected': false};
    });
    addTearDown(() async {
      session.dispose();
      await db.close();
    });
    Future<void> emit(String name, Map<String, Object?> data) async {
      await messenger.handlePlatformMessage(
        events.name, codec.encodeSuccessEnvelope({'event': 'rwfit:$name', ...data}), (_) {});
      await tester.pump();
    }

    const ring = BleDevice(name: 'test', mac: 'primary-mac', uuid: 'primary', rssi: -55);
    final connecting = session.connect(ring);
    await tester.pump();
    await emit('functionMenu', ring.toMap());
    await connecting;
    expect(session.syncing, isFalse);
    session.setForeground(false);
    await tester.pump();
    final valid = <String, Object?>{
      'type': 'hr',
      'sourceRing': 'primary',
      'batchId': 'batch-1',
      'data': [{'items': [{'hr': 72, 'time': 1795890000}]}],
    };
    await emit('syncResult', {...valid, 'sourceRing': 'other', 'batchId': 'foreign'});
    expect(store.writes, isEmpty);
    await emit('syncResult', valid);
    await emit('syncResult', valid);
    expect(store.writes, hasLength(1));
    expect(acks, isEmpty);
    store.writes.single.complete();
    await tester.pump();
    expect(acks, ['batch-1']);
    await emit('syncResult', {...valid, 'batchId': null});
    expect(store.writes, hasLength(1));
  });

}
