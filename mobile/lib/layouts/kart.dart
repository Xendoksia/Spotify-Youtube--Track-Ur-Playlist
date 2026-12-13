/// The Card game layout (canvas "dört tema", Kart oyunu), as the desktop app's layouts/kart.css and kart.tsx: a
/// collectible card game's table. Felt in the page's color, card frames edged in gold with a gem on the tiles, the
/// number ones as trading cards (the song legendary, the artist epic), the lists a deck list with the rank on a gem
/// in each row's color and the plays as ×N, the days stacks of cards and the hours a wheel of 24 gems. Everything is
/// painted once: the felt as a cached picture, the frames and gems as small painters.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const cardFont = 'MarcellusSC';
const tableFont = 'Signika';

const _face = Color(0xFFF4ECD9);
const _faceInk = Color(0xFF2A221B);
const _frame = Color(0xFF2A2420);
const gilt = Color(0xFFE2B54B);

/// The layout's colors, given to the pages it dresses as a theme extension
class KartColors extends ThemeExtension<KartColors> {
  final bool dark;
  final Color felt;
  final Color felt2;
  final Color surface;
  final Color text;
  final Color muted;
  final Color gold;
  final Color border;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color as the gems on the tiles, the backs of the cards and the wheel
  final Color gem;

  const KartColors({
    required this.dark,
    required this.felt,
    required this.felt2,
    required this.surface,
    required this.text,
    required this.muted,
    required this.gold,
    required this.border,
    required this.grid,
    required this.added,
    required this.removed,
    required this.gem,
  });

  static final _made = <String, KartColors>{};

  factory KartColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 160) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) * 1.1 + 0.04) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return KartColors(
        dark: dark,
        felt: dark ? oklchColor(0.27, 0.045, h) : oklchColor(0.9, 0.03, h),
        felt2: dark ? oklchColor(0.22, 0.04, h) : oklchColor(0.84, 0.035, h),
        surface: dark ? const Color(0xFF1C1B20) : const Color(0xFFFBF7EE),
        text: dark ? const Color(0xFFF2EAD8) : const Color(0xFF2A221B),
        muted: dark ? const Color(0xFFB9AE98) : const Color(0xFF6C6152),
        gold: dark ? gilt : const Color(0xFF8A6A1A),
        border: dark ? const Color(0x80E2B54B) : const Color(0x80966E1E),
        grid: dark ? const Color(0x1FF2EAD8) : const Color(0x1F2A221B),
        added: dark ? const Color(0xFF8EE39A) : const Color(0xFF2C7A3A),
        removed: dark ? const Color(0xFFFF8F80) : const Color(0xFFB4321F),
        gem: oklchColor(dark ? 0.7 : 0.55, c, h),
      );
    });
  }

  static KartColors? of(BuildContext context) => Theme.of(context).extension<KartColors>();

  @override
  KartColors copyWith() => this;

  @override
  KartColors lerp(KartColors? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData kartTheme(ThemeData base, KartColors k) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: tableFont, bodyColor: k.text, displayColor: k.text),
    colorScheme: base.colorScheme.copyWith(onSurface: k.text, surfaceContainer: k.surface),
    cardTheme: base.cardTheme.copyWith(
      color: k.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: k.border, width: 1.5)),
    ),
    extensions: [
      Palette(
        muted: k.muted,
        border: k.grid,
        chart: k.gem,
        added: k.added,
        removed: k.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: k.muted,
      ),
      k,
    ],
  );
}

/// The page in the layout: the felt, lit in the middle, kept as a picture
class KartPage extends StatelessWidget {
  final KartColors colors;
  final Widget child;

  const KartPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : kartTheme(base, colors);
    _themes[colors] = (base, theme);
    return CustomPaint(
      painter: _FeltPainter(colors),
      isComplex: true,
      willChange: false,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: tableFont, color: colors.text), child: child),
      ),
    );
  }
}

class _FeltPainter extends CustomPainter {
  final KartColors k;

  _FeltPainter(this.k);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(center: const Alignment(0, -0.6), radius: 1.1, colors: [k.felt, k.felt2], stops: const [0, 0.7])
            .createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FeltPainter old) => old.k != k;
}

/// Small capitals of the card names
TextStyle cardName({double size = 15, Color? color}) =>
    TextStyle(fontFamily: cardFont, fontSize: size, color: color, fontFeatures: const [FontFeature.disable('locl')]);

