import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/rosary_mysteries.dart';

class CatholicRosaryMysteryScreen extends StatelessWidget {
  const CatholicRosaryMysteryScreen({super.key});

  Color _accentFor(String theme) => switch (theme) {
    'joyful' => AppColors.lightOrange,
    'sorrowful' => const Color(0xFF8BA4D9),
    'glorious' => AppColors.lightPurple,
    'luminous' => const Color(0xFFFFD89B),
    _ => AppColors.lightPurple,
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final set = mysterySetForWeekday(now.weekday);
    final focusIndex = todayMysteryIndex(now);
    final focus = set.mysteries[focusIndex];
    final accent = _accentFor(set.themeColor);
    final dateLabel =
        '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';

    return PicPage(
      header: const PicHeading('오늘의 신비'),
      body: ListView(
        padding: pageInsets,
        children: [
          LocalText(
            '${weekdayLabelKo(now.weekday)} · $dateLabel',
            style: detailStyle,
          ),
          LocalText(
            set.name,
            style: titleStyle.copyWith(fontSize: 30, color: accent),
          ),
          LocalText(set.subtitle, style: detailStyle),
          const SizedBox(height: 18),
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LocalText('오늘의 묵상', style: detailStyle),
                LocalText(
                  focus.title,
                  style: titleStyle.copyWith(fontSize: 26),
                ),
                const SizedBox(height: 8),
                LocalText(
                  focus.scripture,
                  style: detailStyle.copyWith(color: accent),
                ),
                const SizedBox(height: 14),
                LocalText(focus.meditation, style: bodyStyle),
              ],
            ),
          ),
          const SizedBox(height: 20),
          LocalText('${set.name} 다섯 묵상', style: titleStyle),
          LocalText('오늘은 ${focusIndex + 1}번째 묵상에 집중해 보세요.', style: detailStyle),
          const SizedBox(height: 10),
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, mystery) in set.mysteries.indexed) ...[
                  if (i > 0) const SizedBox(height: 14),
                  LocalText(
                    '${i + 1}. ${picniqueTr(context, mystery.title)}',
                    style: titleStyle.copyWith(
                      color: i == focusIndex ? accent : inkColor,
                    ),
                  ),
                  LocalText(mystery.scripture, style: detailStyle),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const LocalText(
            '묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.',
            style: detailStyle,
          ),
        ],
      ),
    );
  }
}
