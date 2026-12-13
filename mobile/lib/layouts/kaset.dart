/// The Cassette layout (canvas "düzen temaları", Kaset), as the desktop app's layouts/kaset.css and kaset.tsx: an
/// eighties mixtape's handwritten inlay. Cards are ruled card stock written in ballpoint, the lists are the tape's
/// sides, the number one song is on a cassette whose reels show how far the period has gone, the number one artist
/// on an opened inlay, and the hours are slices round a tape reel.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../data/stats.dart';
import '../theme/palette.dart';

const handFont = 'PatrickHand';
const printFont = 'SairaExtraCondensed';

/// The layout's colors, given to the pages it dresses as a theme extension
class KasetColors extends ThemeExtension<KasetColors> {
  final Color ground;
  final Color paper;
  final Color ink;
  final Color pencil;
  final Color rule;
  final Color label;
  final Color muted;
  final Color border;
  final Color shell;
  final Color shellEdge;

  /// The page's color and its second, the printed stripes and the accents
  final Color mood;
  final Color mood2;

  const KasetColors({
    required this.ground,
    required this.paper,
    required this.ink,
    required this.pencil,
    required this.rule,
    required this.label,
    required this.muted,
    required this.border,
    required this.shell,
    required this.shellEdge,
    required this.mood,
    required this.mood2,
  });

  /// The colors made so far, by the page's two colors in steps: a new period with a cover of nearly the same
  /// colors keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, KasetColors>{};

  factory KasetColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent(
        '$h $c $h2 $c2 $lift ${brightness.name}', () => KasetColors._make(h, c, h2, c2, lift, brightness));
  }

  factory KasetColors._make(double h, double c, double h2, double c2, double lift, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final light = dark ? 0.64 : 0.55;
    final first = oklchColor(light + lift, c, h);
    final second = oklchColor(light + lift + 0.1, c2, h2);
    return dark
        ? KasetColors(
            ground: oklchColor(0.14, 0.012, h),
            paper: const Color(0xFF1B1C20),
            ink: const Color(0xFFE9ECF3),
            pencil: const Color(0xFF8B939E),
            rule: const Color(0xFF2C3140),
            label: const Color(0xFFF1F0EC),
            muted: const Color(0xFFA3ABBB),
            border: const Color(0xFF2B2E35),
            shell: Color.lerp(const Color(0xFF0C0D10), first, 0.22)!,
            shellEdge: Colors.black,
            mood: first,
            mood2: second,
          )
        : KasetColors(
            ground: oklchColor(0.9, 0.02, h),
            paper: const Color(0xFFFDFDFB),
            ink: const Color(0xFF1D3A8F),
            pencil: const Color(0xFF7E8696),
            rule: const Color(0xFFCFDBF0),
            label: Colors.white,
            muted: const Color(0xFF56617C),
            border: const Color(0xFFD8DDE7),
            shell: Color.lerp(const Color(0xFF23262C), first, 0.28)!,
            shellEdge: Color.lerp(const Color(0xFF121317), first, 0.2)!,
            mood: first,
            mood2: second,
          );
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static KasetColors? of(BuildContext context) => Theme.of(context).extension<KasetColors>();

  @override
  KasetColors copyWith() => this;

  @override
  KasetColors lerp(KasetColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: ballpoint handwriting on card stock
ThemeData kasetTheme(ThemeData base, KasetColors k) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: handFont, bodyColor: k.ink, displayColor: k.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: k.ink, surfaceContainer: k.paper),
    cardTheme: base.cardTheme.copyWith(
      color: k.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: k.border)),
    ),
    extensions: [
      Palette(
        muted: k.muted,
        border: k.rule,
        chart: k.mood,
        added: base.brightness == Brightness.dark ? const Color(0xFF4CC777) : const Color(0xFF17803D),
        removed: base.brightness == Brightness.dark ? const Color(0xFFFF7A72) : const Color(0xFFC3262C),
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: k.muted,
      ),
      k,
    ],
  );
}

/// The page in the layout on its ground, with the layout's theme for everything on it
class KasetPage extends StatelessWidget {
  final KasetColors colors;
  final Widget child;

  const KasetPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : kasetTheme(base, colors);
    _themes[colors] = (base, theme);
    return ColoredBox(
      color: colors.ground,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: handFont, color: colors.ink), child: child),
      ),
    );
  }
}

/// Printed words: the stock's labels and small headings
TextStyle printStyle(BuildContext context, {double size = 13, Color? color}) => TextStyle(
      fontFamily: printFont,
      fontWeight: FontWeight.w700,
      fontSize: size,
      letterSpacing: size * 0.07,
      color: color ?? KasetColors.of(context)?.muted,
    );

