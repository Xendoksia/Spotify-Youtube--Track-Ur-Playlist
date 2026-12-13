/// The Space opera layout (canvas "destan temaları", Uzay operası), as the desktop app's layouts/uzay.css and
/// uzay.tsx: the opening of a space saga. The period's summary crawls away in yellow into the stars after a jump to
/// light speed, panels carry targeting brackets in the page's color, the number one song floats over a hologram
/// projector and the artist is a ringed planet, bars are blades of light in each row's colors, the days a dark
/// targeting display and the hours a radar scope locked on the busiest hour. In the dark the page is space, in the
/// light a white ship's corridor with the crawl seen through a window.
///
/// Everything heavy is drawn once: the ground as a picture the screen caches, the glows as faint wider shapes
/// without any blur, the crawl's box alone repainting while it moves.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const crawlFont = 'NewsCycle';
const techFont = 'Oxanium';

/// The crawl's yellow and the hologram's blue on the screens, the same in both themes
const crawlYellow = Color(0xFFF0CF3A);
const screenBlack = Color(0xFF03050A);
const screenText = Color(0xFFE2EEFB);
const screenMuted = Color(0xFF8EA2B9);
const _screenLine = Color(0x298FD8FF);
const _voidColor = Color(0xFF04060B);

/// The layout's colors, given to the pages it dresses as a theme extension
class UzayColors extends ThemeExtension<UzayColors> {
  final bool dark;
  final Color steel;
  final Color steel2;
  final Color text;
  final Color muted;
  final Color border;
  final Color grid;
  final Color holo;
  final Color added;
  final Color removed;

  /// The page's color on the brackets, the lights and the period key, and brighter on the dark screens
  final Color bracket;
  final Color screenMood;
  final Color rank;

  const UzayColors({
    required this.dark,
    required this.steel,
    required this.steel2,
    required this.text,
    required this.muted,
    required this.border,
    required this.grid,
    required this.holo,
    required this.added,
    required this.removed,
    required this.bracket,
    required this.screenMood,
    required this.rank,
  });

  /// The colors made so far, by the page's hue in steps, so a cover of nearly the same color keeps the same theme
  static final _made = <String, UzayColors>{};

  factory UzayColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 230) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) * 1.1 + 0.03) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return UzayColors(
        dark: dark,
        steel: dark ? const Color(0xFF0D121A) : const Color(0xFFF8F9FB),
        steel2: dark ? const Color(0xFF151B25) : Colors.white,
        text: dark ? const Color(0xFFE6EDF6) : const Color(0xFF18202A),
        muted: dark ? const Color(0xFF8E9CB0) : const Color(0xFF566273),
        border: dark ? const Color(0x3396CDFF) : const Color(0xFFC4CCD6),
        grid: dark ? const Color(0x2496CDFF) : const Color(0xFFD1D7DF),
        holo: dark ? const Color(0xFF8FD8FF) : const Color(0xFF1C78B8),
        added: dark ? const Color(0xFF5FE08F) : const Color(0xFF1B8547),
        removed: dark ? const Color(0xFFFF6B5E) : const Color(0xFFC23A2C),
        bracket: dark ? oklchColor(0.8, c, h) : oklchColor(0.52, c, h),
        screenMood: oklchColor(0.8, c, h),
        rank: dark ? crawlYellow : oklchColor(0.55, 0.12, 80),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static UzayColors? of(BuildContext context) => Theme.of(context).extension<UzayColors>();

  @override
  UzayColors copyWith() => this;

  @override
  UzayColors lerp(UzayColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: steel panels, the crawl's letters
ThemeData uzayTheme(ThemeData base, UzayColors s) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: crawlFont, bodyColor: s.text, displayColor: s.text),
    colorScheme: base.colorScheme.copyWith(onSurface: s.text, surfaceContainer: s.steel),
    cardTheme: base.cardTheme.copyWith(
      color: s.steel,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3), side: BorderSide(color: s.border)),
    ),
    extensions: [
      Palette(
        muted: s.muted,
        border: s.grid,
        chart: s.bracket,
        added: s.added,
        removed: s.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: s.muted,
      ),
      s,
    ],
  );
}

/// The page in the layout: space with a nebula in the page's color, or the corridor's wall panels
class UzayPage extends StatelessWidget {
  final UzayColors colors;
  final Widget child;

  const UzayPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : uzayTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: kept as a picture the screen caches
    return CustomPaint(
      painter: _GroundPainter(colors),
      isComplex: true,
      willChange: false,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: crawlFont, color: colors.text), child: child),
      ),
    );
  }
}

