import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/user_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/apple_health_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/ring_battery_alert_row.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/setting_card.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:shared_preferences/shared_preferences.dart';

import 'picnique_accessible_flow_test.dart' show capture, loadFonts;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Ring alerts and Apple Health entry for ${platform.name}', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final ring = RwfitSession(store: RwfitHistoryStore(db));
      RingBackend.rwfit = ring;
      addTearDown(() async {
        RingBackend.rwfit = null;
        ring.dispose();
        await db.close();
      });
      const healthChannel = MethodChannel('picnique/apple_health');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(healthChannel, (call) async {
        expect(call.method, 'status');
        return {'available': true, 'hr': 'unknown', 'bo': 'unknown'};
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(healthChannel, null),
      );
      if (const bool.fromEnvironment('PICNIQUE_RENDER')) {
        await tester.runAsync(loadFonts);
      }

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => Ring()),
            ChangeNotifierProvider(
              create: (_) => UserSetting()..loadFromPrefs(),
            ),
          ],
          child: RepaintBoundary(
            key: const ValueKey('preview-boundary'),
            child: sh.ShadcnApp(
              debugShowCheckedModeBanner: false,
              theme: picniqueTheme,
              home: const PicPage(
                header: PicHeading('설정'),
                body: SingleChildScrollView(
                  padding: pageInsets,
                  child: SettingCard(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RingBatteryAlertRow), findsOneWidget);
      expect(find.text('링 배터리 부족 알림'), findsOneWidget);
      final health = find.text('Apple 건강');
      expect(
        health,
        platform == TargetPlatform.iOS ? findsOneWidget : findsNothing,
      );
      await capture(tester, 'ring-alerts-settings-${platform.name}');
      if (platform == TargetPlatform.iOS) {
        await tester.tap(health);
        await tester.pumpAndSettle();
        expect(find.byType(AppleHealthScreen), findsOneWidget);
        await capture(tester, 'apple-health-ios');
      }
    });
  }
}
