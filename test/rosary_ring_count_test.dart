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
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  late final ring = RwfitSession(store: RwfitHistoryStore(db));
  late final peer = BleDevice(
    name: 'Test',
    mac: 'sample',
    uuid: platform == TargetPlatform.iOS ? 'test' : null,
    rssi: -50,
  );
  bool armed = false;
  bool reject = false;
  Completer<void>? delayed;
  Completer<void>? reading;
  Future<void> open({bool linked = true, bool support = true}) async {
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
      if (c.method == 'setCountControl') {
        final next = (c.arguments as Map)['armed'] as bool;
        calls.add(next ? 'arm' : 'disarm');
        if (next) await delayed?.future;
        if (reject) return {'code': -1};
        armed = next;
      }
      if (c.method == 'getCountControl') {
        calls.add('get');
        await reading?.future;
      }
      return {'code': 0, 'armed': armed, 'connected': false, 'power': 80};
    });
    if (linked) {
      final connecting = ring.connect(peer);
      await t.pump();
      await menu(support);
      await connecting;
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

  Future<void> menu(bool supported) => emit('functionMenu', {
    ...peer.toMap(),
    'supportMenu': {'isSupportCountControl': supported},
  });
  Future<void> count(int value, {int seconds = 0}) => emit('ringCount', {
    'count': value,
    'timestampSec': DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds,
  });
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
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform live pushes add one per tap, manual input is independent',
      (t) async {
        final page = _Page(t, platform);
        await page.open();
        expect(page.calls, ['arm', 'get']);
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
  testWidgets('old ring keeps debounced touch input', (t) async {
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
      expect(page.calls, ['arm']);
      await page.tap(_manual);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(page.calls, ['arm']);
      page.delayed!.complete();
      await t.pumpAndSettle();
      expect(page.calls, ['arm', 'disarm']);
      expect(
        (await page.db.select(page.db.rosarySessions).getSingle()).tapCount,
        1,
      );
    },
  );
}