/// Stars in a box, the same every time
List<(Offset, double, double, Color)> _stars(Size size, int seed, double per) {
  final random = math.Random(seed);
  return [
    for (var k = 0; k < size.width * size.height / per; k++)
      () {
        final tint = random.nextDouble();
        return (
          Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
          random.nextDouble() < 0.07 ? 1.2 + random.nextDouble() * 0.7 : 0.4 + random.nextDouble() * 0.6,
          0.3 + random.nextDouble() * 0.7,
          tint < 0.08 ? const Color(0xFFFFE8BA) : tint < 0.18 ? const Color(0xFFBADCFF) : const Color(0xFFECF3FF),
        );
      }(),
  ];
}

class _GroundPainter extends CustomPainter {
  final UzayColors s;

  _GroundPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (!s.dark) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [Color(0xFFEEF1F4), Color(0xFFE0E5EA)],
            stops: [0, math.min(1, 720 / math.max(1, size.height))],
          ).createShader(rect),
      );
      final seam = Paint()..color = const Color(0x4D8C98A8);
      for (var x = 239.0; x < size.width; x += 240) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), seam);
      }
      for (var y = 179.0; y < size.height; y += 180) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), seam);
      }
      return;
    }
    canvas.drawRect(rect, Paint()..color = _voidColor);
    final nebula = Rect.fromCircle(center: Offset(size.width * 0.88, 0), radius: math.max(size.width, 420));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [s.bracket.withValues(alpha: 0.22), s.bracket.withValues(alpha: 0)],
          stops: const [0, 0.7],
        ).createShader(nebula),
    );
    final dot = Paint();
    for (final (at, r, a, color) in _stars(size, 17, 2400)) {
      canvas.drawCircle(at, r, dot..color = color.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.s != s;
}

/// The crawl's and the screens' letters
TextStyle tech({double size = 12, Color? color, FontWeight weight = FontWeight.w600, double spacing = 0}) =>
    TextStyle(fontFamily: techFont, fontSize: size, fontWeight: weight, color: color, letterSpacing: size * spacing);

/// Capitals in the crawl's letters, spaced out, for labels and titles
TextStyle caps({double size = 10.5, Color? color, double spacing = 0.16}) => TextStyle(
  fontFamily: crawlFont,
  fontSize: size,
  fontWeight: FontWeight.w700,
  letterSpacing: size * spacing,
  color: color,
);

/// Targeting brackets in the four corners of a panel, [inset] in from its edge
class Brackets extends CustomPainter {
  final Color color;
  final double inset;
  final double length;

  Brackets(this.color, {this.inset = 4, this.length = 9});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final l = inset, t = inset, r = size.width - inset, b = size.height - inset;
    const w = 1.5;
    for (final (x, y, dx, dy) in [(l, t, 1.0, 1.0), (r, t, -1.0, 1.0), (l, b, 1.0, -1.0), (r, b, -1.0, -1.0)]) {
      canvas.drawRect(Rect.fromPoints(Offset(x, y), Offset(x + dx * length, y + dy * w)), paint);
      canvas.drawRect(Rect.fromPoints(Offset(x, y), Offset(x + dx * w, y + dy * length)), paint);
    }
  }

  @override
  bool shouldRepaint(Brackets old) => old.color != color;
}

/// A console panel: steel edged in a thin line, brackets in its corners
class UzayPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const UzayPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    return CustomPaint(
      foregroundPainter: Brackets(s.bracket),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: s.steel,
          gradient: s.dark
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(s.steel, Colors.white, 0.035)!, s.steel],
                  stops: const [0, 0.46],
                )
              : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, s.steel], stops: const [0, 0.6]),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: s.border),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A card: a console panel, its title in spaced capitals trailing off into a line
class UzaySection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const UzaySection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    return UzayPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                flex: 5,
                child: Text(title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: caps(size: 11.5, color: s.holo, spacing: 0.18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [s.holo.withValues(alpha: 0.55), s.holo.withValues(alpha: 0)])),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Ten console lights, as many lit as the period reaches of the previous one, the last in yellow past it
class ConsoleLights extends StatelessWidget {
  final double share;

  const ConsoleLights({super.key, required this.share});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    final lit = (share * 10).round().clamp(0, 10);
    return Padding(
      padding: const EdgeInsets.only(top: 7, bottom: 5),
      child: Row(
        children: [
          for (var k = 0; k < 10; k++) ...[
            if (k > 0) const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: k >= lit
                      ? s.text.withValues(alpha: 0.13)
                      : share > 1 && k == 9
                      ? crawlYellow
                      : s.bracket,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A share as a blade of light from a small hilt: a white core and a glow in [colors], drawn without blur
class BladeBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const BladeBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    return SizedBox(
      height: 12,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _BladePainter(share, colors, s.dark)),
      ),
    );
  }
}

class _BladePainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final bool dark;

