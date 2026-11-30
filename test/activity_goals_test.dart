import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/main.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/user_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/activity/activity_goal_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/activity/goal_graph.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_bar_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'picnique_accessible_flow_test.dart' show capture, loadFonts;

void main() {
  test('activity goal editor strings exist in every supported locale', () {
    for (final locale in PicniqueLanguage.supportedLocales) {
      final strings = PicniqueStrings(locale);
      for (final key in [
        '목표 편집',
        '일일 활동 목표',
        '저장',
        '정수를 입력해 주세요 ({min}~{max}).',
        '{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.',
        '목표를 저장하지 못했어요.',
      ]) {
        final label = strings.translate(key);
        expect(label, isNotEmpty, reason: '${locale.languageCode}: $key');
        if (locale.languageCode != 'ko') {
          expect(label, isNot(key), reason: '${locale.languageCode}: $key');
        }
        if (key.contains('{min}')) {
          expect(label, contains('{min}'));
          expect(label, contains('{max}'));
        }
      }
    }
  });

  test(
    'preferences recover each goal independently from malformed values',
    () async {
      SharedPreferences.setMockInitialValues({
        'picnique.daily-activity-goals.v1': <String>['360', '0', '3001'],
      });
      final settings = UserSetting();
      addTearDown(settings.dispose);
      await settings.loadFromPrefs();
      expect(settings.activityGoals.caloriesKcal, 360);
      expect(settings.activityGoals.steps, 10000);
      expect(settings.activityGoals.distanceMeters, 3000);
      await expectLater(
        settings.setActivityGoals(
          const DailyActivityGoals(
            caloriesKcal: 360,
            steps: 100001,
            distanceMeters: 3000,
          ),
        ),
        throwsArgumentError,
      );
      expect(settings.activityGoals.steps, 10000);
    },
  );

  testWidgets(
    'activity route saves independent goals and updates real progress',
    (t) async {
      await t.runAsync(loadFonts);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final language = PicniqueLanguage(prefs);
      final dispatcher = t.binding.platformDispatcher;
      dispatcher.localesTestValue = const [Locale('ko')];
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      DbManager.I.setForTesting(db);
      final session = RwfitSession(store: RwfitHistoryStore(db));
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
      await db.insertSport(
        SportDetailsCompanion.insert(
          date: DateTime(now.year, now.month, now.day, 6),
          timeIndex: 12,
          walkSteps: 1250,
          runSteps: 1000,
          distance: 5320,
          calorie: 138500,
        ),
      );

      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview-boundary'),
          child: PicniqueApp(language: language),
        ),
      );
      await t.pumpAndSettle();

      await tap(find.byKey(const ValueKey('main-tab-1')));
      final activityModule = find.byKey(
        const ValueKey('health-activity-section'),
      );
      await t.scrollUntilVisible(activityModule, 160);
      await tap(find.descendant(of: activityModule, matching: find.text('활동')));

      final card = find.byType(ActivityGoalCard);
      ActivityGoalCard goals() => t.widget<ActivityGoalCard>(card);
      final mainRing = find.byWidgetPredicate(
        (w) => w is GoalGraph && !w.isMini,
      );
      final miniRings = find.byWidgetPredicate(
        (w) => w is GoalGraph && w.isMini,
      );
      HealthBarChart chart(DataType type) => t.widget<HealthBarChart>(
        find.byWidgetPredicate(
          (w) => w is HealthBarChart && w.dataType == type,
        ),
      );
      final fields = find.byType(EditableText);
      String inputAt(int index) =>
          t.widget<EditableText>(fields.at(index)).controller.text;
      Future<void> enter(int index, String value) async {
        await t.ensureVisible(fields.at(index));
        await t.enterText(fields.at(index), value);
        await t.pumpAndSettle();
      }

      expect(
        (goals().calorieGoal, goals().stepGoal, goals().distanceGoal),
        (300000, 10000, 3),
      );
      expect(
        (goals().calories, goals().steps, goals().distance),
        (138500, 2250, 5.32),
      );
      for (final (name, color) in [
        ('칼로리', GoalGraph.calorieColor),
        ('걸음수', GoalGraph.stepsColor),
        ('거리', GoalGraph.distanceColor),
      ]) {
        final label = find.descendant(of: card, matching: find.text(name));
        expect(t.widget<Text>(label).style?.color, color);
        expect(
          (color.computeLuminance() + .05) /
              (panelColor.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      }
      for (final (type, color) in [
        (DataType.Kcal, GoalGraph.calorieColor),
        (DataType.Steps, GoalGraph.stepsColor),
        (DataType.Distance, GoalGraph.distanceColor),
      ]) {
        expect(chart(type).data[6].barRods.single.color, color);
      }
      final week = find.byKey(const ValueKey('activity-week-row'));
      final dayTiles = [
        for (final day in [7, 1, 2, 3, 4, 5, 6])
          find.byKey(ValueKey('activity-week-day-$day')),
      ];
      for (final tile in dayTiles) {
        expect(
          t.getCenter(tile).dy,
          closeTo(t.getCenter(dayTiles.first).dy, 1),
        );
        expect(t.getSize(tile).width, greaterThanOrEqualTo(44));
        expect(week.hitTestable(), findsOneWidget);
      }
      final selectedDay = DateTime(now.year, now.month, now.day);
      final dayBefore = DateTime(now.year, now.month, now.day - 1);
      final previous = find.byKey(const ValueKey('vital-date-previous-day'));
      final next = find.byKey(const ValueKey('vital-date-next-day'));
      await tap(previous);
      expect(goals().date, dayBefore);
      expect(goals().steps, 0);
      await tap(next);
      expect(goals().date, selectedDay);
      expect(goals().steps, 2250);
      await capture(t, 'activity-date-navigation-and-colors-ko');
      await tap(find.text('목표 편집'));
      await capture(t, 'activity-goals-editor-ko');
      expect([for (var i = 0; i < 3; i++) inputAt(i)], ['300', '10000', '3']);
      await enter(0, '0');
      await enter(1, '100001');
      await enter(2, '0.001');
      await tap(find.text('저장'));
      expect(find.text('일일 활동 목표'), findsOneWidget);
      expect(find.textContaining('정수를 입력해 주세요'), findsNWidgets(2));
      expect(find.textContaining('소수 둘째 자리까지'), findsOneWidget);
      await tap(find.text('취소'));
      expect(
        (goals().calorieGoal, goals().stepGoal, goals().distanceGoal),
        (300000, 10000, 3),
      );

      await tap(find.text('목표 편집'));
      await enter(0, '425');
      await tap(find.text('저장'));
      expect(
        (goals().calorieGoal, goals().stepGoal, goals().distanceGoal),
        (425000, 10000, 3),
      );
      expect(chart(DataType.Kcal).goalLineY, 425);
      await tap(find.text('목표 편집'));
      await enter(1, '7200');
      await tap(find.text('저장'));
      expect(
        (goals().calorieGoal, goals().stepGoal, goals().distanceGoal),
        (425000, 7200, 3),
      );
      expect(chart(DataType.Steps).goalLineY, 7200);

      await language.select('fr');
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(320, 820);
      dispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      await tap(find.text('Modifier les objectifs'));
      await enter(2, '4,25');
      expect(find.text('Objectifs d’activité quotidiens'), findsOneWidget);
      await capture(t, 'activity-goals-editor-fr-200');
      t.view.viewInsets = const FakeViewPadding(bottom: 230);
      await t.pumpAndSettle();
      await tap(find.text('Enregistrer'));
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(find.text('/ 4,25 km'), findsOneWidget);
      expect(find.text(' / 4,25 km'), findsOneWidget);
      expect(chart(DataType.Distance).goalLineY, 4.25);
      expect(chart(DataType.Distance).data[6].barRods.single.toY, 5.32);
      expect(
        t.widget<GoalGraph>(mainRing).distancePercent,
        closeTo(100 * 5.32 / 4.25, 1e-8),
      );
      final populatedMini = t
          .widgetList<GoalGraph>(miniRings)
          .singleWhere((ring) => ring.stepsPercent > 0);
      expect(populatedMini.stepsPercent, closeTo(100 * 2250 / 7200, 1e-8));

      t.view.physicalSize = const Size(390, 844);
      dispatcher.clearTextScaleFactorTestValue();
      await language.select('ko');
      await t.pumpAndSettle();
      Scrollable.of(t.element(card)).position.jumpTo(0);
      await t.pumpAndSettle();
      await capture(t, 'activity-goals-after');
      await tap(find.byKey(const ValueKey('vital-date-open-calendar')));
      final sheet = find.byKey(const ValueKey('vital-calendar-sheet'));
      expect(sheet, findsOneWidget);
      final calendarRing = t
          .widgetList<GoalGraph>(
            find.descendant(of: sheet, matching: miniRings),
          )
          .singleWhere((ring) => ring.stepsPercent > 0);
      expect(calendarRing.stepsPercent, closeTo(100 * 2250 / 7200, 1e-8));
      await capture(t, 'activity-date-calendar-ko');
      if (dayBefore.month != selectedDay.month) {
        await tap(find.byKey(const ValueKey('vital-calendar-previous-month')));
      }
      await tap(
        find.byKey(
          ValueKey(
            'vital-calendar-day-${dayBefore.year}-${dayBefore.month}-${dayBefore.day}',
          ),
        ),
      );
      expect(goals().date, dayBefore);
      await tap(next);
      expect(goals().date, selectedDay);
      await language.select('fr');
      await t.pumpAndSettle();
      await tap(find.text('Modifier les objectifs'));
      expect(inputAt(2), '4,25');
      await tap(find.text('Annuler'));

      // New provider instance reads the underlying preferences, as on relaunch.
      await prefs.reload();
      final reopened = UserSetting();
      addTearDown(reopened.dispose);
      await reopened.loadFromPrefs();
      expect(
        (
          reopened.activityGoals.caloriesKcal,
          reopened.activityGoals.steps,
          reopened.activityGoals.distanceKm,
        ),
        (425, 7200, 4.25),
      );
      expect(
        (goals().calories, goals().steps, goals().distance),
        (138500, 2250, 5.32),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump();
    },
  );
}
