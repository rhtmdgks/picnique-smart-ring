import 'de.dart';
import 'fil.dart';
import 'pl.dart';
import 'sw.dart';
import 'vi.dart';

/// Additional catalogs use the same Korean keys as the original app catalog.
const additionalLanguageCodes = ['fil', 'pl', 'de', 'sw', 'vi'];

final additionalCatalogs = {
  'fil': _rows(filMessages),
  'pl': _rows(plMessages),
  'de': _rows(deMessages),
  'sw': _rows(swMessages),
  'vi': _rows(viMessages),
};

final additionalPatterns = {
  'fil': _rows(filPatterns),
  'pl': _rows(plPatterns),
  'de': _rows(dePatterns),
  'sw': _rows(swPatterns),
  'vi': _rows(viPatterns),
};

Map<String, String> _rows(String text) => Map.unmodifiable({
  for (final line in text.trim().split('\n'))
    if (line.isNotEmpty)
      line.substring(0, line.indexOf('|')).replaceAll(r'\n', '\n'): line
          .substring(line.indexOf('|') + 1)
          .replaceAll(r'\n', '\n'),
});
