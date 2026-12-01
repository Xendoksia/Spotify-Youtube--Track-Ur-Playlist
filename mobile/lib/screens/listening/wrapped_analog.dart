/// The summary's "analog" theme, as the desktop app's (api/wrapped_analog.py, WrappedAnalog.tsx): the song of the
/// month on a cassette, the artist on a magazine cover, the top songs on a jukebox, the top artists as record spines
/// on a shelf, the new artists as passport stamps, the hours on an equalizer, the music age on a radio dial and the
/// genres as record crates. Each comes in its own way: the reels turn and the counter runs, the cover zooms out, the
/// jukebox lights chase, the spines slide in, the stamps thump, the bars dance, the needle tunes in and the records
/// flip up.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/mood.dart';
import 'wrapped_scene.dart';

/// Keeps running while shown: [builder] gets the time in turns of [period]
class _Loop extends StatefulWidget {
  final Duration period;
  final Widget Function(BuildContext context, double t) builder;

  const _Loop({required this.period, required this.builder});

  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _run, builder: (context, _) => widget.builder(context, _run.value));
}

/// The song of the month on a cassette, its reels turning and its counter running up to the plays
class AnalogCassette extends StatelessWidget {
  final String label;
  final String side;
  final String period;
  final int counter;
  final String counterLabel;

  const AnalogCassette(
      {super.key, required this.label, required this.side, required this.period, required this.counter, required this.counterLabel});

