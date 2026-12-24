import 'package:flutter/material.dart';

import '../../data/artwork.dart';
import '../../data/memories.dart';
import '../../data/mood.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../layouts/area.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import 'detail_screen.dart';
import 'listening_chart.dart';
import 'memory_card.dart' show memoryTexts;

/// One day's page, opened from the memory card, as the desktop app's Day page (data/memories.dart DayPage): its
/// four numbers, its hours, its artists and its songs in the order they played
class DayScreen extends StatefulWidget {
  final DataStore store;
  final DateTime day;

  /// How many months ago it was, for its subtitle
  final int months;

  const DayScreen({super.key, required this.store, required this.day, required this.months});

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> {
  /// Dressed in the chosen layout as the statistics it comes from, on its ground without a page color
  final _plain = ValueNotifier<Mood?>(null);
  var _all = false;

  @override
  void dispose() {
    _plain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final floor = historyFloor(AppScope.of(context).limits.historyDays, DateTime.now());
    final page = DayPage.of(withinReach(widget.store.plays, floor), widget.day, widget.months, memoryTexts(context));
    final palette = Palette.of(context);
    final order = _all ? page.order : page.order.take(dayOrderShown).toList();
    const gap = SizedBox(height: 12);
    return LayoutWash(
      mood: _plain,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(page.title),
              Text(page.subtitle, style: TextStyle(color: palette.muted, fontSize: 13)),
            ],
          ),
        ),
        body: ListView(
          padding: pagePadding(context),
          children: [
            Row(
              children: [
                for (final (index, (label, value)) in page.figures.indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        border: Border.all(color: palette.border),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                          Text(label,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            gap,
            SectionCard(
              title: context.t('day.hours'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (page.hoursText.isNotEmpty) ...[
                    Text(page.hoursText, style: TextStyle(color: palette.muted, fontSize: 13)),
                    const SizedBox(height: 8),
                  ],
                  ListeningChart(
                    period: Period.month,
                    plays: true,
                    buckets: [for (final (hour, plays) in page.hours.indexed) Bucket(DateTime(2000, 1, 1, hour), 0, plays)],
                    label: (context, start) => start.hour.toString().padLeft(2, '0'),
                    peak: (context, start, value) => context.t('day.hours.peak', {
                      'hour': '${start.hour.toString().padLeft(2, '0')}:00',
                      'count': context.number(value),
                    }),
                  ),
                ],
              ),
            ),
            gap,
            SectionCard(
              title: context.t('day.artists'),
              child: RankedList(
                rows: page.artists,
                round: true,
                image: (row) => ArtworkImage.artist(artist: row.artist),
                picture: (row) => Artwork.instance.artistPhoto(row.artist),
                onTap: (row) => openDetail(context, widget.store, DetailTarget.artist(row.artist)),
              ),
            ),
            gap,
            SectionCard(
              title: context.t('day.order'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in order)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => openDetail(context, widget.store, DetailTarget.track(item.play)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 42,
                              child: Text(item.time, style: TextStyle(color: palette.muted, fontSize: 12)),
                            ),
                            ArtworkImage.cover(artist: item.play.artist, album: item.play.album, name: item.play.name, size: 38, corner: 6),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.play.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  Text(item.play.artist,
                                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                            if (item.times != null)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(item.times!,
                                    style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (!_all && page.order.length > dayOrderShown)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _all = true),
                        child: Text(context.t('day.more', {'count': '${page.order.length - dayOrderShown}'})),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
