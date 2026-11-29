import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

import 'picnique_catalog.dart';

class PicniqueLanguage extends ValueNotifier<Locale?> {
  PicniqueLanguage(this._prefs) : super(_restore(_prefs));

  static const preferenceKey = 'picnique.display-language.v1';
  final SharedPreferences _prefs;

  // Display order follows product priority. English is the fallback
  // only when none of the phone's preferred languages are supported.
  // Spanish uses one neutral catalog; Portuguese uses Brazilian usage.
  static const names = {
    'ko': '한국어',
    'es': 'Español',
    'pt': 'Português',
    'en': 'English',
    'fr': 'Français',
    'it': 'Italiano',
    'fil': 'Filipino',
    'pl': 'Polski',
    'de': 'Deutsch',
    'sw': 'Kiswahili',
    'vi': 'Tiếng Việt',
  };

  static final supportedLocales = List<Locale>.unmodifiable(
    names.keys.map(Locale.new),
  );

  static String? canonicalCode(String? code) => code == 'tl' ? 'fil' : code;

  static Locale resolveDeviceLocales(
    List<Locale>? preferred,
    Iterable<Locale> supported,
  ) {
    final normalized = preferred
        ?.map(
          (locale) => locale.languageCode == 'tl'
              ? Locale.fromSubtags(
                  languageCode: 'fil',
                  scriptCode: locale.scriptCode,
                  countryCode: locale.countryCode,
                )
              : locale,
        )
        .toList();
    return basicLocaleListResolution(normalized, [
      const Locale('en'),
      ...supported.where((locale) => locale.languageCode != 'en'),
    ]);
  }

  static Locale? _restore(SharedPreferences prefs) {
    final code = canonicalCode(prefs.getString(preferenceKey));
    return names.containsKey(code) ? Locale(code!) : null;
  }

  Future<void> select(String? code) async {
    code = canonicalCode(code);
    if (code != null && !names.containsKey(code)) {
      throw ArgumentError.value(code, 'code');
    }
    final success = code == null
        ? await _prefs.remove(preferenceKey)
        : await _prefs.setString(preferenceKey, code);
    if (!success) throw StateError('Could not save the language setting.');
    value = code == null ? null : Locale(code);
  }
}

class PicniqueStrings {
  const PicniqueStrings(this.locale);
  final Locale locale;

  static const delegate = _PicniqueStringsDelegate();

  static PicniqueStrings of(BuildContext context) =>
      Localizations.of<PicniqueStrings>(context, PicniqueStrings) ??
      const PicniqueStrings(Locale('ko'));

  String get code => locale.languageCode;

  String translate(String source) {
    final language = picniqueTranslationCodes.indexOf(
      PicniqueLanguage.canonicalCode(code) ?? code,
    );
    if (language < 0) return source;
    final exact = picniqueCatalog[source];
    if (exact != null) return exact[language];
    final date = _formatDateLabel(source);
    if (date != null) return date;
    final pattern = translatePicniquePattern(source, language);
    if (pattern != null) return pattern;
    // Composite insight copy contains lines with labels and separately authored
    // sentences. Translate them without modifying device or user-supplied data.
    if (source.contains('\n')) {
      return source.split('\n').map(translate).join('\n');
    }
    final colon = source.indexOf(': ');
    if (colon > 0) {
      final label = picniqueCatalog[source.substring(0, colon)]?[language];
      if (label != null) {
        return '$label: ${translate(source.substring(colon + 2))}';
      }
    }
    return source;
  }

  static final _dateLabel = RegExp(
    r'^(?:(\d{2,4})년 )?(\d{1,2})월(?: (\d{1,2})일)?(?: \(([가-힣]+)\))?$',
  );

  String? _formatDateLabel(String value) {
    final date = _dateLabel.firstMatch(value);
    if (date == null) return null;
    final year = int.tryParse(date[1] ?? '') ?? 2000;
    final month = int.parse(date[2]!);
    final day = int.tryParse(date[3] ?? '');
    if (month < 1 || month > 12 || (day != null && (day < 1 || day > 31))) {
      return null;
    }
    final dt = DateTime(year < 100 ? 2000 + year : year, month, day ?? 1);
    final tag = locale.toLanguageTag();
    try {
      if (day == null) {
        return (date[1] == null ? DateFormat.MMM(tag) : DateFormat.yMMM(tag))
            .format(dt);
      }
      final label =
          (date[1] == null ? DateFormat.MMMd(tag) : DateFormat.yMMMd(tag))
              .format(dt);
      if (date[4] != null) return '$label (${translate(date[4]!)})';
      return label;
    } catch (_) {
      return null;
    }
  }
}

class _PicniqueStringsDelegate extends LocalizationsDelegate<PicniqueStrings> {
  const _PicniqueStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      PicniqueLanguage.names.containsKey(locale.languageCode);

  @override
  Future<PicniqueStrings> load(Locale locale) =>
      SynchronousFuture(PicniqueStrings(locale));

  @override
  bool shouldReload(_PicniqueStringsDelegate old) => false;
}

String picniqueTr(BuildContext context, String source) =>
    PicniqueStrings.of(context).translate(source);

/// Translates at render time so existing routes update when the locale changes.
/// User values, device names and untranslated resources pass through unchanged.
class LocalText extends StatelessWidget {
  const LocalText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final String? semanticsIdentifier;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) {
    final strings = PicniqueStrings.of(context);
    return Text(
      strings.translate(data),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel == null
          ? null
          : strings.translate(semanticsLabel!),
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}
