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
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_rosary_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';
import 'package:provider/provider.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:shared_preferences/shared_preferences.dart';

const _events = MethodChannel('rwfit_ble/events');
const _methods = MethodChannel('rwfit_ble/methods');
final _record = find.byKey(const ValueKey('rosary-record'));
final _manual = find.byKey(const ValueKey('rosary-increment'));

class _Page {
  _Page(this.t, this.platform);
  final WidgetTester t;
  final TargetPlatform platform;
  final calls = <String>[];
  final methods = <String>[];
  bool traceEnabled = false;
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  late final ring = RwfitSession(store: RwfitHistoryStore(db));
  late final peer = BleDevice(
    name: displayName,
    mac: 'sample',
    uuid: platform == TargetPlatform.iOS ? 'test' : null,
    rssi: -50,
  );
  String displayName = 'Test';
  String model = 'SY17B';
  Completer<void>? modelRead;
  int modelRequests = 0;
  bool modelError = false;
  bool armed = false;
  bool reject = false;
  Completer<void>? probe;
  int? probeError;
  bool malformedProbe = false;
  bool powerError = false;
  final reads = <String>[];
  Completer<void>? delayed;
  Completer<void>? reading;
  Future<void> open({
    bool linked = true,
    bool? support = true,
    bool menuPending = false,
  }) async {
    debugDefaultTargetPlatformOverride = platform;
    SharedPreferences.setMockInitialValues({});
    DbManager.I.setForTesting(db);
    RingBackend.rwfit = ring;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(() async {
      t.view.reset();
      ring.dispose();
      RingBackend.rwfit = null;
      debugDefaultTargetPlatformOverride = null;
      await DbManager.I.close();
    });
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_events, (_) async => null);
    messenger.setMockMethodCallHandler(_methods, (c) async {
      methods.add(c.method);
      if (c.method == 'initSDK') {
        traceEnabled = (c.arguments as Map)['rosaryDiagnostics'] == true;
      }
      if (c.method == 'getFirmwareVersion') {
        modelRequests++;
        final result = model;
        await modelRead?.future;
        if (modelError) return {'code': -1};
        return {'code': 0, 'deviceClazz': result, 'deviceNo': '1.0.0'};
      }
      if (c.method == 'getPower' || c.method == 'getCountControl') {
        reads.add(c.method);
        if (powerError && c.method == 'getPower') return {'code': -1};
      }
      if (c.method == 'setCountControl') {
        final next = (c.arguments as Map)['armed'] as bool;
        calls.add(next ? 'arm' : 'disarm');
        if (next) await delayed?.future;
        if (reject) return {'code': -1};
        armed = next;
      }
      if (c.method == 'getCountControl') {
        final isProbe = calls.isEmpty || calls.last != 'arm';
        calls.add('get');
        if (isProbe) {
          await probe?.future;
          if (probeError != null) return {'code': probeError};
          if (malformedProbe) return {'code': 0, 'armed': 1};
        } else {
          await reading?.future;
        }
      }
      return {'code': 0, 'armed': armed, 'connected': false, 'power': 80};
    });
    if (linked) {
      final connecting = ring.connect(peer);
      await t.pump();
      if (!menuPending) {
        await menu(support);
        await connecting;
      } else {
        await emit('connectState', {...peer.toMap(), 'state': 'connected'});
      }
    }
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => Ring(),
        child: sh.ShadcnApp(
          theme: picniqueTheme,
          home: const CatholicRosaryScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('기록을 시작하시려면 클릭하세요.'), findsOneWidget);
    await tap(_record);
  }

  Future<void> tap(Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Future<void> emit(String event, Map<String, Object?> data) async {
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      _events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': 'rwfit:$event',
        ...data,
      }),
      (_) {},
    );
    await t.pump();
  }

  Future<void> menu(bool? supported) => emit('functionMenu', {
    ...peer.toMap(),
    'supportMenu': {'isSupportCountControl': ?supported},
  });
  Future<void> count(int value, {int seconds = 0}) => emit('ringCount', {
    'count': value,
    'timestampSec': DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds,
  });
  Future<void> iosPush(
    int value, {
    int clockOffset = 0,
    int arrivalOffset = 0,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return emit('ringCount', {
      'count': value,
      'timestampSec': now ~/ 1000 + clockOffset,
      'receivedAtMs': now + arrivalOffset,
    });
  }

  Future<void> touch() => emit('touchEvent', {'action': 'singleTap'});
  void expectCount(int count) => expect(find.text('$count 단'), findsOneWidget);
  Future<void> finish(int count) async {
    await tap(_record);
    await this.count(123);
    expectCount(count);
    expect((await db.select(db.rosarySessions).getSingle()).tapCount, count);
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }
}

