/// The Hi-Fi layout (canvas "düzen temaları", Hi-Fi), as the desktop app's layouts/hifi.css and hifi.tsx: an eighties
/// stereo's front panel in brushed metal. Numbers are on a display glass in dot matrix letters with a faint 888
/// behind them, labels engraved, the number ones on VU meters whose red zone starts at the second's plays, the lists'
/// bars LED ladders, the days a spectrum analyser and the hours an LED ring round a volume knob.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const dotFont = 'Doto';
const engraveFont = 'Michroma';

/// The layout's colors, given to the pages it dresses as a theme extension
class HifiColors extends ThemeExtension<HifiColors> {
  final bool dark;
  final Color groundTop;
  final Color groundBottom;
  final Color panel;
  final Color panel2;
  final Color engrave;
  final Color edgeHi;
  final Color edgeLo;
  final Color dispBg;
  final Color dispInk;
  final Color dispGhost;
  final Color ledOff;
  final Color vuFace;
  final Color vuInk;
  final Color vuRed;
  final Color vuBase;
  final Color text;
  final Color muted;
  final Color border;
  final Color added;
  final Color removed;

  /// The page's color and its second, the lit LEDs and the peaks
  final Color mood;
  final Color mood2;

  const HifiColors({
    required this.dark,
    required this.groundTop,
    required this.groundBottom,
    required this.panel,
    required this.panel2,
    required this.engrave,
    required this.edgeHi,
    required this.edgeLo,
    required this.dispBg,
    required this.dispInk,
    required this.dispGhost,
    required this.ledOff,
    required this.vuFace,
    required this.vuInk,
    required this.vuRed,
    required this.vuBase,
    required this.text,
    required this.muted,
    required this.border,
    required this.added,
    required this.removed,
    required this.mood,
    required this.mood2,
  });

  /// The colors made so far, by the page's two colors in steps: a new period with a cover of nearly the same
  /// colors keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, HifiColors>{};

  factory HifiColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent(
        '$h $c $h2 $c2 $lift ${brightness.name}', () => HifiColors._make(h, c, h2, c2, lift, brightness));
  }

  factory HifiColors._make(double h, double c, double h2, double c2, double lift, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final light = (dark ? 0.7 : 0.56) + lift;
    final first = oklchColor(light, c, h);
    final second = oklchColor(light + 0.1, c2, h2);
    return dark
        ? HifiColors(
            dark: true,
            groundTop: const Color(0xFF111214),
            groundBottom: const Color(0xFF111214),
            panel: const Color(0xFF18191C),
            panel2: const Color(0xFF0F1012),
            engrave: const Color(0xFF9097A1),
            edgeHi: const Color(0x0FFFFFFF),
            edgeLo: const Color(0xB3000000),
            dispBg: const Color(0xFF050607),
            dispInk: oklchColor(0.87, 0.13, h),
            dispGhost: oklchColor(0.87, 0.13, h).withValues(alpha: 0.07),
            ledOff: const Color(0x0FFFFFFF),
            vuFace: oklchColor(0.8, 0.1, 75),
            vuInk: const Color(0xFF2A2622),
            vuRed: const Color(0xFFC8322A),
            vuBase: const Color(0xFF0B0C0E),
            text: const Color(0xFFE3E5E9),
            muted: const Color(0xFF8D939C),
            border: const Color(0xFF26282C),
            added: const Color(0xFF4FD27A),
            removed: const Color(0xFFFF6B5F),
            mood: first,
            mood2: second,
          )
        : HifiColors(
            dark: false,
            groundTop: const Color(0xFFDCDEE2),
            groundBottom: const Color(0xFFC7CACE),
            panel: const Color(0xFFD8DADD),
            panel2: const Color(0xFFC6C9CE),
            engrave: const Color(0xFF474C54),
            edgeHi: const Color(0xBFFFFFFF),
            edgeLo: const Color(0x29000000),
            dispBg: oklchColor(0.85, 0.05, h),
            dispInk: oklchColor(0.24, 0.06, h),
            dispGhost: oklchColor(0.24, 0.06, h).withValues(alpha: 0.08),
            ledOff: const Color(0x1A000000),
            vuFace: oklchColor(0.94, 0.045, 85),
            vuInk: const Color(0xFF2A2622),
            vuRed: const Color(0xFFC8322A),
            vuBase: const Color(0xFF2B2D31),
            text: const Color(0xFF202328),
            muted: const Color(0xFF5A606A),
            border: const Color(0xFFB0B4BA),
            added: const Color(0xFF157A35),
            removed: const Color(0xFFC12A2A),
            mood: first,
            mood2: second,
          );
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static HifiColors? of(BuildContext context) => Theme.of(context).extension<HifiColors>();

  @override
  HifiColors copyWith() => this;

  @override
  HifiColors lerp(HifiColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: metal panels with engraved labels
ThemeData hifiTheme(ThemeData base, HifiColors f) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: f.text, displayColor: f.text),
    colorScheme: base.colorScheme.copyWith(onSurface: f.text, surfaceContainer: f.panel),
    cardTheme: base.cardTheme.copyWith(
      color: f.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: f.border)),
    ),
    extensions: [
      Palette(
        muted: f.muted,
        border: f.ledOff,
        chart: f.mood,
        added: f.added,
        removed: f.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: f.muted,
      ),
      f,
    ],
  );
}

