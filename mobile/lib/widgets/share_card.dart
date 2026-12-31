import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../data/photo_credits.dart';
import '../data/stats.dart' show Ranked;
import '../l10n/strings.dart';
import 'artwork_image.dart';
import 'format.dart';
import 'moments_card.dart';

/// The designs of a period's share card, as the desktop app's components/ShareCard.tsx: the list and moments ones on
/// the free plan, all of them with Premium (plan shareDesigns)
const shareDesigns = ['list', 'receipt', 'grid', 'poster', 'cassette', 'polaroid', 'moments'];

/// What a share card shows of a period
class ShareCardData {
  final String caption;
  final String period;
  final String time;
  final int hours;
  final int plays;
  final int tracks;
  final int artists;
  final List<Ranked> songs;
  final List<Ranked> topArtists;

  /// The app's name at the bottom, left out with Premium
  final bool mark;

  /// The period's moments, for the moments design
  final List<MomentText> moments;

  const ShareCardData({
    required this.caption,
    required this.period,
    required this.time,
    required this.hours,
    required this.plays,
    required this.tracks,
    required this.artists,
    required this.songs,
    required this.topArtists,
    required this.mark,
    this.moments = const [],
  });

  int get moreArtists => artists > 9 ? artists - 9 : 0;
}

/// A period's share card: 360 x 640, made into a 1080 x 1920 picture three times larger
class ShareCard extends StatelessWidget {
  final ShareCardData data;
  final String design;

  const ShareCard({super.key, required this.data, required this.design});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 360,
        height: 640,
        child: DefaultTextStyle(
          style: const TextStyle(color: Color(0xFFE6E8EB), fontSize: 13, height: 1.25),
          child: switch (design) {
            'receipt' => _Receipt(data),
            'grid' => _Grid(data),
            'poster' => _Poster(data),
            'cassette' => _Cassette(data),
            'polaroid' => _Polaroid(data),
            'moments' => _Moments(data),
            _ => _List(data),
          },
        ),
      );
}

const _muted = Color(0xFF9AA1AB);
const _green = Color(0xFF3FB950);

Widget _cover(Ranked song, double size, {double corner = 6}) =>
    ArtworkImage.cover(artist: song.artist, album: song.album, name: song.title, size: size, corner: corner);

Text _caption(String text, {Color color = const Color(0xFFC9CED6)}) => Text(text.toUpperCase(),
    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2));

Widget _mark({Color strong = const Color(0xFFE6E8EB)}) => Row(
      children: [Text('Songlog', style: TextStyle(color: strong, fontSize: 11, fontWeight: FontWeight.w700))],
    );

/// The credit of the list design's artist photos, small above the app's name (data/photo_credits.dart), once the
/// photos are looked up, nothing without one
class _CreditLine extends StatefulWidget {
  final List<String> artists;

  const _CreditLine({required this.artists});

  @override
  State<_CreditLine> createState() => _CreditLineState();
}

class _CreditLineState extends State<_CreditLine> {
  Future<String?>? _line;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _line ??= creditLineFor(widget.artists, context.t);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
        future: _line,
        builder: (context, found) => found.data == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(found.data!,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 9, height: 1.35)),
              ),
      );
}

class _List extends StatelessWidget {
  final ShareCardData data;

  const _List(this.data);

