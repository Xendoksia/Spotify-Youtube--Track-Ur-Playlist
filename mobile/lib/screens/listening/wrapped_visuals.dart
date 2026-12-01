/// The pictures that fill the summary's slides: a wall of the month's covers, a record turning out of its sleeve,
/// a ring of the artist's share, a constellation of new artists, the top artist's race, a clock
/// of the hours, a calendar of dots and the music ID card.
///
/// They stay smooth by moving only drawings that are kept (each moving part sits in its own RepaintBoundary and is
/// only shifted or turned), and what has to be painted again (the rings, the clock) is small and short.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/genres.dart';
import '../../data/mood.dart';

/// A tilted wall of covers behind a slide, its rows gliding slowly in turns, darker in the middle so the text over
/// it stays readable
class CoverWall extends StatefulWidget {
  final List<Widget Function(double size)> covers;

  const CoverWall({super.key, required this.covers});

  @override
  State<CoverWall> createState() => _CoverWallState();
}

class _CoverWallState extends State<CoverWall> with SingleTickerProviderStateMixin {
  static const _size = 96.0;
  static const _gap = 10.0;

  late final _glide = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final covers = widget.covers;
    if (covers.isEmpty) return const SizedBox();
    const step = _size + _gap;
    // Enough rows for the tilted wall to cover however tall it is drawn, up behind the bars too
    return LayoutBuilder(builder: (context, box) {
      final rows = (box.maxHeight.isFinite ? box.maxHeight / step : 6).ceil() + 2;
      return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform.rotate(
              angle: -0.2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var row = 0; row < rows; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: _gap),
                      child: _row(row, step),
                    ),
                ],
              ),
            ),
          ),
          // Darker in the middle, where the slide's text is
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [Color(0xCC000000), Color(0x66000000)],
              ),
            ),
          ),
        ],
      ),
      );
    });
  }

  Widget _row(int row, double step) {
    final covers = widget.covers;
    // Each row starts further along the covers, so neighbouring rows do not repeat each other
    const count = 7;
    final items = [for (var i = 0; i < count * 2; i++) covers[(row * 3 + i) % covers.length]];
    final width = count * step;
    final cached = RepaintBoundary(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final cover in items) Padding(padding: const EdgeInsets.only(right: _gap), child: cover(_size)),
        ],
      ),
    );
    return SizedBox(
      width: width,
      height: _size,
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        maxWidth: double.infinity,
        child: AnimatedBuilder(
          animation: _glide,
          // Every other row glides the other way, by one set of covers per turn so that it loops without a jump
          builder: (context, child) {
            final shift = (_glide.value * (row.isEven ? 1 : -1) + row * 0.37) % 1;
            return Transform.translate(offset: Offset(-shift * width, 0), child: child);
          },
          child: cached,
        ),
      ),
    );
  }
}

/// The song's cover with its record sliding out from behind it and turning
class SpinningRecord extends StatefulWidget {
  final Widget cover;
  final Widget label;
  final double size;

  const SpinningRecord({super.key, required this.cover, required this.label, this.size = 200});

  @override
  State<SpinningRecord> createState() => _SpinningRecordState();
}

class _SpinningRecordState extends State<SpinningRecord> with TickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late final _out = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) _out.forward();
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final disc = size * 0.94;
    final reach = size * 0.36;
    final record = RepaintBoundary(
      child: SizedBox.square(
        dimension: disc,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(child: CustomPaint(painter: _GroovesPainter())),
            ClipOval(child: SizedBox.square(dimension: disc * 0.36, child: widget.label)),
            Container(
              width: disc * 0.04,
              height: disc * 0.04,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF111111)),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      width: size + reach,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          AnimatedBuilder(
            animation: _out,
            builder: (context, child) => Transform.translate(
              offset: Offset((size - disc) / 2 + reach * Curves.easeOutBack.transform(_out.value), 0),
              child: child,
            ),
            child: RotationTransition(turns: _spin, child: record),
          ),
          // The light on the record stays still while it turns
          AnimatedBuilder(
            animation: _out,
            builder: (context, child) => Transform.translate(
              offset: Offset((size - disc) / 2 + reach * Curves.easeOutBack.transform(_out.value), 0),
              child: child,
            ),
            child: IgnorePointer(
              child: SizedBox.square(dimension: disc, child: const CustomPaint(painter: _SheenPainter())),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.08),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(6, 10))],
            ),
            child: widget.cover,
          ),
        ],
      ),
    );
  }
}

