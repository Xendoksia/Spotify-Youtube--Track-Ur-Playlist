import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/artwork.dart';
import '../../data/comebacks.dart';
import '../../data/models.dart';
import '../../data/mood.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import '../../widgets/sliding.dart';
import 'detail_screen.dart';

const discoveryCount = 5;
const forgottenDays = 30;
const forgottenMinPlays = 3;

/// Tracks and artists heard for the first time ever in the period, as the desktop app's discoveries card. Over all
/// time everything is new, so the tracks once played a lot but not lately take its place.
class Discoveries extends StatelessWidget {
  final DataStore store;
  final Period period;
  final DateRange range;

  /// The period's plays
  final List<Play> plays;

  const Discoveries({super.key, required this.store, required this.period, required this.range, required this.plays});

  @override
  Widget build(BuildContext context) => period == Period.all ? _forgotten(context) : _discoveries(context);

  Widget _discoveries(BuildContext context) {
    final all = store.plays;
    final tracks = newTracks(all, range);
    final artists = newArtists(all, range);
    final muted = Palette.of(context).muted;
    String summary;
    if (tracks.isEmpty && artists.isEmpty) {
      summary = context.t('stats.discoveries.none');
    } else {
      summary = context.t('stats.discoveries.summary',
          {'tracks': context.number(tracks.length), 'artists': context.number(artists.length)});
      if (plays.isNotEmpty) {
        final share = (tracks.fold<int>(0, (sum, d) => sum + d.row.plays) * 100 / plays.length).round();
        summary += '  ·  ${context.t('stats.discoveries.share', {
              'percent': context.t('stats.percent', {'value': share})
            })}';
      }
      final first = all.map((p) => p.playedAt).reduce((a, b) => a.isBefore(b) ? a : b);
      if (!first.isBefore(range.start)) summary += '\n${context.t('stats.discoveries.first_period')}';
    }
    return SectionCard(
      title: context.t('stats.discoveries'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(summary, style: TextStyle(color: muted, fontSize: 13)),
          if (tracks.isNotEmpty) ...[
            _heading(context, 'stats.new_tracks'),
            RankedList(
              rows: [for (final d in tracks.take(discoveryCount)) d.row],
              image: (row) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title),
              picture: (row) => Artwork.instance.cover(row.artist, row.album, row.title),
              onTap: (row) => openDetail(context, store, DetailTarget.ranked(DetailKind.track, row)),
            ),
          ],
          if (artists.isNotEmpty) ...[
            _heading(context, 'stats.new_artists'),
            RankedList(
              rows: [
                for (final d in artists.take(discoveryCount))
                  Ranked(d.row.key, d.row.title, _tracks(context, d.tracks), d.row.plays, d.row.minutes,
                      artist: d.row.artist),
              ],
              image: (row) => ArtworkImage.artist(artist: row.artist),
              picture: (row) => Artwork.instance.artistPhoto(row.artist),
              onTap: (row) => openDetail(context, store, DetailTarget.artist(row.artist)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _forgotten(BuildContext context) => _ForgottenCard(store: store, all: store.plays);

  static String _tracks(BuildContext context, int count) => count == 1
      ? context.t('stats.different_tracks_one')
      : context.t('stats.different_tracks', {'count': context.number(count)});

  static Widget _heading(BuildContext context, String key) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(context.t(key), style: const TextStyle(fontWeight: FontWeight.w600)),
      );
}

/// Over all time: the tracks forgotten lately, and beside them the songs and artists come back to after a break
/// (data/comebacks.dart), as the desktop app's Forgotten card
class _ForgottenCard extends StatefulWidget {
  final DataStore store;
  final List<Play> all;

  const _ForgottenCard({required this.store, required this.all});

  @override
  State<_ForgottenCard> createState() => _ForgottenCardState();
}

class _ForgottenCardState extends State<_ForgottenCard> {
  bool? _back;
  var _artists = false;
  var _everything = false;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final songs = comebacks(widget.all, artists: false);
    final back = _back ?? (songs.isNotEmpty || comebacks(widget.all, artists: true).isNotEmpty);
    final accent = MoodColor.of(context) ?? Theme.of(context).colorScheme.primary;
    return SectionCard(
      title: context.t(back ? 'stats.comeback' : 'stats.forgotten'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SlidingSegments<bool>(
            values: const [false, true],
            selected: back,
            label: (value) => context.t(value ? 'stats.comeback' : 'stats.forgotten'),
            onChanged: (value) => setState(() => _back = value),
            color: accent,
          ),
          const SizedBox(height: 8),
          if (back) _comebacks(context, now, _artists ? comebacks(widget.all, artists: true) : songs) else _forgotten(context, now),
        ],
      ),
    );
  }

  Widget _comebacks(BuildContext context, DateTime now, List<Comeback> found) {
    final palette = Palette.of(context);
    final texts = ComebackTexts(t: context.t, number: context.number);
    final shown = _everything ? found : found.take(comebacksShown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('stats.comeback.summary'), style: TextStyle(color: palette.muted, fontSize: 13)),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            if (found.isNotEmpty) Text(texts.story(found, now, artists: _artists)),
            SizedBox(
              width: 180,
              child: SlidingSegments<bool>(
                values: const [false, true],
                selected: _artists,
                label: (artists) => context.t(artists ? 'stats.comeback.artists' : 'stats.comeback.songs'),
                onChanged: (artists) => setState(() {
                  _artists = artists;
                  _everything = false;
                }),
                color: MoodColor.of(context) ?? Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (found.isEmpty)
          Text(context.t('stats.comeback.none'), style: TextStyle(color: palette.muted))
        else
          for (final (index, item) in shown.indexed) ...[
            if (index > 0) const SizedBox(height: 14),
            _ComebackRow(
              item: item,
              artists: _artists,
              subtitle: texts.subtitle(item, now, artists: _artists),
              gap: texts.gap(item),
              after: texts.after(item),
              onTap: () => openDetail(
                context,
                widget.store,
                _artists
                    ? DetailTarget.artist(item.name)
                    : DetailTarget.ranked(
                        DetailKind.track,
                        Ranked(item.key, item.name, item.artist, item.before + item.after, 0,
                            artist: item.artist, album: item.album),
                      ),
              ),
            ),
          ],
        if (!_everything && found.length > comebacksShown)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _everything = true),
              child: Text(context.t('stats.comeback.more', {'count': context.number(found.length)})),
            ),
          ),
      ],
    );
  }

  Widget _forgotten(BuildContext context, DateTime now) {
    final rows = forgotten(widget.all, now, days: forgottenDays, minPlays: forgottenMinPlays);
    final muted = Palette.of(context).muted;
    final store = widget.store;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t(rows.isEmpty ? 'stats.forgotten.none' : 'stats.forgotten.summary',
                {'days': forgottenDays, 'plays': forgottenMinPlays}),
            style: TextStyle(color: muted, fontSize: 13),
          ),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 8),
            RankedList(
              rows: [
                for (final d in rows)
                  Ranked(
                      d.row.key,
                      d.row.title,
                      '${d.row.artist}  ·  ${context.t('stats.forgotten.last', {
                            'date': context.date(d.at),
                            'days': context.number(now.difference(d.at).inDays)
                          })}',
                      d.row.plays,
                      d.row.minutes,
                      artist: d.row.artist,
                      album: d.row.album),
              ],
              image: (row) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title),
              picture: (row) => Artwork.instance.cover(row.artist, row.album, row.title),
              onTap: (row) => openDetail(context, store, DetailTarget.ranked(DetailKind.track, row)),
            ),
          ],
        ],
    );
  }
}

