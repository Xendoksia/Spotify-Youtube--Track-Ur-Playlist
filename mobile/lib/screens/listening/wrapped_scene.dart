/// The summary's "stage" theme, as the desktop app's (api/wrapped_scene.py, WrappedScene.tsx): the song of the
/// month as a polaroid, the artist on a ticket, the top songs on a setlist, the top artists on a festival poster, the
/// new artists as a card collection, the hours as a pulse, the music age as a receipt and the genres on a mixer.
/// Each is drawn at one size and shrunk to the slide's width, so both apps show one layout, and each comes in its
/// own way, once: the polaroid develops, the ticket's stub tears off, the tally marks are drawn, the poster's names
/// are stamped, the cards are dealt, the pulse sweeps, the receipt is printed and the faders rise.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/mood.dart';

const sceneHand = 'Caveat';

/// Capitals as the language writes them: a Turkish i is İ (as the desktop app's upper)
String upperIn(String language, String text) =>
    (language == 'tr' ? text.replaceAll('i', 'İ').replaceAll('ı', 'I') : text).toUpperCase();

/// A song's or an artist's name in capitals: by Turkish rules only when it has Turkish letters (as the desktop
/// app's name_upper), so Linkin Park stays LINKIN PARK
String nameUpper(String name) =>
    RegExp('[çğıöşüÇĞİÖŞÜ]').hasMatch(name) ? upperIn('tr', name) : name.toUpperCase();

/// A drawing made at [width] that shrinks to fit the slide
class SceneFit extends StatelessWidget {
  final double width;
  final Widget child;

  const SceneFit({super.key, required this.width, required this.child});

  @override
  Widget build(BuildContext context) =>
      Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: width, child: child)));
}

/// Runs once from 0 to 1 after [delay] (ms) over [duration] (ms); [builder] gets how far it is
class ScenePlay extends StatefulWidget {
  final int delay;
  final int duration;
  final Curve curve;
  final Widget Function(BuildContext context, double t) builder;

  const ScenePlay({super.key, required this.delay, required this.duration, required this.builder, this.curve = Curves.easeOutCubic});

  @override
  State<ScenePlay> createState() => ScenePlayState();
}

class ScenePlayState extends State<ScenePlay> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: Duration(milliseconds: widget.duration));
  late final _curved = CurvedAnimation(parent: _run, curve: widget.curve);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _run.forward();
    });
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _curved, builder: (context, _) => widget.builder(context, _curved.value));
}

/// Keeps running while shown: [builder] gets the time in turns of [period]
class SceneLoop extends StatefulWidget {
  final Duration period;
  final Widget Function(BuildContext context, double t) builder;

  const SceneLoop({super.key, required this.period, required this.builder});

  @override
  State<SceneLoop> createState() => _SceneLoopState();
}

class _SceneLoopState extends State<SceneLoop> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _run, builder: (context, _) => widget.builder(context, _run.value));
}

/// Written from left to right, as a hand writes it
Widget _written(int delay, int duration, Widget child) => ScenePlay(
      delay: delay,
      duration: duration,
      curve: Curves.linear,
      builder: (context, t) => ClipRect(child: Align(alignment: Alignment.centerLeft, widthFactor: t, child: child)),
    );

/// A picture cut to a rectangle, from a square one
Widget sceneCover(Widget Function(double size) picture, double width, double height, double radius) => ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: picture(math.max(width, height))),
      ),
    );

Widget sceneTurned(double degrees, Widget child) => Transform.rotate(angle: degrees * math.pi / 180, child: child);

const sceneShadow = [BoxShadow(color: Color(0x73000000), blurRadius: 44, offset: Offset(0, 22))];

/// The song of the month as a pinned polaroid that drops in and develops, with notes written round it
class ScenePolaroid extends StatelessWidget {
  final Widget Function(double size) photo;
  final String caption;
  final List<String> notes;

  const ScenePolaroid({super.key, required this.photo, required this.caption, required this.notes});