/// The cassette maker's three slanted stripes in the page's colors
class KasetMark extends StatelessWidget {
  const KasetMark({super.key});

  @override
  Widget build(BuildContext context) {
    final k = KasetColors.of(context)!;
    return Transform(
      transform: Matrix4.skewX(-0.42),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, color) in [k.mood, k.mood2, Color.lerp(k.mood, Colors.black, 0.45)!].indexed) ...[
            if (index > 0) const SizedBox(width: 3),
            Container(width: 6, height: 16, color: color),
          ],
        ],
      ),
    );
  }
}

/// Ruled lines every [every] pixels from [from], as on an inlay
class RuledPainter extends CustomPainter {
  final Color color;
  final double every;
  final double from;

  const RuledPainter(this.color, {this.every = 26, this.from = 34});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = from; y < size.height; y += every) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), paint);
    }
  }

  @override
  bool shouldRepaint(RuledPainter old) => old.color != color || old.every != every || old.from != from;
}

/// A card's title written in capitals and underlined in ballpoint, a list's with its side of the tape
class KasetSection extends StatelessWidget {
  final String title;
  final String? side;
  final Widget child;
  final Widget? trailing;

  const KasetSection({super.key, required this.title, required this.child, this.side, this.trailing});

  @override
  Widget build(BuildContext context) {
    final k = KasetColors.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.only(bottom: 3),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: k.ink, width: 2))),
              child: Row(
                children: [
                  if (side != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        border: Border.all(color: k.ink, width: 1.5),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(side!.toUpperCase(), style: printStyle(context, color: k.ink)),
                    )
                  else
                    const KasetMark(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: handFont, fontSize: 19, color: k.ink, letterSpacing: 0.4),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// A share as a ballpoint hatch with a line under it, in [colors].$1
class KasetBar extends StatelessWidget {
  final double share;
  final Color color;

  const KasetBar({super.key, required this.share, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 7,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: share),
          duration: changeDuration,
          curve: changeCurve,
          builder: (context, share, _) => CustomPaint(painter: _HatchPainter(share, color)),
        ),
      );
}

class _HatchPainter extends CustomPainter {
  final double share;
  final Color color;

  _HatchPainter(this.share, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * share.clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, width, size.height));
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = -size.height; x < width + size.height; x += 3.6) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawRect(Rect.fromLTWH(0, size.height - 1.5, width, 1.5), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HatchPainter old) => old.share != share || old.color != color;
}

/// How far the shown period has gone: days passed of its days (a period over is full)
typedef PeriodProgress = ({int passed, int days});

/// The days of a week, month or year [offset] periods back and how many have passed, the current one counted, as
/// the desktop app's periodProgress; null for all time
PeriodProgress? periodProgress(Period period, int offset, DateTime now) {
  if (period == Period.all) return null;
  final range = periodRange(period, offset, now);
  int daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  final days = daysBetween(range.start, range.end);
  final passed = offset > 0 ? days : daysBetween(range.start, now) + 1;
  return (passed: passed.clamp(1, days), days: days);
}

/// The shown period's progress for the number one's cassette, set round the statistics
class KasetProgress extends InheritedWidget {
  final PeriodProgress? progress;

  const KasetProgress({super.key, required this.progress, required super.child});

  static PeriodProgress? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KasetProgress>()?.progress;

  @override
  bool updateShouldNotify(KasetProgress old) => old.progress != progress;
}

/// A tile's ruled card stock with the maker's stripes in its corner
class KasetStock extends StatelessWidget {
  final Widget child;

  const KasetStock({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final k = KasetColors.of(context)!;
    return CustomPaint(
      painter: RuledPainter(k.rule, from: 34),
      child: Stack(
        children: [
          child,
          const Positioned(top: 12, right: 16, child: KasetMark()),
        ],
      ),
    );
  }
}

/// The number one song on a cassette: its name and artist written on the label beside its cover, the label's
/// stripes in the page's colors and the reels as full as the period has gone
class Cassette extends StatelessWidget {
  final String title;
  final String artist;
  final Widget image;
  final PeriodProgress? progress;
  final String Function(int passed, int days)? dayText;

  const Cassette({super.key, required this.title, required this.artist, required this.image, this.progress, this.dayText});

