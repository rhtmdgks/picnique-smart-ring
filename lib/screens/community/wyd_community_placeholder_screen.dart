import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

class WydCommunityPlaceholderScreen extends StatelessWidget {
  const WydCommunityPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('WYD 커뮤니티'),
      body: ListView(
        padding: pageInsets,
        children: const [
          PicPanel(child: LocalText('WYD 커뮤니티 기능은 준비 중입니다.', style: bodyStyle)),
        ],
      ),
    );
  }
}
