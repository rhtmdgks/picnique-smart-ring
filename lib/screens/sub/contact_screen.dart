import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:url_launcher/url_launcher.dart';

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  static const supportEmail = 'ceo@picnique.kr';

  Future<void> _openEmail(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: const {'subject': 'Picnique Smart Ring 문의'},
    );
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      picMessage(context, '이메일 앱을 열 수 없습니다. $supportEmail 로 직접 보내 주세요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('문의하기'),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LocalText(
                  '서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.',
                  style: bodyStyle,
                ),
                const SizedBox(height: 20),
                const LocalText('문의 이메일', style: detailStyle),
                const sh.SelectableText(supportEmail, style: titleStyle),
                const SizedBox(height: 16),
                PicAction(
                  '이메일 보내기',
                  primary: true,
                  onPressed: () => _openEmail(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
