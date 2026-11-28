import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({super.key});

  static const _appName = 'Picnique Smart Ring';
  static const _version = '1.0.0';
  static const _buildNumber = '1';

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('앱 정보'),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LocalText(_appName, style: titleStyle),
                const SizedBox(height: 6),
                const LocalText(
                  '버전 $_version ($_buildNumber)',
                  style: detailStyle,
                ),
                const SizedBox(height: 16),
                const LocalText('앱에 대한 상세 정보는 준비 중입니다.', style: bodyStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