/// The page in the layout on its brushed metal, with the layout's theme for everything on it
class HifiPage extends StatelessWidget {
  final HifiColors colors;
  final Widget child;

  const HifiPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : hifiTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: turned into an image once, as the phone's renderer keeps no pictures
    // and would draw its grain again on every frame of a scroll
    return CustomPaint(
      painter: PaintedOnce(_BrushedPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(data: theme, child: DefaultTextStyle.merge(style: TextStyle(color: colors.text), child: child)),
    );
  }
}

/// Brushed metal: the panel's two tones from top to bottom and a fine vertical grain
class _BrushedPainter extends CustomPainter {
  final HifiColors f;

  _BrushedPainter(this.f);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [f.groundTop, f.groundBottom]).createShader(rect),
    );
    final grain = Paint()..color = f.dark ? const Color(0x05FFFFFF) : const Color(0x29FFFFFF);
    for (var x = 0.0; x < size.width; x += 3) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), grain);
    }
  }

  @override
  bool shouldRepaint(_BrushedPainter old) => old.f != f;
}

/// Engraved letters: a label on the panel
TextStyle engraved(BuildContext context, {double size = 9.5, Color? color}) => TextStyle(
      fontFamily: engraveFont,
      fontSize: size,
      letterSpacing: size * 0.16,
      height: 1.3,
      color: color ?? HifiColors.of(context)?.engrave,
    );

/// A card's title engraved, with a groove cut into the panel after it
class HifiSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const HifiSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final f = HifiColors.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: engraved(context)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(height: 1, color: f.edgeLo),
                      Container(height: 1, color: f.edgeHi),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Text on the display glass in dot matrix letters, its unlit segments (every digit an 8) faintly behind it when
/// [ghost] is set
class HifiDisplay extends StatelessWidget {
  final String text;
  final double size;
  final String? second;
  final bool ghost;

  const HifiDisplay({super.key, required this.text, this.size = 28, this.second, this.ghost = true});

  @override
  Widget build(BuildContext context) {
    final f = HifiColors.of(context)!;
    // The lit letters glow in the dark as a faint copy just behind them, no blur: a blurred shadow on every letter of
    // every display held up the scrolling
    final glow = f.dark ? [Shadow(color: f.dispInk.withValues(alpha: 0.35), offset: const Offset(0, 0.6))] : null;
    TextStyle style(double size, Color color, {List<Shadow>? shadows}) => TextStyle(
          fontFamily: dotFont,
          fontWeight: FontWeight.w800,
          fontSize: size,
          height: 1.15,
          color: color,
          shadows: shadows,
        );
    Widget line(String text, double size) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false,
        style: style(size, f.dispInk, shadows: glow));
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        // A sunk glass: darker at its top edge
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.18],
          colors: [Color.lerp(f.dispBg, Colors.black, 0.25)!, f.dispBg],
        ),
        border: Border(bottom: BorderSide(color: f.edgeHi)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ghost)
            Stack(
              children: [
                Text(text.replaceAll(RegExp(r'\d'), '8'), maxLines: 1, softWrap: false, overflow: TextOverflow.clip,
                    style: style(size, f.dispGhost)),
                line(text, size),
              ],
            )
          else
            line(text, size),
          if (second != null)
            Opacity(opacity: 0.8, child: line(second!, size * 0.76)),
        ],
      ),
    );
  }
}

/// A small LED in a color, lit with a glow
class HifiLed extends StatelessWidget {
  final Color color;

  const HifiLed({super.key, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: color, blurRadius: 5)],
        ),
      );
}

