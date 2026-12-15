import 'services/ring_diagnostics.dart';
import 'integrations/rwfit/ring_backend.dart';
import 'integrations/rwfit/rwfit_session.dart';
import 'integrations/rwfit/rwfit_history_store.dart';
import 'integrations/rwfit/rwfit_screen.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'widgets/picnique_ui.dart';
import 'widgets/legacy_material_scope.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/picnique_locale.dart';
import 'l10n/shadcn_sw.dart';
import 'screens/sub/language_setting_screen.dart';

import 'package:flutter/services.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/monitoring_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/user_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/community/wyd_community_placeholder_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/connect_ring_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/firmware_update_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/layouts/main_screen_layout.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/monitoring_setting_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/system_setting_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_info_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_rosary_mystery_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_rosary_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_rosary_statistics_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_activity_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_heart_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_oxygen_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_sleep_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_stress_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/services/battery_notification_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_live_activity.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';
import 'package:provider/provider.dart';

Future<void> main() => runPicnique(useRwfit: true);

Future<void> runPicnique({required bool useRwfit}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  if (useRwfit && !Platform.isAndroid && !Platform.isIOS) {
    runApp(
      sh.ShadcnApp(
        theme: picniqueTheme,
        home: const Center(child: Text('RWFit은 Android/iOS 전용입니다.')),
      ),
    );
    return;
  }
  if (Platform.isAndroid || Platform.isIOS) {
    await const MethodChannel(
      'picnique/backend',
    ).invokeMethod('selectBackend', {'backend': useRwfit ? 'rwfit' : 'qring'});
  }
  if (useRwfit) unawaited(RingDiagnostics.instance.initialize());
  try {
    await DbManager.I.open(
      filename: useRwfit ? 'rwfit_db.sqlite' : 'db.sqlite',
    );
  } catch (e, st) {
    debugPrint('DbManager.open failed: $e\n$st');
    rethrow;
  }

  if (useRwfit) {
    RingBackend.rwfit = RwfitSession(
      store: RwfitHistoryStore(DbManager.I.appDB),
    );
    await RingBackend.rwfit!.restoreBinding();
    try {
      await RingBackend.rwfit!.store.prepare();
    } catch (error) {
      debugPrint('RWFit history preparation failed: ${error.runtimeType}');
    }
  } else {
    await _ensureBatteryOptExclusion();
  }
  try {
    await BatteryNotificationService.initialize();
  } catch (error) {
    debugPrint('Ring alert setup failed: ${error.runtimeType}');
  }
  final appLanguage = PicniqueLanguage(await SharedPreferences.getInstance());
  runApp(PicniqueApp(language: appLanguage));
}

class PicniqueApp extends StatelessWidget {
  const PicniqueApp({super.key, required this.language});
  final PicniqueLanguage language;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<DbManager>(
        create: (_) => DbManager.I,
        dispose: (_, m) => m.close(),
      ),
      ProxyProvider<DbManager, AppDatabase>(update: (_, m, _) => m.appDB),
      ChangeNotifierProvider(create: (_) => Ring()..loadFromPrefs()),
      ChangeNotifierProvider(create: (_) => UserSetting()..loadFromPrefs()),
      ChangeNotifierProvider(create: (_) => MonitoringSetting()),
      ChangeNotifierProvider(create: (_) => RingSyncController()),
      ChangeNotifierProvider(create: (_) => RingLiveActivity()),
      ChangeNotifierProvider(create: (_) => HealthLiveMetrics()),
      ChangeNotifierProvider(create: (_) => HealthDataRefreshNotifier()),
    ],
    child: MyApp(language: language),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.language});

  final PicniqueLanguage? language;

  @override
  Widget build(BuildContext context) {
    final preference = language;
    if (preference == null) return _app(null);
    return ValueListenableBuilder<Locale?>(
      valueListenable: preference,
      builder: (_, locale, _) => _app(locale),
    );
  }

  Widget _app(Locale? locale) {
    final routes = <String, WidgetBuilder>{
      '/connect-ring-setting': (_) => RingBackend.isRwfit
          ? RwfitScreen(session: RingBackend.rwfit!)
          : ConnectRingSettingScreen(),
      '/monitoring-setting': (_) => MonitoringSettingScreen(),
      FirmwareUpdateScreen.routeName: (_) => FirmwareUpdateScreen.forBackend(
        isRwfit: RingBackend.isRwfit,
        isIOS: Platform.isIOS,
      ),
      '/system-setting': (_) => const SystemSettingScreen(),
      if (language != null)
        '/language-setting': (_) => LanguageSettingScreen(language: language!),
      '/health-heart-rate-detail': (_) => const HealthCareHeartScreen(),
      '/health-oxygen-detail': (_) => const HealthCareOxygenScreen(),
      '/health-care-stress-detail': (_) => const HealthCareStressScreen(),
      '/health-care-activity-detail': (_) => const HealthCareActivityScreen(),
      '/health-care-sleep-detail': (_) => const HealthCareSleepScreen(),
      '/catholic-info-screen': (_) => CatholicInfoScreen(),
      '/catholic-rosary-screen': (_) => const CatholicRosaryScreen(),
      '/catholic-rosary-mystery-screen': (_) =>
          const CatholicRosaryMysteryScreen(),
      '/wyd-community': (_) => const WydCommunityPlaceholderScreen(),
      '/catholic-rosary-statistics-screen': (_) =>
          const CatholicRosaryStatisticsScreen(),
    };
    return sh.ShadcnApp(
      locale: locale,
      supportedLocales: PicniqueLanguage.supportedLocales,
      localeListResolutionCallback: PicniqueLanguage.resolveDeviceLocales,
      localizationsDelegates: const [
        PicniqueStrings.delegate,
        picniqueShadcnSwDelegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      title: 'Picnique Smart Ring',
      debugShowCheckedModeBanner: false,
      theme: picniqueTheme,
      enableThemeAnimation: false,
      builder: (context, child) =>
          RingBackend.isRwfit ? child! : LegacyMaterialScope(child: child!),
      home: const MainScreenLayout(),
      navigatorObservers: [mainRouteObserver],
      onGenerateRoute: (settings) {
        final builder = routes[settings.name];
        return builder == null
            ? null
            : PicRoute<void>(settings: settings, builder: builder);
      },
    );
  }
}

Future<void> _ensureBatteryOptExclusion() async {
  if (!Platform.isAndroid) return;
  const channel = MethodChannel('com.example.picnique_ring/ble');
  try {
    await channel.invokeMethod<bool>('ensureIgnoreBatteryOptimizations');
  } on MissingPluginException {
    debugPrint('[RING] battery opt not implemented on Android yet');
  } catch (e) {
    debugPrint('[RING] battery opt check failed: $e');
  }
}