  @override
  Widget build(BuildContext context) {
    final first = data.songs.firstOrNull;
    return ColoredBox(
      color: const Color(0xFF16181D),
      child: Stack(
        children: [
          if (first != null)
            Positioned(
              left: -40,
              top: -40,
              child: Opacity(
                opacity: 0.55,
                child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30), child: _cover(first, 440, corner: 0)),
              ),
            ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x3316181D), Color(0xFF16181D)],
                  stops: [0, 0.62],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption('${data.caption} · ${data.period}'),
                const SizedBox(height: 14),
                // A long time ("7 h 23 min") is made smaller rather than cut
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      _stat(data.time, context.t('share.listened')),
                      const SizedBox(width: 18),
                      _stat(context.number(data.plays), context.t('share.played')),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _label(context.t('share.top_songs')),
                for (final (index, song) in data.songs.take(4).indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Row(
                      children: [
                        SizedBox(width: 14, child: Text('${index + 1}', style: const TextStyle(color: _muted, fontWeight: FontWeight.w700))),
                        const SizedBox(width: 10),
                        _cover(song, 42),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                              Text('${song.artist} · ${context.t('share.times', {'count': context.number(song.plays)})}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                _label(context.t('share.my_artists')),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final artist in data.topArtists.take(5))
                      Padding(
                        padding: EdgeInsets.zero,
                        child: SizedBox(
                          width: 56,
                          child: Column(
                            children: [
                              ArtworkImage.artist(artist: artist.title, size: 52),
                              const SizedBox(height: 4),
                              Text(artist.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                _CreditLine(artists: [for (final artist in data.topArtists.take(5)) artist.title]),
                if (data.mark) _mark(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1)),
          Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
        ],
      );

  Widget _label(String text) =>
      Text(text, style: const TextStyle(color: _green, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1));
}

class _Receipt extends StatelessWidget {
  final ShareCardData data;

  const _Receipt(this.data);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1F2328);
    const faint = Color(0xFF555D6A);
    const style = TextStyle(fontFamily: 'Courier Prime', fontSize: 12, color: ink, height: 1.35);
    Widget row(String left, String right, {bool bold = false}) => Row(
          children: [
            Expanded(child: Text(left, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(fontWeight: bold ? FontWeight.w700 : null))),
            Text(right, style: style.copyWith(fontWeight: bold ? FontWeight.w700 : null)),
          ],
        );
    Widget line() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text('- ' * 24, maxLines: 1, overflow: TextOverflow.clip, style: style.copyWith(color: faint)),
        );
    final top = data.topArtists.firstOrNull;
    return ColoredBox(
      color: const Color(0xFF2A2E36),
      child: Center(
        child: Container(
          width: 290,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          decoration: const BoxDecoration(color: Color(0xFFF4F1EA), boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 10))]),
          child: DefaultTextStyle(
            style: style,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('SONGLOG', textAlign: TextAlign.center, style: style.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 4)),
                Text('${context.t('share.receipt')} · ${data.period}'.toUpperCase(), textAlign: TextAlign.center, style: style.copyWith(color: faint)),
                line(),
                row(context.t('share.receipt.song'), context.t('share.receipt.count'), bold: true),
                for (final (index, song) in data.songs.take(5).indexed) ...[
                  row('${(index + 1).toString().padLeft(2, '0')} ${song.title.toUpperCase()}', context.number(song.plays)),
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Text(song.artist.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(color: faint)),
                  ),
                ],
                line(),
                row(context.t('share.receipt.plays'), context.number(data.plays)),
                row(context.t('share.receipt.tracks'), context.number(data.tracks)),
                row(context.t('share.receipt.artists'), context.number(data.artists)),
                row(context.t('share.receipt.total'), data.time.toUpperCase(), bold: true),
                line(),
                if (top != null)
                  Text(context.t('share.receipt.most', {'name': top.title.toUpperCase(), 'count': context.number(top.plays)}),
                      textAlign: TextAlign.center, style: style.copyWith(color: faint)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                  child: SizedBox(
                    height: 34,
                    child: Row(
                      children: [
                        for (final (index, width) in [2, 1, 3, 1, 2, 1, 4, 1, 2, 1, 3, 2, 1, 2].indexed)
                          Expanded(flex: width, child: Container(margin: const EdgeInsets.only(right: 2), color: index.isEven ? ink : null)),
                      ],
                    ),
                  ),
                ),
                if (data.mark) Text('songlog', textAlign: TextAlign.center, style: style.copyWith(color: faint)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final ShareCardData data;

  const _Grid(this.data);

  @override
  Widget build(BuildContext context) {
    Widget labelled(Ranked song, String text, double width, double height) => SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: _cover(song, width, corner: 0)),
              ),
              Positioned(
                left: 10,
                right: 8,
                bottom: 6,
                child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 4)])),
              ),
            ],
          ),
        );
    Widget stat(int value, String label) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFF1F2228), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text(context.number(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
            ]),
          ),
        );
    final songs = data.songs;
    return Container(
      color: const Color(0xFF16181D),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _caption('${data.caption} · ${data.period}'),
          const SizedBox(height: 12),
          if (songs.isNotEmpty) labelled(songs[0], '1 · ${songs[0].title} · ${songs[0].artist}', 312, 190),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (index, song) in songs.skip(1).take(2).indexed) ...[
                if (index > 0) const SizedBox(width: 6),
                labelled(song, '${index + 2} · ${song.title}', 153, 153),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(children: [
            stat(data.plays, context.t('share.stat.plays')),
            stat(data.hours, context.t('share.stat.time')),
            stat(data.artists, context.t('share.stat.artists')),
          ]),
          const SizedBox(height: 12),
          Text('${context.t('share.my_artists')}: ${data.topArtists.take(5).map((a) => a.title).join(', ')}',
              style: const TextStyle(fontSize: 12, color: Color(0xFFC9CED6))),
          const Spacer(),
          if (data.mark) _mark(),
        ],
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  final ShareCardData data;

  const _Poster(this.data);

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFFFF4E8);
    const anton = TextStyle(fontFamily: 'Anton', color: cream, letterSpacing: 1, height: 1.1);
    final names = data.topArtists.map((a) => a.title.toUpperCase()).toList();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF120A26), Color(0xFF2B1145), Color(0xFF7A1F4E), Color(0xFFF06A3A), Color(0xFFFFB35C)],
          stops: [0, 0.38, 0.64, 0.84, 1],
        ),
      ),
      child: Stack(
        children: [
          for (final (x, y) in [(40.0, 70.0), (300.0, 50.0), (250.0, 120.0), (90.0, 150.0), (325.0, 175.0)])
            Positioned(left: x, top: y, child: Container(width: 2, height: 2, color: Colors.white)),
          Positioned(
            left: 70,
            top: 330,
            child: ClipOval(
              child: SizedBox(
                width: 220,
                height: 220,
                child: Column(children: [
                  for (var i = 0; i < 10; i++)
                    Container(
                      height: 18,
                      margin: const EdgeInsets.only(bottom: 4),
                      color: Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF7A3D), i / 9),
                    ),
                ]),
              ),
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 120, height: 120, child: ClipPath(clipper: _Hills(far: true), child: const ColoredBox(color: Color(0xFF3A0F2E)))),
          Positioned(left: 0, right: 0, bottom: 120, height: 70, child: ClipPath(clipper: _Hills(far: false), child: const ColoredBox(color: Color(0xFF23091D)))),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(border: Border.all(color: cream.withValues(alpha: 0.6)), borderRadius: BorderRadius.circular(999)),
                    child: Text('${data.caption} · ${data.period}'.toUpperCase(),
                        style: const TextStyle(color: cream, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 2)),
                  ),
                  const SizedBox(height: 12),
                  Text(context.t('share.fest'),
                      style: anton.copyWith(fontSize: 50, color: const Color(0xFFFFD27A), height: 1,
                          shadows: const [Shadow(color: Color(0xFFB4362F), offset: Offset(0, 3)), Shadow(color: Color(0x80000000), blurRadius: 18, offset: Offset(0, 8))])),
                  const SizedBox(height: 12),
                  Text(context.t('share.headliner'), style: const TextStyle(color: Color(0xFFFFCFB0), fontSize: 10, letterSpacing: 3)),
                  if (names.isNotEmpty) Text(names[0], textAlign: TextAlign.center, style: anton.copyWith(fontSize: 42, height: 1.05)),
                  if (names.length > 1) Text(names.skip(1).take(2).join('  ✦  '), textAlign: TextAlign.center, style: anton.copyWith(fontSize: 25)),
                  if (names.length > 3) Text(names.skip(3).take(2).join('  ✦  '), textAlign: TextAlign.center, style: anton.copyWith(fontSize: 18)),
                  if (names.length > 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(names.skip(5).join(' ✦ '), textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFFFE6D2), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, height: 1.5)),
                    ),
                  if (data.moreArtists > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(context.t('share.more_artists', {'count': data.moreArtists}),
                          style: const TextStyle(color: Color(0xFFFFCFB0), fontSize: 10, letterSpacing: 3)),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            height: 86,
            child: Container(
              decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('share.ticket'), style: const TextStyle(color: Color(0xFFB4362F), fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 2)),
                          Text('${data.time.toUpperCase()} · ${context.number(data.plays)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: anton.copyWith(color: const Color(0xFF2B1145), fontSize: 20)),
                          Text(context.t('share.ticket_line', {'artists': context.number(data.artists), 'tracks': context.number(data.tracks)}),
                              style: const TextStyle(color: Color(0xFF6A4A6E), fontSize: 10)),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    width: 96,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0xFFC9A9B9), width: 2))),
                    child: Text(data.mark ? 'Songlog' : '✦', style: anton.copyWith(color: const Color(0xFF2B1145), fontSize: 15)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The poster's hills, as the desktop app's clip-path polygons
class _Hills extends CustomClipper<Path> {
  final bool far;

  _Hills({required this.far});

  @override
  Path getClip(Size size) {
    final points = far
        ? const [(0.0, 0.6), (0.18, 0.2), (0.33, 0.55), (0.52, 0.08), (0.7, 0.5), (0.85, 0.25), (1.0, 0.55)]
        : const [(0.0, 0.4), (0.25, 0.75), (0.45, 0.3), (0.65, 0.7), (0.82, 0.35), (1.0, 0.6)];
    final path = Path()..moveTo(0, size.height * points.first.$2);
    for (final (x, y) in points.skip(1)) {
      path.lineTo(size.width * x, size.height * y);
    }
    return path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_Hills old) => old.far != far;
}

class _Cassette extends StatelessWidget {
  final ShareCardData data;

  const _Cassette(this.data);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    const hand = TextStyle(fontFamily: 'Caveat', fontSize: 20, color: ink, height: 1.15);
    Widget reel() => Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF8A7F72)),
          child: Center(child: Container(width: 18, height: 18, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE9E2D4)))),
        );
    final songs = data.songs.take(4).toList();
    String line(int index) => '${index + 1}. ${songs[index].title} · ${songs[index].artist}';
    return Container(
      color: const Color(0xFFE9E2D4),
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0xFFF4EFE3), borderRadius: BorderRadius.circular(6)),
                  child: Text('${data.caption.toLowerCase()} · ${data.period}', maxLines: 1, overflow: TextOverflow.ellipsis, style: hand),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFF3A332D), borderRadius: BorderRadius.circular(30)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      reel(),
                      Container(width: 70, height: 18, decoration: BoxDecoration(color: const Color(0xFF1F1B17), borderRadius: BorderRadius.circular(4))),
                      reel(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DefaultTextStyle(
            style: hand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('share.side_a'), style: hand.copyWith(fontWeight: FontWeight.w700)),
                for (var i = 0; i < songs.length && i < 2; i++) Text(line(i), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (songs.length > 2) ...[
                  const SizedBox(height: 6),
                  Text(context.t('share.side_b'), style: hand.copyWith(fontWeight: FontWeight.w700)),
                  for (var i = 2; i < songs.length; i++) Text(line(i), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(context.t('share.total', {'time': data.time, 'plays': context.number(data.plays)}),
              style: const TextStyle(color: Color(0xFF6B6158), fontSize: 12)),
          const Spacer(),
          if (data.mark) _mark(strong: ink),
        ],
      ),
    );
  }
}