/// A share as a ladder of 24 LEDs in [colors] (the row's), the last lit one in its second color
class HifiLadder extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const HifiLadder({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final f = HifiColors.of(context)!;
    return SizedBox(
      height: 7,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _LadderPainter(share, colors, f)),
      ),
    );
  }
}

class _LadderPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final HifiColors f;

  _LadderPainter(this.share, this.colors, this.f);

  @override
  void paint(Canvas canvas, Size size) {
    const count = 24;
    const gap = 2.0;
    final width = (size.width - gap * (count - 1)) / count;
    final lit = math.max(1, (count * share.clamp(0.0, 1.0)).round());
    for (var k = 0; k < count; k++) {
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(k * (width + gap), 0, width, size.height), const Radius.circular(1));
      final color = k < lit - 1 ? colors.$1 : k == lit - 1 ? colors.$2 : f.ledOff;
      // A glow in the dark as a wider faint LED under it, no blur: a blur on every LED held up the scrolling
      if (f.dark && k < lit) {
        canvas.drawRRect(rect.inflate(1.5), Paint()..color = colors.$1.withValues(alpha: 0.3));
      }
      canvas.drawRRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LadderPainter old) => old.share != share || old.colors != colors || old.f != f;
}

/// The meter's full scale for a number of plays: the smallest of 5, 10, 25, 50, 100, 250... it fits, as the desktop
/// app's meterScale
int meterScale(int plays) {
  for (var size = 1;; size *= 10) {
    for (final step in [5, 10, 25]) {
      if (plays <= step * size) return step * size;
    }
  }
}

/// A VU meter for a number one: the needle at its [plays], the red zone from the [second]'s plays to the end, so how
/// far the needle is into the red is how far ahead the number one is. The needle swings up to its place.
class HifiMeter extends StatelessWidget {
  final int plays;
  final int second;
  final String label;
  final String secondLabel;
  final String playsLabel;