  _BladePainter(this.share, this.colors, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const hilt = 15.0;
    final end = hilt + (size.width - hilt) * share.clamp(0.0, 1.0);
    if (end > hilt + 0.5) {
      RRect blade(double grow) => RRect.fromRectAndCorners(
        Rect.fromLTRB(hilt, y - 2 - grow, end + grow, y + 2 + grow),
        topRight: Radius.circular(3 + grow),
        bottomRight: Radius.circular(3 + grow),
      );
      final color = colors.$1;
      // The glow as two faint wider blades under it
      canvas.drawRRect(blade(3.5), Paint()..color = color.withValues(alpha: dark ? 0.16 : 0.12));
      canvas.drawRRect(blade(1.5), Paint()..color = color.withValues(alpha: dark ? 0.5 : 0.35));
      canvas.drawRRect(
        blade(0),
        Paint()
          ..color = dark ? Color.lerp(Colors.white, colors.$2, 0.12)! : Color.lerp(Colors.white, color, 0.3)!,
      );
      if (!dark) {
        canvas.drawRRect(
          blade(0),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
    // The hilt: a short metal grip with ridges and a dark collar
    final grip = Rect.fromLTWH(0, y - 4.5, hilt, 9);
    canvas.drawRRect(
      RRect.fromRectAndRadius(grip, const Radius.circular(1.5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEEF2F6), Color(0xFFA3ACB8), Color(0xFF59616C)],
          stops: [0, 0.45, 1],
        ).createShader(grip),
    );
    final ridge = Paint()..color = const Color(0xFF4F5762);
    for (var x = 2.0; x < 10; x += 2.6) {
      canvas.drawRect(Rect.fromLTWH(x, y - 4.5, 1.2, 9), ridge);
    }
    canvas.drawRect(Rect.fromLTWH(11, y - 4.5, 1.5, 9), Paint()..color = const Color(0xFF3D444E));
  }

  @override
  bool shouldRepaint(_BladePainter old) => old.share != share || old.colors != colors || old.dark != dark;
}

/// The number one song over a hologram projector: its cover as it is, the cone of light under it
class Hologram extends StatelessWidget {
  final Widget image;

  const Hologram({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    return SizedBox(
      width: 100,
      height: 114,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _ProjectorPainter(s.holo, s.dark))),
          Positioned(
            left: 14,
            top: 0,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(color: s.holo.withValues(alpha: 0.85), spreadRadius: 1),
                  BoxShadow(color: s.holo.withValues(alpha: 0.35), blurRadius: 12),
                ],
              ),
              child: SizedBox.square(dimension: 72, child: FittedBox(child: image)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The projector's cone of light with its scan lines, and the glowing disc it rises from
class _ProjectorPainter extends CustomPainter {
  final Color holo;
  final bool dark;

  _ProjectorPainter(this.holo, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    const top = 72.0;
    final bottom = size.height - 6;
    final cone = Path()
      ..moveTo(10, top)
      ..lineTo(size.width - 10, top)
      ..lineTo(size.width * 0.63, bottom)
      ..lineTo(size.width * 0.37, bottom)
      ..close();
    final box = Rect.fromLTRB(10, top, size.width - 10, bottom);
    canvas.drawPath(
      cone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [holo.withValues(alpha: 0.52), holo.withValues(alpha: 0.06)],
        ).createShader(box),
    );
    canvas.save();
    canvas.clipPath(cone);
    final line = Paint()..color = holo.withValues(alpha: 0.16);
    for (var y = top + 2; y < bottom; y += 3) {
      canvas.drawRect(Rect.fromLTWH(10, y, size.width - 20, 1), line);
    }
    canvas.restore();
    final disc = Rect.fromLTRB(28, size.height - 11, size.width - 28, size.height - 1);
    canvas.drawOval(disc.inflate(3), Paint()..color = holo.withValues(alpha: 0.25));
    canvas.drawOval(
      disc,
      Paint()
        ..shader = RadialGradient(
          colors: dark
              ? [const Color(0xFFEFFAFF), holo, const Color(0xFF33485C), const Color(0xFF18202B)]
              : [Colors.white, const Color(0xFF9FD3F2), const Color(0xFF8D97A4), const Color(0xFF59626E)],
          stops: const [0, 0.4, 0.78, 1],
        ).createShader(disc),
    );
  }

  @override
  bool shouldRepaint(_ProjectorPainter old) => old.holo != holo || old.dark != dark;
}

/// The number one artist as a ringed planet: the ring's back half behind the photo, its front half and a moon over it
class Planet extends StatelessWidget {
  final Widget image;

  const Planet({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    return SizedBox(
      width: 108,
      height: 100,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: CustomPaint(painter: _RingPainter(s.holo, front: false))),
          SizedBox.square(dimension: 76, child: FittedBox(child: image)),
          Positioned.fill(child: CustomPaint(painter: _RingPainter(s.holo, front: true))),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color holo;
  final bool front;

  _RingPainter(this.holo, {required this.front});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-16 * math.pi / 180);
    final ring = Rect.fromCenter(center: Offset.zero, width: 116 * size.width / 108, height: 28);
    canvas.drawArc(
      ring,
      front ? 0 : math.pi,
      math.pi,
      false,
      Paint()
        ..color = holo.withValues(alpha: front ? 1 : 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7,
    );
    if (front) {
      final a = 53 * math.pi / 180;
      canvas.drawCircle(Offset(ring.width / 2 * math.cos(a), ring.height / 2 * math.sin(a)), 3.6, Paint()..color = crawlYellow);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.holo != holo || old.front != front;
}

/// The episode a period is: its month's number, its week of the year or its year, none for all time or picked days
int? episodeOf(String period, int offset, DateTime today) {
  if (period == 'month') return DateTime(today.year, today.month - offset).month;
  if (period == 'year') return today.year - offset;
  if (period != 'week') return null;
  final day = DateTime.utc(today.year, today.month, today.day - 7 * offset);
  // The ISO week: the one holding that week's Thursday
  final thursday = day.add(Duration(days: 4 - day.weekday));
  final first = DateTime.utc(thursday.year);
  return (thursday.difference(first).inDays / 7).floor() + 1;
}

/// A song's name without its edition note, for the crawl ("Sad But True - Remastered 2021" → "Sad But True")
String shortTitle(String title) =>
    title.replaceFirst(RegExp(r'\s+-\s+((\d{4}\s+)?Remaster(ed)?|Live|Mono|Radio Edit|Single Version)\b.*$', caseSensitive: false), '');

/// The period's summary crawling away into the stars: the episode, the number one song as its title and what the
/// period's numbers say. A new [play] jumps to light speed and crawls in again; only this box repaints meanwhile.
class UzayCrawl extends StatefulWidget {
  final String play;
  final String? episode;
  final String title;
  final String text;

  const UzayCrawl({super.key, required this.play, required this.episode, required this.title, required this.text});

  @override
  State<UzayCrawl> createState() => _UzayCrawlState();
}

class _UzayCrawlState extends State<UzayCrawl> with SingleTickerProviderStateMixin {
  // The jump takes the first 0.8 s, the crawl the rest
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 5800));
  static const _jump = 0.8 / 5.8;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    if (MediaQuery.of(context).disableAnimations) {
      _run.value = 1;
    } else {
      _run.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(UzayCrawl old) {
    super.didUpdateWidget(old);
    if (old.play != widget.play) _start();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = UzayColors.of(context)!;
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(s.dark ? 0 : 20),
      child: SizedBox(
        height: 196,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _SkyPainter(_run, s.bracket))),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) => AnimatedBuilder(
                  animation: _run,
                  builder: (context, child) {
                    final t = ((_run.value - _jump) / (1 - _jump)).clamp(0.0, 1.0);
                    final rise = Curves.easeOutCubic.transform(t);
                    return Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0045)
                        ..rotateX(0.5),
                      child: Transform.translate(offset: Offset(0, (1 - rise) * 260), child: child),
                    );
                  },
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SizedBox(
                        width: constraints.maxWidth * 0.86,
                        child: DefaultTextStyle(
                          style: const TextStyle(fontFamily: crawlFont, fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.38, color: crawlYellow),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.episode case final episode?) Text(episode, style: const TextStyle(fontSize: 12, letterSpacing: 1.7)),
                              Padding(
                                padding: const EdgeInsets.only(top: 3, bottom: 9),
                                child: Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, height: 1.05, letterSpacing: 2)),
                              ),
                              Text(widget.text, textAlign: TextAlign.justify),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // The words fade into the distance: the sky's own black over their far end, no mask
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 52,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_voidColor, Color(0x0004060B)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return RepaintBoundary(
      child: s.dark
          ? box
          : DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFFAFBFC), width: 5),
                boxShadow: const [BoxShadow(color: Color(0xFFBCC4CE), spreadRadius: 1), BoxShadow(color: Color(0x29283C5A), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: box,
            ),
    );
  }
}

