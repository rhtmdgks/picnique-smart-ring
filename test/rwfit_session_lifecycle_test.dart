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

void main() {
  testWidgets(
    'iOS completion, serialized metric switch, touch and link state',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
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
        isEmpty,
      );
      session.leavePicker();
      expect(session.connected, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(
        commands.where((call) => call.method == 'reconnectDevice'),
        hasLength(1),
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
        hasLength(1),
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
