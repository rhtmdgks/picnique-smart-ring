import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class SleepWakeBadge extends StatelessWidget {
  const SleepWakeBadge({super.key, required this.wake});

  final DateTime wake;

  String _spokenTime(Locale locale) {
    if (locale.languageCode == 'ko') {
      if (wake.hour == 0 && wake.minute == 0) return '자정';
      if (wake.hour == 12 && wake.minute == 0) return '정오';
      final hour = wake.hour % 12 == 0 ? 12 : wake.hour % 12;
      final period = wake.hour < 12 ? '오전' : '오후';
      final minutes = wake.minute == 0 ? '' : ' ${wake.minute}분';
      return '$period ${hour}시$minutes';
    }
    final time = DateFormat.jm(locale.toLanguageTag()).format(wake);
    return switch (locale.languageCode) {
      'es' => "${wake.hour == 1 ? 'la' : 'las'} $time",
      'pt' => "${wake.hour == 1 ? 'à' : 'às'} $time",
      'it' => "${wake.hour == 1 ? 'all’' : 'alle '}$time",
      _ => time,
    };
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final sentence = picniqueTr(
      context,
      '{time}에 일어났어요',
    ).replaceAll('{time}', _spokenTime(locale));
    // Korean can wrap between syllables. Keep the final word together while
    // exposing the original sentence to assistive technology.
    final visible = locale.languageCode == 'ko'
        ? sentence.replaceFirst('일어났어요', '일\u2060어\u2060났\u2060어\u2060요')
        : sentence;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accentColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(
          visible,
          semanticsLabel: sentence,
          style: bodyStyle.copyWith(
            color: plumInk,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
