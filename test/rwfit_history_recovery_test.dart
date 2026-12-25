import 'package:drift/native.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shared_preferences/shared_preferences.dart';

const events = MethodChannel('rwfit_ble/events');
const methods = MethodChannel('rwfit_ble/methods');
const ring = BleDevice(
  name: 'fixture',
  mac: 'unit',
  uuid: 'unit-ring',
  rssi: -55,
);
DateTime hour(int h, [int m = 0]) => DateTime.utc(2026, 1, 8, h, m);

class _App {
  _App(this.t);
  final WidgetTester t;
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  late final session = RwfitSession(
    otaJournal: _EmptyJournal(),
    store: RwfitHistoryStore(db),
  );
  late final sync = RingSyncController();
  final requests = <String>[];
  final monitoringReads = <String>[];
  final monitoringWrites = <String>[];
  int reconnects = 0;
  final acks = <String>[];
  final inbox = <Map<String, dynamic>>[];
  bool enabled = true;
  bool monitoringReadable = true;
  bool failAck = false;
  DateTime now = hour(12, 12);
  Future<void> open({bool settings = true}) async {
    SharedPreferences.setMockInitialValues({});
    RingBackend.rwfit = session;
    session.historyNow = () => now;
    sync.setForeground(true);
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(methods, (call) async {
      if (call.method == 'reconnectDevice') reconnects++;
      if (call.method.startsWith('setTimed')) monitoringWrites.add(call.method);
      if (call.method.startsWith('getTimed')) {
        monitoringReads.add(call.method);
        if (!monitoringReadable) return {'code': -2};
        return {
          'code': 0,
          'isOpen': enabled,
          'duration': call.method == 'getTimedHeartRate' ? 30 : 60,
        };
      }
      if (call.method == 'syncAllHealthData') {
        requests.add((call.arguments as Map)['requestId'] as String);
      }
      if (call.method == 'acknowledgeHistoryBatch') {
        if (failAck) return {'code': -3};
        final id = (call.arguments as Map)['id'] as String;
        acks.add(id);
        inbox.removeWhere((batch) => batch['batchId'] == id);
      }
      if (call.method == 'pendingHistoryBatches') {
        return {'code': 0, 'batches': inbox};
      }
      return {'code': 0, 'connected': false, 'power': 80};
    });
    addTearDown(() async {
      sync.dispose();
      session.dispose();
      RingBackend.rwfit = null;
      await db.close();
    });
    final connecting = session.connect(ring);
    await t.pump();
    await menu();
    await connecting;
    if (settings) await session.readMonitoring();
  }

  Future<void> emit(
    String event, [
    Map<String, dynamic> data = const {},
  ]) async {
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': 'rwfit:$event',
        ...data,
      }),
      (_) {},
    );
    await t.pump();
  }

  Future<void> menu() => emit('functionMenu', ring.toMap());
  Future<void> drop() =>
      emit('connectState', {'state': 'disconnected', 'uuid': ring.uuid});
  Future<void> finish([String? request]) =>
      emit('syncFinish', {'requestId': request ?? requests.last});
  void foreground(bool value) {
    session.setForeground(value);
    sync.setForeground(value);
  }

  Future<void> advance(int sec) => t.pump(Duration(seconds: sec));
  Map<String, dynamic> batch(String metric, List<DateTime> times, String id) =>
      {
        'sourceRing': ring.uuid,
        'batchId': id,
        'type': metric,
        'data': [
          {
            'items': [
              for (final time in times)
                {
                  'time': time.millisecondsSinceEpoch ~/ 1000,
                  metric == 'bo' ? 'bloodOxy' : metric: 42,
                },
            ],
          },
        ],
      };
}

class _EmptyJournal implements OtaJournal {
  @override
  Future<OtaPending?> read() async => null;
  @override
  Future<void> write(OtaPending value) async {}
  @override
  Future<void> clear() async {}
}

class _Fails extends RwfitHistoryStore {
  _Fails(super.db);
  @override
  Future<void> save(String deviceId, SyncResult result) async {
    throw StateError('synthetic write failure');
  }
}

