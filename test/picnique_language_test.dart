import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/packs/catalog_packs.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/language_setting_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/rosary_mysteries.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_catalog.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';

void main() {
  test(
    'all catalog keys, personal insight placeholders and devotional copy are localized',
    () {
      expect(picniqueCatalog.length, greaterThan(250));
      for (final translations in picniqueCatalog.values) {
        expect(translations, hasLength(10));
        expect(translations.every((s) => s.trim().isNotEmpty), isTrue);
      }
      for (final code in picniqueTranslationCodes) {
        final copy = PicniqueStrings(Locale(code));
        // Follow a seven-day span so all four canonical sets are covered.
        for (var day = 1; day <= 7; day++) {
          final mysteries = mysterySetForWeekday(
            DateTime(2026, 11, day).weekday,
          );
          for (final item in mysteries.mysteries) {
            expect(copy.translate(item.meditation), isNot(item.meditation));
            expect(copy.translate(item.title), isNot(item.title));
            expect(copy.translate(item.scripture), isNot(item.scripture));
          }
        }
      }
      final variables = RegExp(r'\{\w+\}');
      for (final pack in additionalCatalogs.values) {
        expect(pack.keys.toSet(), picniqueCatalog.keys.toSet());
        for (final entry in pack.entries) {
          List<String?> tokens(String text) =>
              variables.allMatches(text).map((m) => m[0]).toList()
                ..sort((a, b) => a!.compareTo(b!));
          expect(
            tokens(entry.value),
            tokens(picniqueCatalog[entry.key]!.first),
            reason: entry.key,
          );
          expect(entry.value, isNot(matches(RegExp('[가-힣]'))));
        }
      }
      const italian = PicniqueStrings(Locale('it'));
      expect(italian.translate('1 단'), '1 decina');
      expect(italian.translate('3 단'), '3 decine');
      expect(
        italian.translate('자동 측정 간격: 30분'),
        'Intervallo automatico: 30 min',
      );
      expect(italian.translate('SY-17-A'), 'SY-17-A');
    },
  );

  testWidgets(
    'production app follows device locale and applies saved manual override live',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final language = PicniqueLanguage(prefs);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      DbManager.I.setForTesting(db);
      RingBackend.rwfit = RwfitSession(store: RwfitHistoryStore(db));
      final platform = tester.binding.platformDispatcher;
      addTearDown(() async {
        platform.clearLocalesTestValue();
        RingBackend.rwfit?.dispose();
        RingBackend.rwfit = null;
        language.dispose();
        DbManager.I.setForTesting(null);
        await db.close();
      });
      platform.localesTestValue = const [Locale('es', 'MX')];
      await tester.pumpWidget(PicniqueApp(language: language));
      await tester.pumpAndSettle();
      expect(find.text('Rosario'), findsAtLeastNWidgets(1));
      expect(find.text('Salud'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed('/system-setting');
      await tester.pumpAndSettle();
      expect(find.text('Ajustes del sistema'), findsOneWidget);
      await tester.tap(find.text('Idioma'));
      await tester.pumpAndSettle();
      expect(find.text('Usar el idioma del dispositivo'), findsOneWidget);

      await tester.tap(find.text('Italiano'));
      await tester.pumpAndSettle();
      expect(find.text('Lingua'), findsOneWidget);
      expect(find.text('Usa la lingua del dispositivo'), findsOneWidget);
      expect(PicniqueLanguage(prefs).value, const Locale('it'));

      platform.localesTestValue = const [Locale('pt', 'PT')];
      await tester.pumpAndSettle();
      expect(find.text('Lingua'), findsOneWidget);
      await tester.tap(find.text('Usa la lingua del dispositivo'));
      await tester.pumpAndSettle();
      expect(find.text('Idioma'), findsOneWidget);
      expect(find.text('Usar o idioma do dispositivo'), findsOneWidget);
      expect(prefs.containsKey(PicniqueLanguage.preferenceKey), isFalse);

      platform.localesTestValue = const [Locale('fr', 'CA')];
      await tester.pumpAndSettle();
      expect(find.text('Suivre les réglages de l’appareil'), findsOneWidget);
      platform.localesTestValue = const [Locale('ko')];
      await tester.pumpAndSettle();
      expect(find.text('시스템 설정 따르기'), findsOneWidget);
      platform.localesTestValue = const [Locale('ja')];
      await tester.pumpAndSettle();
      expect(find.text('Follow device settings'), findsOneWidget);
      await tester.ensureVisible(find.text('Français'));
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();
      expect(PicniqueLanguage(prefs).value, const Locale('fr'));
      expect(find.text('Langue'), findsOneWidget);
      await language.select(null);
      for (final (device, canonical) in const [
        (Locale('fil', 'PH'), 'fil'),
        (Locale('tl', 'PH'), 'fil'),
        (Locale('sw', 'KE'), 'sw'),
        (Locale('es', 'MX'), 'es'),
        (Locale('pt', 'PT'), 'pt'),
      ]) {
        platform.localesTestValue = [device];
        await tester.pumpAndSettle();
        final settings = tester.element(find.byType(LanguageSettingScreen));
        expect(Localizations.localeOf(settings).languageCode, canonical);
        expect(
          find.text(PicniqueStrings(Locale(canonical)).translate('시스템 설정 따르기')),
          findsOneWidget,
        );
        expect(
          MaterialLocalizations.of(settings),
          isA<GlobalMaterialLocalizations>(),
        );
        expect(
          CupertinoLocalizations.of(settings),
          isA<GlobalCupertinoLocalizations>(),
        );
        expect(
          DateFormat.yMMMd(canonical).format(DateTime(2026, 11, 29)),
          isNotEmpty,
        );
        expect(
          NumberFormat.decimalPattern(canonical).format(12345),
          isNotEmpty,
        );
      }
      await language.select('tl');
      expect(prefs.getString(PicniqueLanguage.preferenceKey), 'fil');
      expect(PicniqueLanguage(prefs).value, const Locale('fil'));
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      for (final code in PicniqueLanguage.names.keys) {
        await language.select(code);
        navigator.pushNamed('/catholic-info-screen');
        await tester.pumpAndSettle();
        final tr = PicniqueStrings(Locale(code)).translate;
        expect(find.text(tr('미사 · 말씀')), findsOneWidget, reason: code);
        expect(find.textContaining('예배'), findsNothing);
        navigator.pop();
        await tester.pumpAndSettle();
        navigator.pushNamed('/health-heart-rate-detail');
        await tester.pumpAndSettle();
        final calendar = find.byKey(const ValueKey('vital-date-open-calendar'));
        await tester.ensureVisible(calendar);
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(tr('다음 달')), findsOneWidget, reason: code);
        navigator.pop();
        await tester.pumpAndSettle();
        navigator.pop();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
