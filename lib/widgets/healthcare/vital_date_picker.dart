import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

/// Uses the local civil day, not a 24-hour offset that can drift at DST changes.
DateTime vitalDateOffset(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

class VitalDateNavigator extends StatelessWidget {
  const VitalDateNavigator({
    super.key,
    required this.date,
    required this.onChanged,
    this.now,
    this.dayDetail,
  });

  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final DateTime? now;
  final Widget Function(DateTime)? dayDetail;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final words = _DateWords.of(context);
    final label = DateFormat.yMMMd(locale).format(date);
    final full = DateFormat.yMMMMEEEEd(locale).format(date);
    Future<void> choose() async {
      final chosen = await showVitalDateSheet(
        context: context,
        date: date,
        now: now,
        dayDetail: dayDetail,
      );
      if (context.mounted && chosen != null && !chosen.isAtSameMomentAs(date)) {
        onChanged(chosen);
      }
    }

    return Row(
      key: const ValueKey('vital-date-navigation'),
      children: [
        _StepButton(
          controlKey: const ValueKey('vital-date-previous-day'),
          label: words.previousDay,
          icon: sh.LucideIcons.chevronLeft,
          onPressed: () => onChanged(vitalDateOffset(date, -1)),
        ),
        Expanded(
          child: Semantics(
            excludeSemantics: true,
            button: true,
            liveRegion: true,
            label: '${words.pick}, $full',
            onTap: choose,
            child: ConstrainedBox(
              key: const ValueKey('vital-date-open-calendar'),
              constraints: const BoxConstraints(minHeight: 48),
              child: sh.GhostButton(
                density: sh.ButtonDensity.compact,
                disableTransition: MediaQuery.disableAnimationsOf(context),
                onPressed: choose,
                child: Row(
                  key: const ValueKey('vital-date-centered-label'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PicIcon(sh.LucideIcons.calendarDays, size: 17),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: bodyStyle.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: inkColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _StepButton(
          controlKey: const ValueKey('vital-date-next-day'),
          label: words.nextDay,
          icon: sh.LucideIcons.chevronRight,
          onPressed: () => onChanged(vitalDateOffset(date, 1)),
        ),
      ],
    );
  }
}

Future<DateTime?> showVitalDateSheet({
  required BuildContext context,
  required DateTime date,
  DateTime? now,
  Widget Function(DateTime)? dayDetail,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<DateTime>(
    context: context,
    barrierDismissible: true,
    barrierLabel: _DateWords.of(context).close,
    barrierColor: const Color(0x940c0a10),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) => _VitalDateSheet(
      selected: vitalDateOffset(date, 0),
      today: vitalDateOffset(now ?? DateTime.now(), 0),
      dayDetail: dayDetail,
    ),
    transitionBuilder: (_, animation, _, child) => reduceMotion
        ? child
        : SlideTransition(
            position: Tween(begin: const Offset(0, 0.14), end: Offset.zero)
                .animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOut),
                ),
            child: FadeTransition(opacity: animation, child: child),
          ),
  );
}

class _VitalDateSheet extends StatefulWidget {
  const _VitalDateSheet({
    required this.selected,
    required this.today,
    this.dayDetail,
  });
  final DateTime selected;
  final DateTime today;
  final Widget Function(DateTime)? dayDetail;

  @override
  State<_VitalDateSheet> createState() => _VitalDateSheetState();
}

class _VitalDateSheetState extends State<_VitalDateSheet> {
  late DateTime _month = DateTime(widget.selected.year, widget.selected.month);

  double get _rowHeight => widget.dayDetail == null ? 48 : 56;

  void _stepMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final words = _DateWords.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final monthFormat = DateFormat.yMMMM(locale);
    return SafeArea(
      minimum: const EdgeInsets.only(top: 12),
      bottom: false,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final scale = MediaQuery.textScalerOf(context);
          final useGrid = bounds.maxWidth >= 320 && scale.scale(16) <= 25;
          final start =
              (_month.weekday -
                  1 -
                  monthFormat.dateSymbols.FIRSTDAYOFWEEK +
                  7) %
              7;
          final dayCount = DateTime(_month.year, _month.month + 1, 0).day;
          final weeks = (start + dayCount + 6) ~/ 7;
          final target = useGrid
              ? 164 + weeks * _rowHeight + MediaQuery.paddingOf(context).bottom
              : 650.0;
          final height = math.min(bounds.maxHeight * .92, target);
          return Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: math.min(bounds.maxWidth, 500),
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: panelColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(color: borderColor),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    key: const ValueKey('vital-calendar-sheet'),
                    children: [
                      const SizedBox(height: 9),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: secondaryInk.withValues(alpha: .36),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const SizedBox(width: 32, height: 4),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(words.pick, style: titleStyle),
                              ),
                            ),
                            _StepButton(
                              controlKey: const ValueKey(
                                'vital-calendar-close',
                              ),
                              label: words.close,
                              icon: sh.LucideIcons.x,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            _StepButton(
                              controlKey: const ValueKey(
                                'vital-calendar-previous-month',
                              ),
                              label: words.previousMonth,
                              icon: sh.LucideIcons.chevronLeft,
                              onPressed: () => _stepMonth(-1),
                            ),
                            Expanded(
                              child: Semantics(
                                liveRegion: true,
                                header: true,
                                child: Text(
                                  monthFormat.format(_month),
                                  textAlign: TextAlign.center,
                                  style: titleStyle.copyWith(
                                    fontSize: 17,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            _StepButton(
                              controlKey: const ValueKey(
                                'vital-calendar-next-month',
                              ),
                              label: words.nextMonth,
                              icon: sh.LucideIcons.chevronRight,
                              onPressed: () => _stepMonth(1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: days(useGrid: useGrid, scale: scale),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget days({required bool useGrid, required TextScaler scale}) {
    final words = _DateWords.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final format = DateFormat.yMMMMEEEEd(locale);
    final firstWeekday = format.dateSymbols.FIRSTDAYOFWEEK;
    final offset = (_month.weekday - 1 - firstWeekday + 7) % 7;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    Widget dayTile(int day) {
      final date = DateTime(_month.year, _month.month, day);
      final full = format.format(date);
      return _DayTile(
        date: date,
        full: full,
        todayWord: words.today,
        dayNumber: NumberFormat.decimalPattern(locale).format(day),
        selected: date == widget.selected,
        today: date == widget.today,
        compact: useGrid,
        rowHeight: _rowHeight,
        extra: widget.dayDetail?.call(date),
      );
    }

    if (!useGrid) {
      return _LargeDateList(
        key: ValueKey(_month),
        selectedDay:
            _month.year == widget.selected.year &&
                _month.month == widget.selected.month
            ? widget.selected.day
            : 1,
        itemCount: count,
        rowHeight: math.max(60.0, scale.scale(15) * 3.75 + 22),
        item: (i) => dayTile(i + 1),
      );
    }

    final weekdays = format.dateSymbols.SHORTWEEKDAYS;
    return ListView(
      key: ValueKey(_month),
      padding: const EdgeInsets.fromLTRB(5, 2, 5, 4),
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  weekdays[(firstWeekday + 1 + i) % 7],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: detailStyle.copyWith(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        for (var week = 0; week < (offset + count + 6) ~/ 7; week++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child:
                      week * 7 + col >= offset &&
                          week * 7 + col < offset + count
                      ? dayTile(week * 7 + col + 1 - offset)
                      : SizedBox(height: _rowHeight),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.date,
    required this.full,
    required this.todayWord,
    required this.dayNumber,
    required this.selected,
    required this.today,
    required this.compact,
    required this.rowHeight,
    this.extra,
  });

  final DateTime date;
  final String full, todayWord, dayNumber;
  final bool selected, today, compact;
  final double rowHeight;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    void choose() => Navigator.of(context).pop(date);
    final label = Text(
      compact ? dayNumber : full,
      textAlign: compact ? TextAlign.center : TextAlign.start,
      maxLines: compact ? 1 : null,
      style: bodyStyle.copyWith(
        fontSize: 15,
        height: compact ? 1.1 : 1.25,
        color: selected ? plumInk : inkColor,
        fontWeight: today || selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
    final content = switch (extra) {
      null => label,
      final detail when compact => Column(
        mainAxisSize: MainAxisSize.min,
        children: [label, const SizedBox(height: 2), detail],
      ),
      final detail => Row(
        children: [
          Expanded(child: label),
          const SizedBox(width: 8),
          detail,
        ],
      ),
    };
    return Semantics(
      excludeSemantics: true,
      button: true,
      selected: selected,
      label: today ? '$full, $todayWord' : full,
      onTap: choose,
      child: ConstrainedBox(
        constraints: compact
            ? BoxConstraints.tightFor(height: rowHeight)
            : const BoxConstraints(minHeight: 56),
        child: sh.GhostButton(
          key: ValueKey(
            'vital-calendar-day-${date.year}-${date.month}-${date.day}',
          ),
          density: sh.ButtonDensity.compact,
          disableTransition: MediaQuery.disableAnimationsOf(context),
          onPressed: choose,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? accentColor : const Color(0x00000000),
              border: today && !selected
                  ? Border.all(color: accentColor.withValues(alpha: .75))
                  : null,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 0 : 12,
                vertical: compact ? (extra == null ? 8 : 2) : 6,
              ),
              child: Align(
                alignment: compact
                    ? Alignment.center
                    : AlignmentDirectional.centerStart,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LargeDateList extends StatefulWidget {
  const _LargeDateList({
    super.key,
    required this.selectedDay,
    required this.itemCount,
    required this.rowHeight,
    required this.item,
  });
  final int selectedDay, itemCount;
  final double rowHeight;
  final Widget Function(int) item;

  @override
  State<_LargeDateList> createState() => _LargeDateListState();
}

class _LargeDateListState extends State<_LargeDateList> {
  late final _controller = ScrollController(
    initialScrollOffset: math.max(0, widget.selectedDay - 2) * widget.rowHeight,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    key: const ValueKey('vital-calendar-accessible-list'),
    controller: _controller,
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    itemExtent: widget.rowHeight,
    itemCount: widget.itemCount,
    itemBuilder: (context, index) => widget.item(index),
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.controlKey,
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final Key controlKey;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    excludeSemantics: true,
    button: true,
    label: label,
    onTap: onPressed,
    child: SizedBox.square(
      key: controlKey,
      dimension: 48,
      child: sh.GhostButton(
        density: sh.ButtonDensity.compact,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        onPressed: onPressed,
        child: PicIcon(icon, size: 18),
      ),
    ),
  );
}

class _DateWords {
  const _DateWords(
    this.pick,
    this.close,
    this.previousDay,
    this.nextDay,
    this.previousMonth,
    this.nextMonth,
    this.today,
  );
  final String pick,
      close,
      previousDay,
      nextDay,
      previousMonth,
      nextMonth,
      today;

  static _DateWords of(BuildContext context) {
    final tr = PicniqueStrings.of(context).translate;
    return _DateWords(
      tr('날짜 선택'),
      tr('닫기'),
      tr('이전 날'),
      tr('다음 날'),
      tr('이전 달'),
      tr('다음 달'),
      tr('오늘'),
    );
  }
}
