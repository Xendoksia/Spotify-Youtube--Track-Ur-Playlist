import 'package:flutter/material.dart';

import '../../data/mood.dart';
import '../../data/plan.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../widgets/format.dart';
import '../../widgets/sliding.dart';

/// Week, month, year or all time, with arrows to go back and forward by one period. With Premium the period's
/// name opens a calendar to pick any days instead, as the desktop app's RangePicker.
class PeriodBar extends StatelessWidget {
  final Period period;
  final int offset;
  final DateRange range;
  final ValueChanged<Period> onPeriod;
  final ValueChanged<int> onOffset;

  /// Beside the period buttons (the notifications' bell)
  final Widget? trailing;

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
    this.floor,
    this.picked,
    this.onPick,
    this.canPick = true,
  });

  String _title(BuildContext context) {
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

  @override
  Widget build(BuildContext context) {
    final mood = MoodColor.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              // The selected period in the color of the number one's cover, its mark sliding to a new one
              child: SlidingSegments<Period>(
                values: Period.values,
                selected: picked == null ? period : null,
                label: (p) => context.t('period.${p.name}'),
                icon: (p) => p == Period.all && floor != null ? Icons.lock_outline : null,
                onChanged: (p) {
                  if (p != Period.all || floor == null) return onPeriod(p);
                  // The Premium card is on the account tab, under the pages opened over the statistics
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  showPremium.value++;
                },
                color: mood,
              ),
            ),
            ?trailing,
          ],
        ),
        if (period != Period.all || picked != null)
          Row(
            children: [
              IconButton(
                onPressed:
                    picked == null &&
                        (floor == null || periodRange(period, offset + 1, DateTime.now()).end.isAfter(floor!))
                    ? () => onOffset(offset + 1)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: onPick == null
                    ? Text(_title(context), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)
                    : InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _pick(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  _title(context),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                canPick ? Icons.date_range : Icons.lock_outline,
                                size: 18,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              IconButton(
                onPressed: picked != null || offset == 0 ? null : () => onOffset(offset - 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
      ],
    );
  }

  /// The calendar for days picked by hand, from the period on display; without Premium the way to it
  Future<void> _pick(BuildContext context) async {
    if (!canPick) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      showPremium.value++;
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