class _GroovesPainter extends CustomPainter {
  const _GroovesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF0E0E10));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var r = radius * 0.4; r < radius * 0.97; r += 3.2) {
      groove.color = Colors.white.withValues(alpha: ((r * 7).round() % 3 == 0) ? 0.09 : 0.04);
      canvas.drawCircle(center, r, groove);
    }
  }

  @override
  bool shouldRepaint(_GroovesPainter old) => false;
}

class _SheenPainter extends CustomPainter {
  const _SheenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawCircle(
      rect.center,
      size.width / 2,
      Paint()
        ..shader = SweepGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.13),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.1),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0.05, 0.13, 0.22, 0.55, 0.63, 0.72],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SheenPainter old) => false;
}

/// A round photo in a ring that fills to [share] (0 to 1) once, with soft rings beating out of it
class ShareRing extends StatefulWidget {
  final Widget photo;
  final double share;
  final double size;

  const ShareRing({super.key, required this.photo, required this.share, this.size = 200});

  @override
  State<ShareRing> createState() => _ShareRingState();
}

class _ShareRingState extends State<ShareRing> with TickerProviderStateMixin {
  late final _fill = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _fill.forward();
    });
  }

  @override
  void dispose() {
    _fill.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final outer = size + 110;
    return SizedBox.square(
      dimension: outer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _BeatPainter(_beat, size / 2 + 14))),
          ),
          SizedBox.square(
            dimension: size + 28,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ArcPainter(CurvedAnimation(parent: _fill, curve: Curves.easeOutCubic), widget.share),
              ),
            ),
          ),
          RepaintBoundary(child: widget.photo),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final Animation<double> progress;
  final double share;

  _ArcPainter(this.progress, this.share) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, line..color = Colors.white.withValues(alpha: 0.18));
    final sweep = 2 * math.pi * share.clamp(0.0, 1.0) * progress.value;
    if (sweep > 0) canvas.drawArc(rect, -math.pi / 2, sweep, false, line..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.share != share;
}

class _BeatPainter extends CustomPainter {
  final Animation<double> beat;
  final double from;

  _BeatPainter(this.beat, this.from) : super(repaint: beat);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.width / 2 - from;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final offset in [0.0, 0.5]) {
      final t = (beat.value + offset) % 1;
      ring.color = Colors.white.withValues(alpha: 0.35 * (1 - t));
      canvas.drawCircle(center, from + reach * Curves.easeOut.transform(t), ring);
    }
  }

  @override
  bool shouldRepaint(_BeatPainter old) => false;
}

/// The day's 24 hours as bars round a clock, growing in once, the busiest one bright, with [center] in the middle
class HourClock extends StatefulWidget {
  final List<int> hours;
  final Widget center;
  final double size;

  const HourClock({super.key, required this.hours, required this.center, this.size = 250});

  @override
  State<HourClock> createState() => _HourClockState();
}

class _HourClockState extends State<HourClock> with SingleTickerProviderStateMixin {
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ClockPainter(_grow, widget.hours, Theme.of(context).textTheme.labelSmall!),
                ),
              ),
            ),
            widget.center,
          ],
        ),
      );
}

class _ClockPainter extends CustomPainter {
  final Animation<double> grow;
  final List<int> hours;
  final TextStyle label;