/// A card frame: gold edged, a gold line inside a thin gap
class KartFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool gem;

  const KartFrame({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.gem = false});

  @override
  Widget build(BuildContext context) {
    final k = KartColors.of(context)!;
    return CustomPaint(
      painter: _FramePainter(k, gem),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _FramePainter extends CustomPainter {
  final KartColors k;
  final bool gem;

  _FramePainter(this.k, this.gem);

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(box, Paint()..color = k.surface);
    canvas.drawRRect(
      box.deflate(0.75),
      Paint()
        ..color = k.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRRect(
      box.deflate(4),
      Paint()
        ..color = gilt.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke,
    );
    if (gem) paintGem(canvas, Offset(size.width - 20, 20), 8, k.gem);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.k != k || old.gem != gem;
}

/// A gem: a square turned on its point, light at its top, ringed in gold
void paintGem(Canvas canvas, Offset at, double half, Color color, {Color rim = gilt, double rimWidth = 1.5}) {
  final gem = Path()
    ..moveTo(at.dx, at.dy - half)
    ..lineTo(at.dx + half, at.dy)
    ..lineTo(at.dx, at.dy + half)
    ..lineTo(at.dx - half, at.dy)
    ..close();
  canvas.drawPath(
    gem,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, 0.45)!, color],
      ).createShader(Rect.fromCircle(center: at, radius: half)),
  );
  canvas.drawPath(
    gem,
    Paint()
      ..color = rim
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimWidth,
  );
}

/// A card: a card frame, its title in the cards' small capitals
class KartSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const KartSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final k = KartColors.of(context)!;
    return KartFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: cardName(size: 17, color: k.gold))),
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

/// A number one as a trading card: its name on a plate, its picture in the art window, a type line with its time and
/// its plays in the corner, framed in its rarity (the song legendary, the artist epic)
class TradingCard extends StatelessWidget {
  final Widget image;
  final String title;
  final String type;
  final String time;
  final int plays;
  final bool epic;

  const TradingCard({super.key, required this.image, required this.title, required this.type, required this.time, required this.plays, required this.epic});

  @override
  Widget build(BuildContext context) {
    final (a, b) = epic ? (const Color(0xFFB27AE6), const Color(0xFF4B1F78)) : (const Color(0xFFF0B43C), const Color(0xFF8A5A10));
    const plate = TextStyle(fontFamily: tableFont, fontSize: 9, fontWeight: FontWeight.w600, color: _faceInk, height: 1.2);
    return Container(
      width: 104,
      height: 146,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b, a]),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 5))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(color: _face, borderRadius: BorderRadius.circular(3)),
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: cardName(size: 9, color: _faceInk)),
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(2)),
                  clipBehavior: Clip.hardEdge,
                  alignment: Alignment.center,
                  child: epic ? SizedBox.square(dimension: 60, child: FittedBox(child: image)) : SizedBox.expand(child: FittedBox(fit: BoxFit.cover, child: image)),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                // Clear of the plays in the corner
                padding: const EdgeInsets.fromLTRB(4, 2, 26, 2),
                decoration: BoxDecoration(color: _face, borderRadius: BorderRadius.circular(3)),
                child: Row(
                  children: [
                    Expanded(child: Text(type, maxLines: 1, overflow: TextOverflow.ellipsis, style: plate)),
                    Text(time, style: plate),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              constraints: const BoxConstraints(minWidth: 24),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _frame,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: gilt, width: 1.5),
              ),
              child: Text('$plays', style: const TextStyle(fontFamily: tableFont, fontSize: 10, fontWeight: FontWeight.w700, color: gilt)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The rarity line under a number one's names
class Rarity extends StatelessWidget {
  final String text;
  final bool epic;

  const Rarity({super.key, required this.text, required this.epic});

  @override
  Widget build(BuildContext context) {
    final color = epic ? const Color(0xFF9B5FD8) : const Color(0xFFD8901E);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Transform.rotate(angle: math.pi / 4, child: Container(width: 7, height: 7, color: color)),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: TextStyle(fontFamily: tableFont, fontSize: 12.5, fontWeight: FontWeight.w600, color: color))),
        ],
      ),
    );
  }
}

/// A deck list's rank on a round gem in the row's own color
class RankGem extends StatelessWidget {
  final int rank;
  final Color color;

