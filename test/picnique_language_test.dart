import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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

void main() {
  test(
    'every catalog key has four translations and prayer copy has no fallback',
    () {
      expect(picniqueCatalog.length, greaterThan(250));
      for (final translations in picniqueCatalog.values) {
        expect(translations, hasLength(4));
        expect(translations.every((s) => s.trim().isNotEmpty), isTrue);
      }
      for (final code in ['en', 'es', 'pt', 'it']) {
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
      RingBackend.rwfit = RwfitSession(store: RwfitHistoryStore(db));
      final platform = tester.binding.platformDispatcher;
      addTearDown(() async {
        platform.clearLocalesTestValue();
        RingBackend.rwfit?.dispose();
        RingBackend.rwfit = null;
        language.dispose();
        await db.close();
      });
      platform.localesTestValue = const [Locale('es', 'MX')];
      await tester.pumpWidget(MyApp(language: language));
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

      platform.localesTestValue = const [Locale('ko')];
      await tester.pumpAndSettle();
      expect(find.text('시스템 설정 따르기'), findsOneWidget);
      platform.localesTestValue = const [Locale('ja')];
      await tester.pumpAndSettle();
      expect(find.text('Follow device settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
