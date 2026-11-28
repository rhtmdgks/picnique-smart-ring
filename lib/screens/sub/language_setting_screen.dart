import 'package:flutter/material.dart';
import '../../l10n/picnique_locale.dart';
import '../layouts/background_layout.dart';
import '../../widgets/sub_app_bar.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: LocalText('언어 설정을 저장하지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => BackgroundLayout(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const SubAppBar(title: '언어'),
      body: ValueListenableBuilder<Locale?>(
        valueListenable: widget.language,
        builder: (context, selected, _) => ListView(
          children: [
            ListTile(
              title: const LocalText('시스템 설정 따르기'),
              subtitle: const LocalText('휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.'),
              trailing: selected == null ? const Icon(Icons.check) : null,
              selected: selected == null,
              enabled: !_saving,
              onTap: () => _select(null),
            ),
            for (final item in PicniqueLanguage.names.entries)
              ListTile(
                title: Text(item.value),
                trailing: selected?.languageCode == item.key
                    ? const Icon(Icons.check)
                    : null,
                selected: selected?.languageCode == item.key,
                enabled: !_saving,
                onTap: () => _select(item.key),
              ),
          ],
        ),
      ),
    ),
  );
}
