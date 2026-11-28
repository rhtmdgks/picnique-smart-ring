import '../widgets/picnique_ui.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/app_info_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/bug_report_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/contact_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/legal_document_screen.dart';

class SystemSettingScreen extends StatelessWidget {
  const SystemSettingScreen({super.key});

  static const _items = <_SystemSettingItem>[
    _SystemSettingItem(title: '언어', icon: sh.LucideIcons.languages),
    _SystemSettingItem(title: '개인정보 처리방침', icon: sh.LucideIcons.shieldCheck),
    _SystemSettingItem(title: '서비스 이용약관', icon: sh.LucideIcons.fileText),
    _SystemSettingItem(title: '문의하기', icon: sh.LucideIcons.mail),
    _SystemSettingItem(title: '앱 정보', icon: sh.LucideIcons.info),
    _SystemSettingItem(title: '버그 신고', icon: sh.LucideIcons.bug),
  ];

  void _open(BuildContext context, _SystemSettingItem item) {
    final Widget screen;
    switch (item.title) {
      case '언어':
        Navigator.of(context).pushNamed('/language-setting');
        return;
      case '개인정보 처리방침':
        screen = const LegalDocumentScreen(
          title: '개인정보 처리방침',
          assetPath: 'assets/legal/privacy_policy.md',
        );
        break;
      case '서비스 이용약관':
        screen = const LegalDocumentScreen(
          title: '서비스 이용약관',
          assetPath: 'assets/legal/terms_of_service.md',
        );
        break;
      case '문의하기':
        screen = const ContactScreen();
        break;
      case '앱 정보':
        screen = const AppInfoScreen();
        break;
      case '버그 신고':
        screen = const BugReportScreen();
        break;
      default:
        return;
    }
    Navigator.of(context).push(PicRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('시스템 설정'),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final item in _items) ...[
                  if (item != _items.first) const sh.Divider(),
                  PicRow(
                    item.title,
                    icon: item.icon,
                    onPressed: () => _open(context, item),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SystemSettingItem {
  const _SystemSettingItem({required this.title, required this.icon});

  final String title;
  final IconData icon;
}