/// The crawl's sky: black with a glow of the page's color at the top right and stars, stretched into streaks from the
/// middle during the jump
class _SkyPainter extends CustomPainter {
  final Animation<double> run;
  final Color glow;

  _SkyPainter(this.run, this.glow) : super(repaint: run);

  static List<(Offset, double, double, Color)>? _kept;
  static Size? _keptFor;

  double get _stretch {
    final t = run.value / _UzayCrawlState._jump;
    if (!run.isAnimating || t >= 1) return 0;
    return t < 0.54 ? 1.1 * math.pow(t / 0.54, 2) : 1.1 * math.pow(1 - (t - 0.54) / 0.46, 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = _voidColor);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.76, -1),
          radius: 1.1,
          colors: [glow.withValues(alpha: 0.26), glow.withValues(alpha: 0)],
        ).createShader(rect),
    );
    if (_keptFor != size) {
      _kept = _stars(size, 5, 1300);
      _keptFor = size;
    }
    final stretch = _stretch;
    final middle = Offset(size.width / 2, size.height * 0.45);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final (at, r, a, color) in _kept!) {
      paint.color = color.withValues(alpha: a);
      if (stretch == 0) {
        canvas.drawCircle(at, r, paint);
      } else {
        paint.strokeWidth = r * 1.3;
        canvas.drawLine(at, at + (at - middle) * stretch, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.glow != glow || old.run != run;
}

/// The days' screen: the targeting display's black with its faint lines, under the columns
class TargetingScreen extends StatelessWidget {
  final Widget child;

  const TargetingScreen({super.key, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _ScreenPainter(),
    child: Padding(padding: const EdgeInsets.fromLTRB(8, 24, 8, 2), child: child),
  );
}

class _ScreenPainter extends CustomPainter {
  const _ScreenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas.drawRRect(box, Paint()..color = screenBlack);
    final line = Paint()..color = _screenLine;
    for (var y = size.height - 30; y > 0; y -= 30) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), line);
    }
    canvas.drawRRect(
      box,
      Paint()
        ..color = const Color(0x338FD8FF)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ScreenPainter old) => false;
}

