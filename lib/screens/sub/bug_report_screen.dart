import '../../widgets/picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

class BugReportScreen extends StatelessWidget {
  const BugReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: const PicHeading('버그 신고'),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LocalText('버그 신고 양식은 준비 중입니다.', style: bodyStyle),
                const SizedBox(height: 16),
                const PicAction('제출 (준비 중)', onPressed: null),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
