import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../data/artwork.dart';
import '../../data/mood.dart';
import '../../data/plan.dart';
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
import 'period_bar.dart';

/// The kinds of top list a card opens whole
enum ListKind { tracks, artists, albums }

/// The whole top list a top list card opens, as the desktop app's pages/TopList.tsx: up to [listCount] songs,
/// artists or albums of a period, each opening its page. Without Premium the first few show and the rest stay
/// blurred in their places under a lock card.
/// No page color: the whole list is dressed on the layout's own ground
final _plain = ValueNotifier<Mood?>(null);

class TopListScreen extends StatefulWidget {
  final DataStore store;
  final ListKind kind;
  final Period period;
  final int offset;

  /// Days picked by hand in place of the period
  final DateRange? picked;

  const TopListScreen({
    super.key,
    required this.store,
    required this.kind,
    required this.period,
    required this.offset,
    this.picked,
  });

  /// Rows of the whole list, as the desktop app's LIST_COUNT
  static const listCount = 100;

  /// Locked rows drawn blurred under the lock card, as the desktop app's BLURRED_ROWS: enough to fill the space under
  /// it, as a blur over every one of them would weigh on the phone
  static const blurredRows = 20;

  @override
  State<TopListScreen> createState() => _TopListScreenState();
}

class _TopListScreenState extends State<TopListScreen> {
  late var _kind = widget.kind;
  late var _period = widget.period;
  late var _offset = widget.offset;
  late var _picked = widget.picked;

  DetailKind get _detailKind => switch (_kind) {
    ListKind.tracks => DetailKind.track,
    ListKind.artists => DetailKind.artist,
    ListKind.albums => DetailKind.album,
  };

  Widget _image(Ranked row, [double size = 44]) => switch (_kind) {
    ListKind.tracks => ArtworkImage.cover(
      artist: row.artist,
      album: row.album,
      name: row.title,
      size: size,
      hero: heroTag(DetailKind.track, row.key, 2),
    ),
    ListKind.artists => ArtworkImage.artist(
      artist: row.artist,
      size: size,
      hero: heroTag(DetailKind.artist, row.key, 2),
    ),
    ListKind.albums => ArtworkImage.album(
      artist: row.artist,
      album: row.album,
      size: size,
      hero: heroTag(DetailKind.album, row.key, 2),
    ),
  };

  Future<String?> _picture(Ranked row) => switch (_kind) {
    ListKind.tracks => Artwork.instance.cover(row.artist, row.album, row.title),
    ListKind.artists => Artwork.instance.artistPhoto(row.artist),
    ListKind.albums => Artwork.instance.albumCover(row.artist, row.album),
  };