  @override
  Widget build(BuildContext context) {
    const note = TextStyle(fontFamily: sceneHand, fontSize: 24, height: 1.1, color: Colors.white, fontWeight: FontWeight.w600);
    final card = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 280,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: BoxDecoration(color: oklchColor(0.97, 0.01, 90), boxShadow: sceneShadow),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  photo(248),
                  // Developing: white at first, the picture comes through
                  ScenePlay(
                    delay: 500,
                    duration: 2600,
                    curve: Curves.easeIn,
                    builder: (context, t) => Container(width: 248, height: 248, color: Colors.white.withValues(alpha: 0.92 * (1 - t))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(caption,
                  style: TextStyle(fontFamily: sceneHand, fontSize: 26, height: 1, color: oklchColor(0.3, 0.05, 260), fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        Positioned(
          top: -10,
          left: 129,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: oklchColor(0.6, 0.2, 25),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
            ),
          ),
        ),
      ],
    );
    return SceneFit(
      width: 330,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 14),
          ScenePlay(
            delay: 0,
            duration: 800,
            curve: Curves.easeOutBack,
            builder: (context, t) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(0, -40 * (1 - t)), child: sceneTurned(-4 - 6 * (1 - t), card)),
            ),
          ),
          SizedBox(
            height: 50,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (notes.isNotEmpty) Positioned(left: 0, top: 10, child: sceneTurned(-6, _written(1900, 700, Text(notes[0], style: note)))),
                if (notes.length > 1) Positioned(right: 0, top: 4, child: sceneTurned(5, _written(2350, 700, Text(notes[1], style: note)))),
              ],
            ),
          ),
          // Under the two, free to take a second line
          if (notes.length > 2)
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 4),
              child: sceneTurned(-2, _written(2800, 900, Text(notes[2], textAlign: TextAlign.center, style: note))),
            ),
        ],
      ),
    );
  }
}

/// The artist of the month on a concert ticket whose stub tears off at the perforation
class SceneTicket extends StatelessWidget {
  final Widget Function(double size) photo;
  final String badge;
  final String tour;
  final String name;
  final String line;
  final List<(String, String)> fields;

