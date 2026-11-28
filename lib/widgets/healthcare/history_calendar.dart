import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

/// A calendar with a single-column alternative when seven full-sized targets
/// and their labels no longer fit. The activity calendar supplies a daily goal graph.
Future<DateTime?> showActivityCalendarSheet({
  required BuildContext context,
  required DateTime initialDate,
  Widget Function(DateTime)? dayDetail,
}) => Navigator.push(
  context,
  PicRoute<DateTime>(builder: (_) => _HistoryCalendar(initialDate, dayDetail)),
);

class _HistoryCalendar extends StatefulWidget {
  const _HistoryCalendar(this.selected, this.dayDetail);
  final DateTime selected;
  final Widget Function(DateTime)? dayDetail;
  @override
  State<_HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<_HistoryCalendar> {
  late DateTime month = DateTime(widget.selected.year, widget.selected.month);
  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final label = DateFormat.yMMMM(locale).format(month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final start = month.weekday % 7;
    return PicPage(
      header: const PicHeading('날짜 선택'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _monthButton(-1, '이전 달', sh.LucideIcons.chevronLeft),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    header: true,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: titleStyle,
                    ),
                  ),
                ),
                _monthButton(1, '다음 달', sh.LucideIcons.chevronRight),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final minimum = math.max(
                  48.0,
                  MediaQuery.textScalerOf(context).scale(32),
                );
                final grid = box.maxWidth - 8 >= 7 * minimum;
                Widget day(int n) {
                  final date = DateTime(month.year, month.month, n);
                  final selected =
                      date.year == widget.selected.year &&
                      date.month == widget.selected.month &&
                      date.day == widget.selected.day;
                  final full = DateFormat.yMMMMEEEEd(locale).format(date);
                  final extra = widget.dayDetail?.call(date);
                  if (!grid) {
                    return PicRow(
                      DateFormat.MMMMEEEEd(locale).format(date),
                      selected: selected,
                      trailing: extra,
                      onPressed: () => Navigator.pop(context, date),
                    );
                  }
                  return Semantics(
                    button: true,
                    label: full,
                    selected: selected,
                    child: sh.GhostButton(
                      density: sh.ButtonDensity.compact,
                      onPressed: () => Navigator.pop(context, date),
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$n',
                              style: titleStyle.copyWith(
                                color: selected ? accentColor : inkColor,
                                decoration: selected
                                    ? TextDecoration.underline
                                    : null,
                              ),
                            ),
                            ?extra,
                          ],
                        ),
                      ),
                    ),
                  );
                }

                if (!grid) {
                  return ListView.builder(
                    key: ValueKey(month),
                    padding: pageInsets,
                    itemCount: days,
                    itemBuilder: (_, i) => day(i + 1),
                  );
                }
                return ListView(
                  key: ValueKey(month),
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Center(
                              child: Text(
                                DateFormat.E(
                                  locale,
                                ).format(DateTime(2023, 1, 1 + i)),
                                style: detailStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (var week = 0; week < (start + days + 6) ~/ 7; week++)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var col = 0; col < 7; col++)
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 52,
                                  ),
                                  child:
                                      week * 7 + col >= start &&
                                          week * 7 + col < start + days
                                      ? day(week * 7 + col - start + 1)
                                      : const SizedBox(),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthButton(int offset, String label, IconData icon) => Semantics(
    button: true,
    label: picniqueTr(context, label),
    child: SizedBox(
      width: 52,
      height: 52,
      child: sh.GhostButton(
        onPressed: () =>
            setState(() => month = DateTime(month.year, month.month + offset)),
        child: Icon(icon),
      ),
    ),
  );
}