  _ClockPainter(this.grow, this.hours, this.label) : super(repaint: grow);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 18;
    final inner = outer * 0.48;
    final most = hours.fold(1, math.max);
    final peak = List.generate(24, (h) => h).reduce((a, b) => hours[b] > hours[a] ? b : a);
    final bar = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (2 * math.pi * inner / 24) * 0.62;
    canvas.drawCircle(
        center,
        inner - 6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.2));
    for (var h = 0; h < 24; h++) {
      // The bars grow one after another round the clock
      final start = h / 24 * 0.5;
      final t = Curves.easeOutCubic.transform(((grow.value - start) / 0.5).clamp(0.0, 1.0));
      final angle = -math.pi / 2 + h / 24 * 2 * math.pi + math.pi / 24;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final length = 4 + (outer - inner - 4) * hours[h] / most;
      bar.color = h == peak ? Colors.white : Colors.white.withValues(alpha: 0.4);
      canvas.drawLine(center + direction * inner, center + direction * (inner + length * t), bar);
    }
    for (final h in [0, 6, 12, 18]) {
      final angle = -math.pi / 2 + h / 24 * 2 * math.pi;
      final text = TextPainter(
        text: TextSpan(
            text: h.toString().padLeft(2, '0'), style: label.copyWith(color: Colors.white.withValues(alpha: 0.6))),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = center + Offset(math.cos(angle), math.sin(angle)) * (outer + 10);
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.hours != hours;
}

/// A calendar of dots, one per day (or per month of a year), each as big as its plays, popping in one after
/// another; [blank] empty places before the first (the weekday the month starts on), the busiest one ringed
class DotCalendar extends StatefulWidget {
  final List<int> counts;
  final int columns;
  final int blank;
  final List<String> headers;

  const DotCalendar({super.key, required this.counts, this.columns = 7, this.blank = 0, this.headers = const []});

  @override
  State<DotCalendar> createState() => _DotCalendarState();
}

class _DotCalendarState extends State<DotCalendar> with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = ((widget.blank + widget.counts.length) / widget.columns).ceil();
    const cell = 30.0;
    final muted = Colors.white.withValues(alpha: 0.6);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.headers.isNotEmpty)
          SizedBox(
            width: cell * widget.columns,
            child: Row(
              children: [
                for (final header in widget.headers)
                  SizedBox(
                    width: cell,
                    child: Text(header,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        SizedBox(
          width: cell * widget.columns,
          height: cell * rows,
          child: RepaintBoundary(
            child: CustomPaint(painter: _DotsPainter(_pop, widget.counts, widget.columns, widget.blank, cell)),
          ),
        ),
      ],
    );
  }
}

class _DotsPainter extends CustomPainter {
  final Animation<double> pop;
  final List<int> counts;
  final int columns;
  final int blank;
  final double cell;

  _DotsPainter(this.pop, this.counts, this.columns, this.blank, this.cell) : super(repaint: pop);

  @override
  void paint(Canvas canvas, Size size) {
    final most = counts.fold(1, math.max);
    final busiest = counts.indexOf(most);
    final dot = Paint();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white;
    for (var i = 0; i < counts.length; i++) {
      final place = blank + i;
      final center = Offset((place % columns + 0.5) * cell, (place ~/ columns + 0.5) * cell);
      final start = i / counts.length * 0.6;
      final t = Curves.easeOutBack.transform(((pop.value - start) / 0.4).clamp(0.0, 1.0));
      if (counts[i] == 0) {
        dot.color = Colors.white.withValues(alpha: 0.16);
        canvas.drawCircle(center, 2.5 * t, dot);
        continue;
      }
      final radius = (3.5 + 9 * math.sqrt(counts[i] / most)) * t;
      dot.color = Colors.white.withValues(alpha: 0.35 + 0.6 * counts[i] / most);
      canvas.drawCircle(center, radius, dot);
      if (i == busiest) canvas.drawCircle(center, cell / 2 - 1, ring..color = Colors.white.withValues(alpha: t));
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.counts != counts;
}


/// One place on a podium or below it
class PodiumEntry {
  final String title;
  final String subtitle;
  final String value;
  final int plays;

  /// "Tie", a word under the name and how far behind the first
  final String? badge;
  final String? note;
  final String? gap;
  final Widget Function(double size) picture;
  final VoidCallback onTap;

  const PodiumEntry({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.plays,
    required this.picture,
    required this.onTap,
    this.badge,
    this.note,
    this.gap,
  });
}

/// A pill under a name on the podium: the tie badge in gold, the artist's word in white
Widget _pill(String text, {bool gold = false}) => Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: gold ? oklchColor(0.86, 0.15, 85) : Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(gold ? text.toUpperCase() : text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: gold ? oklchColor(0.3, 0.08, 75) : Colors.white,
              fontSize: gold ? 10 : 11,
              fontWeight: gold ? FontWeight.w800 : FontWeight.w500)),
    );

/// The crown over the first place
class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 34;
    final sy = size.height / 24;
    final path = Path()
      ..moveTo(3 * sx, 20 * sy)
      ..lineTo(5 * sx, 6 * sy)
      ..lineTo(12 * sx, 13 * sy)
      ..lineTo(17 * sx, 3 * sy)
      ..lineTo(22 * sx, 13 * sy)
      ..lineTo(29 * sx, 6 * sy)
      ..lineTo(31 * sx, 20 * sy)
      ..close();
    canvas.drawPath(path, Paint()..color = oklchColor(0.86, 0.15, 85));
    canvas.drawPath(
        path,
        Paint()
          ..color = oklchColor(0.7, 0.14, 75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

/// The top three on steps as high as their plays, the first in the middle with a crown, rising one after another
/// from the third; the fourth and fifth come in below with a bar of their plays
class Podium extends StatefulWidget {
  final List<PodiumEntry> entries;

  const Podium({super.key, required this.entries});

  @override
  State<Podium> createState() => _PodiumState();
}

class _PodiumState extends State<Podium> with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..forward();

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  Animation<double> _part(double start, double end, Curve curve) =>
      CurvedAnimation(parent: _rise, curve: Interval(start, end, curve: curve));

  Widget _step(BuildContext context, int rank) {
    final entry = widget.entries[rank];
    final first = rank == 0;
    // The third rises first and the first last
    final start = const [0.3, 0.15, 0.0][rank];
    final size = first ? 112.0 : 82.0;
    final most = math.max(1, widget.entries.first.plays);
    final height = 46 + 96 * entry.plays / most;
    final muted = Colors.white.withValues(alpha: 0.72);
    return Expanded(
      child: GestureDetector(
        onTap: entry.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _part(start + 0.25, start + 0.5, Curves.easeOut),
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -0.6), end: Offset.zero)
                    .animate(_part(start + 0.25, start + 0.6, Curves.easeOutBack)),
                child: Column(
                  children: [
                    if (first)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: CustomPaint(size: Size(34, 24), painter: _CrownPainter()),
                      ),
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          if (first) BoxShadow(color: Colors.white.withValues(alpha: 0.35), blurRadius: 28),
                        ],
                      ),
                      child: RepaintBoundary(child: entry.picture(size)),
                    ),
                    const SizedBox(height: 8),
                    Text(entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: first ? 15 : 13, height: 1.15)),
                    if (entry.subtitle.isNotEmpty)
                      Text(entry.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted, fontSize: 12)),
                    if (entry.badge != null) _pill(entry.badge!, gold: true),
                    if (entry.note != null && entry.note!.isNotEmpty) _pill(entry.note!),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            ScaleTransition(
              alignment: Alignment.bottomCenter,
              scale: _part(start, start + 0.45, Curves.easeOutCubic),
              child: Container(
                height: height,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  border: Border.all(color: Colors.white.withValues(alpha: first ? 0.55 : 0.3)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: first ? 0.34 : 0.2),
                      Colors.white.withValues(alpha: 0.04),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${rank + 1}',
                        style: TextStyle(fontSize: first ? 40 : 30, fontWeight: FontWeight.w800, height: 1)),
                    Text(entry.value, style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                    if (entry.gap != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(entry.gap!,
                            style: TextStyle(color: oklchColor(0.88, 0.12, 80), fontSize: 11, fontWeight: FontWeight.w700)),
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

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final muted = Colors.white.withValues(alpha: 0.72);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (entries.length > 1) _step(context, 1) else const Spacer(),
            _step(context, 0),
            if (entries.length > 2) _step(context, 2) else const Spacer(),
          ],
        ),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.3)),
        const SizedBox(height: 12),
        for (var rank = 3; rank < entries.length; rank++)
          FadeTransition(
            opacity: _part(0.65 + (rank - 3) * 0.1, 0.9 + (rank - 3) * 0.1, Curves.easeOut),
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
                  .animate(_part(0.65 + (rank - 3) * 0.1, 0.95 + (rank - 3) * 0.05, Curves.easeOutCubic)),
              child: InkWell(
                onTap: entries[rank].onTap,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${rank + 1}', style: TextStyle(color: muted, fontWeight: FontWeight.w800)),
                      ),
                      entries[rank].picture(42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entries[rank].title,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            if ((entries[rank].note ?? '').isNotEmpty || entries[rank].subtitle.isNotEmpty)
                              Text((entries[rank].note ?? '').isNotEmpty ? entries[rank].note! : entries[rank].subtitle,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 12)),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: entries[rank].plays / math.max(1, entries.first.plays),
                                minHeight: 4,
                                color: Colors.white,
                                backgroundColor: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (entries[rank].badge != null) ...[_pill(entries[rank].badge!, gold: true), const SizedBox(width: 8)],
                      Text(entries[rank].value, style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A number from 0 to 1 that looks random but is the same for the same [i] and [seed], on the phone and the
/// desktop alike
double _noise(int i, int seed) {
  final v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// A ring drawn in the manner of a genre family round its middle: sharp spikes for metal, thick bars for rock,
/// stepped bars for electronic music, bouncing dots for pop, soft waves for jazz and calm music, an eight pointed
/// star for Turkish music
class _SigilPainter extends CustomPainter {
  final String family;

  const _SigilPainter(this.family);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final inner = size.width * 0.37;
    final reach = size.width * 0.12;
    final white = Paint()..color = Colors.white;
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Offset at(double angle, double radius) => c + Offset(math.cos(angle), math.sin(angle)) * radius;
    final seed = family.length;
    switch (family) {
      case 'metal':
        // Jagged spikes of every length
        const count = 44;
        final path = Path();
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          final half = math.pi / count * 0.8;
          final tip = inner + reach * (0.35 + 0.65 * _noise(i, seed));
          path
            ..moveTo(at(a - half, inner).dx, at(a - half, inner).dy)
            ..lineTo(at(a, tip).dx, at(a, tip).dy)
            ..lineTo(at(a + half, inner).dx, at(a + half, inner).dy)
            ..close();
        }
        canvas.drawPath(path, white);
      case 'rock':
        const count = 26;
        line.strokeWidth = size.width * 0.03;
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          canvas.drawLine(at(a, inner + 3), at(a, inner + 3 + reach * (0.3 + 0.7 * _noise(i, seed))), line);
        }
      case 'electronic':
        // Bars that climb in steps, with a dotted ring inside
        const count = 36;
        line
          ..strokeWidth = size.width * 0.022
          ..strokeCap = StrokeCap.butt;
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          final steps = 1 + (_noise(i, seed) * 4).floor();
          canvas.drawLine(at(a, inner + 4), at(a, inner + 4 + reach * steps / 4), line);
        }
        for (var i = 0; i < 72; i++) {
          canvas.drawCircle(at(i / 72 * 2 * math.pi, inner - 1), 1, white);
        }
      case 'hiphop':
        const count = 14;
        line.strokeWidth = size.width * 0.06;
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          canvas.drawLine(at(a, inner + 6), at(a, inner + 6 + reach * (0.2 + 0.5 * _noise(i, seed))), line);
        }
        line.strokeWidth = 2;
        canvas.drawCircle(c, inner + 1, line);
        canvas.drawCircle(c, inner + reach + 8, line..color = Colors.white.withValues(alpha: 0.5));
      case 'pop':
        const count = 20;
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          final r = size.width * (0.015 + 0.03 * _noise(i, seed));
          canvas.drawCircle(at(a, inner + reach * 0.55 + 6 * math.sin(i * 1.7)), r, white);
        }
      case 'jazz' || 'calm' || 'latin':
        // Waves round the ring, softer for calm music
        final waves = family == 'calm' ? 6 : family == 'latin' ? 14 : 9;
        for (final (k, alpha) in [(0, 1.0), (1, 0.45)]) {
          final path = Path();
          for (var s = 0; s <= 240; s++) {
            final a = s / 240 * 2 * math.pi;
            final r = inner + reach * (0.45 + 0.35 * math.sin(a * waves + k * 1.2)) + k * 6;
            final p = at(a, r);
            s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(
              path,
              line
                ..strokeWidth = 2.5
                ..color = Colors.white.withValues(alpha: alpha));
        }
      case 'turkish':
        // An eight pointed star of two squares, with a ring of small dots
        line.strokeWidth = 2.5;
        for (final turn in [0.0, math.pi / 4]) {
          final path = Path();
          for (var i = 0; i < 4; i++) {
            final p = at(turn + i * math.pi / 2, inner + reach * 0.95);
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path..close(), line);
        }
        for (var i = 0; i < 32; i++) {
          canvas.drawCircle(at(i / 32 * 2 * math.pi, inner + reach + 6), 1.6, white);
        }
      case 'folk':
        const count = 12;
        for (var i = 0; i < count; i++) {
          final a = i / count * 2 * math.pi;
          canvas.save();
          canvas.translate(at(a, inner + reach * 0.55).dx, at(a, inner + reach * 0.55).dy);
          canvas.rotate(a);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: reach * 0.95, height: reach * 0.38), white);
          canvas.restore();
        }
      default:
        // The grooves of a record
        line.strokeWidth = 1.5;
        for (var k = 0; k < 5; k++) {
          canvas.drawCircle(c, inner + 4 + k * reach / 5, line..color = Colors.white.withValues(alpha: 1 - k * 0.17));
        }
    }
  }

  @override
  bool shouldRepaint(_SigilPainter old) => old.family != family;
}