void main() {
  testWidgets('empty reconnect transfer reads real cadence without opening settings',
      (t) async {
    final app = _App(t);
    await app.open(settings: false);
    expect(app.monitoringReads, isEmpty);
    await app.drop();
    app.now = hour(13, 2);
    await app.menu();
    await app.advance(3);
    expect(app.requests, hasLength(1));
    expect(app.monitoringReads, isEmpty);
    await app.finish();
    await app.advance(1);
    expect(app.monitoringReads, [
      'getTimedHeartRate', 'getTimedBloodOxygen', 'getTimedStress',
    ]);
    expect(app.monitoringWrites, isEmpty);
    expect(app.session.pendingPeriodicHistory, containsAll(['hr', 'bo', 'pressure']));
    expect(app.sync.historyPending, isTrue);
    await app.advance(30);
    expect(app.requests, hasLength(2));
    await app.finish();
    expect(app.monitoringReads, hasLength(3));
  });

  testWidgets(
    'long exclusive work defers recovery until release with one fresh delay',
    (t) async {
      final a = _App(t);
      await a.open();
      final owner = RingSessionArbiter.instance;
      addTearDown(owner.exitToBackground);
      expect(owner.enter(RingSessionMode.rosaryTouch), isTrue);
      await a.drop();
      await a.advance(301);
      expect(a.reconnects, 0);
      owner.exitToBackground();
      await a.advance(1);
      expect(a.reconnects, 0);
      await a.advance(1);
      expect(a.reconnects, 1);
      await a.menu();
    },
  );

  testWidgets(
    'an interrupted transfer without a link drop retries each unanswered enabled metric',
    (t) async {
      final a = _App(t);
      await a.open();
      a.sync.requestHealthcareEntryRefresh();
      await t.pump();
      await a.emit('syncError', {'requestId': a.requests.single});
      await a.advance(31);
      expect(a.requests, hasLength(2));
      await a.emit('syncResult', {
        ...a.batch('hr', [hour(12)], 'only-hr'),
        'requestId': a.requests.last,
      });
      await a.finish();
      expect(a.session.pendingPeriodicHistory, {'bo', 'pressure'});
      expect(a.session.hasUnfilledKnownPeriodicGap, isFalse);
      await a.advance(91);
      expect(a.requests, hasLength(3));
      await a.emit('syncResult', {
        ...a.batch('bo', [hour(12)], 'stale'),
        'requestId': a.requests.first,
      });
      await a.finish();
      expect(a.session.pendingPeriodicHistory, {'bo', 'pressure'});
      await a.emit('syncResult', {
        ...a.batch('bo', [hour(12)], 'late'),
        'requestId': a.requests.last,
      });
      expect(a.session.pendingPeriodicHistory, {'pressure'});
      a.enabled = false;
      await a.session.readMonitoring();
      await a.advance(310);
      expect(a.session.pendingPeriodicHistory, isEmpty);
      expect(a.requests, hasLength(3));
    },
  );

  testWidgets(
    'a process restart during a drop retains only an unconfirmed hint',
    (t) async {
      final a = _App(t);
      await a.open();
      a.foreground(false);
      await a.drop();
      final restarted = RwfitSession(
        store: RwfitHistoryStore(a.db),
        otaJournal: _EmptyJournal(),
      );
      addTearDown(restarted.dispose);
      restarted.historyNow = () => hour(15);
      await restarted.restoreBinding();
      final connecting = restarted.reconnectSaved();
      await t.pump();
      await a.menu();
      await connecting;
      expect(restarted.pendingPeriodicHistory, {'hr', 'bo', 'pressure'});
      expect(restarted.hasUnfilledKnownPeriodicGap, isFalse);
      expect(restarted.hasConfiguredHistoryWindow, isFalse);
    },
  );

  testWidgets('a restarted app requests the same ring without opening a chart', (t) async {
    final a = _App(t);
    await a.open();
    a.foreground(false);
    await a.drop();
    final restarted = RwfitSession(
      store: RwfitHistoryStore(a.db),
      otaJournal: _EmptyJournal(),
    );
    addTearDown(restarted.dispose);
    restarted.historyNow = () => hour(15);
    await restarted.restoreBinding();
    RingBackend.rwfit = restarted;
    final controller = RingSyncController();
    addTearDown(controller.dispose);
    final connecting = restarted.reconnectSaved();
    await t.pump();
    await a.menu();
    await connecting;
    expect(a.requests, isEmpty);
    await a.advance(4);
    expect(a.requests, hasLength(1));
    await a.finish();
    expect(restarted.pendingPeriodicHistory, {'hr', 'bo', 'pressure'});
  });

  testWidgets(
    'an acknowledged HR-only batch cannot erase pending oxygen or stress on restart',
    (t) async {
      final a = _App(t);
      await a.open();
      a.foreground(false);
      await a.drop();
      a.now = hour(14);
      await a.menu();
      await a.emit(
        'syncResult',
        a.batch('hr', [hour(12, 30), hour(13), hour(13, 30)], 'saved'),
      );
      expect(a.acks, ['saved']);
      expect(a.inbox, isEmpty);
      final restarted = RwfitSession(
        store: RwfitHistoryStore(a.db),
        otaJournal: _EmptyJournal(),
      );
      addTearDown(restarted.dispose);
      await restarted.restoreBinding();
      expect(restarted.pendingPeriodicHistory, {'bo', 'pressure'});
      expect(restarted.hasUnfilledKnownPeriodicGap, isFalse);
      expect(a.requests, isEmpty);
    },
  );

  testWidgets('an explicit SDK authentication failure stops blind reconnects', (
    t,
  ) async {
    final a = _App(t);
    await a.open();
    await a.emit('connectState', {
      'state': 'disconnected',
      'uuid': ring.uuid,
      'reason': 'authFailed',
    });
    a.foreground(false);
    a.foreground(true);
    await a.advance(40);
    expect(a.reconnects, 0);
    expect(a.requests, isEmpty);
  });
  testWidgets('briefly ready links do not reset radio backoff', (t) async {
    final a = _App(t);
    await a.open();
    await a.drop();
    await a.advance(2);
    expect(a.reconnects, 1);
    await a.menu();
    await a.drop();
    await a.advance(3);
    expect(a.reconnects, 1);
    await a.advance(3);
    expect(a.reconnects, 2);
    await a.menu();
  });

  testWidgets(
    'restart offline replays valid later batches across midnight and never a foreign peer',
    (t) async {
      final a = _App(t);
      await a.open();
      a.inbox.addAll([
        {
          ...a.batch('hr', [], 'malformed'),
          'data': ['invalid'],
        },
        {
          ...a.batch('bo', [hour(9)], 'foreign'),
          'sourceRing': 'other',
        },
        a.batch('bo', [hour(23, 59), hour(24, 1)], 'valid'),
      ]);
      final restarted = RwfitSession(
        otaJournal: _EmptyJournal(),
        store: RwfitHistoryStore(a.db),
      );
      addTearDown(restarted.dispose);
      await restarted.restoreBinding();
      expect(restarted.ready, isFalse);
      expect(a.requests, isEmpty);
      expect(a.acks, ['valid']);
      final rows = await a.db.select(a.db.bloodOxygenDetails).get();
      expect(
        rows.map((r) => r.date.toUtc()),
        unorderedEquals([hour(23, 59), hour(24, 1)]),
      );
    },
  );
  testWidgets(
    'failed storage or acknowledgement retains batch and replay stays idempotent',
    (t) async {
      final a = _App(t);
      await a.open();
      a.inbox.add(a.batch('pressure', [hour(12)], 'stored'));
      final failed = RwfitSession(
        otaJournal: _EmptyJournal(),
        store: _Fails(a.db),
      );
      addTearDown(failed.dispose);
      await failed.restoreBinding();
      expect(a.acks, isEmpty);
      expect(a.inbox, hasLength(1));
      a.failAck = true;
      final restarted = RwfitSession(
        otaJournal: _EmptyJournal(),
        store: RwfitHistoryStore(a.db),
      );
      addTearDown(restarted.dispose);
      await restarted.restoreBinding();
      expect(a.acks, isEmpty);
      expect(await a.db.select(a.db.stressDetails).get(), hasLength(1));
      a.failAck = false;
      final replay = RwfitSession(
        otaJournal: _EmptyJournal(),
        store: RwfitHistoryStore(a.db),
      );
      addTearDown(replay.dispose);
      await replay.restoreBinding();
      expect(a.acks, ['stored']);
      expect(await a.db.select(a.db.stressDetails).get(), hasLength(1));
    },
  );

  testWidgets('empty replies move to slow recovery without dropping the gap', (
    t,
  ) async {
    final a = _App(t);
    await a.open();
    await a.drop();
    a.now = hour(15);
    await a.menu();
    await a.advance(4);
    await a.finish();
    for (final delay in [30, 90, 300]) {
      final count = a.requests.length;
      a.sync.requestHealthcareEntryRefresh();
      await a.advance(delay - 1);
      expect(a.requests, hasLength(count));
      await a.advance(1);
      expect(a.requests, hasLength(count + 1));
      await a.finish();
    }
    await a.advance(3599);
    expect(a.requests, hasLength(4));
    expect(a.session.pendingPeriodicHistory, {'hr', 'bo', 'pressure'});
    await a.advance(1);
    expect(a.requests, hasLength(5));
    final recoveryId = a.requests.last;
    for (final metric in ['hr', 'bo', 'pressure']) {
      await a.emit('syncResult', {
        ...a.batch(metric, [
          hour(12, 30), hour(13), hour(13, 30), hour(14), hour(14, 30),
        ], 'late-$metric'),
        'requestId': recoveryId,
      });
    }
    await a.finish();
    expect(a.session.pendingPeriodicHistory, isEmpty);
    await a.advance(3601);
    expect(a.requests, hasLength(5));
  });
  testWidgets(
    'another drop during transfer coalesces and ignores the prior terminal callback',
    (t) async {
      final a = _App(t);
      await a.open();
      await a.drop();
      a.now = hour(13);
      await a.menu();
      await a.advance(4);
      expect(a.requests, hasLength(1));
      await a.drop();
      a.now = hour(14);
      await a.menu();
      await a.advance(5);
      expect(a.requests, hasLength(1));
      await a.advance(26);
      expect(a.requests, hasLength(2));
      await a.finish(a.requests.first);
      expect(a.session.syncing, isTrue);
      await a.finish();
    },
  );

  testWidgets(
    'foreground entry keeps two provisional metrics after HR-only background catchup',
    (t) async {
      final a = _App(t);
      await a.open();
      a.foreground(false);
      await a.drop();
      a.now = hour(15);
      await a.menu();
      await a.emit(
        'syncResult',
        a.batch('hr', [
          hour(12, 30),
          hour(13),
          hour(13, 30),
          hour(14),
          hour(14, 30),
        ], 'hr-inbox'),
      );
      expect(a.session.pendingPeriodicHistory, {'bo', 'pressure'});
      await a.advance(45);
      expect(a.requests, isEmpty);
      a.foreground(true);
      a.sync.requestHealthcareEntryRefresh();
      await a.advance(3);
      expect(a.requests, hasLength(1));
      await a.emit('syncResult', {
        ...a.batch('bo', [hour(15)], 'later'),
        'requestId': a.requests.single,
      });
      await a.finish();
      expect(a.sync.status, RingSyncStatus.done);
      expect(a.session.pendingPeriodicHistory, {'bo', 'pressure'});
      await a.advance(31);
      expect(a.requests, hasLength(2));
      await a.finish(a.requests.first);
      expect(a.session.syncing, isTrue);
      await a.finish();
      final bo = a.batch('bo', [hour(13), hour(14)], 'late');
      await a.emit('syncResult', {...bo, 'sourceRing': 'different'});
      expect(a.acks, isNot(contains('late')));
      await a.emit('syncResult', bo);
      await a.emit('syncResult', bo);
      expect(a.session.pendingPeriodicHistory, {'pressure'});
      expect((await a.db.select(a.db.bloodOxygenDetails).get()).length, 3);
      await a.emit(
        'syncResult',
        a.batch('pressure', [hour(13), hour(14)], 'stress'),
      );
      expect(a.session.pendingPeriodicHistory, isEmpty);
      await a.advance(360);
      expect(a.requests, hasLength(2));
    },
  );
  testWidgets(
    'two drops join a stable-link request, defer to OTA and stop on OFF',
    (t) async {
      final a = _App(t);
      await a.open();
      await a.drop();
      a.now = hour(13);
      await a.menu();
      await a.advance(1);
      await a.drop();
      a.now = hour(14);
      await a.menu();
      a.sync.requestHealthcareEntryRefresh();
      expect(a.requests, isEmpty);
      final arbiter = RingSessionArbiter.instance;
      expect(arbiter.enter(RingSessionMode.firmwareUpdate), isTrue);
      await a.advance(6);
      expect(a.requests, isEmpty);
      arbiter.exitToBackground();
      await a.advance(1);
      expect(a.requests, hasLength(1));
      await a.finish();
      a.enabled = false;
      await a.session.readMonitoring();
      expect(a.session.pendingPeriodicHistory, isEmpty);
      await a.advance(500);
      expect(a.requests, hasLength(1));
    },
  );
  testWidgets(
    'cold reconnect with unknown settings has one conservative retry',
    (t) async {
      final a = _App(t);
      a.monitoringReadable = false;
      await a.open(settings: false);
      await a.drop();
      a.now = hour(14);
      await a.menu();
      await a.advance(4);
      await a.finish();
      await a.advance(31);
      expect(a.requests, hasLength(2));
      await a.finish();
      await a.advance(600);
      expect(a.requests, hasLength(2));
    },
  );
  testWidgets('manual disconnect cancels unfinished recovery', (t) async {
    final a = _App(t);
    await a.open();
    await a.drop();
    a.now = hour(14);
    await a.menu();
    await a.advance(4);
    await a.finish();
    await a.session.disconnect();
    await a.advance(400);
    expect(a.requests, hasLength(1));
    expect(a.session.pendingPeriodicHistory, isEmpty);
  });
}