  const SceneTicket(
      {super.key, required this.photo, required this.badge, required this.tour, required this.name, required this.line, required this.fields});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.25, 0.04, 260);
    final faint = oklchColor(0.5, 0.05, 260);
    final paper = oklchColor(0.95, 0.03, 85);
    final bars = [for (var i = 0; i < 30; i++) 1 + ((name.codeUnitAt(i % name.length) * (i + 7)) % 4)];
    final stub = Container(
      decoration: BoxDecoration(
        color: oklchColor(0.93, 0.035, 85),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 8))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: SizedBox(
              height: 34,
              child: Row(children: [for (final width in bars) ...[Container(width: width.toDouble(), color: ink), const SizedBox(width: 2)]]),
            ),
          ),
          // The perforation: a dashed line with a notch at each side
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Row(children: [
              for (var i = 0; i < 34; i++) Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 2), color: oklchColor(0.7, 0.03, 85))),
            ]),
          ),
          for (final left in [-10.0, 330.0])
            Positioned(
              left: left,
              top: -11,
              child: Container(width: 20, height: 20, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x59000000))),
            ),
        ],
      ),
    );
    return SceneFit(
      width: 340,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: paper, borderRadius: const BorderRadius.vertical(top: Radius.circular(18)), boxShadow: sceneShadow),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    sceneCover(photo, 340, 210, 0),
                    Positioned(
                      left: 14,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        color: oklchColor(0.85, 0.16, 85),
                        child: Text(badge, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tour, style: TextStyle(color: faint, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.7)),
                      const SizedBox(height: 4),
                      Text(name, style: TextStyle(color: ink, fontSize: 32, fontWeight: FontWeight.w800, height: 1)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  child: Row(
                    children: [
                      for (final (label, value) in fields)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label, style: TextStyle(color: faint, fontSize: 10, fontWeight: FontWeight.w700)),
                              Text(value, style: TextStyle(color: ink, fontSize: 22, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (line.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: oklchColor(0.75, 0.03, 85), width: 2))),
                    child: Text(line, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 14),
              ],
            ),
          ),
          // Torn off a moment after the ticket shows
          ScenePlay(
            delay: 1600,
            duration: 900,
            curve: Curves.easeOutBack,
            builder: (context, t) => Transform.translate(
              offset: Offset(0, 16 * t),
              child: Transform.rotate(angle: 5 * math.pi / 180 * t, alignment: Alignment.topLeft, child: stub),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tally marks in groups of five, the fifth across the four, [shown] of them drawn so far
class _TallyPainter extends CustomPainter {
  final int count;
  final double shown;
  final Color color;

  const _TallyPainter(this.count, this.shown, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    var x = 0.0;
    var y = 0.0;
    var stroke = 0;
    void line(Offset a, Offset b) {
      final part = (shown - stroke).clamp(0.0, 1.0);
      stroke++;
      if (part > 0) canvas.drawLine(a, Offset.lerp(a, b, part)!, pen);
    }

    for (var left = count; left > 0; left -= 5) {
      if (x + 17 > size.width) {
        x = 0;
        y += 19;
      }
      final n = math.min(5, left);
      for (var i = 0; i < math.min(4, n); i++) {
        line(Offset(x + 2 + i * 4, y + 2), Offset(x + 2 + i * 4, y + 14));
      }
      if (n == 5) line(Offset(x, y + 12), Offset(x + 16, y + 4));
      x += 20;
    }
  }

  @override
  bool shouldRepaint(_TallyPainter old) => old.count != count || old.shown != shown;
}

/// How long one tally stroke takes, the next starting as it ends (the desktop app's STROKE_MS)
const _strokeMs = 28;

/// The top songs on a taped setlist, each play a tally mark drawn one after another (the number past the desktop
/// app's TALLY_MOST), the note written last
class SceneSetlist extends StatelessWidget {
  final String title;
  final String period;
  final String note;
  final List<({String title, String artist, int plays, bool tally})> rows;

  const SceneSetlist({super.key, required this.title, required this.period, required this.note, required this.rows});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.2, 0.01, 60);
    final red = oklchColor(0.45, 0.15, 25);
    final tape = Container(width: 80, height: 26, color: const Color(0xBFFFF0BE));
    // When each row's marks begin: one row after the other
    final starts = <int>[];
    var at = 500;
    for (final row in rows) {
      starts.add(at);
      at += (row.tally ? row.plays + row.plays ~/ 5 : 4) * _strokeMs + 150;
    }
    return SceneFit(
      width: 330,
      child: Padding(
        padding: const EdgeInsets.only(top: 22),
        child: sceneTurned(
          1.5,
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(22, 30, 22, 20),
                decoration: BoxDecoration(color: oklchColor(0.96, 0.01, 95), boxShadow: sceneShadow),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ink, width: 2))),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(title, style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w900)),
                          const Spacer(),
                          Text(period, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    for (final (i, row) in rows.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                SizedBox(
                                  width: 23,
                                  child: Text('${i + 1}', style: TextStyle(color: oklchColor(0.5, 0.02, 60), fontSize: 13, fontWeight: FontWeight.w900)),
                                ),
                                Expanded(
                                  child: Text(row.title,
                                      style: TextStyle(color: ink, fontSize: const [22.0, 18.0, 16.0, 15.0][math.min(i, 3)], fontWeight: FontWeight.w900, height: 1.05)),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 23, top: 2),
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(row.artist, style: TextStyle(color: oklchColor(0.42, 0.02, 60), fontSize: 12)),
                                  if (row.tally)
                                    ScenePlay(
                                      delay: starts[i],
                                      duration: (row.plays + row.plays ~/ 5) * _strokeMs,
                                      curve: Curves.linear,
                                      builder: (context, t) => CustomPaint(
                                        size: Size(math.min(260, (row.plays / 5).ceil() * 20.0), 16.0 + 19 * (((row.plays / 5).ceil() * 20 - 1) ~/ 260)),
                                        painter: _TallyPainter(row.plays, t * (row.plays + row.plays ~/ 5), red),
                                      ),
                                    )
                                  else
                                    ScenePlay(
                                      delay: starts[i],
                                      duration: 380,
                                      builder: (context, t) => Opacity(
                                        opacity: t,
                                        child: Text('×${row.plays}', style: TextStyle(color: red, fontSize: 12, fontWeight: FontWeight.w800)),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: sceneTurned(
                          -2,
                          _written(
                            at + 400,
                            1100,
                            Text(note, style: TextStyle(fontFamily: sceneHand, fontSize: 22, height: 1.1, color: oklchColor(0.42, 0.15, 25), fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(top: -12, left: 34, child: sceneTurned(-6, tape)),
              Positioned(top: -12, right: 30, child: sceneTurned(5, tape)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stamped onto the poster: down from bigger, a little after [delay]
Widget _stamped(int delay, Widget child) => ScenePlay(
      delay: delay,
      duration: 420,
      curve: Curves.easeOutBack,
      builder: (context, t) => Opacity(opacity: (t * 1.6).clamp(0.0, 1.0), child: Transform.scale(scale: 1.7 - 0.7 * t, child: child)),
    );

/// The top artists on a festival poster, the first as the headliner, the rest smaller by their place, stamped on
/// from the smallest to the headliner
class SceneFestival extends StatelessWidget {
  final String dates;
  final String name;
  final String stage;
  final List<String> artists;
  final String more;
  final String line;

  const SceneFestival(
      {super.key, required this.dates, required this.name, required this.stage, required this.artists, required this.more, required this.line});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.3, 0.12, 30);
    final red = oklchColor(0.45, 0.17, 30);
    Widget rule() => Container(height: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: oklchColor(0.45, 0.15, 30));
    Widget act(String text, double size, [Color? color]) => Text(text,
        textAlign: TextAlign.center, style: TextStyle(color: color ?? ink, fontSize: size, fontWeight: FontWeight.w900, height: 1.05));
    const gap = SizedBox(height: 8);
    return SceneFit(
      width: 340,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
        decoration: BoxDecoration(
          color: oklchColor(0.93, 0.05, 75),
          border: Border.all(color: oklchColor(0.45, 0.15, 30), width: 6),
          boxShadow: sceneShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(dates, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 3.6)),
            gap,
            act(name, 38, red),
            gap,
            rule(),
            gap,
            if (artists.isNotEmpty) _stamped(1700, act(artists[0], 44)),
            if (artists.isNotEmpty)
              _stamped(1900, Text(stage, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.8))),
            for (final (i, artist) in artists.skip(1).take(2).indexed) ...[gap, _stamped(1250 - i * 350, act(artist, i == 0 ? 30 : 24))],
            if (artists.length > 3) ...[gap, _stamped(500, act(artists.skip(3).join('  ·  '), 20, oklchColor(0.42, 0.1, 30)))],
            gap,
            rule(),
            if (more.isNotEmpty) ...[gap, Text(more, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700))],
            if (line.isNotEmpty) ...[gap, Text(line, textAlign: TextAlign.center, style: TextStyle(color: oklchColor(0.4, 0.08, 40), fontSize: 12, height: 1.4))],
          ],
        ),
      ),
    );
  }
}

/// One card of the collection
class CollectCard {
  final String name;
  final Widget Function(double size) picture;
  final List<String> lines;
  final String? badge;

  const CollectCard({required this.name, required this.picture, required this.lines, this.badge});
}

/// The new artists as a fanned card collection, dealt one after another, the one behind the new song played most
/// turned over in front
class SceneCards extends StatelessWidget {
  final CollectCard? front;
  final List<CollectCard> back;

  const SceneCards({super.key, required this.front, required this.back});

  Widget _card(CollectCard card, {bool big = false}) {
    final ink = big ? oklchColor(0.22, 0.05, 30) : oklchColor(0.25, 0.04, 260);
    return Container(
      width: big ? 210 : 150,
      height: big ? 300 : 220,
      padding: EdgeInsets.all(big ? 10 : 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(big ? 16 : 12),
        color: big ? null : oklchColor(0.92, 0.03, 85),
        gradient: big ? LinearGradient(colors: [oklchColor(0.9, 0.1, 85), oklchColor(0.85, 0.12, 30)]) : null,
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (card.badge != null) Text(card.badge!, style: TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
          if (card.badge != null) const SizedBox(height: 6),
          sceneCover(card.picture, big ? 190 : 134, big ? 150 : 130, 8),
          const SizedBox(height: 6),
          Text(card.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: big ? 16 : 11, fontWeight: FontWeight.w800)),
          for (final line in card.lines)
            Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: big ? 12 : 10, height: 1.4)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const spots = [(10.0, -16.0), (40.0, -8.0), (160.0, 8.0), (190.0, 16.0)];
    return SceneFit(
      width: 350,
      child: SizedBox(
        height: 440,
        child: Stack(
          children: [
            for (final (i, card) in back.take(4).indexed)
              Positioned(
                left: spots[i].$1,
                top: 30,
                child: ScenePlay(
                  delay: 300 + i * 150,
                  duration: 650,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(offset: Offset(60 * (1 - t), 220 * (1 - t)), child: sceneTurned(spots[i].$2 * t, _card(card))),
                  ),
                ),
              ),
            if (front != null)
              Positioned(
                left: 70,
                top: 120,
                child: ScenePlay(
                  delay: 1100,
                  duration: 800,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0014)
                        ..rotateY((1 - t) * 100 * math.pi / 180)
                        ..translateByDouble(0.0, 30 * (1 - t), 0.0, 1.0),
                      child: _card(front!, big: true),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The day's hours as a heart monitor's line swept in from the left, its peak beating once it is drawn
class ScenePulse extends StatelessWidget {
  final List<int> hours;
  final int peak;

  const ScenePulse({super.key, required this.hours, required this.peak});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Container(
          height: 258,
          decoration: BoxDecoration(
            color: oklchColor(0.14, 0.03, 160),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: oklchColor(0.3, 0.05, 160), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 36, offset: Offset(0, 18))],
          ),
          child: ScenePlay(
            delay: 300,
            duration: 2600,
            curve: Curves.linear,
            builder: (context, t) => CustomPaint(painter: _PulsePainter(hours, peak, t)),
          ),
        ),
      );
}

class _PulsePainter extends CustomPainter {
  final List<int> hours;
  final int peak;
  final double progress;

  const _PulsePainter(this.hours, this.peak, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = oklchColor(0.3, 0.05, 160).withValues(alpha: 0.3);
    for (var x = 0.0; x < size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final most = math.max(1, hours.reduce(math.max));
    const top = 14.0;
    final path = Path();
    for (var h = 0; h < 24; h++) {
      final x = 10 + h * 14.5;
      final amp = hours[h] / most * 120;
      final points = [Offset(x, top + 150), Offset(x + 4, top + 150 - amp), Offset(x + 7, top + 150 + amp * 0.35), Offset(x + 10, top + 150)];
      for (final (i, p) in points.indexed) {
        h == 0 && i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
    }
    final shown = Path();
    for (final metric in path.computeMetrics()) {
      shown.addPath(metric.extractPath(0, metric.length * progress), Offset.zero);
    }
    final green = oklchColor(0.85, 0.18, 150);
    canvas.drawPath(
        shown,
        Paint()
          ..color = green.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawPath(
        shown,
        Paint()
          ..color = green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
    if (progress >= 1) canvas.drawCircle(Offset(14 + peak * 14.5, top + 30), 5, Paint()..color = oklchColor(0.88, 0.16, 85));
    for (final h in [0, 6, 12, 18]) {
      final label = TextPainter(
        text: TextSpan(text: h.toString().padLeft(2, '0'), style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(10 + h * 14.5, top + 200));
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.hours != hours || old.progress != progress;
}

/// The bottom of a receipt torn in teeth
class _TornClipper extends CustomClipper<Path> {
  const _TornClipper();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 10);
    final step = size.width / 20;
    for (var i = 19; i >= 0; i--) {
      path.lineTo(step * i + step / 2, size.height);
      path.lineTo(step * i, size.height - 10);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornClipper old) => false;
}

/// The music age as a till receipt printed out of a slot: the decades line by line, the median year, the oldest
/// and the age
class SceneReceipt extends StatelessWidget {
  final String shop;
  final String head;
  final List<(String, String)> lines;
  final List<(String, String)> totals;
  final String ageLabel;
  final int age;
  final String thanks;

  const SceneReceipt(
      {super.key, required this.shop, required this.head, required this.lines, required this.totals, required this.ageLabel, required this.age, required this.thanks});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.2, 0.01, 0);
    final style = TextStyle(color: ink, fontFamily: 'monospace', fontSize: 14, height: 1.7);
    Widget rule() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            for (var i = 0; i < 26; i++) Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 2), color: oklchColor(0.5, 0.01, 0))),
          ]),
        );
    Widget line((String, String) row) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(row.$1, style: style),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: Text('.' * 40, maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: style.copyWith(color: oklchColor(0.6, 0.01, 0), height: 1)),
              ),
            ),
            Text(row.$2, style: style),
          ],
        );
    final paper = sceneTurned(
      2,
      ClipPath(
        clipper: const _TornClipper(),
        child: Container(
          width: 300,
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 34),
          color: oklchColor(0.98, 0.005, 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(shop, textAlign: TextAlign.center, style: style.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(head, textAlign: TextAlign.center, style: style.copyWith(fontSize: 12)),
              rule(),
              for (final row in lines) line(row),
              rule(),
              for (final row in totals) line(row),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Text(ageLabel, style: style.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text('$age', style: style.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              rule(),
              Text(thanks, textAlign: TextAlign.center, style: style.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
    return SceneFit(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 330,
            height: 14,
            decoration: BoxDecoration(
              color: oklchColor(0.18, 0.01, 260),
              borderRadius: BorderRadius.circular(7),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 6))],
            ),
          ),
          // Coming out of the slot, line by line
          ScenePlay(
            delay: 300,
            duration: 2200,
            curve: Curves.linear,
            builder: (context, t) => ClipRect(
              child: Align(alignment: Alignment.bottomCenter, heightFactor: ((t * 22).floor() / 22).clamp(0.0, 1.0), child: paper),
            ),
          ),
        ],
      ),
    );
  }
}

/// The biggest genres as a mixing desk's channels, each fader rising to the genre's share and its lights coming on
class SceneMixer extends StatelessWidget {
  final List<(String name, int value, String text)> channels;

  const SceneMixer({super.key, required this.channels});

  @override
  Widget build(BuildContext context) {
    final loudest = math.max(1, channels.map((c) => c.$2).reduce(math.max));
    return SceneFit(
      width: 358,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: oklchColor(0.17, 0.01, 260),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: oklchColor(0.3, 0.01, 260)),
          boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 36, offset: Offset(0, 18))],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (name, value, text)) in channels.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: ScenePlay(
                  delay: 300 + i * 120,
                  duration: 1100,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => _channel(name, value / loudest, t, text, i),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _channel(String name, double level, double t, String text, int index) {
    final lit = (level * 12).round();
    final on = (lit * t.clamp(0.0, 1.0)).round();
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
      decoration: BoxDecoration(color: oklchColor(0.24, 0.01, 260), borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: oklchColor(0.32, 0.01, 260)),
            child: Transform.rotate(
              angle: (-120 + level * 240 * t.clamp(0.0, 1.0)) * math.pi / 180,
              child: Align(alignment: const Alignment(0, -0.75), child: Container(width: 2, height: 10, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 200,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var k = 11; k >= 0; k--)
                      Container(
                        width: 8,
                        height: 7,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(1),
                          color: k < on
                              ? (k >= 10 ? oklchColor(0.68, 0.2, 25) : k >= 7 ? oklchColor(0.86, 0.17, 90) : oklchColor(0.76, 0.17, 145))
                              : oklchColor(0.3, 0.01, 260),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 28,
                  height: 200,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(width: 6, decoration: BoxDecoration(color: oklchColor(0.1, 0.01, 260), borderRadius: BorderRadius.circular(3))),
                      Positioned(
                        bottom: 8 + level * 170 * t,
                        child: Container(
                          width: 28,
                          height: 16,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.9, 0.01, 260), oklchColor(0.62, 0.01, 260)]),
                            boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 3))],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          sceneTurned(
            index.isEven ? -2 : 2,
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              color: oklchColor(0.93, 0.04, 85),
              child: Text(name.replaceFirst(RegExp('^Alternative ', caseSensitive: false), 'Alt '),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: sceneHand, fontSize: 15, height: 1.05, color: oklchColor(0.25, 0.04, 40), fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
