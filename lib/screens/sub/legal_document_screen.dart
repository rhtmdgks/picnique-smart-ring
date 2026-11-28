import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' show Colors;
import '../../widgets/legacy_material_scope.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import '../../widgets/picnique_ui.dart';

/// assets/legal/ 아래 마크다운 법적 문서(개인정보 처리방침·서비스 이용약관 등)를 표시한다.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.assetPath,
  });

  final String title;
  final String assetPath;

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  late final Future<String> _contentFuture = rootBundle.loadString(
    widget.assetPath,
  );

  MarkdownStyleSheet get _styleSheet => MarkdownStyleSheet(
    p: TextStyle(
      color: AppColors.lightGray,
      fontSize: 17,
      height: 1.65,
      fontWeight: AppFontWeight.regular,
    ),
    h1: TextStyle(
      color: Colors.white,
      fontSize: 22,
      fontWeight: AppFontWeight.bold,
    ),
    h2: TextStyle(
      color: Colors.white,
      fontSize: 17,
      fontWeight: AppFontWeight.semiBold,
    ),
    h3: TextStyle(
      color: Colors.white,
      fontSize: 15,
      fontWeight: AppFontWeight.semiBold,
    ),
    strong: TextStyle(color: Colors.white, fontWeight: AppFontWeight.semiBold),
    blockquote: TextStyle(
      color: AppColors.lightGray,
      fontSize: 13,
      height: 1.5,
    ),
    blockquoteDecoration: BoxDecoration(
      color: AppColors.mutePurple.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(8),
      border: Border(left: BorderSide(color: AppColors.lightPurple, width: 3)),
    ),
    listBullet: TextStyle(color: AppColors.lightGray, fontSize: 17),
    tableHead: TextStyle(
      color: Colors.white,
      fontWeight: AppFontWeight.semiBold,
      fontSize: 13,
    ),
    tableBody: TextStyle(
      color: AppColors.lightGray,
      fontSize: 13,
      height: 1.45,
    ),
    tableBorder: TableBorder.all(
      color: AppColors.darkGray.withValues(alpha: 0.8),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: AppColors.darkGray.withValues(alpha: 0.7)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: PicHeading(widget.title),
      body: FutureBuilder<String>(
        future: _contentFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: PicBusy());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: LocalText(
                '문서를 불러오지 못했습니다.',
                style: TextStyle(color: AppColors.lightGray),
              ),
            );
          }

          return RawScrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 8, bottom: 32),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (PicniqueStrings.of(context).code != 'ko')
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: LocalText('공식 문서는 한국어로 제공됩니다.'),
                      ),
                    LegacyMaterialScope(
                      child: MarkdownBody(
                        data: snapshot.data!,
                        styleSheet: _styleSheet,
                        extensionSet: md.ExtensionSet.gitHubWeb,
                        selectable: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
