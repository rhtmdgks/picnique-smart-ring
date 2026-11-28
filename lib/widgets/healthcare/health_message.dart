import '../picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

class HealthMessageCard extends StatelessWidget {
  final String message;
  final String title;

  const HealthMessageCard({
    super.key,
    required this.message,
    this.title = '오늘의 건강 메세지',
  });

  @override
  Widget build(BuildContext context) {
    return PicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: LocalText(title, style: titleStyle)),
          const SizedBox(height: 8),
          LocalText(message, style: detailStyle),
        ],
      ),
    );
  }
}