  Widget _reel() => _Loop(
        period: const Duration(seconds: 3),
        builder: (context, t) => SizedBox.square(dimension: 60, child: CustomPaint(painter: _ReelPainter(t))),
      );

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.25, 0.05, 40);
    return SceneFit(
      width: 330,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          height: 210,
          decoration: BoxDecoration(
            color: oklchColor(0.28, 0.02, 260),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: oklchColor(0.38, 0.02, 260), width: 2),
            boxShadow: sceneShadow,
          ),
          child: Stack(
            children: [
              Positioned(
                left: 18,
                right: 18,
                top: 16,
                height: 132,
                child: Container(
                  decoration: BoxDecoration(color: oklchColor(0.93, 0.04, 85), borderRadius: BorderRadius.circular(10)),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text(side, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
                              const Spacer(),
                              Text(period, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
                            ]),
                            Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: sceneHand, fontSize: 28, height: 1, color: ink, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 8,
                        child: Center(
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(color: oklchColor(0.2, 0.02, 260), borderRadius: BorderRadius.circular(8)),
                            child: OverflowBox(
                              maxHeight: 60,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [_reel(), const SizedBox(width: 40), _reel()]),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 22,
                bottom: 22,
                child: Text(counterLabel, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w600)),
              ),
              Positioned(
                right: 22,
                bottom: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: oklchColor(0.15, 0.01, 0), borderRadius: BorderRadius.circular(6)),
                  child: ScenePlay(
                    delay: 400,
                    duration: 1400,
                    builder: (context, t) => Text((counter * t).round().toString().padLeft(3, '0'),
                        style: TextStyle(
                            color: oklchColor(0.85, 0.15, 140), fontFamily: 'monospace', fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 2.6)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReelPainter extends CustomPainter {
  final double turn;

  const _ReelPainter(this.turn);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, 30, Paint()..color = oklchColor(0.22, 0.02, 40));
    canvas.drawCircle(c, 22, Paint()..color = oklchColor(0.92, 0.01, 90));
    final spoke = Paint()
      ..color = oklchColor(0.3, 0.01, 0)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 3; k++) {
      final a = turn * 2 * math.pi + k * 2 * math.pi / 3 - math.pi / 2;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 15, spoke);
    }
    canvas.drawCircle(c, 6, Paint()..color = oklchColor(0.3, 0.01, 0));
  }

  @override
  bool shouldRepaint(_ReelPainter old) => old.turn != turn;
}

/// The artist of the month on a magazine cover, the photo slowly zooming out and the cover lines sliding in
class AnalogMagazine extends StatelessWidget {
  final Widget Function(double size) photo;
  final String issue;
  final String badge;
  final String name;
  final List<(String big, String text)> lines;
  final String foot;

  const AnalogMagazine(
      {super.key, required this.photo, required this.issue, required this.badge, required this.name, required this.lines, required this.foot});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Container(
          height: 560,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), boxShadow: sceneShadow),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ScenePlay(
                delay: 0,
                duration: 6000,
                builder: (context, t) => Transform.scale(scale: 1.25 - 0.25 * t, child: sceneCover(photo, 358, 560, 0)),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xD9000000)],
                    stops: [0, 0.28, 0.45, 1],
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                top: 14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('SONGLOG', style: TextStyle(color: Colors.white, fontSize: 46, fontWeight: FontWeight.w800, height: 1)),
                    const Spacer(),
                    Text(issue, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.3)),
                  ],
                ),
              ),
              Positioned(
                left: 18,
                top: 84,
                width: 150,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, (big, text)) in lines.indexed)
                      ScenePlay(
                        delay: 700 + i * 250,
                        duration: 600,
                        curve: Curves.easeOutBack,
                        builder: (context, t) => Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(-40 * (1 - t), 0),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(4)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (big.isNotEmpty)
                                    Text(big, style: TextStyle(color: oklchColor(0.85, 0.16, 85), fontSize: 26, fontWeight: FontWeight.w700)),
                                  Text(text, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, height: 1.25)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 20,
                child: ScenePlay(
                  delay: 1200,
                  duration: 600,
                  builder: (context, t) => Opacity(
                    opacity: t,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          color: oklchColor(0.85, 0.16, 85),
                          child: Text(badge, style: const TextStyle(color: Color(0xFF111111), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1)),
                        ),
                        const SizedBox(height: 6),
                        Text(name, style: const TextStyle(color: Colors.white, fontSize: 50, fontWeight: FontWeight.w800, height: 0.95)),
                        if (foot.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(foot, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// The top songs on a jukebox, its lights chasing, the first button pressed and glowing
class AnalogJukebox extends StatelessWidget {
  final List<({String code, String title, String artist, String plays})> rows;

  const AnalogJukebox({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.22, 0.03, 40);
    return SceneFit(
      width: 350,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 70, 16, 20),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(175), bottom: Radius.circular(24)),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.55, 0.16, 30), oklchColor(0.35, 0.12, 20)]),
          border: Border.all(color: oklchColor(0.8, 0.03, 80), width: 6),
          boxShadow: sceneShadow,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: -52,
              child: Center(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(100)),
                  child: SizedBox(
                    width: 200,
                    height: 40,
                    child: _Loop(
                      period: const Duration(milliseconds: 900),
                      builder: (context, t) => CustomPaint(painter: _LightsPainter(t)),
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                for (final (i, row) in rows.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                    child: ScenePlay(
                      delay: 300 + i * 160,
                      duration: 380,
                      builder: (context, t) => Opacity(
                        opacity: t,
                        child: _Loop(
                          period: const Duration(milliseconds: 1600),
                          builder: (context, pulse) {
                            final glow = i == 0 ? (0.5 - 0.5 * math.cos(pulse * 2 * math.pi)) : 0.0;
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                              decoration: BoxDecoration(
                                color: i == 0 ? oklchColor(0.95, 0.08, 90) : oklchColor(0.93, 0.02, 90),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: glow > 0
                                    ? [
                                        BoxShadow(color: oklchColor(0.85, 0.16, 85).withValues(alpha: glow), spreadRadius: 3),
                                        BoxShadow(color: oklchColor(0.85, 0.16, 85).withValues(alpha: 0.8 * glow), blurRadius: 26),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? oklchColor(0.6, 0.2, 25) : oklchColor(0.75, 0.02, 260)),
                                    child: Text(row.code, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w800)),
                                        Text(row.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: oklchColor(0.45, 0.03, 40), fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                  Text(row.plays, style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LightsPainter extends CustomPainter {
  final double shift;

  const _LightsPainter(this.shift);

  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = oklchColor(0.88, 0.16, 85);
    final b = Paint()..color = oklchColor(0.7, 0.18, 40);
    for (var x = -40.0 + shift * 40; x < size.width; x += 40) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 20, size.height), a);
      canvas.drawRect(Rect.fromLTWH(x + 20, 0, 20, size.height), b);
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.shift != shift;
}

/// The top artists as record spines sliding onto a shelf, as thick as their plays, the first pulled out by its photo
class AnalogShelf extends StatelessWidget {
  final Widget Function(double size) photo;
  final List<({String name, String plays, double width})> spines;

  const AnalogShelf({super.key, required this.photo, required this.spines});

  static final _tones = [
    (oklchColor(0.3, 0.02, 260), Colors.white),
    (oklchColor(0.72, 0.14, 60), oklchColor(0.2, 0.03, 60)),
    (oklchColor(0.92, 0.02, 90), oklchColor(0.25, 0.03, 260)),
    (oklchColor(0.45, 0.14, 300), Colors.white),
    (oklchColor(0.55, 0.18, 25), Colors.white),
  ];

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 350,
        child: SizedBox(
          height: 420,
          child: Stack(
            children: [
              Positioned(
                right: 6,
                top: 20,
                child: ScenePlay(
                  delay: 1200,
                  duration: 600,
                  builder: (context, t) => Opacity(
                    opacity: t,
                    child: sceneTurned(6, Container(decoration: const BoxDecoration(boxShadow: sceneShadow), child: sceneCover(photo, 150, 150, 4))),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 18,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, spine) in spines.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      ScenePlay(
                        delay: 200 + i * 140,
                        duration: 600,
                        curve: Curves.easeOutBack,
                        builder: (context, t) => Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(280 * (1 - t), 0),
                            child: i == 0
                                ? ScenePlay(
                                    delay: 1300,
                                    duration: 700,
                                    builder: (context, pull) => Transform.translate(
                                      offset: Offset(0, -34 * pull),
                                      child: sceneTurned(-4 * pull, _spine(i, spine)),
                                    ),
                                  )
                                : _spine(i, spine),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 18,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.55, 0.08, 55), oklchColor(0.4, 0.07, 50)]),
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 8))],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _spine(int i, ({String name, String plays, double width}) spine) {
    final (bg, fg) = _tones[i % _tones.length];
    final style = TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800);
    return Container(
      width: 20 + spine.width * 44,
      height: i == 0 ? 360 : 330 - i * 6.0,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: Column(
        children: [
          Text('${i + 1}', style: style),
          Expanded(
            child: RotatedBox(
              quarterTurns: 3,
              child: Center(
                child: Text(spine.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(fontSize: 13, letterSpacing: 1)),
              ),
            ),
          ),
          Text(spine.plays, style: style),
        ],
      ),
    );
  }
}

/// The new artists as stamps thumped onto a passport page one after another, the find of the period the big one
class AnalogPassport extends StatelessWidget {
  final String page;
  final List<({String name, String date, String shape, String label})> stamps;

  const AnalogPassport({super.key, required this.page, required this.stamps});

  static const _spots = [(18.0, 20.0, -8.0), (178.0, 28.0, 6.0), (24.0, 150.0, -4.0), (196.0, 150.0, 10.0), (30.0, 268.0, -12.0), (168.0, 278.0, 4.0), (70.0, 372.0, -5.0)];

  @override
  Widget build(BuildContext context) {
    final inks = [oklchColor(0.5, 0.17, 25), oklchColor(0.45, 0.13, 260), oklchColor(0.45, 0.12, 150), oklchColor(0.45, 0.14, 300)];
    final paper = oklchColor(0.93, 0.04, 85);
    return SceneFit(
      width: 340,
      child: Container(
        height: 500,
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(12), boxShadow: sceneShadow),
        child: Stack(
          children: [
            for (var y = 22.0; y < 500; y += 23) Positioned(left: 0, right: 0, top: y, child: Container(height: 1, color: oklchColor(0.88, 0.04, 85))),
            for (final (i, stamp) in stamps.indexed)
              Positioned(
                left: _spots[i % _spots.length].$1,
                top: _spots[i % _spots.length].$2,
                child: ScenePlay(
                  delay: 300 + i * 220,
                  duration: 360,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => Opacity(
                    opacity: (t * 2).clamp(0.0, 1.0) * (stamp.shape == 'big' ? 1 : 0.88),
                    child: Transform.scale(scale: 1.6 - 0.6 * t, child: sceneTurned(_spots[i % _spots.length].$3, _stamp(stamp, stamp.shape == 'big' ? oklchColor(0.5, 0.17, 40) : inks[i % 4], paper))),
                  ),
                ),
              ),
            Positioned(
              right: 14,
              bottom: 10,
              child: Text(page, style: TextStyle(color: oklchColor(0.55, 0.04, 70), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stamp(({String name, String date, String shape, String label}) stamp, Color ink, Color paper) {
    final big = stamp.shape == 'big';
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(stamp.label, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(stamp.name, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: big ? 15 : 12, fontWeight: FontWeight.w800, height: 1.15)),
        ),
        Text(stamp.date, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w700)),
      ],
    );
    if (stamp.shape == 'circle') {
      return Container(
        width: 118,
        height: 118,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink, width: 3)),
        child: Container(
          margin: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink, width: 1)),
          child: content,
        ),
      );
    }
    return Container(
      width: big ? 190 : 128,
      padding: EdgeInsets.all(big ? 4 : 8),
      decoration: BoxDecoration(border: Border.all(color: ink, width: big ? 3 : 2), borderRadius: BorderRadius.circular(big ? 10 : 6)),
      child: big
          ? Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(border: Border.all(color: ink, width: 2), borderRadius: BorderRadius.circular(7)),
              child: content,
            )
          : content,
    );
  }
}

/// The hours as an equalizer's bars growing in and then dancing, the busiest part of the day bright, its peak gold
class AnalogEqualizer extends StatelessWidget {
  final List<int> hours;
  final int peak;
  final int from;

  const AnalogEqualizer({super.key, required this.hours, required this.peak, required this.from});

  @override
  Widget build(BuildContext context) {
    final most = math.max(1, hours.reduce(math.max));
    return SceneFit(
      width: 350,
      child: Column(
        children: [
          SizedBox(
            height: 320,
            child: ScenePlay(
              delay: 0,
              duration: 1500,
              builder: (context, grow) => _Loop(
                period: const Duration(milliseconds: 1600),
                builder: (context, t) => Row(
                  children: [
                    for (var h = 0; h < 24; h++) ...[
                      if (h > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Center(
                          child: Container(
                            height: (4 + hours[h] / most * 150) *
                                ((grow * 24 - h * 0.6).clamp(0.0, 1.0)) *
                                (0.94 + 0.06 * math.cos((t + (h % 5) * 0.19) * 2 * math.pi)),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: h == peak
                                  ? oklchColor(0.86, 0.15, 85)
                                  : h >= from && h < from + 6
                                      ? Colors.white.withValues(alpha: 0.9)
                                      : Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final label in ['00', '06', '12', '18', '23']) Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12))],
          ),
        ],
      ),
    );
  }
}

/// The music age on a radio's dial: the needle tuning in to the median year, the decades as signal bars
class AnalogRadio extends StatelessWidget {
  final String display;
  final int born;
  final int first;
  final int last;
  final List<(int decade, double value)> segments;

  const AnalogRadio({super.key, required this.display, required this.born, required this.first, required this.last, required this.segments});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 350,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.52, 0.08, 50), oklchColor(0.38, 0.07, 45)]),
            boxShadow: sceneShadow,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text('SONGLOG FM', style: TextStyle(color: oklchColor(0.9, 0.04, 85), fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2.6)),
                  const Spacer(),
                  ScenePlay(
                    delay: 300,
                    duration: 900,
                    curve: Curves.linear,
                    builder: (context, t) => Opacity(
                      opacity: t >= 1 || (t * 6).floor().isOdd ? 1 : 0.15,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: oklchColor(0.16, 0.02, 140), borderRadius: BorderRadius.circular(6)),
                        child: Text(display, style: TextStyle(color: oklchColor(0.85, 0.18, 140), fontFamily: 'monospace', fontSize: 20, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 110,
                decoration: BoxDecoration(color: oklchColor(0.93, 0.05, 85), borderRadius: BorderRadius.circular(10)),
                child: ScenePlay(
                  delay: 400,
                  duration: 1800,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => CustomPaint(painter: _DialPainter(born, first, last, segments, t)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 120,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: LinearGradient(
                        colors: [for (var i = 0; i < 40; i++) i.isEven ? oklchColor(0.25, 0.03, 45) : oklchColor(0.33, 0.04, 45)],
                        stops: [for (var i = 0; i < 40; i++) i / 39],
                      ),
                    ),
                  ),
                  const Spacer(),
                  for (var k = 0; k < 2; k++) ...[
                    if (k > 0) const SizedBox(width: 14),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(center: const Alignment(-0.3, -0.3), colors: [oklchColor(0.85, 0.02, 80), oklchColor(0.55, 0.02, 70)]),
                        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  final int born;
  final int first;
  final int last;
  final List<(int, double)> segments;
  final double tune;

  const _DialPainter(this.born, this.first, this.last, this.segments, this.tune);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 338;
    double x(num year) => (24 + (year - first) / (last - first) * 290) * sx;
    final ink = oklchColor(0.3, 0.04, 60);
    for (var y = first; y <= last; y++) {
      canvas.drawLine(Offset(x(y), y % 10 == 0 ? 30 : 38), Offset(x(y), 52), Paint()
        ..color = ink
        ..strokeWidth = y % 10 == 0 ? 1.6 : 0.8);
      if (y % 10 == 0) {
        final label = TextPainter(text: TextSpan(text: '$y', style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)
          ..layout();
        label.paint(canvas, Offset(x(y) - label.width / 2, 8));
      }
    }
    final signal = Paint()..color = oklchColor(0.55, 0.15, 145);
    for (final (decade, value) in segments) {
      final bars = 1 + (value * 100 / 8).round();
      for (var k = 0; k < bars; k++) {
        canvas.drawRect(Rect.fromLTWH(x(decade + 5) - 12 + k * 5, 80 - k * 5.0, 3.5, 6 + k * 5.0), signal);
      }
    }
    final needle = x(first) + (x(born) - x(first)) * tune;
    final red = oklchColor(0.6, 0.22, 25);
    canvas.drawLine(Offset(needle, 0), Offset(needle, size.height), Paint()
      ..color = red.withValues(alpha: 0.4)
      ..strokeWidth = 7
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawLine(Offset(needle, 0), Offset(needle, size.height), Paint()
      ..color = red
      ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.tune != tune;
}

/// The genres as record crates, a divider with the genre's share in front of its artists' records flipping up
class AnalogCrates extends StatelessWidget {
  final List<({String name, String share, int value, List<Widget Function(double size)> covers})> crates;

  const AnalogCrates({super.key, required this.crates});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 350,
        child: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(
            children: [
              for (final (i, crate) in crates.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 26),
                  child: Transform.scale(
                    scale: 1 - i * 0.03,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(32, 14, 14, 12),
                          decoration: BoxDecoration(
                            color: oklchColor(0.42, 0.06, 55),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(12)),
                            border: Border(bottom: BorderSide(color: oklchColor(0.34, 0.06, 50), width: 10)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final (j, cover) in crate.covers.indexed)
                                Transform.translate(
                                  offset: Offset(-18.0 * j, 0),
                                  child: ScenePlay(
                                    delay: 300 + i * 200 + j * 90,
                                    duration: 600,
                                    curve: Curves.easeOutBack,
                                    builder: (context, t) => Opacity(
                                      opacity: t.clamp(0.0, 1.0),
                                      child: Transform(
                                        alignment: Alignment.bottomCenter,
                                        transform: Matrix4.identity()
                                          ..setEntry(3, 2, 0.0016)
                                          ..rotateX(-70 * math.pi / 180 * (1 - t)),
                                        child: sceneTurned((j - 1) * 6.0, sceneCover(cover, 64 - i * 6.0, 64 - i * 6.0, 4)),
                                      ),
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              ScenePlay(
                                delay: 600,
                                duration: 700,
                                builder: (context, t) => Container(
                                  width: crate.value * 7.0 * t,
                                  height: 8,
                                  decoration: BoxDecoration(color: oklchColor(0.86, 0.15, 85), borderRadius: BorderRadius.circular(4)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 14,
                          top: -14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(color: oklchColor(0.93, 0.04, 85), borderRadius: const BorderRadius.vertical(top: Radius.circular(6))),
                            child: Text('${crate.name} ${crate.share}',
                                style: TextStyle(color: oklchColor(0.3, 0.06, 40), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.7)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