  const RankGem({super.key, required this.rank, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(center: const Alignment(-0.3, -0.4), colors: [Color.lerp(color, Colors.white, 0.5)!, color], stops: const [0, 0.7]),
      border: Border.all(color: gilt, width: 1.5),
    ),
    child: Text(
      '$rank',
      style: const TextStyle(fontFamily: tableFont, fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(color: Color(0x80000000), offset: Offset(0, 1))]),
    ),
  );
}

/// The days as stacks of cards, the top one face down, the highest starred with [peakLabel]; [labels] (null where a
/// day has none) under the ground
class CardStacks extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const CardStacks({super.key, required this.values, required this.labels, required this.peakLabel});

  @override
  Widget build(BuildContext context) {
    final k = KartColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    return SizedBox(
      height: 168,
      width: double.infinity,
      child: RepaintBoundary(child: CustomPaint(painter: _StackPainter(values, labels, most == 0 ? '' : peakLabel(peak, most), k))),
    );
  }
}

class _StackPainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String flag;
  final KartColors k;

  _StackPainter(this.values, this.labels, this.flag, this.k);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    const base = 140.0;
    const top = 34.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    final face = Paint()..color = _face;
    final edge = Paint()
      ..color = const Color(0xFF6B5A3A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    final back = Paint()..color = Color.lerp(k.gem, _frame, 0.4)!;
    final backEdge = Paint()
      ..color = gilt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (final (index, value) in values.indexed) {
      final x0 = index * cw + 1.2, cardW = cw - 2.4;
      if (index > last || value == 0) {
        canvas.drawRect(Rect.fromLTWH(x0, base - 2, cardW, 2), Paint()..color = k.grid);
        continue;
      }
      final cards = math.max(1, ((base - top) * value / most / 4).round());
      for (var c = 0; c < cards; c++) {
        final top = c == cards - 1;
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(x0 + (c % 2) * 0.6, base - 4 * (c + 1), cardW, top ? 5 : 3.4), const Radius.circular(1));
        canvas.drawRRect(r, top ? back : face);
        canvas.drawRRect(r, top ? backEdge : edge);
      }
      if (index == peak && flag.isNotEmpty) {
        final cx = x0 + cardW / 2, y = base - 4 * cards - 13;
        final star = Path();
        for (var p = 0; p < 10; p++) {
          final a = -math.pi / 2 + p * math.pi / 5, r = p.isEven ? 6.0 : 2.6;
          final point = Offset(cx + r * math.cos(a), y + r * math.sin(a));
          p == 0 ? star.moveTo(point.dx, point.dy) : star.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(star..close(), Paint()..color = gilt);
        final tag = TextPainter(
          text: TextSpan(text: flag, style: TextStyle(fontFamily: tableFont, fontSize: 12, fontWeight: FontWeight.w700, color: k.gold)),
          textDirection: TextDirection.ltr,
        )..layout();
        final right = cx < w * 0.62;
        tag.paint(canvas, Offset(right ? cx + 10 : cx - 10 - tag.width, y - tag.height / 2));
      }
    }
    canvas.drawLine(const Offset(0, base), Offset(w, base), Paint()..color = k.border);
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: tableFont, fontSize: 11, fontWeight: FontWeight.w600, color: k.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 7));
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) => old.k != k || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours as a wheel of 24 gems, each as large as its hour's plays, the shown one in gold
class GemWheelPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final KartColors k;

  GemWheelPainter({required this.hours, required this.shown, required this.k});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final rim = Paint()
      ..color = k.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(c, 108, rim);
    canvas.drawCircle(c, 76, rim);
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      final a = (hour + 0.5) * step;
      final at = c + Offset(92 * math.sin(a), -92 * math.cos(a));
      final half = value == 0 ? 3.0 : 4 + 8 * value / most;
      if (value == 0) {
        paintGem(canvas, at, half, k.grid, rim: k.border, rimWidth: 1);
      } else if (hour == shown) {
        paintGem(canvas, at, half, gilt, rim: const Color(0xFFFFF6D8));
      } else {
        paintGem(canvas, at, half, Color.lerp(k.surface, k.gem, 0.7)!, rimWidth: 1);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GemWheelPainter old) => old.shown != shown || old.hours != hours || old.k != k;
}
