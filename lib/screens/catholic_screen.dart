import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../l10n/picnique_locale.dart';
import '../widgets/picnique_ui.dart';

class CatholicScreen extends StatelessWidget {
  const CatholicScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final strings = PicniqueStrings.of(context);
    final rosaryTitle = strings.translate('묵주기도');
    // German compounds should break at the word boundary on narrow screens.
    final rosaryHeading = strings.code == 'de'
        ? 'Rosen\u00adkranz'
        : rosaryTitle;
    return ListView(
      padding: mainTabInsets(context),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/rosary.png',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -.35),
                  excludeFromSemantics: true,
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x08121713),
                        Color(0x2518141a),
                        Color(0xf8211727),
                      ],
                      stops: [0, .34, 1],
                    ),
                  ),
                ),
              ),
              sh.GhostButton(
                density: sh.ButtonDensity.compact,
                disableTransition: MediaQuery.disableAnimationsOf(context),
                onPressed: () =>
                    Navigator.pushNamed(context, '/catholic-rosary-screen'),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(22, large ? 70 : 132, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              rosaryHeading,
                              semanticsLabel: rosaryTitle,
                              style: titleStyle.copyWith(
                                fontSize: large ? 25 : 32,
                                letterSpacing: -.7,
                              ),
                            ),
                          ),
                          if (!large)
                            const PicIcon(
                              sh.LucideIcons.arrowUpRight,
                              color: inkColor,
                              size: 23,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const LocalText(
                        '반지로 기도 단수를 기록하세요.',
                        style: TextStyle(
                          fontFamily: 'Paperlogy',
                          fontSize: 16,
                          height: 1.5,
                          color: inkColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        for (final item in const [
          (
            '가톨릭정보',
            '매일미사·성경·성가 등 모아보기',
            sh.LucideIcons.bookOpen,
            '/catholic-info-screen',
          ),
          (
            '오늘의 신비',
            '오늘의 묵상과 성경 구절',
            sh.LucideIcons.sunrise,
            '/catholic-rosary-mystery-screen',
          ),
          (
            '기도 기록',
            '묵주기도 통계와 기록',
            sh.LucideIcons.calendarDays,
            '/catholic-rosary-statistics-screen',
          ),
        ]) ...[
          if (item.$1 != '가톨릭정보') const sh.Divider(),
          PicRow(
            item.$1,
            subtitle: item.$2,
            icon: item.$3,
            inset: 0,
            onPressed: () => Navigator.pushNamed(context, item.$4),
          ),
        ],
      ],
    );
  }
}