/// A song or artist come back to: its plays before the break as faint dots, the break's length between dashes and
/// the plays since as full dots, in the colors of its own cover or photo
class _ComebackRow extends StatefulWidget {
  final Comeback item;
  final bool artists;
  final String subtitle;
  final String gap;
  final String after;
  final VoidCallback onTap;

  const _ComebackRow({
    required this.item,
    required this.artists,
    required this.subtitle,
    required this.gap,
    required this.after,
    required this.onTap,
  });

  /// The colors found so far, by row (null for a picture without any)
  static final _known = <String, Mood?>{};

  @override
  State<_ComebackRow> createState() => _ComebackRowState();
}

class _ComebackRowState extends State<_ComebackRow> {
  String get _name => '${widget.artists}|${widget.item.key}';

  @override
  void initState() {
    super.initState();
    if (!_ComebackRow._known.containsKey(_name)) _find();
  }

  Future<void> _find() async {
    final item = widget.item;
    final url = await (widget.artists
        ? Artwork.instance.artistPhoto(item.name)
        : Artwork.instance.cover(item.artist, item.album, item.name));
    if (url == null) return;
    final colors = await paletteOf(url);
    _ComebackRow._known[_name] = colors;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final item = widget.item;
    final color = _ComebackRow._known[_name]?.color(Theme.of(context).brightness) ??
        MoodColor.of(context) ??
        palette.chart;
    final small = TextStyle(color: palette.muted, fontSize: 11);
    Widget dot(double size, double opacity) => Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color.withValues(alpha: opacity), shape: BoxShape.circle),
          ),
        );
    final dash = Expanded(child: CustomPaint(size: const Size.fromHeight(2), painter: _Dash(palette.border)));
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          widget.artists
              ? ArtworkImage.artist(artist: item.name, size: 48)
              : ArtworkImage.cover(artist: item.artist, album: item.album, name: item.name, size: 48, corner: 8),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(item.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Text(widget.after, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ],
                ),
                Text(widget.subtitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
                const SizedBox(height: 4),
                SizedBox(
                  height: 16,
                  child: LayoutBuilder(builder: (context, constraints) {
                    // As many dots as the row has room for beside its words and two short dashes: the plays since
                    // first, then the faint ones before
                    final style = DefaultTextStyle.of(context).style.merge(small);
                    double width(String text) => (TextPainter(
                          text: TextSpan(text: text, style: style),
                          textDirection: TextDirection.ltr,
                          textScaler: MediaQuery.textScalerOf(context),
                        )..layout())
                        .width;
                    final before = context.number(item.before);
                    var room = constraints.maxWidth - width(before) - width(widget.gap) - 4 - 12 - 4 - 2 * 12;
                    final after = math.max(0, math.min(math.min(item.after, comebackAfterDots(widget.artists)), room ~/ 11));
                    room -= after * 11;
                    // As many faint dots as plays before the break, five at most
                    final faint = math.max(0, math.min(math.min(comebackBeforeDots, item.before), room ~/ 10));
                    return Row(
                      children: [
                        Padding(padding: const EdgeInsets.only(right: 4), child: Text(before, style: small)),
                        for (var index = 0; index < faint; index++) dot(6, 0.4),
                        dash,
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(widget.gap, style: small)),
                        dash,
                        const SizedBox(width: 4),
                        for (var index = 0; index < after; index++) dot(7, 1),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A dashed line across its width
class _Dash extends CustomPainter {
  final Color color;

  const _Dash(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_Dash old) => old.color != color;
}