void main() {
  if (const bool.fromEnvironment('PICNIQUE_ROSARY_DIAGNOSTICS')) {
    for (final model in ['SY17B', 'SY17A', 'OTHER']) {
      for (final flag in [true, false, null]) {
        testWidgets('R6 debug observer $model menu $flag stays read-only', (
          t,
        ) async {
          final page = _Page(t, TargetPlatform.iOS)..model = model;
          await page.open(support: flag);
          expect(page.calls, isEmpty);
          expect(page.traceEnabled, isTrue);
          expect(page.modelRequests, 1);
          expect(find.textContaining('R6 · '), findsOneWidget);
          await page.emit('countControl', {'armed': true});
          await page.iosPush(41);
          await page.touch();
          await page.menu(true);
          await page.iosPush(42);
          page.expectCount(0);
          await page.tap(_manual);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          await t.pump();
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await t.pumpAndSettle();
          await page.finish(1);
          expect(page.calls, isEmpty);
          expect(
            page.methods.where(
              {
                'controlSensorRaw',
                'ringOta',
                'getCountControl',
                'setCountControl',
              }.contains,
            ),
            isEmpty,
          );
        });
      }
    }
    testWidgets('R6 debug no menu never reads firmware or changes count', (
      t,
    ) async {
      final page = _Page(t, TargetPlatform.iOS);
      await page.open(menuPending: true);
      expect(find.text('R6 · MENU WAIT'), findsOneWidget);
      await page.touch();
      await page.iosPush(19);
      expect(page.modelRequests, 0);
      await page.menu(false);
      await t.pumpAndSettle();
      expect(page.modelRequests, 1);
      await page.finish(0);
      expect(page.calls, isEmpty);
    });
    testWidgets('R6 debug native traces reach console before UI filtering', (
      t,
    ) async {
      final page = _Page(t, TargetPlatform.iOS)..model = 'SY17A';
      await page.open(support: false);
      final previous = debugPrint;
      final lines = <String>[];
      const labels = [
        'L2 CAPS_RX SDK_MENU_OBJECT',
        'L2 COUNT_FLAG decoded=false RAW_PRESENCE UNKNOWN',
        'L2 TOUCH_EVENT keyType=1 touchType=1 SINGLE_TAP',
        'L2 TOUCH_EVENT keyType=1 touchType=5 SHAKE',
        'L2 TOUCH_EVENT OTHER_KEY',
        'L2 PUSH COUNT_CONTROL',
        'L2 PUSH MUSLIM_COUNT',
      ];
      try {
        debugPrint = (String? line, {int? wrapWidth}) {
          if (line != null && line.startsWith('[ROSARY R6]')) lines.add(line);
        };
        for (final label in labels) {
          await page.emit('rosaryTrace', {
            'label': label,
            'ignored': 'private',
          });
        }
        await page.emit('rosaryTrace', {'label': 12});
        await page.touch();
        await page.iosPush(12);
      } finally {
        debugPrint = previous;
      }
      expect(lines, [for (final label in labels) '[ROSARY R6] $label']);
      await page.finish(0);
      expect(page.calls, isEmpty);
    });
    testWidgets('R6 debug iOS setting leaves Android R5 unchanged', (t) async {
      final page = _Page(t, TargetPlatform.android);
      await page.open();
      expect(page.traceEnabled, isFalse);
      await page.count(19);
      await page.finish(1);
      expect(page.calls, ['get', 'arm', 'get', 'disarm']);
    });
    return;
  }

  testWidgets('R5 standard iOS never enables the debug observer', (t) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open();
    expect(page.traceEnabled, isFalse);
    expect(find.textContaining('R5 · '), findsOneWidget);
    await page.iosPush(1);
    await page.finish(1);
    expect(page.calls, ['get', 'arm', 'get', 'disarm']);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final flag in [false, null]) {
      testWidgets('Passive SY17B $platform flag $flag never queries or arms', (
        t,
      ) async {
        final page = _Page(t, platform);
        await page.open(support: flag);
        expect(page.calls, isEmpty);
        await t.pump(const Duration(seconds: 7));
        await page.emit('countControl', {'armed': true});
        await page.count(12, seconds: -10);
        await page.count(13);
        await page.touch();
        await page.count(13);
        await page.count(14);
        await page.tap(_manual);
        await page.finish(3);
        expect(page.calls, isEmpty);
      });
    }
    testWidgets('Passive SY17B $platform status alone is never a tap', (
      t,
    ) async {
      final page = _Page(t, platform);
      await page.open(support: false);
      await page.emit('countControl', {'armed': false});
      await page.count(90);
      await page.emit('countControl', {'armed': true});
      page.expectCount(0);
      await page.count(91);
      await page.emit('countControl', {'armed': false});
      await page.count(92);
      await page.emit('countControl', {'armed': true});
      await page.count(93);
      await page.finish(2);
      expect(page.calls, isEmpty);
    });
    testWidgets(
      'Passive SY17B $platform revoking support cancels pending arm',
      (t) async {
        final page = _Page(t, platform)..probe = Completer<void>();
        await page.open();
        await page.menu(false);
        page.probe!.complete();
        await t.pumpAndSettle();
        await page.count(13);
        await page.finish(1);
        expect(page.calls, ['get']);
      },
    );
    testWidgets(
      'Passive SY17B $platform live taps during model check wait for verification',
      (t) async {
        final page = _Page(t, platform)..modelRead = Completer<void>();
        await page.open(support: false);
        await page.count(24);
        await page.count(24);
        await page.count(25);
        await page.touch();
        page.expectCount(0);
        page.modelRead!.complete();
        await t.pumpAndSettle();
        await page.finish(2);
        expect(page.calls, isEmpty);
      },
    );
  }

  testWidgets(
    'SY17B reply from before disconnect cannot authorize a new link',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..modelRead = Completer<void>();
      await page.open();
      await page.emit('connectState', {
        ...page.peer.toMap(),
        'state': 'disconnected',
      });
      page.model = 'SY17A';
      await page.menu(true);
      page.modelRead!.complete();
      await t.pumpAndSettle();
      await page.iosPush(19);
      await page.touch();
      await page.finish(0);
      expect(page.calls, isEmpty);
      expect(page.modelRequests, 2);
    },
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final flag in [false, true]) {
      testWidgets(
        'SY17A $platform manual only despite a B name and flag $flag',
        (t) async {
          final page = _Page(t, platform)
            ..model = 'SY-17-A'
            ..displayName = 'SY17B';
          await page.open(support: flag);
          expect(page.ring.ready, isTrue);
          expect(RingSessionArbiter.instance.backgroundOpsAllowed, isTrue);
          expect(find.text('R5 · SY17A · MANUAL'), findsOneWidget);
          await page.touch();
          await page.emit('countControl', {'armed': true});
          await page.iosPush(59);
          await page.count(60);
          await page.tap(_manual);
          await page.finish(1);
          expect(page.calls, isEmpty);
          expect(page.modelRequests, 1);
        },
      );
    }
    testWidgets(
      'SY17A $platform provisional taps are discarded on model response',
      (t) async {
        final page = _Page(t, platform)
          ..model = 'SY17A'
          ..modelRead = Completer<void>();
        await page.open(support: false);
        await page.count(24);
        await page.touch();
        page.modelRead!.complete();
        await t.pumpAndSettle();
        await page.finish(0);
        expect(page.calls, isEmpty);
      },
    );
    testWidgets('SY17B $platform SDK model wins over A display name', (
      t,
    ) async {
      final page = _Page(t, platform)
        ..model = 'SY-17-B'
        ..displayName = 'SY17A';
      await page.open();
      await page.count(40);
      await page.touch();
      await page.count(40);
      await page.count(41);
      await page.finish(2);
      expect(page.modelRequests, 1);
      expect(page.calls, ['get', 'arm', 'get', 'disarm']);
    });
  }
  for (final model in ['SY17A', '', 'OTHER', 'SY17B-PRO', 'UNKNOWN SY17B']) {
    testWidgets('SY17 manual fallback for SDK model [$model]', (t) async {
      final page = _Page(t, TargetPlatform.iOS)
        ..model = model
        ..displayName = 'SY17B';
      await page.open(support: false);
      await page.touch();
      await page.iosPush(36);
      await page.tap(_manual);
      await page.finish(1);
      expect(page.calls, isEmpty);
    });
  }
  testWidgets('SY17 failed model read never enables ring input', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..modelError = true;
    await page.open();
    await page.touch();
    await page.iosPush(77);
    await page.finish(0);
    expect(page.calls, isEmpty);
  });
  testWidgets('SY17 delayed B read never authorizes an unverified session', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)..modelRead = Completer<void>();
    await page.open();
    await page.touch();
    await page.iosPush(34);
    await t.pump(const Duration(seconds: 6));
    page.modelRead!.complete();
    await t.pumpAndSettle();
    await page.iosPush(35);
    await page.tap(_manual);
    await page.finish(1);
    expect(page.calls, isEmpty);
  });
  testWidgets(
    'SY17 reconnect discards previously verified model and legacy taps',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..armed = true;
      await page.open();
      await page.iosPush(4);
      await page.emit('connectState', {
        ...page.peer.toMap(),
        'state': 'disconnected',
      });
      page.model = 'SY17A';
      await page.menu(true);
      await t.pumpAndSettle();
      await page.touch();
      await page.iosPush(5);
      await page.finish(1);
      expect(page.modelRequests, 2);
      expect(page.calls, ['get']);
    },
  );
  testWidgets('SY17B M1 delayed SDK error cannot cause a write', (t) async {
    final page = _Page(t, TargetPlatform.iOS)
      ..probe = Completer<void>()
      ..probeError = 3;
    await page.open(support: true);
    await t.pump(const Duration(seconds: 6));
    page.probe!.complete();
    await t.pumpAndSettle();
    expect(find.text('R5 · SY17B · M1 · LATE ERR 3'), findsOneWidget);
    await page.tap(_manual);
    await page.finish(1);
    expect(page.calls, ['get']);
  });

  testWidgets(
    'R4 iOS status ON during an unanswered read admits fresh live taps immediately',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
      await page.open(support: true);
      await page.emit('countControl', {'armed': true});
      await page.iosPush(70);
      await page.iosPush(70);
      await page.iosPush(71);
      final counted = find.text('2 단').evaluate().length;
      await t.pump(const Duration(seconds: 6));
      page.probe!.complete();
      await t.pumpAndSettle();
      await page.finish(2);
      expect(page.calls, ['get']);
      expect(counted, 1);
    },
  );

  testWidgets(
    'R4 iOS OFF then ON after read timeout unblocks real input without toggling',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
      await page.open(support: true);
      await page.emit('countControl', {'armed': false});
      await t.pump(const Duration(seconds: 6));
      await page.emit('countControl', {'armed': true});
      await page.iosPush(93);
      page.probe!.complete();
      await t.pumpAndSettle();
      await page.finish(1);
      expect(page.calls, ['get']);
    },
  );

  testWidgets(
    'R4 iOS pending prior callback does not masquerade as another read timeout',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
      await page.open(support: true);
      await t.pump(const Duration(seconds: 6));
      await page.tap(_record);
      await page.tap(_record);
      await t.pump(const Duration(seconds: 6));
      final queued = find
          .text('R5 · SY17B · M1 · QUEUE WAIT · LEGACY')
          .evaluate()
          .length;
      await page.iosPush(93);
      page.probe!.complete();
      await t.pumpAndSettle();
      final live = find.text('1 단').evaluate().length;
      await page.tap(_record);
      await t.pumpWidget(const SizedBox());
      expect(page.calls, ['get']);
      expect(queued, 1);
      expect(live, 1);
    },
  );

  for (final failed in [true, false]) {
    testWidgets(
      'R4 iOS compares count timeout with existing power read (failed=$failed)',
      (t) async {
        final page = _Page(t, TargetPlatform.iOS)
          ..probe = Completer<void>()
          ..powerError = failed;
        await page.open(support: true);
        await t.pump(const Duration(seconds: 6));
        final marker = failed ? 'BAT ?' : 'BAT OK';
        final timedOut = find
            .text('R5 · SY17B · M1 · READ TIMEOUT · $marker')
            .evaluate()
            .length;
        page.probe!.complete();
        await t.pumpAndSettle();
        await page.finish(0);
        expect(page.reads, ['getPower', 'getCountControl']);
        expect(timedOut, 1);
      },
    );
  }

  testWidgets(
    'R3 iOS query fails after two live pushes with a paired legacy touch',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)
        ..probeError = 6
        ..probe = Completer<void>();
      await page.open(support: true);
      await page.iosPush(70);
      await page.touch();
      await page.iosPush(71);
      page.probe!.complete();
      await t.pumpAndSettle();
      await page.finish(2);
      expect(page.calls, ['get']);
    },
  );

  testWidgets(
    'R3 iOS rejected read can observe genuine native live counts without any writes',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..probeError = 6;
      await page.open(support: true);
      await page.iosPush(58, arrivalOffset: -100000);
      await page.iosPush(0);
      await page.iosPush(59);
      await page.touch();
      await page.iosPush(59);
      await page.iosPush(60);
      await page.finish(2);
      expect(page.calls, ['get']);
    },
  );
  testWidgets('Verified B keeps one legacy input source on a rejected read', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)
      ..probeError = 6
      ..probe = Completer<void>();
    await page.open(support: true);
    await page.touch();
    page.probe!.complete();
    await t.pumpAndSettle();
    await page.iosPush(12);
    await page.finish(1);
    expect(page.calls, ['get']);
  });
  testWidgets(
    'R3 iOS reconnect with existing ON never assumes earlier write ownership',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS);
      await page.open(support: true);
      await page.iosPush(18);
      await page.emit('connectState', {
        ...page.peer.toMap(),
        'state': 'disconnected',
      });
      await page.menu(true);
      await t.pumpAndSettle();
      await page.iosPush(18);
      await page.iosPush(19);
      await page.finish(2);
      expect(page.calls, ['get', 'arm', 'get', 'get']);
      expect(page.armed, isTrue);
    },
  );
  testWidgets('R3 iOS status ON while reading suppresses a stale OFF write', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
    await page.open(support: true);
    await page.emit('countControl', {'armed': true});
    page.probe!.complete();
    await t.pumpAndSettle();
    await page.iosPush(81);
    await page.finish(1);
    expect(page.calls, ['get']);
  });
  testWidgets('R3 iOS no delayed arm when paused during probe', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
    await page.open(support: true);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    page.probe!.complete();
    await t.pumpAndSettle();
    expect(page.calls, ['get']);
    page.armed = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    await page.iosPush(7);
    await page.finish(1);
    expect(page.calls, ['get', 'get']);
  });

  testWidgets(
    'iOS verified B with valid OFF reads before enabling and deduplicates',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS);
      await page.open(support: true);
      expect(find.text('R5 · SY17B · M1 · GET ON'), findsOneWidget);
      await page.iosPush(484);
      await page.touch();
      await page.iosPush(484);
      await page.iosPush(485);
      await page.iosPush(486);
      await page.tap(_manual);
      await page.finish(4);
      expect(page.calls, ['get', 'arm', 'get', 'disarm']);
    },
  );
  for (final flag in [false, true, null]) {
    testWidgets('R3 iOS respects pre-existing ON when menu is $flag', (
      t,
    ) async {
      final page = _Page(t, TargetPlatform.iOS)..armed = true;
      await page.open(support: flag);
      final marker = flag == null ? 'M?' : (flag ? 'M1' : 'M0');
      final mode = flag == true ? 'READ ON' : 'PASSIVE';
      expect(find.text('R5 · SY17B · $marker · $mode'), findsOneWidget);
      await page.iosPush(60);
      await page.touch();
      await page.finish(1);
      expect(page.calls, flag == true ? ['get'] : isEmpty);
      expect(page.armed, isTrue);
    });
  }
  testWidgets(
    'R3 iOS unsupported query retains ordinary touch and manual input',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..probeError = 6;
      await page.open(support: true);
      expect(
        find.text('R5 · SY17B · M1 · READ ERR 6 · LEGACY'),
        findsOneWidget,
      );
      await page.touch();
      await page.touch();
      await page.tap(_manual);
      await page.finish(2);
      expect(page.calls, ['get']);
    },
  );
  testWidgets('R3 iOS malformed result is never treated as OFF', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..malformedProbe = true;
    await page.open(support: true);
    await page.tap(_manual);
    await page.finish(1);
    expect(page.calls, ['get']);
  });
  testWidgets('R3 iOS timeout allows fallback, late OFF cannot arm', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
    await page.open(support: true);
    await t.pump(const Duration(seconds: 6));
    await page.touch();
    page.probe!.complete();
    await t.pumpAndSettle();
    await page.finish(1);
    expect(page.calls, ['get']);
  });
  testWidgets('R3 iOS captures rapid live taps while reading existing state', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)
      ..probe = Completer<void>()
      ..armed = true;
    await page.open(support: true);
    await page.iosPush(81);
    await page.iosPush(81);
    await page.iosPush(82);
    await page.touch();
    page.probe!.complete();
    await t.pumpAndSettle();
    await page.finish(2);
    expect(page.calls, ['get']);
  });
  testWidgets('R3 iOS later external ON after OFF is left alone', (t) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open(support: true);
    await page.emit('countControl', {'armed': false});
    await page.emit('countControl', {'armed': true});
    await page.iosPush(9);
    await page.finish(1);
    expect(page.calls, ['get', 'arm', 'get']);
  });
  testWidgets('R3 iOS an outstanding read cannot arm after leaving', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..probe = Completer<void>();
    await page.open(support: true);
    await t.pumpWidget(const SizedBox());
    await t.pump();
    page.probe!.complete();
    await t.pumpAndSettle();
    expect(page.calls, ['get']);
  });

  testWidgets('iOS waits for the saved ring and ignores another menu', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS);
    page.ring.savedDevice = page.peer;
    await page.open(linked: false);
    final connecting = page.ring.connect(page.peer);
    await t.pump();
    await page.emit('functionMenu', {
      ...page.peer.toMap(),
      'uuid': 'another',
      'mac': 'another',
      'supportMenu': {'isSupportCountControl': true},
    });
    await page.iosPush(7);
    page.expectCount(0);
    expect(page.calls, isEmpty);
    await page.menu(true);
    await connecting;
    await t.pumpAndSettle();
    expect(page.calls, ['get', 'arm', 'get']);
    await page.iosPush(8);
    await page.finish(1);
  });

  testWidgets(
    'iOS a newer positive read resolves an OFF before arm completion',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS)..delayed = Completer<void>();
      await page.open();
      await page.emit('countControl', {'armed': false});
      page.delayed!.complete();
      await t.pumpAndSettle();
      await page.iosPush(80);
      await page.finish(1);
    },
  );

  testWidgets('iOS GET OFF supersedes a status before the arm callback', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)
      ..delayed = Completer<void>()
      ..reading = Completer<void>();
    await page.open();
    await page.emit('countControl', {'armed': true});
    page.delayed!.complete();
    await t.pumpAndSettle();
    page.armed = false;
    page.reading!.complete();
    await t.pumpAndSettle();
    expect(find.text('R5 · SY17B · M1 · GET OFF'), findsOneWidget);
    await page.iosPush(83);
    await page.finish(0);
  });

  testWidgets('iOS OFF during GET takes priority over an older query', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)..reading = Completer<void>();
    await page.open();
    await page.emit('countControl', {'armed': false});
    page.reading!.complete();
    await t.pumpAndSettle();
    await page.iosPush(80);
    await page.finish(0);
  });

  testWidgets('iOS handles a late support bit and malformed live event', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open(support: false);
    expect(page.calls, isEmpty);
    await page.menu(true);
    await t.pumpAndSettle();
    expect(page.calls, ['get', 'arm', 'get']);
    await page.emit('ringCountInvalid', {});
    expect(find.text('R5 · PUSH FORMAT'), findsOneWidget);
    await page.touch();
    page.expectCount(0);
    await page.iosPush(50);
    await page.finish(1);
  });

  testWidgets('iOS recording before the function menu attaches when ready', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open(menuPending: true);
    expect(find.text('R5 · MENU WAIT'), findsOneWidget);
    expect(page.calls, isEmpty);
    await page.tap(_manual);
    await page.menu(true);
    await t.pumpAndSettle();
    expect(page.calls, ['get', 'arm', 'get']);
    expect(find.text('R5 · SY17B · M1 · GET ON'), findsOneWidget);
    await page.iosPush(31);
    expect(find.text('R5 · PUSH OK'), findsOneWidget);
    await page.finish(2);
  });

  testWidgets('iOS fresh native push survives a slow ring clock', (t) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open();
    await page.iosPush(98, clockOffset: -190, arrivalOffset: -100000);
    page.expectCount(0);
    await page.iosPush(99, clockOffset: -180);
    await page.iosPush(100, clockOffset: -180);
    await page.iosPush(100, clockOffset: -180);
    await page.finish(2);
  });

  testWidgets(
    'iOS suppresses a delayed native notification from before recording',
    (t) async {
      final page = _Page(t, TargetPlatform.iOS);
      await page.open();
      await page.iosPush(98, arrivalOffset: -100000);
      await page.finish(0);
    },
  );

  testWidgets('iOS reset after reconnect can use a new device clock', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open();
    await page.iosPush(47);
    await page.emit('connectState', {
      ...page.peer.toMap(),
      'state': 'disconnected',
    });
    await page.menu(true);
    await t.pumpAndSettle();
    await page.iosPush(1, clockOffset: -3600);
    await page.iosPush(2, clockOffset: -3600);
    await page.finish(3);
  });

  testWidgets('iOS live count before set completion is confirmed once', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)..delayed = Completer<void>();
    await page.open();
    await page.iosPush(77);
    page.expectCount(0);
    page.delayed!.complete();
    await t.pumpAndSettle();
    expect(page.calls, ['get', 'arm', 'get']);
    await page.finish(1);
  });

  testWidgets('iOS rejected arm drops an early push despite positive status', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)
      ..delayed = Completer<void>()
      ..reject = true;
    await page.open();
    await page.iosPush(77);
    await page.emit('countControl', {'armed': true});
    page.delayed!.complete();
    await t.pumpAndSettle();
    expect(page.calls, ['get', 'arm']);
    expect(find.text('R5 · SY17B · M1 · ARM ERROR'), findsOneWidget);
    await page.finish(0);
  });

  testWidgets('iOS armed push confirms live taps while a read is pending', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.iOS)..reading = Completer<void>();
    await page.open();
    await page.emit('countControl', {'armed': true});
    await page.iosPush(33);
    await t.pumpAndSettle();
    final counted = find.text('1 단').evaluate().length;
    page.reading!.complete();
    await t.pumpAndSettle();
    await page.finish(1);
    expect(counted, 1);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform live pushes add one per tap, manual input is independent',
      (t) async {
        final page = _Page(t, platform);
        await page.open();
        expect(page.calls, ['get', 'arm', 'get']);
        await page.count(100, seconds: -100);
        page.expectCount(0);
        await page.count(101);
        await page.touch();
        await page.count(101);
        page.expectCount(1);
        await page.count(102);
        await page.count(103);
        page.expectCount(3);
        await page.tap(_manual);
        await page.count(0);
        await page.count(1);
        await page.count(1);
        await page.finish(5);
        expect(page.calls.last, 'disarm');
      },
    );
    testWidgets(
      '$platform disconnect, reconnect and background exclude stale pushes',
      (t) async {
        final page = _Page(t, platform);
        await page.open();
        await page.count(51);
        await page.emit('connectState', {
          ...page.peer.toMap(),
          'state': 'disconnected',
        });
        await page.count(52);
        page.armed = false; // This link restarted disarmed.
        await page.menu(true);
        await page.count(51);
        await page.count(56);
        page.expectCount(2);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await t.pump();
        expect(page.calls.last, 'disarm');
        await page.count(57);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump();
        await page.count(59);
        await page.emit('countControl', {'armed': false});
        await page.count(60);
        await page.tap(_manual);
        await page.finish(4);
      },
    );
  }
  testWidgets('an early live tap waits for the arm confirmation', (t) async {
    final page = _Page(t, TargetPlatform.android)..reading = Completer<void>();
    await page.open();
    await page.count(1000);
    await page.count(1000);
    page.expectCount(0);
    page.reading!.complete();
    await t.pumpAndSettle();
    page.expectCount(1);
    await page.finish(1);
  });
  testWidgets('out of order and sync records never add extra taps', (t) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open();
    await page.count(1);
    await page.count(2);
    await page.count(1, seconds: -1);
    await page.emit('syncResult', {'type': 'muslimCount', 'data': []});
    await page.emit('healthData', {'dataType': 10, 'dataValue': 20, 'time': 1});
    await page.finish(2);
  });
  testWidgets('Verified B without count support keeps debounced touch input', (
    t,
  ) async {
    final page = _Page(t, TargetPlatform.android);
    await page.open(support: false);
    await page.touch();
    await page.touch();
    await page.count(17);
    await page.tap(_manual);
    await page.finish(2);
    expect(page.calls, isEmpty);
  });
  testWidgets('offline recording keeps the manual button', (t) async {
    final page = _Page(t, TargetPlatform.iOS);
    await page.open(linked: false);
    await page.tap(_manual);
    await page.finish(1);
    expect(page.calls, isEmpty);
  });
  testWidgets('failed arm never counts live pushes', (t) async {
    final page = _Page(t, TargetPlatform.iOS)..reject = true;
    await page.open();
    await page.count(3);
    await page.tap(_manual);
    await page.finish(1);
  });
  testWidgets(
    'a late arm response after leaving is disarmed, no concurrent get',
    (t) async {
      final page = _Page(t, TargetPlatform.android)
        ..delayed = Completer<void>();
      await page.open();
      expect(page.calls, ['get', 'arm']);
      await page.tap(_manual);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(page.calls, ['get', 'arm']);
      page.delayed!.complete();
      await t.pumpAndSettle();
      expect(page.calls, ['get', 'arm', 'disarm']);
      expect(
        (await page.db.select(page.db.rosarySessions).getSingle()).tapCount,
        1,
      );
    },
  );
}
