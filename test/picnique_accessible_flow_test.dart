import 'dart:io';
import 'dart:async';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/activity/activity_goal_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_bar_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_sleep_timeline_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/vital_history.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';
import 'package:rwfit_ble/rwfit_ble.dart' show TimedConfig, SyncResult;
import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_activity_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_stress_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/range_toggle.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/real_time_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/vital_range_summary.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/vital_history_chart.dart';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/main.dart';

const _boundary = ValueKey('preview-boundary');

Future<void> loadFonts() async {
  final text = FontLoader('Paperlogy');
  for (final face in ['4Regular', '5Medium', '6SemiBold', '7Bold']) {
    text.addFont(rootBundle.load('lib/assets/fonts/Paperlogy-$face.ttf'));
  }
  await text.load();
  await (FontLoader(
    'Picnique Noto Sans',
  )..addFont(rootBundle.load('lib/assets/fonts/NotoSans-Variable.ttf'))).load();
  await (FontLoader('packages/shadcn_flutter/LucideIcons')..addFont(
        rootBundle.load('packages/shadcn_flutter/lib/icons/LucideIcons.ttf'),
      ))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

// Opt in to PNGs from the same tested widget tree. All values in these renders
// come from an isolated in-memory database and simulated SDK messages.
Future<void> capture(WidgetTester t, String name) async {
  if (!const bool.fromEnvironment('PICNIQUE_RENDER')) return;
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(_boundary),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await Directory(
        'build/shadcn-previews',
      ).create(recursive: true);
      await File(
        '${dir.path}/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

// Compose the fixed chrome once and append only newly exposed viewport pixels.
// The screen stays at the requested phone size for every captured frame.
Future<void> captureFullPage(
  WidgetTester t,
  Finder content,
  String name,
) async {
  if (!const bool.fromEnvironment('PICNIQUE_RENDER')) return;
  const scale = 2.0;
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  final el = t.element(content);
  final scrollable = el is StatefulElement && el.state is ScrollableState
      ? el.state as ScrollableState
      : Scrollable.of(el);
  final view = scrollable.context.findRenderObject()! as RenderBox;
  final bounds = MatrixUtils.transformRect(
    view.getTransformTo(boundary),
    view.paintBounds,
  );
  final glass = find.byKey(const ValueKey('ios-glass-tabs'));
  final bottom = glass.evaluate().isEmpty
      ? bounds.bottom
      : math.min(bounds.bottom, t.getRect(glass).top - 12);
  final position = scrollable.position;
  final original = position.pixels;
  final start = position.minScrollExtent;
  final stride = math.max(1.0, ((bottom - bounds.top) * .65).floorToDouble());
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final frames = <ui.Image>[];
  final viewBottom = (bottom * scale).round();
  var appended = 0;
  try {
    for (
      var offset = start;
      ;
      offset = math.min(position.maxScrollExtent, offset + stride)
    ) {
      position.jumpTo(offset);
      await t.pumpAndSettle();
      expect(position.pixels, closeTo(offset, .01));
      final frame = (await t.runAsync(
        () => boundary.toImage(pixelRatio: scale),
      ))!;
      frames.add(frame);
      final width = frame.width.toDouble();
      final pixels = ((offset - start) * scale).round();
      final isFirst = frames.length == 1;
      final from = isFirst ? 0 : viewBottom - (pixels - appended);
      final src = Rect.fromLTRB(
        0,
        from.toDouble(),
        width,
        viewBottom.toDouble(),
      );
      canvas.drawImageRect(
        frame,
        src,
        src.shift(Offset(0, isFirst ? 0 : pixels.toDouble())),
        Paint(),
      );
      appended = pixels;
      if (offset >= position.maxScrollExtent) {
        if (viewBottom < frame.height) {
          final footer = Rect.fromLTRB(
            0,
            viewBottom.toDouble(),
            width,
            frame.height.toDouble(),
          );
          canvas.drawImageRect(
            frame,
            footer,
            footer.shift(Offset(0, pixels.toDouble())),
            Paint(),
          );
        }
        break;
      }
    }
    final picture = recorder.endRecording();
    try {
      await t.runAsync(() async {
        final image = await picture.toImage(
          frames.first.width,
          frames.first.height + appended,
        );
        try {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File(
            'build/shadcn-previews/$name.png',
          ).writeAsBytes(png.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    } finally {
      picture.dispose();
    }
  } finally {
    for (final frame in frames) {
      frame.dispose();
    }
    position.jumpTo(original);
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'production navigation, accessible text, RWFit connection, decades, history and measurement',
    (t) async {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      await t.runAsync(loadFonts);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final dispatcher = t.binding.platformDispatcher;
      dispatcher.localesTestValue = const [Locale('ko')];
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final language = PicniqueLanguage(prefs);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      DbManager.I.setForTesting(db);
      final session = RwfitSession(store: RwfitHistoryStore(db));
      RingBackend.rwfit = session;
      final messenger = t.binding.defaultBinaryMessenger;
      late MockStreamHandlerEventSink transparency;
      messenger.setMockStreamHandler(
        const EventChannel('picnique/accessibility/transparency'),
        MockStreamHandler.inline(
          onListen: (_, sink) {
            transparency = sink;
            sink.success(false);
          },
        ),
      );
      const commands = MethodChannel('rwfit_ble/methods');
      const events = MethodChannel('rwfit_ble/events');
      const backend = MethodChannel('picnique/backend');
      final calls = <String>[];
      MethodCall? lastConnect;
      Completer<Map<String, Object>>? pendingBattery;
      var failScanOnce = false;
      var autoFinishSync = true;
      int syncCalls() => calls.where((c) => c == 'syncAllHealthData').length;
      messenger.setMockMethodCallHandler(backend, (_) async => 'on');
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final settings = <String, TimedConfig>{
        'HeartRate': const TimedConfig(isOpen: true, duration: 30),
        'BloodOxygen': const TimedConfig(isOpen: false, duration: 10),
        'Stress': const TimedConfig(isOpen: true, duration: 10),
      };
      messenger.setMockMethodCallHandler(commands, (call) async {
        calls.add(call.method);
        if (call.method == 'connectDevice') lastConnect = call;
        if (call.method == 'syncAllHealthData' && autoFinishSync) {
          scheduleMicrotask(
            () => messenger.handlePlatformMessage(
              events.name,
              const StandardMethodCodec().encodeSuccessEnvelope({
                'event': 'rwfit:syncFinish',
              }),
              (_) {},
            ),
          );
        }
        if (call.method == 'startScan' && failScanOnce) {
          failScanOnce = false;
          return {'code': 7};
        }
        if (call.method == 'getFirmwareVersion') {
          return {'code': 0, 'deviceClazz': 'SY17A', 'deviceNo': '1.0.0'};
        }
        if (call.method == 'getPower' && pendingBattery != null) {
          return pendingBattery.future;
        }
        if (call.method.startsWith('getTimed')) {
          return {'code': 0, ...settings[call.method.substring(8)]!.toMap()};
        }
        if (call.method.startsWith('setTimed')) {
          settings[call.method.substring(8)] = TimedConfig.fromMap(
            call.arguments as Map,
          );
          return {'code': 0};
        }
        return {'code': 0, 'connected': false, 'power': 84};
      });
      addTearDown(() async {
        session.dispose();
        RingBackend.rwfit = null;
        DbManager.I.setForTesting(null);
        await db.close();
        language.dispose();
        t.view.reset();
        dispatcher.clearAllTestValues();
        debugDefaultTargetPlatformOverride = null;
      });
      Future<void> emit(
        String event, [
        Map<String, Object?> values = const {},
      ]) async {
        await messenger.handlePlatformMessage(
          events.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'event': 'rwfit:$event',
            ...values,
          }),
          (_) {},
        );
        await t.pump();
      }

      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.tap(f.first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      Future<void> reveal(Finder finder, {double alignment = 0}) async {
        await Scrollable.ensureVisible(
          t.element(finder.first),
          alignment: alignment,
        );
        await t.pumpAndSettle();
      }

      Future<void> page(String name, {bool full = true}) async {
        if (!const bool.fromEnvironment('PICNIQUE_RENDER')) return;
        final vertical = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        if (full && vertical.evaluate().isNotEmpty) {
          if (<String>{
            'health-home',
            'catholic-home',
            'settings',
          }.contains(name)) {
            final scroll = t.state<ScrollableState>(vertical.first).position;
            scroll.jumpTo(scroll.minScrollExtent);
            await t.pumpAndSettle();
            await capture(t, 'page-$name-viewport');
          }
          await captureFullPage(t, vertical.first, 'page-$name');
        } else {
          await capture(t, 'page-$name');
        }
      }

      void checkMeasureAlignment() {
        final button = t.getRect(
          find.byKey(const ValueKey('heart-measure-button')),
        );
        final group = t.getRect(
          find.byKey(const ValueKey('heart-measure-group')),
        );
        final label = t.getRect(
          find.byKey(const ValueKey('heart-measure-label')),
        );
        expect(button.height, greaterThanOrEqualTo(52));
        expect(
          (group.center.dx - button.center.dx).abs(),
          lessThanOrEqualTo(1),
        );
        expect(
          (group.center.dy - button.center.dy).abs(),
          lessThanOrEqualTo(1),
        );
        expect(
          (label.center.dy - button.center.dy).abs(),
          lessThanOrEqualTo(1),
        );
        expect(
          button.contains(label.topLeft) && button.contains(label.bottomRight),
          isTrue,
        );
      }

      Future<void> healthTop() async {
        final body = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;
        t.state<ScrollableState>(body).position.jumpTo(0);
        await t.pumpAndSettle();
      }

      Future<void> tab(int i) => tap(find.byKey(ValueKey('main-tab-$i')));
      Future<void> back() async {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }

      await t.pumpWidget(
        RepaintBoundary(
          key: _boundary,
          child: PicniqueApp(language: language),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(sh.ShadcnApp), findsOneWidget);
      dispatcher.localesTestValue = const [Locale('fr', 'FR')];
      await t.pumpAndSettle();
      expect(find.text('Chapelet'), findsWidgets);
      expect(language.value, isNull);
      await language.select('ko');
      await t.pumpAndSettle();
      expect(find.text('묵주기도'), findsWidgets);
      await language.select(null);
      dispatcher.localesTestValue = const [Locale('ko')];
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final context = t.element(find.byType(sh.ShadcnApp));
        await Future.wait([
          precacheImage(const AssetImage('assets/images/rosary.png'), context),
          precacheImage(
            const AssetImage('assets/images/WYD_logo.jpg'),
            context,
          ),
        ]);
      });
      await t.pump();
      expect(find.byKey(const ValueKey('ios-glass-tabs')), findsOneWidget);
      transparency.success(true);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ios-opaque-tabs')), findsOneWidget);
      transparency.success(false);
      await t.pumpAndSettle();
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(
            disableAnimations: true,
            highContrast: true,
          );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ios-opaque-tabs')), findsOneWidget);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await t.pumpAndSettle();
      await capture(t, '01-catholic');
      dispatcher.localesTestValue = const [Locale('fr', 'FR')];
      await t.pumpAndSettle();
      await capture(t, 'fr-catholic-device');
      dispatcher.localesTestValue = const [Locale('ko')];
      await t.pumpAndSettle();
      await tab(2);
      await capture(t, '02-settings');
      expect(
        find.byKey(const ValueKey('connected-ring-battery')),
        findsNothing,
      );
      void checkDisconnectedLayout() {
        final label = t.getRect(
          find.byKey(const ValueKey('disconnected-ring-label')),
        );
        final status = t.getRect(
          find.byKey(const ValueKey('disconnected-ring-status')),
        );
        final art = t.getRect(
          find.byKey(const ValueKey('disconnected-ring-art')),
        );
        final card = t.getRect(
          find.byKey(const ValueKey('disconnected-ring-card')),
        );
        final action = t.getRect(
          find.byKey(const ValueKey('ring-connection-action')),
        );
        expect(status.top - label.bottom, inInclusiveRange(3, 9));
        expect(art.left, greaterThan(label.left));
        expect(card.contains(art.center), isTrue);
        expect(action.height, greaterThanOrEqualTo(52));
        expect(action.center.dx, closeTo(card.center.dx, 1));
        expect(action.width, closeTo(card.width - 36, 1));
        expect(t.takeException(), isNull);
      }

      checkDisconnectedLayout();
      await capture(t, 'settings-ring-disconnected');
      t.view.physicalSize = const Size(320, 780);
      dispatcher.textScaleFactorTestValue = 2;
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        await t.pumpAndSettle();
        checkDisconnectedLayout();
        if (code == 'ko') await capture(t, 'settings-ring-disconnected-200');
      }
      dispatcher.clearTextScaleFactorTestValue();
      t.view.physicalSize = const Size(390, 844);
      await language.select('ko');
      await t.pumpAndSettle();
      await tap(find.text('연결하기'));
      expect(calls, contains('startScan'));
      const device = {
        'name': 'SY-17-A',
        'uuid': '123e4567-e89b-12d3-a456-426614174000',
        'mac': 'test-ring',
        'rssi': -59,
      };
      final rescan = find.byKey(const ValueKey('rwfit-rescan-action'));
      expect(find.text('탐색 중'), findsOneWidget);
      expect(calls.where((name) => name == 'startScan'), hasLength(1));
      await t.tap(rescan);
      await t.pump();
      expect(calls.where((name) => name == 'startScan'), hasLength(1));
      await emit('scanResult', device);
      await emit('scanResult', device);
      await emit('scanResult', {
        'name': 'Ring with MAC',
        'mac': 'd2:23:45:67:89:ab',
        'uuid': 'device-with-mac',
        'rssi': -32,
      });
      await emit('scanResult', {
        'name': 'Ring with unavailable address',
        'mac': '02:00:00:00:00:00',
        'rssi': -71,
      });
      final address = find.text('MAC 주소: D2:23:45:67:89:AB');
      expect(address, findsOneWidget);
      expect(
        t.getTopLeft(address).dy,
        greaterThan(t.getTopLeft(find.text('Ring with MAC')).dy),
      );
      expect(find.text('Ring with unavailable address'), findsOneWidget);
      expect(find.textContaining('02:00:00:00:00:00'), findsNothing);
      expect(
        calls.where(
          (name) => name == 'connectDevice' || name == 'reconnectDevice',
        ),
        isEmpty,
      );
      expect(find.text('SY-17-A'), findsOneWidget);
      final scanSemantics = t.ensureSemantics();
      expect(find.textContaining('기기 ID'), findsNothing);
      expect(find.textContaining(device['uuid']! as String), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(device['uuid']! as String)),
        findsNothing,
      );
      expect(find.bySemanticsLabel('SY-17-A'), findsOneWidget);
      expect(find.text('-59 dBm'), findsNothing);
      scanSemantics.dispose();
      expect(
        find.textContaining('test-ring', findRichText: false),
        findsNothing,
        reason: 'invalid raw addresses never appear in search results',
      );
      await capture(t, 'device-follow-picker-scanning');
      await emit('scanFinish');
      await t.pumpAndSettle();
      expect(find.text('탐색을 마쳤어요'), findsOneWidget);
      expect(
        t.getTopLeft(rescan).dy,
        lessThan(t.getTopLeft(find.text('SY-17-A')).dy),
      );
      failScanOnce = true;
      await tap(rescan);
      expect(find.text('스마트링 검색 오류'), findsOneWidget);
      expect(find.text('다시 탐색'), findsOneWidget);
      await tap(rescan);
      expect(find.text('탐색 중'), findsOneWidget);
      await emit('scanResult', device);
      await emit('scanFinish');
      await t.pumpAndSettle();
      expect(calls.where((name) => name == 'startScan'), hasLength(3));
      expect(
        calls.where(
          (name) => name == 'connectDevice' || name == 'reconnectDevice',
        ),
        isEmpty,
      );
      await capture(t, 'device-follow-picker-ready');
      await capture(t, '03-discovery');
      await page('connect', full: false);
      await tap(find.text('SY-17-A'));
      expect(lastConnect?.arguments, device);
      await emit('functionMenu', {
        'name': 'Other ring',
        'uuid': 'other-ring-uuid',
        'mac': 'other-test-ring',
      });
      expect(session.ready, isFalse);
      expect(find.text('스마트링 연결 중'), findsOneWidget);
      expect(find.text('연결 끊기'), findsNothing);
      await emit('connectState', {'state': 'failed', 'uuid': device['uuid']});
      await t.pumpAndSettle();
      expect(find.text('연결에 실패했습니다. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('스마트링 연결'), findsOneWidget);
      expect(prefs.containsKey('rwfit.binding.v1'), isFalse);
      pendingBattery = Completer<Map<String, Object>>();
      await tap(find.text('SY-17-A'));
      await emit('functionMenu', device);
      await t.pumpAndSettle();
      expect(session.ready, isTrue);
      expect(
        find.text('스마트링 연결'),
        findsNothing,
        reason:
            'selected confirmed ring returns to Settings without waiting for battery',
      );
      expect(find.text('시스템 설정'), findsOneWidget);
      expect(pendingBattery.isCompleted, isFalse);
      // A duplicate native callback must not also pop the previous tab.
      await emit('functionMenu', device);
      await t.pumpAndSettle();
      expect(find.text('시스템 설정'), findsOneWidget);
      pendingBattery.complete({'code': 0, 'power': 84});
      pendingBattery = null;
      await t.pumpAndSettle();
      expect(
        syncCalls(),
        1,
        reason: 'cold-start request waits for pairing readiness',
      );
      expect(prefs.containsKey('rwfit.binding.v1'), isTrue);
      expect(find.text('연결 끊기'), findsOneWidget);
      void checkConnectionAlignment() {
        final button = t.getRect(
          find.byKey(const ValueKey('ring-connection-action')),
        );
        for (final key in [
          'ring-connection-action-content',
          'ring-connection-action-icon',
          'ring-connection-action-label',
        ]) {
          final rect = t.getRect(find.byKey(ValueKey(key)));
          expect(rect.center.dy, closeTo(button.center.dy, 1));
          expect(rect.left, greaterThanOrEqualTo(button.left));
          expect(rect.right, lessThanOrEqualTo(button.right));
        }
        expect(button.height, greaterThanOrEqualTo(52));
      }

      final identityBlock = find.byKey(
        const ValueKey('connected-ring-identity'),
      );
      final batteryBlock = find.byKey(const ValueKey('connected-ring-battery'));
      final disconnectButton = find.byKey(
        const ValueKey('ring-connection-action'),
      );
      checkConnectionAlignment();
      expect(find.text('연결됨'), findsOneWidget);
      final activeTab = find.byKey(const ValueKey('main-tab-2'));
      expect(
        t
            .widget<Text>(
              find.descendant(of: activeTab, matching: find.text('설정')),
            )
            .style!
            .fontWeight,
        FontWeight.w600,
      );
      expect(
        t
            .widget<Text>(
              find.byKey(const ValueKey('ring-connection-action-label')),
            )
            .style!
            .fontWeight,
        FontWeight.w600,
      );
      expect(
        t.widget<Text>(find.text('SY-17-A')).style!.fontWeight,
        FontWeight.w600,
      );
      expect(
        t.widget<Text>(find.text('연결됨')).style!.fontWeight,
        FontWeight.w500,
      );
      expect(
        t
            .widget<Text>(
              find.byKey(const ValueKey('connected-ring-battery-value')),
            )
            .data,
        '84%',
      );
      expect(
        t.getRect(batteryBlock).left,
        greaterThan(t.getRect(identityBlock).right),
      );
      expect(
        t.getRect(disconnectButton).left,
        closeTo(t.getRect(identityBlock).left, 1),
      );
      expect(
        t.getRect(disconnectButton).right,
        closeTo(t.getRect(batteryBlock).right, 1),
      );
      expect(
        t
            .getRect(
              find.byKey(const ValueKey('ring-connection-action-content')),
            )
            .center
            .dx,
        closeTo(t.getRect(disconnectButton).center.dx, 1),
      );
      await capture(t, 'settings-ui-polished');
      await capture(t, 'settings-ring-connected');
      t.view.physicalSize = const Size(320, 780);
      dispatcher.textScaleFactorTestValue = 2;
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        await t.pumpAndSettle();
        checkConnectionAlignment();
        expect(
          t.getRect(batteryBlock).top,
          greaterThan(t.getRect(identityBlock).bottom),
        );
        expect(
          t.getRect(batteryBlock).left,
          closeTo(t.getRect(identityBlock).left, 1),
        );
        expect(
          t.getRect(batteryBlock).right,
          closeTo(t.getRect(disconnectButton).right, 1),
        );
        expect(t.takeException(), isNull);
        if (code == 'ko') {
          await capture(t, 'settings-ui-polished-200');
          await capture(t, 'settings-ring-connected-200');
        }
      }
      dispatcher.clearTextScaleFactorTestValue();
      t.view.physicalSize = const Size(390, 844);
      await language.select('ko');
      await t.pumpAndSettle();

      await tab(0);
      await tap(find.text('묵주기도'));
      final beads = find.byKey(const ValueKey('rosary-beads'));
      final idleCenter = t.getCenter(beads);
      final dedicationLogo = find.image(
        const AssetImage('assets/images/WYD_logo.jpg'),
      );
      final pixels = find.descendant(
        of: dedicationLogo,
        matching: find.byType(RawImage),
      );
      expect(t.widget<RawImage>(pixels).image, isNotNull);
      await capture(t, 'rosary-idle');
      await page('rosary');
      await tap(find.byKey(const ValueKey('rosary-record')));
      await emit('touchEvent', {'action': 'doubleTap'});
      expect(find.bySemanticsLabel('0 단'), findsOneWidget);
      await emit('touchEvent', {'action': 'singleTap'});
      await emit('touchEvent', {'action': 'singleTap'});
      expect(find.bySemanticsLabel('0 단'), findsOneWidget);
      expect(calls, isNot(contains('setCountControl')));
      await tap(find.byKey(const ValueKey('rosary-increment')));
      expect(find.bySemanticsLabel('1 단'), findsOneWidget);
      expect(t.getCenter(beads), idleCenter);
      await capture(t, '04-rosary');
      await language.select('fr');
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('1 dizaine'), findsOneWidget);
      await capture(t, 'fr-rosary');
      await language.select('ko');
      await t.pumpAndSettle();
      await page('rosary-recording');
      expect(
        t.widget<TweenAnimationBuilder<double>>(beads).duration,
        Duration.zero,
      );
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await t.pumpAndSettle();
      expect(
        t.widget<TweenAnimationBuilder<double>>(beads).duration,
        greaterThan(Duration.zero),
      );
      expect(
        t.widget<TweenAnimationBuilder<double>>(beads).duration,
        const Duration(milliseconds: 400),
      );
      await t.tap(find.byKey(const ValueKey('rosary-increment')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      await capture(t, 'rosary-motion');
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('2 단'), findsOneWidget);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      t.view.physicalSize = const Size(360, 780);
      dispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      await capture(t, 'rosary-200');
      t.view.physicalSize = const Size(320, 780);
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(
          t.getSize(find.byKey(const ValueKey('rosary-record'))).height,
          greaterThanOrEqualTo(48),
        );
      }
      await language.select('ko');
      await t.pumpAndSettle();
      await page('rosary-large');
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      t.view.physicalSize = const Size(390, 844);
      dispatcher.textScaleFactorTestValue = 1;
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('rosary-record')));
      expect((await db.select(db.rosarySessions).getSingle()).tapCount, 2);
      await tap(find.text('WYD 봉헌하기'));
      await page('rosary-dedicate', full: false);
      await tap(find.text('취소'));
      expect(await db.latestUndedicatedRosarySession(), isNotNull);
      await tap(find.text('WYD 봉헌하기'));
      await tap(find.text('봉헌하기'));
      expect(await db.latestUndedicatedRosarySession(), isNull);
      await page('rosary-dedicated', full: false);
      await tap(find.text('닫기'));
      await back();

      await tab(1);
      expect(syncCalls(), 2);
      final afterEntry = syncCalls();
      await tab(1);
      await language.select('fr');
      await t.pumpAndSettle();
      expect(find.text('Aucune mesure'), findsWidgets);
      await capture(t, 'fr-health-override');
      await language.select('ko');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(
        syncCalls(),
        afterEntry,
        reason: 'same tab, locale and OS resume must not request history',
      );
      final beforeManual = syncCalls();
      autoFinishSync = false;
      expect(find.text('측정 데이터 없음'), findsOneWidget);
      await capture(t, 'health-empty');
      final arbiter = RingSessionArbiter.instance;
      arbiter.enter(RingSessionMode.rosaryTouch);
      try {
        await tap(find.text('새로고침'));
        expect(syncCalls(), beforeManual);
        expect(find.text('다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.'), findsOneWidget);
        expect(find.text('불러오는 중'), findsNothing);
      } finally {
        arbiter.exitToBackground();
      }
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await t.pump();
      final button = find.byKey(const ValueKey('health-refresh-action'));
      final feedback = find.descendant(
        of: button,
        matching: find.byKey(const ValueKey('refresh-press-feedback')),
      );
      final spin = find.descendant(
        of: button,
        matching: find.byKey(const ValueKey('refresh-spinner')),
      );
      final press = await t.startGesture(t.getCenter(button));
      await t.pump(const Duration(milliseconds: 35));
      expect(t.widget<AnimatedScale>(feedback).scale, .92);
      await press.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      expect(syncCalls(), beforeManual + 1);
      expect(find.text('불러오는 중'), findsOneWidget);
      expect(find.text('새로고침'), findsNothing);
      final firstTurn = t.widget<RotationTransition>(spin).turns.value;
      await capture(t, 'device-follow-health-loading-frame-1');
      await t.pump(const Duration(milliseconds: 160));
      expect(t.widget<RotationTransition>(spin).turns.value, isNot(firstTurn));
      await capture(t, 'device-follow-health-loading-frame-2');
      await t.tap(find.text('불러오는 중'));
      await t.pump();
      expect(syncCalls(), beforeManual + 1);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await t.pump();
      expect(t.widget<RotationTransition>(spin).turns.value, 0);
      await capture(t, 'health-sync-loading');
      final time = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final now = DateTime.fromMillisecondsSinceEpoch(time * 1000);
      final midnight =
          DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 1000;
      final start = midnight + (time - midnight) ~/ 4;
      const history = [
        68,
        71,
        69,
        70,
        75,
        72,
        76,
        78,
        74,
        81,
        79,
        73,
        72,
        70,
        72,
        75,
        83,
        85,
        80,
        77,
        72,
        74,
        70,
        71,
      ];
      const minutePositions = [
        0,
        2,
        3,
        7,
        9,
        13,
        14,
        20,
        22,
        28,
        30,
        32,
        45,
        47,
        51,
        53,
        68,
        69,
        72,
        76,
        82,
        84,
        94,
        97,
      ];
      int prior(int days, int hour) =>
          DateTime(
            now.year,
            now.month,
            now.day - days,
            hour,
          ).millisecondsSinceEpoch ~/
          1000;
      await emit('syncResult', {
        'type': 'hr',
        'data': [
          {
            'items': [
              for (final d in [
                1,
                2,
                4,
                5,
                6,
                9,
                11,
                14,
                18,
                19,
                24,
                25,
                26,
                34,
                40,
                49,
                54,
                67,
              ])
                for (final h in d == 5 ? [8] : [8, 12, 18])
                  {
                    'time': prior(d, h),
                    'hr': d == 2 ? 72 : 60 + (d * 7 + h * 3) % 27,
                  },
              for (var i = 0; i < history.length; i++)
                {
                  'time': start + (time - start) * minutePositions[i] ~/ 100,
                  'hr': history[i],
                },
            ],
          },
        ],
      });
      await emit('syncResult', {
        'type': 'bo',
        'data': [
          {
            'items': [
              for (final d in [1, 3, 4, 5, 6, 9, 14, 21])
                for (final h in [8, 13, 19])
                  {'time': prior(d, h), 'bloodOxy': 93 + (d + h) % 7},
              for (final part in [1, 3, 5, 6, 8])
                {
                  'time': start + (time - start) * part ~/ 10,
                  'bloodOxy': 94 + part % 5,
                },
              {'time': time, 'bloodOxy': 98},
            ],
          },
        ],
      });
      await emit('syncResult', {
        'type': 'pressure',
        'data': [
          {
            'items': [
              for (var i = 1; i <= 8; i++)
                {
                  'time': midnight + (time - midnight) * i ~/ 10,
                  'pressure': [31, 34, 42, 39, 46, 41, 35, 37][i - 1],
                },
              {'time': time, 'pressure': 38},
            ],
          },
        ],
      });
      await emit('syncResult', {
        'type': 'step',
        'data': [
          {
            'activityDataInterval': 15,
            'items': [
              for (var i = 0; i < 3 && midnight + i * 900 <= time; i++)
                {
                  'time': midnight + i * 900,
                  'steps': [138, 264, 312][i],
                  'calorie': [5200, 8600, 9700][i],
                  'distance': [91, 175, 216][i],
                },
            ],
          },
        ],
      });
      await emit('syncResult', {
        'type': 'sleep',
        'data': [
          {
            'beginTime': midnight - 360 * 60,
            'endTime': midnight,
            'items': [
              {'len': 260, 'sleepType': 1},
              {'len': 100, 'sleepType': 2},
            ],
          },
        ],
      });
      final today = DateFormat('yyyyMMdd').format(now);
      await emit('syncResult', {
        'type': 'step',
        'data': [
          {
            'date': today,
            'time': midnight,
            'activityDataInterval': 60,
            'totalSteps': 987,
            'totalDistance': 620,
            'totalCalorie': 31500.0,
            'items': [
              {
                'time': midnight,
                'steps': 163,
                'distance': 102,
                'calorie': 4500,
              },
            ],
          },
        ],
      });
      final activityYesterday = DateTime(now.year, now.month, now.day - 1);
      final previousHour =
          activityYesterday
              .add(const Duration(hours: 14))
              .millisecondsSinceEpoch ~/
          1000;
      await emit('syncResult', {
        'type': 'step',
        'data': [
          {
            'date': DateFormat('yyyy-MM-dd').format(activityYesterday),
            'activityDataInterval': 60,
            'totalSteps': 4232,
            'totalDistance': 2410,
            'totalCalorie': 195500,
            'items': [
              {
                'time': previousHour,
                'steps': 233,
                'distance': 105,
                'calorie': 10900,
              },
              {
                'time': midnight,
                'steps': 9876,
                'distance': 9999,
                'calorie': 9999,
              },
            ],
          },
        ],
      });
      expect(find.text('불러오는 중'), findsOneWidget);
      expect(find.text('987'), findsNothing);
      await emit('syncFinish');
      await t.pumpAndSettle();
      expect(
        (await db.select(db.heartDetails).get()).map((sample) => sample.bpm),
        containsAll([68, 71, 81]),
      );
      expect(find.text('불러오는 중'), findsNothing);
      expect(find.text('새로고침'), findsOneWidget);
      await reveal(find.byKey(const ValueKey('health-sleep-section')));
      expect(find.text('6 h  0 m'), findsOneWidget);
      expect(find.text('987'), findsOneWidget);
      expect(find.text('0.62 km'), findsOneWidget);
      expect(find.text('31.5 kcal'), findsOneWidget);
      expect(
        (await db.select(db.sportDetails).get()).map((r) => r.walkSteps),
        isNot(contains(163)),
        reason: 'hourly data must not manufacture 15 minute points',
      );

      await healthTop();
      // A pull immediately after success is an intentional refresh, not throttled.
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 500));
      for (var i = 0; i < 10 && !session.syncing; i++) {
        await t.pump(const Duration(milliseconds: 75));
      }
      await t.pump(const Duration(milliseconds: 300));
      expect(syncCalls(), beforeManual + 2);
      expect(find.text('불러오는 중'), findsOneWidget);
      await capture(t, 'health-sync-pull-loading');
      await emit('syncError', {'code': 1});
      await t.pumpAndSettle();
      expect(find.text('불러오는 중'), findsNothing);
      expect(find.text('스마트링 기록을 가져오지 못했습니다.'), findsOneWidget);
      expect(find.text('새로고침'), findsOneWidget);
      await capture(t, 'health-sync-failure');

      final beforeRetry = syncCalls();
      arbiter.enter(RingSessionMode.rosaryTouch);
      final sensorCalls = calls.where((m) => m == 'controlHealthData').length;
      await tab(0);
      await tab(1);
      expect(syncCalls(), beforeRetry);
      arbiter.exitToBackground();
      await t.pumpAndSettle();
      expect(syncCalls(), beforeRetry + 1);
      expect(find.text('불러오는 중'), findsOneWidget);
      await tab(0);
      await tab(1);
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 400));
      await t.pump(const Duration(milliseconds: 350));
      expect(
        syncCalls(),
        beforeRetry + 1,
        reason: 're-entry and pull share the active history operation',
      );
      await emit('syncResult', {
        'type': 'bo',
        'data': [
          {
            'items': [
              {'time': time + 1, 'bloodOxy': 96},
            ],
          },
        ],
      });
      await emit('syncResult', {
        'type': 'pressure',
        'data': [
          {
            'items': [
              {'time': time + 1, 'pressure': 57},
            ],
          },
        ],
      });
      await emit('syncFinish');
      await t.pumpAndSettle();
      expect(find.text('스마트링 기록을 가져오지 못했습니다.'), findsNothing);
      expect(find.text('96 %'), findsOneWidget);
      await reveal(find.text('스트레스'));
      expect(find.text('57'), findsOneWidget);
      expect(calls.where((m) => m == 'controlHealthData').length, sensorCalls);
      await healthTop();
      autoFinishSync = true;
      final beforeDetail = syncCalls();
      await tap(find.text('혈중산소포화도'));
      expect(
        find.descendant(
          of: find.byType(RealTimeDataCard),
          matching: find.text('96'),
        ),
        findsOneWidget,
      );
      await back();
      expect(
        syncCalls(),
        beforeDetail + 1,
        reason: 'real route return to healthcare requests once',
      );
      await reveal(find.byKey(const ValueKey('health-activity-section')));
      expect(
        find.text('987'),
        findsOneWidget,
        reason: 'failure retains the prior saved reading',
      );
      await healthTop();
      // The UI assertions above already exercised real RWFit sleep projection.
      // Keep the later separate night fixture isolated for exact chart labels.
      await db.delete(db.sleepDetails).go();
      // Historical fixtures keep the comparison independent of the test clock,
      // including when this test starts just after local midnight.
      final target = DateTime(now.year, now.month, now.day - 1);
      for (final daysBack in [1, 4, 5, 6, 9, 11, 14, 18]) {
        final selected = daysBack == 1;
        for (final hour in [10, 11, 16, 17]) {
          final at = DateTime(
            now.year,
            now.month,
            now.day - daysBack,
            hour,
            20,
          );
          if (hour < 12) {
            await db.insertHeartDetail(
              HeartDetailsCompanion.insert(date: at, bpm: selected ? 82 : 70),
            );
            await db.insertSpO2(
              BloodOxygenDetailsCompanion.insert(
                date: at,
                spo2: selected ? 94 : 98,
              ),
            );
          }
          await db.insertStress(
            StressDetailsCompanion.insert(
              date: at,
              stress: (selected ? 52 : 38) + (hour >= 16 ? 15 : 0),
            ),
          );
        }
      }
      for (final daysBack in [2, 3]) {
        for (final hour in [10, 11]) {
          await db.insertSpO2(
            BloodOxygenDetailsCompanion.insert(
              date: DateTime(now.year, now.month, now.day - daysBack, hour, 20),
              spo2: 94,
            ),
          );
        }
      }
      // Actual activity route shares the current and historic SDK totals.
      await reveal(find.byKey(const ValueKey('health-activity-section')));
      await tap(find.text('활동'));
      final goal = find.byType(ActivityGoalCard);
      expect(t.widget<ActivityGoalCard>(goal).steps, 987);
      expect(t.widget<ActivityGoalCard>(goal).calories, 31500);
      expect(t.widget<ActivityGoalCard>(goal).distance, .62);
      await page('device-follow-activity-today');
      await tap(find.byKey(const ValueKey('vital-date-open-calendar')));
      if (activityYesterday.month != now.month ||
          activityYesterday.year != now.year) {
        await tap(find.byKey(const ValueKey('vital-calendar-previous-month')));
      }
      await tap(
        find.byKey(
          ValueKey(
            'vital-calendar-day-${activityYesterday.year}-${activityYesterday.month}-${activityYesterday.day}',
          ),
        ),
      );
      expect(t.widget<ActivityGoalCard>(goal).steps, 4232);
      expect(t.widget<ActivityGoalCard>(goal).calories, 195500);
      expect(t.widget<ActivityGoalCard>(goal).distance, 2.41);
      final stepGraph = find.byWidgetPredicate(
        (w) => w is HealthBarChart && w.dataType == DataType.Steps,
      );
      final plotted = t.widget<HealthBarChart>(stepGraph).data;
      expect(
        plotted
            .where((group) => group.barRods.isNotEmpty)
            .map((group) => group.x),
        [14],
      );
      expect(plotted[14].barRods.single.toY, 233);
      await page('device-follow-activity-historical');
      await back();
      await healthTop();
      final range = find.byType(RangeToggle);
      Future<void> chooseDay(DateTime from, DateTime to) async {
        await reveal(range);
        await tap(find.bySemanticsLabel(RegExp('날짜 선택')).first);
        if (from.day == now.day &&
            from.month == now.month &&
            t.view.physicalSize.width == 390) {
          await page('calendar', full: false);
        }
        if (from.month != to.month || from.year != to.year) {
          await tap(find.bySemanticsLabel(to.isBefore(from) ? '이전 달' : '다음 달'));
        }
        final full = DateFormat.yMMMMEEEEd('ko').format(to);
        final short = DateFormat.MMMMEEEEd('ko').format(to);
        final date = find.byWidgetPredicate(
          (w) =>
              w is Semantics && w.properties.label == full ||
              w is Text && w.data == short,
        );
        if (date.evaluate().isEmpty) {
          final list = find.byKey(ValueKey(DateTime(to.year, to.month)));
          await t.scrollUntilVisible(
            date,
            280,
            scrollable: find.descendant(
              of: list,
              matching: find.byType(Scrollable),
            ),
          );
        }
        await tap(date);
      }

      await tap(find.text('스트레스'));
      await chooseDay(now, target);
      final stressPlot = find.byType(VitalHistoryChart);
      final stressHistory = t.widget<VitalHistoryChart>(stressPlot).history;
      expect(stressHistory.marks.map((m) => m.start.hour), [10, 11, 16, 17]);
      expect(stressHistory.marks.map((m) => m.start.minute), everyElement(20));
      expect(find.text('기록된 현지 시각'), findsOneWidget);
      await page('device-follow-stress-clock');
      await back();
      await healthTop();

      Future<void> checkLocalizedFinding(String id, String title) async {
        final size = t.view.physicalSize, scale = dispatcher.textScaleFactor;
        final card = find.byKey(ValueKey('$id-insight'));
        t.view.physicalSize = const Size(320, 780);
        dispatcher.textScaleFactorTestValue = 2;
        for (final code in PicniqueLanguage.names.keys) {
          await language.select(code);
          await t.pumpAndSettle();
          await reveal(card, alignment: .05);
          final words = t
              .widgetList<Text>(
                find.descendant(of: card, matching: find.byType(Text)),
              )
              .map((w) => w.data ?? '')
              .join(' ');
          expect(
            words,
            contains(PicniqueStrings(Locale(code)).translate(title)),
            reason: id,
          );
          if (code != 'ko') {
            expect(words, isNot(matches(RegExp('[가-힣]'))));
          }
          expect(t.getRect(card).right, lessThanOrEqualTo(320));
          if (code == 'ko') await capture(t, 'signal-$id-200');
          expect(t.takeException(), isNull, reason: '$id $code');
        }
        await language.select('ko');
        t.view.physicalSize = size;
        dispatcher.textScaleFactorTestValue = scale;
        await t.pumpAndSettle();
      }

      Future<void> captureSuppressed(String id) async {
        final quiet = DateTime(now.year, now.month, now.day - 4),
            empty = DateTime(now.year, now.month, now.day + 1);
        final card = find.byKey(ValueKey('$id-insight'));
        await chooseDay(target, quiet);
        expect(card, findsNothing);
        await reveal(range, alignment: .12);
        await capture(t, '$id-trivial');
        await chooseDay(quiet, empty);
        expect(card, findsNothing);
        await reveal(range, alignment: .12);
        await capture(t, '$id-empty');
        await chooseDay(empty, target);
      }

      await tap(find.text('심박수'));
      await tap(find.text('측정하기'));
      expect(calls, contains('controlHealthData'));
      await emit('healthData', {'dataType': 2, 'dataValue': 99, 'time': time});
      expect(
        find.byKey(const ValueKey('manual-provisional-reading')),
        findsNothing,
      );
      await emit('healthData', {'dataType': 1, 'dataValue': 73, 'time': time});
      expect(
        find.byKey(const ValueKey('manual-provisional-reading')),
        findsOneWidget,
      );
      await emit('realtimeMeasureComplete');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(
        (await db.select(db.heartDetails).get()).map((r) => r.bpm),
        containsAll([71, 73]),
      );
      await t.pump(const Duration(seconds: 8));
      await t.pumpAndSettle();
      final heartScroll = Scrollable.of(t.element(find.text('측정하기'))).position;
      heartScroll.jumpTo(heartScroll.minScrollExtent);
      await t.pumpAndSettle();
      checkMeasureAlignment();
      await chooseDay(now, target);
      heartScroll.jumpTo(heartScroll.minScrollExtent);
      await t.pumpAndSettle();
      final insight = find.byKey(const ValueKey('heart-insight'));
      final measure = find.byKey(const ValueKey('heart-measure-button'));
      expect(t.getRect(measure).bottom, lessThan(t.getRect(insight).top));
      expect(
        t.getRect(insight).bottom,
        lessThan(t.getRect(find.byType(RangeToggle)).top),
      );
      expect(find.text('오늘의 심박 메시지'), findsNothing);
      await capture(t, '05-heart');
      await reveal(insight, alignment: .08);
      final words = <String>[];
      void readOrder(SemanticsNode node) {
        if (node.label.isNotEmpty) words.add(node.label);
        for (final child in node.debugListChildrenInOrder(
          DebugSemanticsDumpOrder.traversalOrder,
        )) {
          readOrder(child);
        }
      }

      await capture(t, 'insight-heart');
      readOrder(t.getSemantics(insight));
      expect(words.first, contains('심박 인사이트'));
      expect(words[1], contains(DateFormat.yMMMd('ko').format(target)));
      expect(words[2], contains('12\u00a0bpm'));
      expect(
        words[2],
        t.widget<Text>(find.byKey(const ValueKey('heart-insight-lead'))).data,
      );
      expect(words.length, greaterThan(3));
      await reveal(range);
      expect(
        t
            .widget<VitalHistoryChart>(find.byType(VitalHistoryChart))
            .history
            .marks
            .length,
        greaterThan(1),
      );
      await checkLocalizedFinding('heart', '심박 인사이트');
      await reveal(range);
      await capture(t, 'chart-heart-day');
      await captureFullPage(t, range, 'heart-full-day');
      final averageRow = find.byKey(const ValueKey('heart-stat-average'));
      await reveal(find.text('측정 요약'), alignment: .16);
      await capture(t, 'heart-stats');
      await reveal(range);
      await tap(find.byKey(const ValueKey('vital-previous')));
      expect(find.bySemanticsLabel(RegExp('심박수.*차트')), findsOneWidget);
      await tap(find.text('1주'));
      await reveal(range);
      expect(
        t
            .widget<VitalHistoryChart>(find.byType(VitalHistoryChart))
            .history
            .marks
            .length,
        6,
      );
      await capture(t, 'chart-heart-week');
      await captureFullPage(t, range, 'heart-full-week');
      await tap(find.byKey(const ValueKey('vital-previous')));
      await capture(t, 'chart-heart-selection');
      await tap(find.text('1개월'));
      await reveal(range);
      await capture(t, 'chart-heart-month');
      await captureFullPage(t, range, 'heart-full-month');
      await tap(find.text('3개월'));
      await reveal(range);
      await capture(t, 'chart-heart-quarter');
      await captureFullPage(t, range, 'heart-full-quarter');
      await tap(find.text('1일'));
      final past = DateTime(now.year, now.month, now.day - 2);
      await chooseDay(target, past);
      expect(insight, findsNothing);
      for (final name in ['평균', '최소', '최대']) {
        await reveal(find.text(name));
        expect(
          find.bySemanticsLabel(RegExp('^$name, 72 bpm,')),
          findsOneWidget,
        );
      }
      final quietDay = DateTime(now.year, now.month, now.day - 4);
      await chooseDay(past, quietDay);
      expect(insight, findsNothing);
      await reveal(range, alignment: .12);
      await capture(t, 'insight-trivial');
      final empty = DateTime(now.year, now.month, now.day + 1);
      await chooseDay(quietDay, empty);
      expect(averageRow, findsNothing);
      expect(insight, findsNothing);
      await reveal(range, alignment: .12);
      await capture(t, 'insight-empty');
      expect(find.text('측정 데이터 없음'), findsOneWidget);
      await back();
      expect(find.textContaining('73', findRichText: true), findsWidgets);
      final healthScroll = Scrollable.of(t.element(find.text('심박수'))).position;
      healthScroll.jumpTo(healthScroll.minScrollExtent);
      await t.pumpAndSettle();
      await capture(t, '06-health');
      await page('health-grouped');
      await healthTop();
      expect(find.text('새로고침'), findsOneWidget);
      final vitals = find.byKey(const ValueKey('health-vitals-group'));
      for (final name in ['심박수', '스트레스', '혈중산소포화도']) {
        expect(
          find.descendant(of: vitals, matching: find.text(name)),
          findsOneWidget,
        );
      }
      for (final name in ['활동', '수면']) {
        expect(
          find.descendant(of: vitals, matching: find.text(name)),
          findsNothing,
        );
      }
      await reveal(find.text('건강 지표'));
      await capture(t, 'health-modules');
      await tap(find.text('혈중산소포화도'));
      await chooseDay(now, target);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('oxygen-insight-lead'))).data,
        contains('3일 연속'),
      );
      await reveal(
        find.byKey(const ValueKey('oxygen-insight')),
        alignment: .08,
      );
      await capture(t, 'insight-oxygen');
      expect(find.textContaining('4%p'), findsWidgets);
      expect(find.textContaining('미만 · 주의'), findsNothing);
      await reveal(range);
      await capture(t, 'chart-oxygen-day');
      await page('oxygen');
      await checkLocalizedFinding('oxygen', '혈중산소 인사이트');
      await captureSuppressed('oxygen');
      await reveal(range);
      await tap(find.text('1주'));
      await reveal(range);
      await capture(t, 'chart-oxygen-week');
      await back();

      final bed = DateTime(now.year, now.month, now.day - 1, 23);
      final wake = bed.add(const Duration(hours: 7));
      final sid = await db.upsertSleepSession(
        sourceKey: 'preview-session',
        deviceAddress: 'test-ring',
        startAtUtc: bed.toUtc(),
        endAtUtc: wake.toUtc(),
        wakeDayKey: wake.year * 10000 + wake.month * 100 + wake.day,
        timezoneOffsetMinutes: bed.timeZoneOffset.inMinutes,
        autoKind: SleepSessionKind.night,
      );
      await db.replaceSessionStages(sid, [
        for (final part in [
          (0, 30, 2),
          (30, 85, 3),
          (85, 112, 2),
          (112, 142, 4),
          (148, 155, 5),
          (155, 190, 2),
          (190, 244, 3),
          (244, 270, 2),
          (270, 312, 4),
          (312, 336, 2),
          (336, 344, 5),
          (344, 390, 2),
          (390, 420, 4),
        ])
          SleepDetailsCompanion.insert(
            date: bed,
            start: bed.add(Duration(minutes: part.$1)),
            end: bed.add(Duration(minutes: part.$2)),
            type: part.$3,
          ),
      ]);
      await reveal(find.byKey(const ValueKey('health-sleep-section')));
      await tap(find.text('수면'));
      await reveal(range);
      await capture(t, 'chart-sleep');
      final sleepPlot = find.byType(HealthSleepTimelineChart);
      final plottedNight = t.widget<HealthSleepTimelineChart>(sleepPlot).data;
      expect(plottedNight.connectedStages, hasLength(11));
      expect(
        plottedNight.connectedStages.every(
          (link) => link.$1.endTime.isAtSameMomentAs(link.$2.startTime),
        ),
        isTrue,
      );
      await reveal(sleepPlot, alignment: .12);
      void checkSleepGeometry({required bool stacked}) {
        Rect? previous;
        final span = plottedNight.wakeTime
            .difference(plottedNight.bedtime)
            .inMicroseconds;
        for (final type in [
          SleepType.awake,
          SleepType.rem,
          SleepType.shallow,
          SleepType.deep,
        ]) {
          final lane = find.byKey(ValueKey('sleep-lane-${type.name}'));
          final laneRect = t.getRect(lane);
          final boxes = find.descendant(
            of: lane,
            matching: find.byType(DecoratedBox),
          );
          final stages = plottedNight.sleep
              .where((stage) => stage.sleepType == type)
              .toList();
          expect(boxes, findsNWidgets(stages.length + 1));
          final block = t.getRect(boxes.at(1));
          expect(block.height, 30);
          expect(laneRect.height, 48);
          if (previous != null && !stacked) {
            expect(block.top - previous.bottom, 18);
          }
          if (stacked) {
            final label = t.getRect(find.text(type.koreanChartLabel));
            expect(block.top - label.bottom, greaterThanOrEqualTo(9));
          }
          for (final (i, stage) in stages.indexed) {
            final segment = t.getRect(boxes.at(i + 1));
            final start = stage.startTime.difference(plottedNight.bedtime);
            final duration = stage.endTime.difference(stage.startTime);
            expect(
              segment.left - laneRect.left,
              closeTo(laneRect.width * start.inMicroseconds / span, .01),
            );
            expect(
              segment.width,
              closeTo(laneRect.width * duration.inMicroseconds / span, .01),
            );
          }
          previous = block;
        }
      }

      checkSleepGeometry(stacked: false);
      await captureFullPage(t, sleepPlot, 'measurement-sleep');
      for (final label in ['깨어남', 'REM수면', '가벼운 잠', '깊은잠']) {
        expect(find.text(label), findsOneWidget);
      }
      dispatcher.textScaleFactorTestValue = 2;
      t.view.physicalSize = const Size(320, 780);
      await t.pumpAndSettle();
      for (final label in ['깨어남', 'REM수면', '가벼운 잠', '깊은잠']) {
        final text = find.text(label);
        await reveal(text, alignment: .3);
        expect(t.getRect(text).left, greaterThan(0));
        expect(t.getRect(text).right, lessThan(320));
        expect(t.takeException(), isNull);
      }
      checkSleepGeometry(stacked: true);
      await captureFullPage(t, sleepPlot, 'measurement-sleep-ko-200');
      dispatcher.clearTextScaleFactorTestValue();
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      await reveal(range);
      await page('sleep');
      final sleepInsight = find.byKey(const ValueKey('sleep-insight'));
      await reveal(sleepInsight, alignment: .05);
      await capture(t, 'sleep-insight-insufficient');
      await reveal(range);
      final deepLane = find.byKey(const ValueKey('sleep-lane-deep'));
      final laneBox = t.getRect(deepLane);
      await t.tapAt(
        Offset(laneBox.left + laneBox.width * .13, laneBox.center.dy),
      );
      await t.pumpAndSettle();
      expect(find.text('23:30 – 00:25'), findsOneWidget);
      expect(t.getSemantics(sleepPlot).value, startsWith('깊은잠'));
      expect(find.text('깊은잠'), findsNWidgets(2));
      final nextStage = find.byKey(const ValueKey('sleep-next-stage'));
      final interval = find.byKey(const ValueKey('sleep-stage-time'));
      await tap(nextStage);
      expect(t.widget<Text>(interval).data, '00:25 – 00:52');
      await tap(nextStage);
      expect(t.widget<Text>(interval).data, '00:52 – 01:22');
      await tap(nextStage);
      expect(t.widget<Text>(interval).data, '01:28 – 01:35'); // six-minute gap

      for (var i = 1; i <= 5; i++) {
        final wake = DateTime(now.year, now.month, now.day - i, 7);
        final sleepStart = wake.subtract(const Duration(hours: 5));
        await session.store.save(
          session.identity(session.device!),
          SyncResult(
            type: 'sleep',
            data: [
              {
                'beginTime': sleepStart.millisecondsSinceEpoch ~/ 1000,
                'endTime': wake.millisecondsSinceEpoch ~/ 1000,
                'items': [
                  {'len': 300, 'sleepType': 1},
                ],
              },
            ],
          ),
        );
      }
      t
          .element(sleepInsight)
          .read<HealthDataRefreshNotifier>()
          .notifyChanged(DataType.Sleep);
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('recorded-total-insight-action')),
        findsOneWidget,
      );
      await reveal(sleepInsight, alignment: .05);
      await capture(t, 'sleep-insight-populated');
      await page('sleep');
      t.view.physicalSize = const Size(320, 780);
      dispatcher.textScaleFactorTestValue = 2;
      await language.select('fr');
      await t.pumpAndSettle();
      await reveal(sleepInsight, alignment: .05);
      expect(find.text('Votre sommeil'), findsOneWidget);
      await capture(t, 'fr-sleep-insight-200');
      expect(t.takeException(), isNull);
      await language.select('ko');
      dispatcher.clearTextScaleFactorTestValue();
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      await reveal(range);
      await tap(find.bySemanticsLabel(RegExp('날짜 선택')).first);
      if (target.month != now.month || target.year != now.year) {
        await tap(find.bySemanticsLabel('이전 달'));
      }
      await tap(
        find.bySemanticsLabel(DateFormat.yMMMMEEEEd('ko').format(target)),
      );
      expect(find.text('02:00 – 07:00'), findsOneWidget);
      await reveal(sleepInsight, alignment: .1);
      expect(
        find.descendant(
          of: sleepInsight,
          matching: find.text(DateFormat.yMMMd('ko').format(target)),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('recorded-total-insight-action')),
        findsNothing,
      );
      await capture(t, 'sleep-after-midnight');
      await back();

      // Capture every app-owned route with Korean locale and the same fixture.
      if (const bool.fromEnvironment('PICNIQUE_RENDER')) {
        final nav = t.state<NavigatorState>(find.byType(Navigator));
        Future<void> visit(String path, String name, {bool full = true}) async {
          nav.pushNamed(path);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: path);
          if (name == 'monitoring') {
            expect(find.textContaining('Bad state'), findsNothing);
          }
          if (name == 'stress') {
            await chooseDay(now, target);
            expect(
              t
                  .widget<Text>(
                    find.byKey(const ValueKey('stress-insight-lead')),
                  )
                  .data,
              contains('14점'),
            );
            await reveal(
              find.byKey(const ValueKey('stress-insight')),
              alignment: .08,
            );
            await capture(t, 'insight-stress');
          }
          await page(name, full: full);
          if (name == 'stress') {
            await checkLocalizedFinding('stress', '링 추정 스트레스 점수');
            await captureSuppressed('stress');
            await reveal(range);
            await tap(find.text('1개월'));
            final signal = find.byKey(const ValueKey('stress-insight'));
            await reveal(signal, alignment: .08);
            expect(
              t
                  .widget<Text>(
                    find.byKey(const ValueKey('stress-insight-lead')),
                  )
                  .data,
              contains('16:00–18:00'),
            );
            await capture(t, 'insight-recurring');
          }
          await back();
        }

        await tab(0);
        await page('catholic-home');
        await visit('/catholic-info-screen', 'catholic-info');
        await visit('/catholic-rosary-mystery-screen', 'mysteries');
        await visit('/catholic-rosary-statistics-screen', 'rosary-history');
        await visit('/wyd-community', 'wyd', full: false);
        await tab(1);
        await healthTop();
        await page('health-home');
        await visit('/health-care-stress-detail', 'stress');
        nav.pushNamed('/health-care-activity-detail');
        await t.pumpAndSettle();
        await page('activity');
        await tap(find.byKey(const ValueKey('vital-date-open-calendar')));
        await page('activity-calendar', full: false);
        await tap(find.byKey(const ValueKey('vital-calendar-close')));
        await back();
        await tab(2);
        await page('settings');
        await visit('/monitoring-setting', 'monitoring');
        await visit('/firmware-update-setting', 'firmware', full: false);
        nav.pushNamed('/system-setting');
        await t.pumpAndSettle();
        await page('system', full: false);
        for (final entry in [
          ('언어', 'language'),
          ('개인정보 처리방침', 'privacy'),
          ('서비스 이용약관', 'terms'),
          ('문의하기', 'contact'),
          ('앱 정보', 'app-info'),
          ('버그 신고', 'bug'),
        ]) {
          await tap(find.text(entry.$1));
          await page(entry.$2, full: false);
          await back();
        }
        await back();
        await tab(1);
      }

      t.view.physicalSize = const Size(390, 700);
      t.view.viewPadding = const FakeViewPadding(bottom: 24);
      t.view.padding = const FakeViewPadding(bottom: 24);
      await t.pumpAndSettle();
      final scroller = Scrollable.of(t.element(find.text('심박수'))).position;
      scroller.jumpTo(0);
      await t.pumpAndSettle();
      await captureFullPage(
        t,
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
        'health-final-full',
      );
      scroller.jumpTo(0);
      await t.pumpAndSettle();
      final glass = find.byKey(const ValueKey('ios-glass-tabs'));
      expect(
        t.getRect(find.byType(Viewport).first).bottom,
        greaterThan(t.getRect(glass).center.dy),
      );
      await capture(t, 'tabs-ios');
      final lens = find.byKey(const ValueKey('ios-tab-selection-lens'));
      final selected = t.getCenter(lens);
      final destination = t.getCenter(find.byKey(const ValueKey('main-tab-2')));
      final gesture = await t.startGesture(selected);
      await t.pump(const Duration(milliseconds: 550));
      await gesture.moveTo(Offset(selected.dx + 35, selected.dy));
      await t.pump();
      expect(t.getCenter(lens).dx, closeTo(selected.dx + 35, 1));
      expect(find.text('건강 지표'), findsOneWidget);
      await capture(t, 'tabs-ios-drag-preview');
      await gesture.moveTo(destination);
      await t.pump();
      expect(find.text('건강 지표'), findsOneWidget);
      await gesture.up();
      await t.pumpAndSettle();
      expect(find.text('기기 관리'), findsOneWidget);
      await tab(1);
      final original = t.getCenter(lens);
      final cancel = await t.startGesture(original);
      await t.pump(const Duration(milliseconds: 550));
      await cancel.moveBy(const Offset(-50, 0));
      await t.pump();
      expect(t.getCenter(lens).dx, closeTo(original.dx - 50, 1));
      await cancel.cancel();
      await t.pumpAndSettle();
      expect(t.getCenter(lens), original);
      expect(find.text('건강 지표'), findsOneWidget);
      final horizontal = await t.startGesture(original);
      await horizontal.moveBy(const Offset(-25, 0));
      await t.pump();
      await horizontal.moveBy(const Offset(-46, 0));
      await t.pump();
      expect(t.getCenter(lens).dx, closeTo(original.dx - 71, 1));
      expect(find.text('건강 지표'), findsOneWidget);
      await horizontal.up();
      await t.pumpAndSettle();
      expect(find.text('건강 지표'), findsNothing);
      await tab(1);
      final bottomScroller = Scrollable.of(
        t.element(find.text('심박수')),
      ).position;
      bottomScroller.jumpTo(bottomScroller.maxScrollExtent);
      await t.pumpAndSettle();
      expect(
        t.getRect(find.byKey(const ValueKey('health-sleep-section'))).bottom,
        lessThan(t.getRect(glass).top),
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tab(2);
      await tab(1);
      expect(glass, findsNothing);
      t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await t.pumpAndSettle();
      await capture(t, 'tabs-android');
      expect(
        t.getRect(find.byType(Viewport).first).bottom,
        lessThanOrEqualTo(
          t.getRect(find.byKey(const ValueKey('main-tab-1'))).top,
        ),
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await tab(1);
      t.view.resetViewPadding();
      t.view.resetPadding();

      t.view.physicalSize = const Size(360, 780);
      dispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      await capture(t, 'health-200');
      t.view.physicalSize = const Size(320, 780);
      await t.pumpAndSettle();
      Future<void> bringActivityIntoView() async {
        if (find.text('활동').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            find.text('활동'),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
      }

      await bringActivityIntoView();
      await reveal(find.text('활동'));
      await capture(t, 'activity-200');
      await reveal(find.text('거리'));
      await capture(t, 'activity-facts-200');
      await healthTop();
      await reveal(find.text('스트레스'));
      await capture(t, 'stress-200');
      await tap(find.text('스트레스'));
      expect(find.byType(HealthCareStressScreen), findsOneWidget);
      await chooseDay(now, target);
      expect(find.byKey(const ValueKey('stress-insight')), findsOneWidget);
      expect(find.text('주의'), findsNothing);
      await back();
      await healthTop();
      await bringActivityIntoView();
      await tap(find.text('활동'));
      expect(find.byType(HealthCareActivityScreen), findsOneWidget);
      await back();
      t.view.physicalSize = const Size(360, 780);
      await t.pumpAndSettle();
      await healthTop();
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await tap(find.text('심박수'));
      await chooseDay(now, target);
      await capture(t, 'heart-200');
      await reveal(range);
      await reveal(find.byKey(const ValueKey('vital-plot')), alignment: .8);
      await capture(t, 'chart-200');
      t.view.physicalSize = const Size(320, 780);
      await t.pumpAndSettle();
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        await t.pumpAndSettle();
        final tr = PicniqueStrings.of(t.element(averageRow)).translate;
        checkMeasureAlignment();
        for (final item in [
          ('average', '평균'),
          ('minimum', '최소'),
          ('maximum', '최대'),
        ]) {
          final row = find.byKey(ValueKey('heart-stat-${item.$1}'));
          await reveal(row, alignment: .25);
          final spoken = t.getSemantics(row).label;
          expect(spoken, startsWith('${tr(item.$2)}, '), reason: code);
          expect(spoken, contains(' bpm, '), reason: code);
          expect(t.getRect(row).left, greaterThanOrEqualTo(0));
          expect(t.getRect(row).right, lessThanOrEqualTo(320));
          expect(t.takeException(), isNull, reason: code);
        }
        if (code == 'ko') {
          await reveal(find.text('측정 요약'), alignment: .05);
          await capture(t, 'heart-stats-200');
          await captureFullPage(t, range, 'heart-full-200');
          await reveal(insight, alignment: .02);
          await capture(t, 'heart-insight-200');
        }
      }
      await language.select('ko');
      t.view.physicalSize = const Size(360, 780);
      await t.pumpAndSettle();
      await tap(find.text('1주'));
      await tap(find.text('1일'));
      await back();
      await tab(2);
      await tap(find.text('시스템 설정'));
      await tap(find.text('언어'));
      for (final entry in PicniqueLanguage.names.entries) {
        await tap(find.text(entry.value));
        expect(PicniqueLanguage(prefs).value?.languageCode, entry.key);
      }
      await language.select('fr');
      await t.pumpAndSettle();
      final languageScroll = Scrollable.of(
        t.element(find.text('Suivre les réglages de l’appareil')),
      ).position;
      languageScroll.jumpTo(languageScroll.minScrollExtent);
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(320, 780);
      await t.pumpAndSettle();

      void expectWordOnOneLine(Finder text, String word) {
        final paragraph = t.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        final start = paragraph.text.toPlainText().indexOf(word);
        expect(start, greaterThanOrEqualTo(0));
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + word.length),
        );
        expect(boxes, isNotEmpty);
        expect(
          boxes.map((box) => box.bottom).toSet(),
          hasLength(1),
          reason: word,
        );
      }

      await capture(t, '07-language-200');
      await capture(t, 'fr-language-200');
      for (final code in ['fil', 'pl', 'de', 'sw', 'vi']) {
        await language.select(code);
        await t.pumpAndSettle();
        if (code == 'de') {
          final title = find.text('Sprache des Geräts');
          for (final word in ['Sprache', 'des', 'Geräts']) {
            expectWordOnOneLine(title, word);
          }
        }
        await capture(t, 'language-$code-200');
      }
      await language.select('fr');
      await t.pumpAndSettle();
      await back();
      await back();
      await tab(0);
      await capture(t, '08-catholic-200');
      for (final code in ['fil', 'pl', 'de', 'sw', 'vi']) {
        await language.select(code);
        await t.pumpAndSettle();
        if (code == 'fil') {
          final tabLabel = find.descendant(
            of: find.byKey(const ValueKey('main-tab-0')),
            matching: find.text('Katoliko'),
          );
          expectWordOnOneLine(tabLabel, 'Katoliko');
          expect(t.widget<Text>(tabLabel).semanticsLabel, 'Buhay Katoliko');
          final title = find.text('Buhay Katoliko');
          expectWordOnOneLine(title, 'Buhay');
          expectWordOnOneLine(title, 'Katoliko');
        }
        if (code == 'de') {
          final title = find.text('Rosen\u00adkranz');
          expectWordOnOneLine(title, 'Rosen');
          expectWordOnOneLine(title, 'kranz');
          expect(t.widget<Text>(title).semanticsLabel, 'Rosenkranz');
        }
        await capture(t, 'catholic-$code-200');
      }
      await language.select('fr');
      await t.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        final size = t.getSize(find.byKey(ValueKey('main-tab-$i')));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      final semantics = t.ensureSemantics();
      try {
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        final nav = t.state<NavigatorState>(find.byType(Navigator));
        for (final path in [
          '/catholic-info-screen',
          '/catholic-rosary-mystery-screen',
          '/catholic-rosary-statistics-screen',
          '/catholic-rosary-screen',
          '/wyd-community',
          '/monitoring-setting',
          '/firmware-update-setting',
          '/health-heart-rate-detail',
          '/health-oxygen-detail',
          '/health-care-stress-detail',
          '/health-care-sleep-detail',
          '/health-care-activity-detail',
        ]) {
          nav.pushNamed(path);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: path);
          if (path == '/health-heart-rate-detail') {
            await tap(find.bySemanticsLabel(RegExp('Choisir une date')));
            await capture(t, 'fr-calendar-200');
            final next = find.bySemanticsLabel('Mois suivant');
            expect(next, findsOneWidget);
            await tap(next);
            await back();
          }
          await back();
        }
        nav.pushNamed('/system-setting');
        await t.pumpAndSettle();
        final tr = PicniqueStrings.of(
          t.element(find.byType(sh.Scaffold).last),
        ).translate;
        for (final title in [
          '개인정보 처리방침',
          '서비스 이용약관',
          '문의하기',
          '앱 정보',
          '버그 신고',
        ]) {
          await tap(find.text(tr(title)));
          expect(t.takeException(), isNull, reason: title);
          await back();
        }
        await back();
      } finally {
        semantics.dispose();
      }
      // Exercise the actual three tabs with long translated labels on small phones.
      for (final config in [(390.0, 1.0), (320.0, 2.0)]) {
        t.view.physicalSize = Size(config.$1, 780);
        dispatcher.textScaleFactorTestValue = config.$2;
        for (final code in PicniqueLanguage.names.keys) {
          await language.select(code);
          await t.pumpAndSettle();
          for (final i in [0, 1, 2]) {
            await tab(i);
            expect(
              t.getSize(find.byKey(ValueKey('main-tab-$i'))).height,
              greaterThanOrEqualTo(48),
              reason: '$code at ${config.$1}',
            );
          }
        }
      }
      t.view.physicalSize = const Size(390, 844);
      dispatcher.clearTextScaleFactorTestValue();
      await language.select('ko');
      await t.pumpAndSettle();
      await tab(2);
      await tap(find.text('연결 끊기'));
      expect(calls, contains('disconnect'));
      expect(session.ready, isFalse);
      expect(find.text('연결하기'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('connected-ring-battery')),
        findsNothing,
      );
      await capture(t, 'settings-ring-disconnected-after-action');
      final afterDisconnect = syncCalls();
      await tab(1);
      expect(syncCalls(), afterDisconnect);
      expect(session.userDisconnected, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    },
  );

  testWidgets('measurement charts on the real detail routes', (t) async {
    await t.runAsync(loadFonts);
    final dispatcher = t.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('ko')];
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    SharedPreferences.setMockInitialValues({});
    final language = PicniqueLanguage(await SharedPreferences.getInstance());
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final session = RwfitSession(store: RwfitHistoryStore(db));
    DbManager.I.setForTesting(db);
    RingBackend.rwfit = session;
    addTearDown(() async {
      session.dispose();
      RingBackend.rwfit = null;
      await DbManager.I.close();
      language.dispose();
      t.view.reset();
      dispatcher.clearAllTestValues();
    });
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 1);
    final sparse = DateTime(now.year, now.month, now.day - 2);
    final nextDay = ValueKey('vital-date-next-day');
    final previousDay = ValueKey('vital-date-previous-day');
    final records = [
      (5, 15, 66, 96, 27),
      (6, 10, 73, 97, 35),
      (7, 15, 71, 97, 40),
      (8, 20, 92, 98, 43),
      (9, 25, 78, 96, 35),
      (10, 30, 83, 97, 48),
      (13, 45, 74, 94, 41),
      (14, 30, 84, 96, 51),
      (15, 35, 104, 97, 69),
      (16, 25, 89, 97, 60),
      (17, 30, 94, 98, 65),
      (18, 15, 80, 95, 50),
      (19, 20, 68, 97, 39),
      (20, 15, 76, 99, 43),
      (21, 20, 70, 98, 31),
    ];
    for (final (hour, minute, bpm, oxygen, stress) in records) {
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        hour,
        minute,
        hour == 21 ? 47 : 0,
      );
      await db.insertHeartDetail(
        HeartDetailsCompanion.insert(date: at, bpm: bpm),
      );
      await db.insertSpO2(
        BloodOxygenDetailsCompanion.insert(date: at, spo2: oxygen),
      );
      await db.insertStress(
        StressDetailsCompanion.insert(date: at, stress: stress),
      );
    }
    for (final bpm in [72, 85]) {
      await db.insertHeartDetail(
        HeartDetailsCompanion.insert(
          date: DateTime(sparse.year, sparse.month, sparse.day, 9, 23, 17),
          bpm: bpm,
        ),
      );
    }
    await t.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: PicniqueApp(language: language),
      ),
    );
    await t.pumpAndSettle();
    final chart = find.byType(VitalHistoryChart);
    final plot = find.byKey(const ValueKey('vital-plot'));
    final value = find.byKey(const ValueKey('vital-value'));
    final time = find.byKey(const ValueKey('vital-time'));
    final rootTab = find.byKey(const ValueKey('main-tab-1'));
    final navigation = Navigator.of(t.element(rootTab));
    final semantics = t.ensureSemantics();

    Future<void> reveal(Finder finder, {double alignment = 0}) async {
      await Scrollable.ensureVisible(t.element(finder), alignment: alignment);
      await t.pumpAndSettle();
    }

    Future<void> step(ValueKey<String> key) async {
      final target = find.byKey(key);
      await reveal(target, alignment: .16);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    String reading() => t.widget<Text>(value).textSpan!.toPlainText();
    String timeAt(DateTime date) => DateFormat.jm('ko').format(date);
    for (final (route, id, metric, unit, last, minimum, maximum) in [
      (
        '/health-heart-rate-detail',
        'heart',
        DataType.HeartRate,
        'bpm',
        70,
        66,
        104,
      ),
      ('/health-oxygen-detail', 'oxygen', DataType.Oxygen, '%', 98, 94, 99),
      (
        '/health-care-stress-detail',
        'stress',
        DataType.Stress,
        '점',
        31,
        27,
        69,
      ),
    ]) {
      unawaited(navigation.pushNamed<void>(route));
      await t.pumpAndSettle();
      await step(previousDay);
      final history = t.widget<VitalHistoryChart>(chart).history;
      expect(history.window.start, day);
      expect(history.marks, hasLength(records.length));
      expect(history.marks.map((m) => m.count), everyElement(1));
      expect(vitalDayLineRuns(history.marks).map((r) => r.length), [6, 9]);
      expect(history.low, minimum);
      expect(history.high, maximum);
      expect(reading(), '$last  $unit');
      expect(history.marks.last.start.second, 47);
      final latestTime = timeAt(history.marks.last.start);
      expect(t.widget<Text>(time).data, latestTime);
      expect(t.getSemantics(plot).value, contains(latestTime));
      final summary = find.byKey(ValueKey('$id-stat-average'));
      void expectCenteredSummary() {
        final panel = find.ancestor(
          of: summary,
          matching: find.byType(VitalRangeSummary),
        );
        final heading = find
            .descendant(of: panel, matching: find.byType(Text))
            .first;
        expect(t.widget<Text>(heading).textAlign, TextAlign.center);
        expect(t.getCenter(heading).dx, closeTo(t.getCenter(panel).dx, .5));
        for (final stat in ['minimum', 'average', 'maximum']) {
          final cell = find.byKey(ValueKey('$id-stat-$stat'));
          final lines = find.descendant(of: cell, matching: find.byType(Text));
          expect(lines, findsAtLeastNWidgets(2));
          for (final line in lines.evaluate()) {
            expect((line.widget as Text).textAlign, TextAlign.center);
            final box = line.renderObject! as RenderBox;
            final x = box.localToGlobal(box.size.center(Offset.zero)).dx;
            expect(x, closeTo(t.getCenter(cell).dx, .5));
          }
        }
      }

      await reveal(chart, alignment: .12);
      expect(find.text('측정 요약'), findsOneWidget);
      expectCenteredSummary();
      expect(
        t.getSemantics(summary).label,
        contains('${history.average} $unit'),
      );
      expect(t.getSemantics(plot).value, contains('$last $unit'));
      if (metric == DataType.Stress) {
        expect(t.getSemantics(plot).label, contains('링 추정 스트레스 점수'));
      }
      await captureFullPage(t, chart, 'measurement-$id');

      if (metric == DataType.HeartRate) {
        final rect = t.getRect(plot);
        Offset atTime(double hour) => Offset(
          rect.left + 6 + (rect.width - 35) * hour / 24,
          rect.center.dy,
        );
        final drag = await t.startGesture(atTime(5.25));
        await drag.moveTo(atTime(8 + 20 / 60));
        await t.pump();
        expect(reading(), '92  bpm');
        expect(
          t.widget<Text>(time).data,
          timeAt(day.add(const Duration(hours: 8, minutes: 20))),
        );
        expect(t.getSemantics(plot).value, contains('92 bpm'));
        await drag.up();
        await t.pumpAndSettle();
        await captureFullPage(t, chart, 'measurement-heart-scrub');
        final afterCapture = t.getRect(plot);
        await t.tapAt(
          Offset(
            afterCapture.left + 6 + (afterCapture.width - 35) / 2,
            afterCapture.center.dy,
          ),
        );
        await t.pumpAndSettle();
        expect(reading(), '70  bpm', reason: 'a gap clears the scrub');
      }

      dispatcher.textScaleFactorTestValue = 2;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(
            disableAnimations: true,
            highContrast: true,
          );
      t.view.physicalSize = const Size(320, 780);
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        await t.pumpAndSettle();
        await reveal(summary, alignment: .25);
        final tr = PicniqueStrings.of(t.element(summary)).translate;
        final spoken = t.getSemantics(summary).label;
        expect(spoken, startsWith(tr('평균')), reason: code);
        expect(spoken, contains(tr(unit)), reason: code);
        expect(t.getRect(summary).left, greaterThan(0), reason: code);
        expect(t.getRect(summary).right, lessThan(320), reason: code);
        expect(t.getSize(plot).width, greaterThan(190), reason: code);
        expect(
          t.widget<Text>(time).data,
          DateFormat.jm(
            Localizations.localeOf(t.element(time)).toLanguageTag(),
          ).format(history.marks.last.start),
          reason: code,
        );
        expect(t.takeException(), isNull, reason: '$metric: $code');
        expectCenteredSummary();
        if (metric == DataType.Stress && code == 'de') {
          await captureFullPage(t, chart, 'measurement-stress-de-200');
        }
      }
      await language.select('ko');
      dispatcher.clearTextScaleFactorTestValue();
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();

      if (metric == DataType.HeartRate) {
        await step(previousDay);
        expect(
          vitalDayLineRuns(t.widget<VitalHistoryChart>(chart).history.marks),
          isEmpty,
        );
        expect(reading(), '85  bpm');
        await step(const ValueKey('vital-previous'));
        expect(reading(), '72  bpm');
        expect(
          t.widget<Text>(time).data,
          timeAt(
            sparse.add(const Duration(hours: 9, minutes: 23, seconds: 17)),
          ),
        );
        await reveal(chart, alignment: .12);
        await captureFullPage(t, chart, 'measurement-heart-sparse');
        await step(nextDay);
        await step(nextDay);
        await step(nextDay);
        expect(t.widget<VitalHistoryChart>(chart).history.marks, isEmpty);
        expect(plot, findsNothing);
        expect(find.byKey(ValueKey('$id-stat-average')), findsNothing);
        await reveal(chart, alignment: .12);
        await captureFullPage(t, chart, 'measurement-heart-future');
      }
      if (metric == DataType.Oxygen) {
        final week = find.text('1주');
        await reveal(week, alignment: .15);
        await t.tap(week);
        await t.pumpAndSettle();
        await reveal(chart, alignment: .12);
        final aggregate = t.widget<VitalHistoryChart>(chart).history;
        expect(aggregate.marks.single.low, 94);
        expect(aggregate.marks.single.high, 99);
        expect(find.text('일별 측정 범위'), findsOneWidget);
        await captureFullPage(t, chart, 'measurement-oxygen-week');
      }
      navigation.pop();
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    semantics.dispose();
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });
}