/// A genre's sigil round [child] (its top artist's photo), turning slowly and beating, faster for heavier music;
/// still when [still]
class GenreSigil extends StatefulWidget {
  final String family;
  final double size;
  final Widget? child;
  final bool still;

  const GenreSigil({super.key, required this.family, this.size = 200, this.child, this.still = false});

  @override
  State<GenreSigil> createState() => _GenreSigilState();
}

class _GenreSigilState extends State<GenreSigil> with TickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 40));
  late final _beat = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: switch (widget.family) {
        'metal' => 520,
        'electronic' || 'hiphop' => 700,
        'rock' || 'pop' || 'latin' => 900,
        _ => 1800,
      }));

  @override
  void initState() {
    super.initState();
    if (!widget.still) {
      _turn.repeat();
      _beat.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final ring = RepaintBoundary(
      child: SizedBox.square(dimension: size, child: CustomPaint(painter: _SigilPainter(widget.family))),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.still)
            ring
          else
            ScaleTransition(
              scale: Tween(begin: 1.0, end: 1.05).animate(CurvedAnimation(parent: _beat, curve: Curves.easeInOut)),
              child: RotationTransition(turns: _turn, child: ring),
            ),
          if (widget.child != null) ClipOval(child: SizedBox.square(dimension: size * 0.66, child: widget.child)),
        ],
      ),
    );
  }
}