  @override
  Widget build(BuildContext context) {
    final k = KasetColors.of(context)!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: AspectRatio(
          aspectRatio: 300 / 190,
          child: LayoutBuilder(builder: (context, constraints) {
            final s = constraints.maxWidth / 300;
            final progress = this.progress;
            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _CassettePainter(k, progress))),
                Positioned(
                  left: 52 * s,
                  top: 26 * s,
                  width: 180 * s,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title,
                        maxLines: 1,
                        style: TextStyle(fontFamily: handFont, fontSize: 18 * s, color: const Color(0xFF1D3A8F))),
                  ),
                ),
                Positioned(
                  left: 52 * s,
                  top: 48 * s,
                  width: 180 * s,
                  child: Text(artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: handFont, fontSize: 14 * s, color: const Color(0xFF4A5A86))),
                ),
                Positioned(
                  left: 240 * s,
                  top: 19 * s,
                  width: 38 * s,
                  height: 38 * s,
                  child: Container(
                    padding: EdgeInsets.all(2 * s),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 1, offset: Offset(0, 1))],
                    ),
                    child: ClipRect(child: FittedBox(fit: BoxFit.cover, child: image)),
                  ),
                ),
                if (progress != null) ...[
                  Positioned(
                    left: 26 * s,
                    top: 114 * s,
                    child: Text('C-${progress.days}',
                        style: printStyle(context, size: 11 * s, color: const Color(0xFF56617C))),
                  ),
                  Positioned(
                    right: 26 * s,
                    top: 114 * s,
                    child: Text((dayText?.call(progress.passed, progress.days) ?? '').toUpperCase(),
                        style: printStyle(context, size: 11 * s, color: const Color(0xFF56617C))),
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _CassettePainter extends CustomPainter {
  final KasetColors k;
  final PeriodProgress? progress;

  _CassettePainter(this.k, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 300;
    canvas.save();
    canvas.scale(s);
    RRect round(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
    canvas.drawRRect(round(2, 2, 296, 186, 14), Paint()..color = k.shell);
    canvas.drawRRect(
        round(2, 2, 296, 186, 14),
        Paint()
          ..color = k.shellEdge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final screw = Paint()..color = Color.lerp(k.shell, Colors.white, 0.4)!;
    for (final at in const [Offset(13, 13), Offset(287, 13), Offset(13, 177), Offset(287, 177), Offset(150, 180)]) {
      canvas.drawCircle(at, 3.2, screw);
    }
    canvas.drawRRect(round(16, 13, 268, 118, 6), Paint()..color = k.label);
    final rule = Paint()..color = const Color(0xFFC9D6EE);
    canvas.drawRect(const Rect.fromLTWH(50, 47, 182, 1), rule);
    canvas.drawRect(const Rect.fromLTWH(50, 66, 182, 1), rule);
    final side = TextPainter(
      text: const TextSpan(
          text: 'A',
          style: TextStyle(fontFamily: printFont, fontWeight: FontWeight.w700, fontSize: 26, color: Color(0xFF1D3A8F))),
      textDirection: TextDirection.ltr,
    )..layout();
    side.paint(canvas, const Offset(26, 19));
    canvas.drawRect(const Rect.fromLTWH(16, 72, 268, 12), Paint()..color = k.mood);
    canvas.drawRect(const Rect.fromLTWH(16, 84, 268, 12), Paint()..color = k.mood2);
    canvas.drawRect(const Rect.fromLTWH(16, 96, 268, 12), Paint()..color = Color.lerp(k.mood, Colors.black, 0.45)!);
    final window = round(76, 78, 148, 36, 6);
    canvas.drawRRect(window, Paint()..color = const Color(0xD108090C));
    final share = progress == null ? 0.5 : progress!.passed / progress!.days;
    canvas.save();
    canvas.clipRRect(window);
    final tape = Paint()..color = const Color(0xFF3B2A22);
    canvas.drawCircle(const Offset(104, 96), 13 + 27 * math.sqrt(1 - share), tape);
    canvas.drawCircle(const Offset(196, 96), 13 + 27 * math.sqrt(share), tape);
    canvas.restore();
    for (final hub in const [Offset(104, 96), Offset(196, 96)]) {
      canvas.drawCircle(hub, 12, Paint()..color = const Color(0xFFF4F4F0));
      for (var t = 0; t < 6; t++) {
        canvas.save();
        canvas.translate(hub.dx, hub.dy);
        canvas.rotate(t * math.pi / 3);
        canvas.drawRect(const Rect.fromLTWH(-1.6, -12, 3.2, 5), Paint()..color = k.shell);
        canvas.restore();
      }
    }
    final head = Path()
      ..moveTo(66, 188)
      ..lineTo(82, 146)
      ..lineTo(218, 146)
      ..lineTo(234, 188)
      ..close();
    canvas.drawPath(head, Paint()..color = k.shellEdge.withValues(alpha: 0.55));
    final hole = Paint()..color = const Color(0x8C000000);
    canvas.drawCircle(const Offset(104, 170), 5, hole);
    canvas.drawCircle(const Offset(196, 170), 5, hole);
    canvas.drawRRect(round(140, 158, 20, 8, 2), hole);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CassettePainter old) => old.k != k || old.progress != progress;
}

/// The number one artist on an opened cassette inlay: the photo on its front, the name down its spine and the
/// numbers on its flap
class CassetteCard extends StatelessWidget {
  final String title;
  final Widget image;
  final List<Widget> flap;

  const CassetteCard({super.key, required this.title, required this.image, required this.flap});

  @override
  Widget build(BuildContext context) {
    final k = KasetColors.of(context)!;
    final edge = BorderSide(color: k.rule);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 105,
            child: Container(
              decoration: BoxDecoration(border: Border(right: edge)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: 1, child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: image)),
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, 0.33, 0.33, 0.66, 0.66, 1],
                        colors: [
                          k.mood, k.mood, k.mood2, k.mood2, //
                          Color.lerp(k.mood, Colors.black, 0.45)!, Color.lerp(k.mood, Colors.black, 0.45)!,
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    child: Text(title, style: TextStyle(fontFamily: handFont, fontSize: 22, height: 1.1, color: k.ink)),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 30,
            decoration: BoxDecoration(
              color: Color.lerp(k.paper, k.mood, 0.09),
              border: Border(right: edge),
            ),
            alignment: Alignment.center,
            child: RotatedBox(
              quarterTurns: 3,
              child: Text(title.toUpperCase(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: printStyle(context, size: 12)),
            ),
          ),
          Expanded(
            flex: 100,
            child: CustomPaint(
              painter: RuledPainter(k.rule, from: 35),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: flap),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The hours as tape wound round a reel: a slice for each hour as far out as its plays, hatched in the page's color,
/// the reel's hub in the middle. Drawn once, its turning teeth are [ReelTeethPainter]'s, so the hatching is not
/// drawn again on every frame of their turn.
class ReelPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final KasetColors k;
  final Color color;

  ReelPainter({required this.hours, required this.shown, required this.k, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    // In the desktop drawing's units: the flange 120 of 144 from the middle
    final u = r / 144;
    canvas.drawCircle(center, 120 * u, Paint()..color = Color.lerp(k.paper, color, 0.08)!);
    canvas.drawCircle(
        center,
        120 * u,
        Paint()
          ..color = k.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final most = hours.fold(0, math.max);
    final step = 2 * math.pi / hours.length;
    final inner = 44 * u;
    final outer = 110 * u;
    for (final (hour, count) in hours.indexed) {
      final reach = count == 0 || most == 0 ? inner + 1.5 * u : inner + 3 * u + (outer - inner - 3 * u) * count / most;
      final a0 = hour * step + 0.03 - math.pi / 2;
      final sweep = step - 0.06;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: center, radius: reach), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: center, radius: inner), a0 + sweep, -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: hour == shown ? 0.4 : 0.22));
      canvas.save();
      canvas.clipPath(path);
      final line = Paint()
        ..color = color
        ..strokeWidth = 1.6;
      for (var x = -r; x < r; x += 5) {
        canvas.drawLine(center + Offset(x - r, r), center + Offset(x + r, -r), line);
      }
      canvas.restore();
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
    }
    canvas.drawCircle(center, 38 * u, Paint()..color = k.paper);
    canvas.drawCircle(
        center,
        38 * u,
        Paint()
          ..color = k.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(ReelPainter old) => old.shown != shown || old.hours != hours || old.k != k || old.color != color;
}

/// The reel's six teeth, turning into place as the hours come
class ReelTeethPainter extends CustomPainter {
  final Color ink;
  final Animation<double> turn;

  ReelTeethPainter({required this.ink, required this.turn}) : super(repaint: turn);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final u = size.width / 2 / 144;
    final spin = (1 - Curves.easeOutCubic.transform(turn.value)) * -3 * math.pi;
    final paint = Paint()..color = ink;
    for (var t = 0; t < 6; t++) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(t * math.pi / 3 + spin);
      canvas.drawRect(Rect.fromLTWH(-2 * u, -36 * u, 4 * u, 8 * u), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ReelTeethPainter old) => old.ink != ink || old.turn != turn;
}