/// The period's moments as a story card, as the desktop app's Moments design
class _Moments extends StatelessWidget {
  final ShareCardData data;

  const _Moments(this.data);

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xFF0F1115),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _caption('${data.caption} · ${data.period}'),
              const SizedBox(height: 14),
              Text(context.t('share.design.moments'),
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1.05)),
              const SizedBox(height: 24),
              if (data.moments.isEmpty)
                Text(context.t('moments.empty'), style: const TextStyle(color: _muted, fontSize: 15)),
              for (final moment in data.moments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(moment.label.toUpperCase(),
                          style: TextStyle(
                              color: momentColor(moment.kind), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                      const SizedBox(height: 3),
                      Text(moment.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.2)),
                      const SizedBox(height: 3),
                      Text(moment.detail, style: const TextStyle(color: _muted, fontSize: 13)),
                    ],
                  ),
                ),
              const Spacer(),
              if (data.mark) _mark(),
            ],
          ),
        ),
      );
}

class _Polaroid extends StatelessWidget {
  final ShareCardData data;

  const _Polaroid(this.data);

  @override
  Widget build(BuildContext context) {
    const places = [(34.0, 70.0, 170.0, -6.0), (150.0, 240.0, 152.0, 5.0), (40.0, 400.0, 142.0, -3.0)];
    return ColoredBox(
      color: const Color(0xFF2F2A26),
      child: Stack(
        children: [
          Positioned(left: 24, top: 26, child: _caption(context.t('share.three'), color: const Color(0xFFE6DCCD))),
          for (final (index, song) in data.songs.take(3).indexed)
            Positioned(
              left: places[index].$1,
              top: places[index].$2,
              child: Transform.rotate(
                angle: places[index].$4 * 3.14159 / 180,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 34),
                  decoration: const BoxDecoration(color: Color(0xFFFAF7F0), boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 20, offset: Offset(0, 8))]),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _cover(song, places[index].$3, corner: 0),
                      Positioned(
                        left: 2,
                        right: 0,
                        bottom: -30,
                        child: Text('${index + 1} · ${song.title}', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'Caveat', fontSize: 18, color: Color(0xFF333333))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 22,
            child: Row(
              children: [
                if (data.mark) const Text('Songlog', style: TextStyle(color: Color(0xFFE6DCCD), fontSize: 11, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${data.caption.toLowerCase()} · ${data.time}', style: const TextStyle(color: Color(0xFFB8AD9E), fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