  RankedList _list(List<Ranked> rows, int firstRank, {bool open = true}) => RankedList(
    rows: rows,
    firstRank: firstRank,
    image: _image,
    picture: _picture,
    round: _kind == ListKind.artists,
    onTap: open ? (row) => openDetail(context, widget.store, DetailTarget.ranked(_detailKind, row), depth: 2) : null,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Dressed in the chosen layout as the statistics it comes from, on its ground without a page color
    return LayoutWash(
      mood: _plain,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, title: Text(context.t('list.title'))),
        body: ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) {
            final now = DateTime.now();
            final range = _picked ?? periodRange(_period, _offset, now);
            // Without Premium the statistics reach the last 12 months
            final floor = historyFloor(AppScope.of(context).limits.historyDays, now);
            final plays = playsIn(withinReach(widget.store.plays, floor), range);
            const count = TopListScreen.listCount;
            final rows = switch (_kind) {
              ListKind.tracks => topTracks(plays, limit: count),
              ListKind.artists => topArtists(plays, limit: count),
              ListKind.albums => topAlbums(plays, limit: count),
            };
            final shown = AppScope.of(context).limits.topRows;
            final open = shown != null && shown < rows.length ? shown : rows.length;
            final first = rows.length >= 3 ? 3 : 0;
            final cardTheme = Theme.of(context).cardTheme;
            final list = _list(rows.sublist(first, open), first + 1);
            // Only the rows on screen are built, so the page opens at once with a hundred rows: the card is drawn
            // round the list as a sliver in the layout's card shape
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.list(
                    children: [
                      PeriodBar(
                        period: _period,
                        offset: _offset,
                        range: range,
                        floor: floor,
                        picked: _picked,
                        canPick: AppScope.of(context).limits.customRange,
                        onPick: (days) => setState(() => _picked = days),
                        onPeriod: (period) => setState(() {
                          _period = period;
                          _offset = 0;
                          _picked = null;
                        }),
                        onOffset: (offset) => setState(() => _offset = offset),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<ListKind>(
                        showSelectedIcon: false,
                        segments: [
                          for (final kind in ListKind.values)
                            ButtonSegment(
                              value: kind,
                              label: Text(context.t('list.kind.${kind.name}'), maxLines: 1, softWrap: false),
                            ),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (chosen) => setState(() => _kind = chosen.first),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: DecoratedSliver(
                    decoration: ShapeDecoration(
                      color: cardTheme.color ?? Theme.of(context).colorScheme.surfaceContainerLow,
                      shape: cardTheme.shape ?? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    sliver: SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: rows.isEmpty
                          ? SliverToBoxAdapter(
                              child: Text(context.t('stats.empty'), style: TextStyle(color: palette.muted)),
                            )
                          : SliverMainAxisGroup(
                              slivers: [
                                // The first three stand on a podium, the list goes on under it
                                if (rows.length >= 3)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 16),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          for (final (index, place) in const [1, 0, 2].indexed) ...[
                                            if (index > 0) const SizedBox(width: 8),
                                            Expanded(
                                              child: _PodiumStep(
                                                row: rows[place],
                                                rank: place + 1,
                                                image: _image(rows[place], place == 0 ? 88 : 68),
                                                picture: () => _picture(rows[place]),
                                                onTap: () => openDetail(
                                                  context,
                                                  widget.store,
                                                  DetailTarget.ranked(_detailKind, rows[place]),
                                                  depth: 2,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                SliverList.builder(
                                  itemCount: list.rows.length,
                                  itemBuilder: (context, index) => list.row(context, index),
                                ),
                                if (open < rows.length)
                                  SliverToBoxAdapter(
                                    child: Stack(
                                      children: [
                                        // The rest blurred in their places, a lock over them
                                        // Room for the lock card however few rows are locked
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(minHeight: 260),
                                          child: IgnorePointer(
                                            child: ExcludeSemantics(
                                              child: Opacity(
                                                opacity: 0.7,
                                                child: ImageFiltered(
                                                  imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                                                  child: _list(
                                                    rows.sublist(
                                                      open,
                                                      math.min(rows.length, open + TopListScreen.blurredRows),
                                                    ),
                                                    open + 1,
                                                    open: false,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 16,
                                          left: 0,
                                          right: 0,
                                          child: _Unlock(kind: _kind, locked: rows.length - open, last: rows.length),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The card over the blurred rows: how many more open with Premium, and the way to the Premium card
class _Unlock extends StatelessWidget {
  final ListKind kind;
  final int locked;
  final int last;

  const _Unlock({required this.kind, required this.locked, required this.last});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Color.alphaBlend(palette.muted.withValues(alpha: 0.08), Theme.of(context).cardColor),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 40, offset: Offset(0, 12))],
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: palette.added.withValues(alpha: 0.18)),
            child: Icon(Icons.lock_outline, color: palette.added, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('list.locked.${kind.name}', {'count': context.number(locked)}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            context.t('list.locked.text', {'last': last}),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                openPremium('lists');
              },
              child: Text(context.t('premium.lock.more')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Under a top list card: opens the whole list, as the desktop app's "list-more" button
class ListMoreButton extends StatelessWidget {
  final DataStore store;
  final ListKind kind;
  final Period period;
  final int offset;
  final DateRange? picked;

  const ListMoreButton({
    super.key,
    required this.store,
    required this.kind,
    required this.period,
    required this.offset,
    this.picked,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TopListScreen(store: store, kind: kind, period: period, offset: offset, picked: picked),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.t('list.open'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the podium's three places, as the desktop app's top-podium-step: the picture, the place's medal, the
/// name and the plays, on a card in the picture's color
class _PodiumStep extends StatefulWidget {
  final Ranked row;
  final int rank;
  final Widget image;
  final Future<String?> Function() picture;
  final VoidCallback onTap;

  const _PodiumStep({
    required this.row,
    required this.rank,
    required this.image,
    required this.picture,
    required this.onTap,
  });

  static const medals = {1: Color(0xFFE3B341), 2: Color(0xFFB8C0CC), 3: Color(0xFFC98A5A)};

  @override
  State<_PodiumStep> createState() => _PodiumStepState();
}

class _PodiumStepState extends State<_PodiumStep> {
  Mood? _colors;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    final url = await widget.picture();
    if (url == null) return;
    final colors = await paletteOf(url);
    if (mounted) setState(() => _colors = colors);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final card = Theme.of(context).cardColor;
    final tint = _colors?.color(Theme.of(context).brightness) ?? palette.chart;
    final row = widget.row;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: EdgeInsets.fromLTRB(8, widget.rank == 1 ? 16 : 10, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(card, tint, 0.3)!, card],
              stops: const [0, 0.75],
            ),
          ),
          child: Column(
            children: [
              widget.image,
              Transform.translate(
                offset: const Offset(0, -13),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _PodiumStep.medals[widget.rank],
                    border: Border.all(color: card, width: 3),
                  ),
                  child: Text(
                    '${widget.rank}',
                    style: const TextStyle(color: Color(0xFF16181D), fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              Text(
                row.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (row.subtitle.isNotEmpty)
                Text(
                  row.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              const SizedBox(height: 4),
              Text(
                context.plays(row.plays),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
