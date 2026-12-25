import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter_svg/svg.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/Web_view_screen.dart';

class CatholicInfoScreen extends StatelessWidget {
  const CatholicInfoScreen({super.key});

  static const List<_CatholicInfoSection> _sections = [
    _CatholicInfoSection(
      title: '미사 · 말씀',
      items: [
        _CatholicInfoItem(
          title: '매일미사',
          subtitle: '오늘의 전례와 복음',
          icon: 'assets/icons/missa.svg',
          accent: Color(0xFFE8AFA0),
          route: _CatholicInfoRoute.webView,
          target:
              'https://maria.catholic.or.kr/mobile/missa/missa_view.asp?today=on',
        ),
        _CatholicInfoItem(
          title: '가톨릭 성경',
          subtitle: '한국천주교회 공식 성경',
          icon: 'assets/icons/bible.svg',
          accent: Color(0xFF8BA4D9),
          route: _CatholicInfoRoute.webView,
          target: 'https://bible.cbck.or.kr/Knb',
        ),
        _CatholicInfoItem(
          title: '가톨릭 성가',
          subtitle: '전례 성가 모음',
          icon: 'assets/icons/music.svg',
          accent: Color(0xFFBEA9FF),
          route: _CatholicInfoRoute.webView,
          target:
              'https://maria.catholic.or.kr/mobile/sungga/sungga.asp?flag=0&page=1',
        ),
      ],
    ),
    _CatholicInfoSection(
      title: '기도 · 묵상',
      items: [
        _CatholicInfoItem(
          title: '기도문',
          subtitle: '교회 기도문 모음',
          icon: 'assets/icons/pray.svg',
          accent: Color(0xFFFFD89B),
          route: _CatholicInfoRoute.webView,
          target:
              'https://maria.catholic.or.kr/mobile/prayer/prayer.asp?pgubun=3&ingId=1',
        ),
        _CatholicInfoItem(
          title: '거룩한 독서',
          subtitle: '영성 독서 플레이리스트',
          icon: 'assets/icons/cross.svg',
          accent: Color(0xFF68A84A),
          route: _CatholicInfoRoute.webView,
          target:
              'https://youtube.com/playlist?list=PLnPHr8PgLnuZiVoPq-GGInW6ma_aQLo9K',
        ),
        _CatholicInfoItem(
          title: '말씀을 먹어라',
          subtitle: '김인호 YouTube 채널',
          icon: 'assets/icons/bible.svg',
          accent: Color(0xFF8BA4D9),
          route: _CatholicInfoRoute.webView,
          target: 'https://youtube.com/@kim_inho?si=_oEVHbXn0f_HFnS4',
        ),
      ],
    ),
    _CatholicInfoSection(
      title: '미디어 · 커뮤니티',
      items: [
        _CatholicInfoItem(
          title: '평화방송(PBC)',
          subtitle: '가톨릭 공영방송',
          icon: 'assets/icons/catholic.svg',
          accent: Color(0xFF408CFF),
          route: _CatholicInfoRoute.webView,
          target: 'https://m.cpbc.co.kr',
        ),
        _CatholicInfoItem(
          title: 'WYD Community',
          subtitle: '세계 청년의 날 커뮤니티',
          icon: 'assets/icons/rosary.svg',
          accent: AppColors.lightPurple,
          route: _CatholicInfoRoute.named,
          target: '/wyd-community',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('가톨릭 정보'),
      body: ListView(
        padding: pageInsets,
        children: [
          for (final section in _sections) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Semantics(
                header: true,
                child: LocalText(section.title, style: titleStyle),
              ),
            ),
            PicPanel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final item in section.items)
                    PicRow(
                      item.title,
                      subtitle: item.subtitle,
                      leading: SvgPicture.asset(
                        item.icon,
                        width: 26,
                        height: 26,
                        excludeFromSemantics: true,
                        colorFilter: ColorFilter.mode(
                          item.accent,
                          BlendMode.srcIn,
                        ),
                      ),
                      onPressed: () {
                        if (item.route == _CatholicInfoRoute.named) {
                          Navigator.pushNamed(context, item.target);
                        } else {
                          Navigator.push(
                            context,
                            PicRoute<void>(
                              builder: (_) => WebViewScreen(
                                url: item.target,
                                title: item.title,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

enum _CatholicInfoRoute { webView, named }

class _CatholicInfoSection {
  const _CatholicInfoSection({required this.title, required this.items});

  final String title;
  final List<_CatholicInfoItem> items;
}

class _CatholicInfoItem {
  const _CatholicInfoItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.route,
    required this.target,
  });

  final String title;
  final String subtitle;
  final String icon;
  final Color accent;
  final _CatholicInfoRoute route;
  final String target;
}
