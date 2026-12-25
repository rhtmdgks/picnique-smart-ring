import 'package:file/memory.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_diagnostics.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:intl/date_symbol_data_local.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/vital_history.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/main.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_sleep_timeline_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/vital_history_chart.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/sleep_wake_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'picnique_accessible_flow_test.dart' show loadFonts, capture;

const _previousDay = ValueKey('vital-date-previous-day');
const _nextDay = ValueKey('vital-date-next-day');
const _channel = MethodChannel('rwfit_ble/methods');
const _events = MethodChannel('rwfit_ble/events');

class _AppFixture {
  _AppFixture(this.t);
  final WidgetTester t;
  late final AppDatabase db;
  late final RwfitSession session;
  late final PicniqueLanguage language;
  final calls = <String>[];
  int measurementStarts = 0;
  int startCode = 0;
  int get syncCalls =>
      calls.where((method) => method == 'syncAllHealthData').length;

  Future<void> start() async {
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
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      if (call.method == 'controlHealthData' &&
          (call.arguments as Map)['state'] == 1) {
        measurementStarts++;
        return {'code': startCode};
      }
      if (call.method.startsWith('getTimed')) {
        return {'code': 0, 'duration': 60, 'isOpen': true};
      }
      return {'code': 0, 'connected': false, 'power': 80};
    });
    addTearDown(() async {
      session.dispose();
      RingBackend.rwfit = null;
      await DbManager.I.close();
      language.dispose();
      t.view.reset();
      dispatcher.clearAllTestValues();
    });

    const ring = BleDevice(
      name: 'Test ring',
      mac: 'D2:23:45:67:89:AB',
      rssi: -55,
    );
    final pending = session.connect(ring);
    await t.pump();
    await emit('functionMenu', ring.toMap());
    await pending;
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('preview-boundary'),
        child: PicniqueApp(language: language),
      ),
    );
    await t.pump();
    expect(syncCalls, 1);
    await emit('syncFinish');
    await t.pumpAndSettle();
  }

  Future<void> tap(Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> open(String path) async {
    t.state<NavigatorState>(find.byType(Navigator).first).pushNamed(path);
    await t.pumpAndSettle();
  }

  Future<void> emit(
    String type, [
    Map<String, Object?> fields = const {},
  ]) async {
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      _events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': 'rwfit:$type',
        ...fields,
      }),
      (_) {},
    );
    await t.pump();
  }

  static int seconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

  Future<void> measure(int type, int value, DateTime time) async {
    await tap(find.text('측정하기'));
    await emit('healthData', {
      'dataType': type,
      'dataValue': value,
      'time': seconds(time),
    });
    expect(
      find.byKey(const ValueKey('manual-provisional-reading')),
      findsOneWidget,
    );
    await emit('realtimeMeasureComplete');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('manual-provisional-reading')),
      findsNothing,
    );
  }
}

