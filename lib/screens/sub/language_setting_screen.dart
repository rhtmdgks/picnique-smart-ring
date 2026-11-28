import 'package:flutter/widgets.dart';
import '../../l10n/picnique_locale.dart';
import '../../widgets/picnique_ui.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

class LanguageSettingScreen extends StatefulWidget {
  const LanguageSettingScreen({super.key, required this.language});
  final PicniqueLanguage language;

  @override
  State<LanguageSettingScreen> createState() => _LanguageSettingScreenState();
}

class _LanguageSettingScreenState extends State<LanguageSettingScreen> {
  bool _saving = false;
  Future<void> _select(String? code) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.language.select(code);
    } catch (_) {
      if (mounted) {
        picMessage(context, '언어 설정을 저장하지 못했습니다.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PicPage(
    header: const PicHeading('언어'),
    body: ValueListenableBuilder<Locale?>(
      valueListenable: widget.language,
      builder: (context, locale, _) => ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final entry in <String?, String>{
                  null: '시스템 설정 따르기',
                  ...PicniqueLanguage.names,
                }.entries)
                  PicRow(
                    entry.value,
                    selected: locale?.languageCode == entry.key,
                    subtitle: entry.key == null
                        ? '휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.'
                        : null,
                    trailing: locale?.languageCode == entry.key
                        ? const PicIcon(sh.LucideIcons.check, size: 20)
                        : const SizedBox(width: 24),
                    onPressed: _saving ? null : () => _select(entry.key),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
