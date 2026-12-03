import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/stats.dart';
import '../../data/years.dart';
import '../../l10n/strings.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import 'detail_screen.dart';

/// When the period's songs first came out, as the desktop app's music age card: the median year, the plays'
/// shares by decade and each decade's most played song; a song opens its page
class MusicAgeCard extends StatelessWidget {
  static const _columnsHeight = 190.0;

  final DataStore store;

  /// The period's plays
  final List<Play> plays;
  final Period period;
  final int offset;

  /// Whether the period is days picked by hand
  final bool picked;
  final DateRange range;

  const MusicAgeCard({
    super.key,
    required this.store,
    required this.plays,
    required this.period,
    required this.offset,
    this.picked = false,
    required this.range,
  });

  @override
  Widget build(BuildContext context) {
    final age = MusicAge.of(plays, store.songYears);
    if (age.total == 0) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final when = ageWhen(period, offset, picked: picked);
    // All time is told in this year's terms
    final reference = period == Period.all && !picked ? DateTime.now().year : range.start.year;
    String percent(int plays) => context.t('stats.percent', {'value': context.number(shareOf(plays, age.found))});
    return SectionCard(
      title: context.t('stats.age.title.$when'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('stats.age.coverage', {'found': context.number(age.found), 'total': context.number(age.total)}),
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (age.median == null)
            Text(context.t('stats.age.from_desktop'), style: TextStyle(color: palette.muted))
          else ...[
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${(reference - age.median!).clamp(0, 9999)}',
                      style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.t('stats.age.born', {'year': '${age.median}'}),
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    '${context.t('stats.age.sentence.$when', {
                      'share': percent(age.topPlays),
                      'decade': context.t(decadeKey(age.topDecade, of: true)),
                    })} ${context.t('stats.age.oldest', {'name': age.oldest!.title, 'year': '${age.oldestYear}'})}',
                    style: const TextStyle(height: 1.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: _columnsHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, column) in age.columns.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: _column(context, column, percent(column.plays))),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: 10),
            Text(
              context.t('stats.age.songs').toUpperCase(),
              style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8),
            ),
            const SizedBox(height: 4),
            for (final song in age.songs)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => openDetail(context, store, DetailTarget.ranked(DetailKind.track, song.track)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: Text(
                          context.t(decadeKey(song.decade)),
                          style: TextStyle(
                            fontSize: 13,
                            color: song.top ? palette.chart : palette.muted,
                            fontWeight: song.top ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: song.track.title),
                            TextSpan(
                              text: ' · ${song.track.artist}, ${song.year}',
                              style: TextStyle(color: palette.muted),
                            ),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(context.plays(song.track.plays), style: TextStyle(color: palette.muted, fontSize: 13)),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _column(BuildContext context, DecadeColumn column, String share) {
    final palette = Palette.of(context);
    final surface = Theme.of(context).colorScheme.surfaceContainer;
    // The share above, the decade's name below, the bar between them
    const bar = _columnsHeight - 50;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          share,
          style: TextStyle(
            fontSize: column.top ? 13 : 12,
            fontWeight: column.top ? FontWeight.w700 : FontWeight.w400,
            color: column.top ? palette.chart : palette.muted,
          ),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 64),
          child: Container(
            width: double.infinity,
            height: (bar * column.height).clamp(3, bar),
            decoration: BoxDecoration(
              color: column.top ? palette.chart : Color.lerp(surface, palette.muted, 0.35),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          context.t(decadeKey(column.decade)),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: TextStyle(
            fontSize: 12,
            color: column.top ? Theme.of(context).colorScheme.onSurface : palette.muted,
            fontWeight: column.top ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