/// The hours on a radar scope: slices as long as their plays in the page's color, the shown hour in yellow with the
/// sweep arm locked on it
class RadarPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final UzayColors s;

  RadarPainter({required this.hours, required this.shown, required this.s});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    Offset at(double r, double a) => c + Offset(r * math.sin(a), -r * math.cos(a));
    canvas.drawCircle(c, 110, Paint()..color = screenBlack);
    final grid = Paint()
      ..color = _screenLine
      ..style = PaintingStyle.stroke;
    for (final r in const [42.0, 66.0, 90.0, 110.0]) {
      canvas.drawCircle(c, r, grid);
    }
    for (var k = 0; k < 4; k++) {
      canvas.drawLine(at(30, k * math.pi / 2), at(110, k * math.pi / 2), grid);
    }
    final tick = Paint()
      ..color = const Color(0x738FD8FF)
      ..strokeWidth = 1.2;
    final step = 2 * math.pi / hours.length;
    for (var hour = 0; hour < hours.length; hour++) {
      canvas.drawLine(at(105, hour * step), at(111, hour * step), tick);
    }
    canvas.drawCircle(
      c,
      110,
      Paint()
        ..color = const Color(0x598FD8FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // The sweep's fading trail behind its arm
    final arm = (shown + 0.5) * step;
    for (var k = 0; k < 12; k++) {
      final a0 = arm - (k + 1) * 0.075 - math.pi / 2;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: 110), a0, 0.075, false)
          ..close(),
        Paint()..color = const Color(0xFF8FD8FF).withValues(alpha: 0.24 * (1 - k / 12)),
      );
    }
    canvas.drawLine(c, at(110, arm), Paint()
      ..color = const Color(0xFFC9EEFF)
      ..strokeWidth = 1.6);
    final most = math.max(1, hours.fold(0, math.max));
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final a0 = hour * step + 0.035 - math.pi / 2;
      final sweep = step - 0.07;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: 32 + 74 * value / most), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 32), a0 + sweep, -sweep, false)
        ..close();
      final color = hour == shown ? crawlYellow : s.screenMood;
      canvas.drawPath(path, Paint()..color = hour == shown ? color : color.withValues(alpha: 0.24));
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
    }
    canvas.drawCircle(c, 30, Paint()..color = screenBlack);
    canvas.drawCircle(
      c,
      30,
      Paint()
        ..color = const Color(0x598FD8FF)
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(RadarPainter old) => old.shown != shown || old.hours != hours || old.s != s;
}