/// The biggest genre in the spotlight: its sigil round its top artist, its name, its other artists, a word to its
/// listener, and the next genres below it with bars that fill once
class GenreSpotlight extends StatefulWidget {
  final String name;
  final String share;
  final String message;
  final List<Widget Function(double size)> photos;

  /// The next genres: name, share in percent and its text
  final List<(String, int, String)> others;

  const GenreSpotlight(
      {super.key,
      required this.name,
      required this.share,
      required this.message,
      required this.photos,
      required this.others});

  @override
  State<GenreSpotlight> createState() => _GenreSpotlightState();
}

class _GenreSpotlightState extends State<GenreSpotlight> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Animation<double> _part(double start, double end, Curve curve) =>
      CurvedAnimation(parent: _in, curve: Interval(start.clamp(0.0, 1.0), end.clamp(0.0, 1.0), curve: curve));

  @override
  Widget build(BuildContext context) {
    final muted = Colors.white.withValues(alpha: 0.72);
    final photos = widget.photos;
    final rest = photos.skip(1).take(3).toList();
    const photo = 48.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ScaleTransition(
          scale: _part(0, 0.45, Curves.elasticOut),
          child: GenreSigil(
            family: genreFamily(widget.name),
            size: 210,
            child: photos.isEmpty ? null : photos.first(139),
          ),
        ),
        const SizedBox(height: 10),
        FadeTransition(
          opacity: _part(0.15, 0.45, Curves.easeOut),
          child: Text(widget.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, height: 1.05)),
        ),
        FadeTransition(
          opacity: _part(0.2, 0.5, Curves.easeOut),
          child: Text(widget.share, style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 15)),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 12),
          // Its other artists side by side, overlapping a little, coming in one after another
          SizedBox(
            height: photo,
            width: photo + (rest.length - 1) * (photo - 12),
            child: Stack(
              children: [
                for (final (index, picture) in rest.indexed)
                  Positioned(
                    left: index * (photo - 12),
                    child: ScaleTransition(
                      scale: _part(0.3 + index * 0.08, 0.6 + index * 0.08, Curves.easeOutBack),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.85)),
                        child: picture(photo - 4),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        FadeTransition(
          opacity: _part(0.45, 0.7, Curves.easeOut),
          child: SlideTransition(
            position:
                Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(_part(0.45, 0.75, Curves.easeOutCubic)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: Text('“${widget.message}”',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic)),
            ),
          ),
        ),
        const SizedBox(height: 18),
        for (final (index, (name, percent, text)) in widget.others.indexed)
          FadeTransition(
            opacity: _part(0.6 + index * 0.1, 0.85 + index * 0.1, Curves.easeOut),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  GenreSigil(family: genreFamily(name), size: 34, still: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            Text(text, style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        // The bar fills once (a small repaint, only while it grows)
                        Container(
                          height: 6,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(3)),
                          alignment: Alignment.centerLeft,
                          child: AnimatedBuilder(
                            animation: _in,
                            builder: (context, _) => FractionallySizedBox(
                              widthFactor: (percent / 100).clamp(0.0, 1.0) *
                                  Curves.easeOutCubic
                                      .transform(((_in.value - 0.65 - index * 0.1) / 0.3).clamp(0.0, 1.0)),
                              child: const ColoredBox(color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One new artist of the constellation: its photo, the day it was met, and whether it is the bright one (the artist
/// of the slide's song)
class ConstellationStar {
  final Widget Function(double size) picture;
  final String date;
  final bool bright;

  const ConstellationStar({required this.picture, required this.date, this.bright = false});
}

/// The new artists as stars joined by a dotted path in the order they were met, each with its day, popping up one
/// after another and then floating, as the desktop app's Constellation
class ConstellationBubbles extends StatefulWidget {
  final List<ConstellationStar> stars;
  final double height;

  const ConstellationBubbles({super.key, required this.stars, this.height = 330});

  @override
  State<ConstellationBubbles> createState() => _ConstellationBubblesState();
}

class _ConstellationBubblesState extends State<ConstellationBubbles> with TickerProviderStateMixin {
  /// Where each star sits, as shares of the box, in the order the artists were met (the desktop app's STAR_SPOTS)
  static const spots = [
    (0.18, 0.17), (0.5, 0.12), (0.82, 0.21), (0.74, 0.52), (0.38, 0.5), (0.18, 0.8), (0.6, 0.83),
  ];

  late final _float = AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();

  @override
  void dispose() {
    _float.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stars = widget.stars.take(spots.length).toList();
    final height = widget.height;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final centers = [for (var i = 0; i < stars.length; i++) Offset(width * spots[i].$1, height * spots[i].$2)];
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: _pop, curve: const Interval(0, 0.5)),
                  child: CustomPaint(painter: _ConstellationPainter(centers)),
                ),
              ),
              for (final (index, star) in stars.indexed)
                Builder(builder: (context) {
                  final size = star.bright ? 88.0 : 56.0;
                  final start = (index * 0.08).clamp(0.0, 0.6);
                  final pop = CurvedAnimation(
                      parent: _pop, curve: Interval(start, (start + 0.4).clamp(0.0, 1.0), curve: Curves.elasticOut));
                  return Positioned(
                    left: centers[index].dx - 50,
                    top: centers[index].dy - size / 2,
                    width: 100,
                    child: AnimatedBuilder(
                      animation: _float,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, 5 * math.sin(2 * math.pi * _float.value + index * 1.3)),
                        child: child,
                      ),
                      child: ScaleTransition(
                        scale: pop,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RepaintBoundary(
                              child: Container(
                                padding: EdgeInsets.all(star.bright ? 3.5 : 2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: star.bright ? 1 : 0.6),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6)),
                                  ],
                                ),
                                child: star.picture(size - (star.bright ? 7 : 4)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(star.date,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

/// The dotted path between the stars and the faint dots of the sky behind
class _ConstellationPainter extends CustomPainter {
  /// The sky's dots, as shares of the box, and their radius (the desktop app's SKY_DOTS)
  static const _sky = [
    (0.04, 0.04, 1.4), (0.94, 0.06, 1.2), (0.9, 0.36, 1.6), (0.03, 0.36, 1.0), (0.56, 0.3, 1.2), (0.97, 0.72, 1.4),
    (0.47, 0.97, 1.2), (0.06, 0.98, 1.6), (0.7, 0.66, 1.0), (0.32, 0.3, 1.0), (0.9, 0.97, 1.0), (0.26, 0.64, 1.1),
  ];

  final List<Offset> centers;

  _ConstellationPainter(this.centers);

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (final (x, y, r) in _sky) {
      canvas.drawCircle(Offset(size.width * x, size.height * y), r, dot);
    }
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    // Dashes of 2 with gaps of 6 along each leg
    for (var i = 1; i < centers.length; i++) {
      final from = centers[i - 1];
      final leg = centers[i] - from;
      final length = leg.distance;
      final step = leg / length;
      for (var at = 0.0; at < length; at += 8) {
        canvas.drawLine(from + step * at, from + step * math.min(at + 2, length), line);
      }
    }
  }

  @override
  bool shouldRepaint(_ConstellationPainter old) => old.centers != centers;
}

/// The top artist's running total against the runner-up's over the month, drawn in once, the finish on the right,
/// as the desktop app's Race
class RaceChart extends StatefulWidget {
  final String title;
  final List<int> top;
  final List<int> runner;
  final String start;
  final String end;
  final String topLabel;
  final String runnerLabel;

  const RaceChart({
    super.key,
    required this.title,
    required this.top,
    required this.runner,
    required this.start,
    required this.end,
    required this.topLabel,
    required this.runnerLabel,
  });

  /// The runner-up's line
  static final runnerColor = oklchColor(0.8, 0.12, 75);

  @override
  State<RaceChart> createState() => _RaceChartState();
}

class _RaceChartState extends State<RaceChart> with SingleTickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _draw.forward();
    });
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  Widget _key(Color color, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 14, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final muted = Colors.white.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          SizedBox(
            height: 118,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RacePainter(CurvedAnimation(parent: _draw, curve: Curves.easeOutCubic), widget.top,
                    widget.runner, RaceChart.runnerColor),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.start, style: TextStyle(color: muted, fontSize: 12)),
              Text(widget.end, style: TextStyle(color: muted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(child: _key(Colors.white, widget.topLabel)),
              const SizedBox(width: 16),
              Flexible(child: _key(RaceChart.runnerColor, widget.runnerLabel)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RacePainter extends CustomPainter {
  final Animation<double> progress;
  final List<int> top;
  final List<int> runner;
  final Color runnerColor;

  _RacePainter(this.progress, this.top, this.runner, this.runnerColor) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final most = math.max(1, [...top, ...runner].reduce(math.max));
    final last = math.max(1, top.length - 1);
    final finish = size.width - 8;
    Offset at(int index, int value) =>
        Offset(index / last * finish, size.height - 3 - value / most * (size.height - 12));
    canvas.drawLine(Offset(0, size.height - 0.5), Offset(size.width, size.height - 0.5),
        Paint()..color = Colors.white.withValues(alpha: 0.25));
    final finishLine = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 7) {
      canvas.drawLine(Offset(finish, y), Offset(finish, math.min(y + 3, size.height)), finishLine);
    }
    void draw(List<int> values, Color color, double width, double dot) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final point = at(i, values[i]);
        i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
      }
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      for (final metric in path.computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * progress.value), paint);
      }
      if (progress.value == 1) canvas.drawCircle(at(values.length - 1, values.last), dot, Paint()..color = color);
    }

    draw(runner, runnerColor, 3, 4.5);
    draw(top, Colors.white, 3.5, 5.5);
  }

  @override
  bool shouldRepaint(_RacePainter old) => old.top != top || old.runner != runner;
}

/// One decade on the music ID card's strip
class IdSegment {
  final String label;
  final String share;

  /// Of the plays whose year is known, 0 to 1
  final double value;
  final bool top;

  const IdSegment(this.label, this.share, this.value, this.top);
}

/// The period's music age as an ID card, a little askew, the oldest song's cover as its photo, as the desktop
/// app's IdCard
class MusicIdCard extends StatelessWidget {
  final Widget Function(double width, double height) photo;
  final String period;
  final String ageLabel;
  final int age;
  final String bornLabel;
  final int born;
  final String decadeLabel;
  final String decade;
  final List<IdSegment> segments;
  final String code;

  const MusicIdCard({
    super.key,
    required this.photo,
    required this.period,
    required this.ageLabel,
    required this.age,
    required this.bornLabel,
    required this.born,
    required this.decadeLabel,
    required this.decade,
    required this.segments,
    required this.code,
  });

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.25, 0.04, 60);
    final faint = oklchColor(0.42, 0.05, 60);
    final strong = oklchColor(0.45, 0.13, 35);
    final tones = [oklchColor(0.6, 0.08, 60), oklchColor(0.72, 0.1, 70), oklchColor(0.82, 0.08, 85), oklchColor(0.55, 0.06, 90)];
    Widget field(String label, String value, double size) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: faint, fontSize: 11)),
            Text(value,
                style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w700, height: 1.1,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        );
    return Transform.rotate(
      angle: -3 * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        decoration: BoxDecoration(
          color: oklchColor(0.95, 0.03, 85),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 44, offset: Offset(0, 22))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('SONGLOG',
                    style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1)),
                const Spacer(),
                Text(period, style: TextStyle(color: faint, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: oklchColor(0.82, 0.04, 80)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      0.86, 0.11, 0.03, 0, 0, //
                      0.06, 0.91, 0.03, 0, 0, //
                      0.06, 0.11, 0.83, 0, 0, //
                      0, 0, 0, 1, 0,
                    ]),
                    child: photo(92, 112),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: field(ageLabel, '$age', 34)),
                          Expanded(child: field(bornLabel, '$born', 22)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      field(decadeLabel, decade, 18),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    for (final (index, segment) in segments.indexed) ...[
                      if (index > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: math.max(1, (segment.value * 1000).round()),
                        child: ColoredBox(color: segment.top ? strong : tones[index % tones.length]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 2,
              children: [
                for (final segment in segments)
                  Text('${segment.label} ${segment.share}',
                      style: TextStyle(
                          color: segment.top ? oklchColor(0.35, 0.11, 35) : faint,
                          fontSize: 12,
                          fontWeight: segment.top ? FontWeight.w700 : FontWeight.w400)),
              ],
            ),
            const SizedBox(height: 12),
            Text(code,
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: TextStyle(
                    color: oklchColor(0.5, 0.04, 60), fontSize: 11, letterSpacing: 1, fontFamily: 'monospace')),
          ],
        ),
      ),
    );
  }
}
