import 'package:drift/native.dart';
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
  late final session = RwfitSession(store: RwfitHistoryStore(db));
  late final sync = RingSyncController();
  final requests = <String>[];
  final acks = <String>[];
  final inbox = <Map<String, dynamic>>[];
  bool enabled = true;
  DateTime now = hour(12, 12);
  Future<void> open({bool settings = true}) async {
    SharedPreferences.setMockInitialValues({});
    RingBackend.rwfit = session;
    session.historyNow = () => now;
    sync.setForeground(true);
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(methods, (call) async {
      if (call.method.startsWith('getTimed')) {
        return {
          'code': 0,
          'isOpen': enabled,
          'duration': call.method == 'getTimedHeartRate' ? 30 : 60,
        };
      }
      if (call.method == 'syncAllHealthData')
        requests.add((call.arguments as Map)['requestId'] as String);
      if (call.method == 'acknowledgeHistoryBatch')
        acks.add((call.arguments as Map)['id'] as String);
      if (call.method == 'pendingHistoryBatches')
        return {'code': 0, 'batches': inbox};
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

void main() {
  testWidgets('late or empty replies do not restart an unlimited retry loop', (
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
    await a.advance(1800);
    expect(a.requests, hasLength(4));
    expect(a.session.pendingPeriodicHistory, {'hr', 'bo', 'pressure'});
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
