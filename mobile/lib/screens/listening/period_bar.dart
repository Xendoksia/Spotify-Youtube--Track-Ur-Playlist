import 'package:flutter/material.dart';

import '../../data/mood.dart';
import '../../data/plan.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../widgets/format.dart';
import '../../widgets/sliding.dart';

/// Week, month, year or all time, with arrows to go back and forward by one period. With Premium a calendar after
/// the periods picks any days instead, as the desktop app's RangePicker beside its period buttons.
class PeriodBar extends StatelessWidget {
  final Period period;
  final int offset;
  final DateRange range;
  final ValueChanged<Period> onPeriod;
  final ValueChanged<int> onOffset;

  /// Last in the period's title row (search and the notifications' bell): beside the period buttons they left a
  /// 360 wide phone too little room, Week, Month and Year running into each other
  final Widget? trailing;

  /// In the period's title row before [trailing] (sharing the period)
  final Widget? action;

  /// How far back the plan's statistics reach (historyFloor): no going back to a period wholly before it, and all
  /// time shows a lock and leads to Premium
  final DateTime? floor;

  /// Days picked by hand in place of the period, and the way to pick them (null where they cannot be)
  final DateRange? picked;
  final ValueChanged<DateRange>? onPick;

  /// Whether the plan lets days be picked: without it the calendar shows a lock and leads to Premium
  final bool canPick;

  const PeriodBar({
    super.key,
    required this.period,
    required this.offset,
    required this.range,
    required this.onPeriod,
    required this.onOffset,
    this.trailing,
    this.action,
    this.floor,
    this.picked,
    this.onPick,
    this.canPick = true,
  });

  String _title(BuildContext context) => periodName(context, period, offset, range, picked);

  @override
  Widget build(BuildContext context) {
    final mood = MoodColor.of(context);
    return Column(
      children: [
        // The selected period in the color of the number one's cover, its mark sliding to a new one, the whole width
        // its own
        SlidingSegments<Period>(
          values: Period.values,
          selected: picked == null ? period : null,
          label: (p) => context.t('period.${p.name}'),
          icon: (p) => p == Period.all && floor != null ? Icons.lock_outline : null,
          onChanged: (p) {
            if (p != Period.all || floor == null) return onPeriod(p);
            openPremium('history');
          },
          color: mood,
          endIcon: onPick == null ? null : (canPick ? Icons.date_range : Icons.lock_outline),
          endLabel: context.t('period.pick'),
          endSelected: picked != null,
          onEnd: onPick == null ? null : () => _pick(context),
        ),
        if (period != Period.all || picked != null)
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed:
                    picked == null &&
                        (floor == null || periodRange(period, offset + 1, DateTime.now()).end.isAfter(floor!))
                    ? () => onOffset(offset + 1)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                // A long name (days picked by hand) shrinks to fit beside the buttons rather than lose its end
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_title(context), maxLines: 1, style: Theme.of(context).textTheme.titleMedium),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: picked != null || offset == 0 ? null : () => onOffset(offset - 1),
                icon: const Icon(Icons.chevron_right),
              ),
              ?action,
              ?trailing,
            ],
          )
        // All time has no title row: the buttons stand alone on the right
        else if (action != null || trailing != null)
          Align(
            alignment: Alignment.centerRight,
            child: Row(mainAxisSize: MainAxisSize.min, children: [?action, ?trailing]),
          ),
      ],
    );
  }

  /// The calendar for days picked by hand, from the period on display; without Premium the way to it
  Future<void> _pick(BuildContext context) async {
    if (!canPick) {
      openPremium('range');
      return;
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final shown = picked ?? range;
    final last = shown.end.subtract(const Duration(days: 1));
    final found = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: shown.start.isAfter(today) ? today : shown.start,
        end: last.isAfter(today) ? today : last,
      ),
    );
    if (found == null) return;
    onPick!(DateRange(DateUtils.dateOnly(found.start), DateTime(found.end.year, found.end.month, found.end.day + 1)));
  }
}

/// The period's name as the bar shows it: this week, a month, a year, all time or the days picked by hand
String periodName(BuildContext context, Period period, int offset, DateRange range, DateRange? picked) {
  if (picked case final days?) {
    final last = days.end.subtract(const Duration(days: 1));
    if (DateUtils.isSameDay(days.start, last)) return context.dateFormat('d MMMM y').format(last);
    final first = context.dateFormat(days.start.year == last.year ? 'd MMM' : 'd MMM y').format(days.start);
    return '$first – ${context.dateFormat('d MMM y').format(last)}';
  }
  switch (period) {
    case Period.week:
      if (offset == 0) return context.t('period.this_week');
      final last = range.end.subtract(const Duration(days: 1));
      return '${context.dateFormat('d MMM').format(range.start)} – ${context.dateFormat('d MMM').format(last)}';
    case Period.month:
      return context.dateFormat('MMMM y').format(range.start);
    case Period.year:
      return '${range.start.year}';
    case Period.all:
      return context.t('period.all_time');
  }
}