  const HifiMeter({
    super.key,
    required this.plays,
    required this.second,
    required this.label,
    required this.secondLabel,
    required this.playsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final f = HifiColors.of(context)!;
    final scale = meterScale(plays);
    double angle(int value) => -50 + 100 * math.min(value, scale) / scale;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: AspectRatio(
          aspectRatio: 280 / 150,
          // The face and the base are drawn once and only the needle moves over them: drawing the face's texts on
          // every frame of the swing held up the scrolling
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _MeterPainter(
                      f: f,
                      scale: scale,
                      second: second,
                      label: label.toUpperCase(),
                      secondLabel: secondLabel.toUpperCase(),
                      playsLabel: playsLabel.toUpperCase(),
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: -50, end: angle(plays)),
                    duration: const Duration(milliseconds: 1300),
                    curve: const Cubic(0.3, 1.4, 0.5, 1),
                    builder: (context, needle, _) => CustomPaint(painter: _NeedlePainter(needle)),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _MeterPainter(
                      f: f,
                      scale: scale,
                      second: second,
                      label: label.toUpperCase(),
                      secondLabel: secondLabel.toUpperCase(),
                      playsLabel: playsLabel.toUpperCase(),
                      base: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The meter's needle, at [needle] degrees, between its face and its base
class _NeedlePainter extends CustomPainter {
  final double needle;

  _NeedlePainter(this.needle);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 280);
    final a = needle * math.pi / 180;
    canvas.drawLine(
      const Offset(140, 168),
      Offset(140 + 122 * math.sin(a), 168 - 122 * math.cos(a)),
      Paint()
        ..color = const Color(0xFF1A1A1A)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_NeedlePainter old) => old.needle != needle;
}

/// The meter's face with its scale, or with [base] the dark strip at its foot over the needle
class _MeterPainter extends CustomPainter {
  final HifiColors f;
  final int scale;
  final int second;
  final String label;
  final String secondLabel;
  final String playsLabel;
  final bool base;

  _MeterPainter({
    required this.f,
    required this.scale,
    required this.second,
    required this.label,
    required this.secondLabel,
    required this.playsLabel,
    this.base = false,
  });

  static const _cx = 140.0;
  static const _cy = 168.0;
  static const _r = 118.0;

  Offset _point(double r, double degrees) {
    final a = degrees * math.pi / 180;
    return Offset(_cx + r * math.sin(a), _cy - r * math.cos(a));
  }

  void _text(Canvas canvas, String text, Offset at, TextStyle style) {
    final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 280);
    if (base) {
      canvas.drawRect(const Rect.fromLTWH(0, 124, 280, 26), Paint()..color = f.vuBase);
      _text(canvas, playsLabel, const Offset(140, 137),
          TextStyle(fontFamily: engraveFont, fontSize: 8, letterSpacing: 1.6, color: const Color(0xFFB9BEC6)));
      canvas.restore();
      return;
    }
    double angle(num value) => -50 + 100 * math.min(value, scale) / scale;
    canvas.drawRect(const Rect.fromLTWH(0, 0, 280, 150), Paint()..color = f.vuFace);
    Rect circle(double r) => Rect.fromCircle(center: const Offset(_cx, _cy), radius: r);
    double radians(double degrees) => (degrees - 90) * math.pi / 180;
    if (second > 0) {
      final from = angle(second);
      canvas.drawArc(circle(_r + 4), radians(from), (50 - from) * math.pi / 180, false, Paint()
        ..color = f.vuRed
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6);
    }
    final ink = Paint()
      ..color = f.vuInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawArc(circle(_r), radians(-50), 100 * math.pi / 180, false, ink);
    final step = scale / 5;
    final numbers = TextStyle(fontFamily: engraveFont, fontSize: 10, color: f.vuInk);
    for (var value = 0.0; value <= scale + 0.001; value += step / 2) {
      final major = (value / step - (value / step).round()).abs() < 0.001;
      canvas.drawLine(_point(_r, angle(value)), _point(_r + (major ? 9 : 5), angle(value)), ink);
      if (major) _text(canvas, '${value.round()}', _point(_r - 13, angle(value)), numbers);
    }
    if (second > 0) {
      _text(canvas, secondLabel, _point(_r + 16, angle(second)),
          TextStyle(fontFamily: engraveFont, fontSize: 7.5, letterSpacing: 0.6, color: f.vuRed));
    }
    _text(canvas, label, const Offset(140, 113),
        TextStyle(fontFamily: engraveFont, fontSize: 11, letterSpacing: 2.2, color: f.vuInk));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.base != base || old.f != f || old.scale != scale || old.second != second || old.label != label;
}

/// The hours as an LED ring round a volume knob: six LEDs an hour lit as far as its plays, the shown hour's in the
/// page's second color, and the knob's pointer on it
class KnobPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final HifiColors f;
  final Color color;
  final Color color2;

  KnobPainter({required this.hours, required this.shown, required this.f, required this.color, required this.color2});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // In the desktop drawing's units, 260 across
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      final middle = (hour + 0.5) * step - math.pi / 2;
      final lit = value == 0 ? 0 : math.max(1, (6 * value / most).ceil());
      for (var k = 0; k < 6; k++) {
        final r0 = 62 + k * 8.4;
        final a0 = middle - step * 0.34;
        final sweep = step * 0.68;
        final path = Path()
          ..arcTo(Rect.fromCircle(center: c, radius: r0 + 6), a0, sweep, true)
          ..arcTo(Rect.fromCircle(center: c, radius: r0), a0 + sweep, -sweep, false)
          ..close();
        canvas.drawPath(path, Paint()..color = k < lit ? (hour == shown ? color2 : color) : f.ledOff);
      }
    }
    Paint metal(double radius, double alpha) => Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.3),
        radius: 0.7,
        colors: [
          for (final color in const [Color(0xFFF4F5F7), Color(0xFFA9AFB8), Color(0xFF5D636C)]) color.withValues(alpha: alpha),
        ],
        stops: const [0, 0.55, 1],
      ).createShader(Rect.fromCircle(center: c, radius: radius));
    canvas.drawCircle(c, 50, metal(50, 1));
    final knurl = Paint()
      ..color = const Color(0x59000000)
      ..strokeWidth = 1;
    for (var k = 0; k < 60; k++) {
      final a = k / 60 * 2 * math.pi;
      canvas.drawLine(c + Offset(44 * math.sin(a), -44 * math.cos(a)), c + Offset(49 * math.sin(a), -49 * math.cos(a)), knurl);
    }
    canvas.drawCircle(c, 38, metal(38, 0.7));
    final pointer = (shown + 0.5) * step;
    canvas.drawLine(
      c + Offset(14 * math.sin(pointer), -14 * math.cos(pointer)),
      c + Offset(36 * math.sin(pointer), -36 * math.cos(pointer)),
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(KnobPainter old) =>
      old.shown != shown || old.hours != hours || old.f != f || old.color != color || old.color2 != color2;
}