void main() {
  testWidgets('health tab refreshes on a late commit and shows incomplete coverage', (t) async {
    final app = _AppFixture(t);
    await app.start();
    await t.tap(find.byKey(const ValueKey('main-tab-1')));
    await t.pump();
    await app.emit('syncFinish');
    await t.pumpAndSettle();
    final peer = app.session.device!;
    final now = DateTime.now();
    await app.emit('syncResult', {
      'sourceRing': app.session.identity(peer),
      'batchId': 'late-oxygen',
      'type': 'bo',
      'data': [
        {
          'items': [
            {'time': _AppFixture.seconds(now), 'bloodOxy': 42},
          ],
        },
      ],
    });
    await t.pumpAndSettle();
    expect(find.text('42 %'), findsOneWidget);
    expect(app.syncCalls, 2);
    await app.session.readMonitoring();
    app.session.historyNow = () => now;
    await app.emit('connectState', {...peer.toMap(), 'state': 'disconnected'});
    app.session.historyNow = () => now.add(const Duration(hours: 2));
    await app.emit('functionMenu', peer.toMap());
    await t.pump(const Duration(seconds: 4));
    await app.emit('syncFinish');
    await t.pumpAndSettle();
    expect(app.syncCalls, 3);
    expect(find.byKey(const ValueKey('rwfit-history-pending')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'diagnostics from settings: delayed packets, duplicate layers, offline and consent before sharing',
    (t) async {
      final app = _AppFixture(t);
      await app.start();
      final previous = RingDiagnostics.instance;
      final fs = MemoryFileSystem();
      final at = DateTime(2026, 12, 15, 13, 3);
      final log = RingDiagnostics.instance = RingDiagnostics(
        fs: fs,
        clock: () => at,
      );
      final sends = <List<String>>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        RingDiagnostics.channel,
        (call) async {
          if (call.method == 'diagnosticDirectories') {
            return {'logs': '/logs', 'export': '/export'};
          }
          if (call.method == 'shareDiagnosticFiles') {
            sends.add((call.arguments as List).cast<String>());
            return true;
          }
          return null;
        },
      );
      addTearDown(() {
        RingDiagnostics.instance = previous;
      });
      await app.tap(find.byKey(const ValueKey('main-tab-2')));
      await app.tap(find.text('정기 측정 진단'));
      expect(log.enabled, isFalse);
      await app.tap(find.text('진단 기록'));
      expect(log.enabled, isTrue);
      await capture(t, 'diagnostics-enabled');
      expect(
        app.calls.where(
          (m) => m.startsWith('setTimed') || m.startsWith('getTimed'),
        ),
        isEmpty,
      );
      app.session.setForeground(false);
      app.session.setForeground(true);
      final sync = app.session.syncHistory();
      await t.pump();
      final stamp = _AppFixture.seconds(at) - 180;
      final records = {
        'items': [
          {'time': stamp - 5400, 'hr': 71},
          {'time': stamp, 'hr': 77},
          {'time': stamp + 30, 'hr': 0},
        ],
        'private': 'secret@example.invalid',
      };
      for (final data in [
        records,
        records,
        {...records, 'sequence': 2},
      ]) {
        await app.emit('syncResult', {
          'type': 'hr',
          'data': [data],
        });
      }
      await app.emit('syncResult', {'type': 'bo', 'data': []});
      await app.emit('syncFinish');
      await sync;
      await app.emit('connectState', {
        'state': 'disconnected',
        'mac': 'D2:23:45:67:89:AB',
      });
      await app.emit('syncResult', {
        'type': 'hr',
        'data': [records],
      });
      final rows = await log.read('2026-12-15');
      final events = rows.map((r) => r['event']);
      expect(
        events,
        containsAll([
          'background',
          'unobserved',
          'foreground',
          'historyRequest',
          'historyFinish',
          'syncComplete',
          'disconnected',
          'ignoredResponse',
        ]),
      );
      final packets = rows.where(
        (r) => r['event'] == 'historyResponse' && r['metric'] == 'hr',
      );
      expect(packets, hasLength(3));
      expect(packets.first['sampleUtcSec'], [stamp - 5400, stamp]);
      expect(packets.first['rejected'], 1);
      expect(rows.where((r) => r['event'] == 'duplicateRecord'), hasLength(1));
      expect(
        rows.where((r) => r['event'] == 'stored').map((r) => r['inserted']),
        [2, 0],
      );
      expect(rows.where((r) => r['event'] == 'stored').last['duplicates'], 2);
      expect(
        rows
            .where((r) => r['event'] == 'noSamplesObserved')
            .map((r) => r['metric']),
        ['bo', 'pressure'],
      );
      expect((await app.db.select(app.db.heartDetails).get()), hasLength(2));
      expect(app.measurementStarts, 0);
      await app.tap(find.text('2026-12-15'));
      expect(find.text('미관측'), findsWidgets);
      await capture(t, 'diagnostics-timeline');
      await app.tap(find.text('로그 보내기'));
      expect(sends, isEmpty);
      await app.tap(find.text('취소'));
      expect(sends, isEmpty);
      await app.tap(find.text('로그 보내기'));
      await capture(t, 'diagnostics-confirm');
      await app.tap(find.text('공유 창 열기'));
      expect(sends.single, ['Picnique-2026-12-15.txt']);
      final copy = fs
          .file('/export/Picnique-2026-12-15.txt')
          .readAsStringSync();
      for (final raw in [
        'secret@',
        'private',
        'D2:23',
        'Test ring',
        '"hr":71',
        '"hr":77',
        '"value"',
        '"payload"',
      ]) {
        expect(copy, isNot(contains(raw)));
      }
      t.view.physicalSize = const Size(320, 820);
      t.binding.platformDispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'diagnostics isolate manual observations, settings and failed history without leaking raw errors',
    (t) async {
      final app = _AppFixture(t);
      await app.start();
      final old = RingDiagnostics.instance;
      final fs = MemoryFileSystem();
      final stamp = DateTime(2026, 12, 16, 12);
      final log = RingDiagnostics.instance = RingDiagnostics(
        fs: fs,
        clock: () => stamp,
      );
      addTearDown(() {
        RingDiagnostics.instance = old;
      });
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        RingDiagnostics.channel,
        (call) async => {'logs': '/logs', 'export': '/export'},
      );
      await log.initialize();
      await log.toggle(true);
      await app.session.readMonitoring();
      expect(app.calls.where((m) => m.startsWith('setTimed')), isEmpty);
      final measuring = app.session.measure(RealtimeMetric.hr);
      await t.pump();
      await app.emit('healthData', {
        'dataType': 1,
        'dataValue': 83,
        'time': _AppFixture.seconds(stamp),
      });
      await app.emit('realtimeMeasureComplete');
      await t.pump(const Duration(seconds: 3));
      await measuring;
      final failed = expectLater(app.session.syncHistory(), throwsStateError);
      await t.pump();
      await app.emit('syncError', {
        'message': 'denied; secret@example.invalid',
      });
      await failed;
      final rows = await log.read('2026-12-16');
      expect(
        rows
            .where((r) => r['event'] == 'settingsReply')
            .map((r) => r['intervalMin']),
        [60, 60, 60],
      );
      expect(
        rows.map((r) => r['event']),
        containsAll([
          'manualStart',
          'manualAck',
          'manualSample',
          'manualTerminal',
          'manualComplete',
          'stopAck',
          'historyError',
          'syncFailed',
        ]),
      );
      expect(rows.singleWhere((r) => r['event'] == 'stored')['manual'], true);
      expect(rows.where((r) => r['event'] == 'noSamplesObserved'), isEmpty);
      expect(rows.toString(), isNot(contains('secret@')));
      expect(rows.any((r) => r.containsKey('sampleUtcSec')), false);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('wake sentence wraps at 200% and uses the local time grammar', (
    t,
  ) async {
    await initializeDateFormatting();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 800);
    addTearDown(t.view.reset);
    Future<void> check(String code, int h, int m, String expected) async {
      await t.pumpWidget(
        Localizations(
          locale: Locale(code),
          delegates: const [
            DefaultWidgetsLocalizations.delegate,
            PicniqueStrings.delegate,
          ],
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Align(
                alignment: Alignment.topRight,
                child: SizedBox(
                  width: 235,
                  child: SleepWakeBadge(wake: DateTime(2026, 11, 30, h, m)),
                ),
              ),
            ),
          ),
        ),
      );
      final badge = find.byType(SleepWakeBadge);
      final text = t.widget<Text>(
        find.descendant(of: badge, matching: find.byType(Text)),
      );
      expect(text.semanticsLabel, expected, reason: code);
      expect(text.data!.replaceAll('\u2060', ''), expected, reason: code);
      expect(t.getSize(find.byType(SleepWakeBadge)).width, 235);
      expect(t.takeException(), isNull, reason: code);
    }

    for (final (hour, minute, expected) in [
      (7, 30, '오전 7시 30분에 일어났어요'),
      (7, 0, '오전 7시에 일어났어요'),
      (19, 15, '오후 7시 15분에 일어났어요'),
      (19, 0, '오후 7시에 일어났어요'),
      (0, 0, '자정에 일어났어요'),
      (0, 10, '오전 12시 10분에 일어났어요'),
      (12, 0, '정오에 일어났어요'),
    ]) {
      await check('ko', hour, minute, expected);
    }
    final templates = {
      'en': 'You woke up at {time}.',
      'es': 'Te despertaste a la {time}.',
      'pt': 'Você acordou à {time}.',
      'it': 'Il tuo sonno si è concluso all’{time}.',
      'fr': 'Votre sommeil s’est terminé à {time}.',
      'de': 'Du bist um {time} aufgewacht.',
      'fil': 'Nagising ka nang {time}.',
      'pl': 'Pobudka była o {time}.',
      'sw': 'Uliamka saa {time}.',
      'vi': 'Bạn đã thức dậy lúc {time}.',
    };
    expect(
      templates.keys.toSet(),
      PicniqueLanguage.names.keys.toSet()..remove('ko'),
    );
    for (final MapEntry(:key, :value) in templates.entries) {
      final time = DateFormat.jm(key).format(DateTime(2026, 11, 30, 1, 30));
      await check(key, 1, 30, value.replaceAll('{time}', time));
    }
  });

  for (final (path, id, sdkType, kind, field, baseline, change) in [
    ('/health-heart-rate-detail', 'heart', 1, 'hr', 'hr', 65, 16),
    ('/health-oxygen-detail', 'oxygen', 3, 'bo', 'bloodOxy', 98, -4),
    ('/health-care-stress-detail', 'stress', 8, 'pressure', 'pressure', 38, 16),
  ]) {
    testWidgets(
      '$id manual completion updates the selected date and only shows qualifying insight',
      (t) async {
        final app = _AppFixture(t);
        await app.start();
        final now = DateTime.now();
        DateTime at(int offset, int hour) =>
            DateTime(now.year, now.month, now.day - 1 + offset, hour, 10);
        final target = at(0, 10);
        final detected = baseline + change;
        final records = [
          for (final day in [-3, -4, -6, -9, -12])
            for (final hour in [10, 11])
              {'time': _AppFixture.seconds(at(day, hour)), field: baseline},
          if (id == 'oxygen')
            for (final day in [-2, -1])
              for (final hour in [10, 11])
                {'time': _AppFixture.seconds(at(day, hour)), field: detected},
          {'time': _AppFixture.seconds(target), field: detected},
        ];
        await app.session.store.save(
          app.session.identity(app.session.device!),
          SyncResult(
            type: kind,
            data: [
              {'source': 'realtime', 'items': records},
            ],
          ),
        );
        await app.open(path);
        final insight = find.byKey(ValueKey('$id-insight'));
        VitalHistory history() =>
            t.widget<VitalHistoryChart>(find.byType(VitalHistoryChart)).history;

        // A genuine completion on an otherwise empty day persists and refreshes the
        // plotted time without creating a comparison from a single observation.
        await app.measure(sdkType, detected, now);
        expect(history().marks.single.low, detected);
        expect(insight, findsNothing);
        await app.tap(find.byKey(_previousDay));
        expect(
          history().window.start,
          DateTime(target.year, target.month, target.day),
        );
        expect(history().marks, hasLength(1));
        expect(insight, findsNothing);

        // Complete the second hour on the selected day through the same SDK
        // channel. No extra route entry, manual refresh, or date change is needed.
        await app.measure(sdkType, detected, at(0, 11));
        final updated = history();
        expect(updated.marks, hasLength(2));
        expect(updated.marks.last.start, at(0, 11));
        expect(updated.finding!.source, 'appManual');
        expect(updated.finding!.difference, closeTo(change, 0.00001));
        expect(insight, findsOneWidget);
        await app.tap(find.byKey(_nextDay));
        expect(history().marks, hasLength(1));
        expect(insight, findsNothing);
        await t.pumpWidget(const SizedBox());
        await t.pump();
      },
    );
  }

  for (final (route, id, title, mappedType, sample) in [
    ('/health-heart-rate-detail', 'heart', '심박수', 1, 76),
    ('/health-oxygen-detail', 'oxygen', '혈중산소포화도', 3, 96),
    ('/health-care-stress-detail', 'stress', '스트레스', 8, 43),
  ]) {
    testWidgets(
      '$id shows live loading, adapts to large text and clears on success and error',
      (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final app = _AppFixture(t);
        await app.start();
        await app.open(route);
        final dispatcher = t.binding.platformDispatcher;
        final semantics = t.ensureSemantics();
        final active = find.byKey(const ValueKey('manual-measurement-active'));
        final provisional = find.byKey(
          const ValueKey('manual-provisional-reading'),
        );
        final button = find.text('측정하기');
        final spinner = find.byKey(const ValueKey('measurement-indeterminate'));

        await t.ensureVisible(button);
        await t.tap(button);
        await t.pump();
        expect(app.measurementStarts, 1);
        expect(active, findsOneWidget);
        expect(button, findsNothing);
        expect(find.bySemanticsLabel('$title, 측정 중…'), findsOneWidget);
        expect(spinner, findsNothing);
        expect(provisional, findsNothing);
        expect(find.textContaining(RegExp(r'약 [0-9]|[0-9]초')), findsNothing);

        dispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures();
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(t.widget<sh.CircularProgressIndicator>(spinner).value, isNull);
        expect(t.getSize(spinner), const Size.square(52));
        await capture(t, 'loading-$id-ko');

        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await app.emit('healthData', {
          'dataType': mappedType,
          'dataValue': sample,
          'time': now,
        });
        expect(provisional, findsOneWidget);
        expect(active, findsOneWidget);
        await capture(t, 'loading-$id-sample-ko');

        dispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        dispatcher.textScaleFactorTestValue = 2;
        t.view.physicalSize = const Size(320, 780);
        await app.language.select('fr');
        await t.pumpAndSettle();
        final french = PicniqueStrings(const Locale('fr'));
        expect(
          find.bySemanticsLabel('${french.translate(title)}, Mesure en cours…'),
          findsOneWidget,
        );
        expect(t.getRect(active).right, lessThanOrEqualTo(320));
        expect(t.getRect(provisional).right, lessThanOrEqualTo(320));
        expect(spinner, findsNothing);
        expect(t.takeException(), isNull);
        if (id == 'oxygen') await capture(t, 'loading-oxygen-fr-200');

        await app.emit('realtimeMeasureComplete');
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        expect(active, findsNothing);
        expect(provisional, findsNothing);
        await app.language.select('ko');
        await t.pumpAndSettle();
        expect(button, findsOneWidget);
        expect(find.text('최근 측정'), findsOneWidget);

        app.startCode =
            -901; // Synthetic SDK rejection, not a real device code.
        await app.tap(button);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        expect(app.measurementStarts, 2);
        expect(active, findsNothing);
        expect(spinner, findsNothing);
        expect(button, findsOneWidget);
        expect(find.text('측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.'), findsOneWidget);
        expect(t.takeException(), isNull);
        semantics.dispose();
        await t.pumpWidget(const SizedBox());
        await t.pump();
      },
    );
  }

  testWidgets(
    'opening sleep with no cached night consumes one late RWFit history sync',
    (t) async {
      final app = _AppFixture(t);
      await app.start();
      final now = DateTime.now();
      final wake = DateTime(now.year, now.month, now.day);
      final bed = wake.subtract(const Duration(hours: 6));
      final payload = {
        'date': DateFormat('yyyyMMdd').format(bed), // vendor bedtime date
        'beginTime': _AppFixture.seconds(bed),
        'endTime': _AppFixture.seconds(wake),
        'items': [
          {'len': 155, 'sleepType': 1},
          {'len': 90, 'sleepType': 2},
          {'len': 78, 'sleepType': 3},
          {'len': 37, 'sleepType': 0},
        ],
      };
      // Simulate the normal user route: tab refresh returns no closed night;
      // by the time the user opens Sleep, the ring has a new payload.
      await t.tap(find.byKey(const ValueKey('main-tab-1')));
      await t.pump();
      expect(app.syncCalls, 2);
      await app.emit('syncFinish');
      await t.pumpAndSettle();
      final sleepTile = find.byKey(const ValueKey('health-sleep-section'));
      await t.scrollUntilVisible(sleepTile, 220);
      await app.tap(find.descendant(of: sleepTile, matching: find.text('수면')));
      expect(find.text('수면 데이터 없음'), findsOneWidget);
      expect(
        app.syncCalls,
        3,
        reason: 'the previous sync finished before the night was available',
      );
      await app.emit('syncResult', {
        'type': 'sleep',
        'data': [
          payload,
          payload,
          {...payload, 'endTime': 0},
        ],
      });
      await app.emit('syncFinish');
      await t.pumpAndSettle();

      final timeline = find.byType(HealthSleepTimelineChart);
      final data = t.widget<HealthSleepTimelineChart>(timeline).data;
      expect(data.date, wake);
      expect(data.bedtime, bed);
      expect(data.wakeTime, wake);
      expect(data.connectedStages, hasLength(3));
      expect(await app.db.select(app.db.sleepSessions).get(), hasLength(1));
      expect(app.syncCalls, 3);
      final wakeReading = find.byKey(
        const ValueKey('sleep-recorded-wake-time'),
      );
      expect(find.text('수면 점수'), findsOneWidget);
      expect(
        t.getRect(wakeReading).left,
        greaterThan(t.getRect(find.text('수면 점수')).right),
      );
      expect(
        find.descendant(
          of: wakeReading,
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.semanticsLabel == '자정에 일어났어요',
          ),
        ),
        findsOneWidget,
      );

      final previous = find.byKey(const ValueKey('sleep-previous-stage'));
      final next = find.byKey(const ValueKey('sleep-next-stage'));
      final stage = find.byKey(const ValueKey('sleep-stage-name'));
      Future<void> checkStage(
        Finder button,
        String name,
        DateTime from,
        DateTime to,
      ) async {
        await app.tap(button);
        expect(t.widget<Text>(stage).data, name);
        expect(
          t.widget<Text>(find.byKey(const ValueKey('sleep-stage-time'))).data,
          '${DateFormat.Hm('ko').format(from)} – ${DateFormat.Hm('ko').format(to)}',
        );
      }

      expect(t.getRect(next).left - t.getRect(previous).right, 12);
      expect(t.getSize(previous), const Size(48, 48));
      await checkStage(
        next,
        '가벼운 잠',
        bed,
        bed.add(const Duration(minutes: 155)),
      );
      await checkStage(
        next,
        '깊은잠',
        bed.add(const Duration(minutes: 155)),
        bed.add(const Duration(minutes: 245)),
      );
      await checkStage(
        previous,
        '가벼운 잠',
        bed,
        bed.add(const Duration(minutes: 155)),
      );
      await app.tap(find.byKey(_nextDay));
      expect(find.text('수면 데이터 없음'), findsOneWidget);
      expect(wakeReading, findsNothing);
      expect(stage, findsNothing);
      await app.tap(find.byKey(_previousDay));
      expect(t.widget<Text>(stage).data, '수면 단계');
      expect(app.syncCalls, 3, reason: 'date navigation is local');
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.pop();
      await t.pump();
      expect(app.syncCalls, 4); // normal healthcare re-entry
      await app.emit('syncFinish');
      await t.pumpAndSettle();
      expect(
        find.descendant(of: sleepTile, matching: find.text('5 h  23 m')),
        findsOneWidget,
      );
      await app.tap(find.descendant(of: sleepTile, matching: find.text('수면')));
      expect(
        app.syncCalls,
        4,
        reason: 'the current wake day is already cached',
      );

      await t.ensureVisible(wakeReading);
      await t.pumpAndSettle();
      await capture(t, 'sleep-date-and-wake');
      t.view.physicalSize = const Size(320, 800);
      t.binding.platformDispatcher.textScaleFactorTestValue = 2;
      await app.language.select('fr');
      await t.pumpAndSettle();
      expect(find.text('Votre sommeil s’est terminé à 00:00.'), findsOneWidget);
      expect(t.getRect(wakeReading).right, lessThan(320));
      expect(t.getSize(next), const Size(48, 48));
      expect(t.takeException(), isNull);
      final semantics = t.ensureSemantics();
      expect(
        find.bySemanticsLabel('Segment de sommeil suivant'),
        findsOneWidget,
      );
      await app.tap(next);
      await Scrollable.ensureVisible(t.element(wakeReading), alignment: .06);
      await t.pumpAndSettle();
      await capture(t, 'sleep-stage-fr-200');
      expect(t.widget<Text>(stage).data, 'Léger');
      semantics.dispose();
      await t.pumpWidget(const SizedBox());
      await t.pump();
    },
  );
}
