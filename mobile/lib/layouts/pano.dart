/// The Board layout (canvas "düzen temaları", Pano), as the desktop app's layouts/pano.css and pano.tsx: an airport's
/// departure board, dark by night and light by day. Numbers on flaps of their own that turn in when they change,
/// names on wide modules split across their middle, labels in condensed capitals, the number ones as the board's
/// first line, a lamp line under each row and the hours a grid of 24 cells lit by their plays.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const flapFont = 'BigShouldersDisplay';
const boardLabelFont = 'SairaCondensed';

/// The layout's colors, given to the pages it dresses as a theme extension
class PanoColors extends ThemeExtension<PanoColors> {
  final Color groundTop;
  final Color ground;
  final Color board;
  final Color flapHi;
  final Color flapLo;
  final Color letter;
  final Color split;
  final Color amber;
  final Color hotInk;
  final Color muted;
  final Color border;
  final Color grid;
  final Color added;
  final Color removed;

  /// The lamp in the page's color and the page's second color
  final Color lamp;
  final Color mood2;

  const PanoColors({
    required this.groundTop,
    required this.ground,
    required this.board,
    required this.flapHi,
    required this.flapLo,
    required this.letter,
    required this.split,
    required this.amber,
    required this.hotInk,
    required this.muted,
    required this.border,
    required this.grid,
    required this.added,
    required this.removed,
    required this.lamp,
    required this.mood2,
  });

  /// The colors made so far, by the page's colors in steps: a new period with a cover of nearly the same colors
  /// keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, PanoColors>{};

  factory PanoColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? mood?.chroma ?? 0.08, 0.02);
    return _made.putIfAbsent('$h $h2 $c2 ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      final lamp = dark ? oklchColor(0.8, 0.14, h) : oklchColor(0.55, 0.15, h);
      return PanoColors(
        groundTop: dark ? const Color(0xFF25282D) : const Color(0xFFD3D6DA),
        ground: dark ? const Color(0xFF1A1C20) : const Color(0xFFC2C5CA),
        board: dark ? const Color(0xFF141518) : const Color(0xFFE6E7E9),
        flapHi: dark ? const Color(0xFF26272B) : Colors.white,
        flapLo: dark ? const Color(0xFF1A1B1E) : const Color(0xFFF1F1EF),
        letter: dark ? const Color(0xFFF3F3F0) : const Color(0xFF141414),
        split: dark ? const Color(0xFF050506) : const Color(0xFFC4C6C9),
        amber: dark ? const Color(0xFFFFB000) : const Color(0xFFB56A00),
        hotInk: dark ? const Color(0xFF101113) : Colors.white,
        muted: dark ? const Color(0xFF9AA0A8) : const Color(0xFF5A6068),
        border: dark ? const Color(0xFF2F3237) : const Color(0xFFB3B6BB),
        grid: dark ? const Color(0xFF2A2C31) : const Color(0xFFC9CBCE),
        added: dark ? lamp : oklchColor(0.5, 0.15, h),
        removed: dark ? const Color(0xFFFF6A5C) : const Color(0xFFC4302B),
        lamp: lamp,
        mood2: oklchColor(dark ? 0.84 : 0.65, c2, h2),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static PanoColors? of(BuildContext context) => Theme.of(context).extension<PanoColors>();

  @override
  PanoColors copyWith() => this;

  @override
  PanoColors lerp(PanoColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: the board's panels with condensed labels
ThemeData panoTheme(ThemeData base, PanoColors p) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.letter, displayColor: p.letter),
    colorScheme: base.colorScheme.copyWith(onSurface: p.letter, surfaceContainer: p.board),
    cardTheme: base.cardTheme.copyWith(
      color: p.board,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: p.border)),
    ),
    extensions: [
      Palette(
        muted: p.muted,
        border: p.grid,
        chart: p.lamp,
        added: p.added,
        removed: p.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: p.muted,
      ),
      p,
    ],
  );
}

/// The page in the layout on its ground, with the layout's theme for everything on it
class PanoPage extends StatelessWidget {
  final PanoColors colors;
  final Widget child;

  const PanoPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : panoTheme(base, colors);
    _themes[colors] = (base, theme);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.groundTop, colors.ground],
          stops: const [0, 0.3],
        ),
      ),
      child: Theme(data: theme, child: DefaultTextStyle.merge(style: TextStyle(color: colors.letter), child: child)),
    );
  }
}

/// A label in condensed capitals
TextStyle boardLabel(BuildContext context, {double size = 11.5, Color? color}) => TextStyle(
      fontFamily: boardLabelFont,
      fontWeight: FontWeight.w600,
      fontSize: size,
      letterSpacing: size * 0.14,
      color: color ?? PanoColors.of(context)?.muted,
    );

BoxDecoration _flap(PanoColors p, {Color? lit}) => BoxDecoration(
      borderRadius: BorderRadius.circular(3),
      gradient: lit != null
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.flapHi, p.flapHi, p.flapLo, p.flapLo],
              stops: const [0, 0.5, 0.5, 1],
            ),
      color: lit,
      boxShadow: const [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1))],
    );

/// A line across a flap's middle, where it splits
class _Split extends StatelessWidget {
  final Color color;
  final double opacity;

  const _Split(this.color, {this.opacity = 1});

  @override
  Widget build(BuildContext context) => Positioned(
        left: 0,
        right: 0,
        top: 0,
        bottom: 0,
        child: Center(child: Container(height: 1, color: color.withValues(alpha: opacity))),
      );
}

/// A number with each character on a flap of its own; with [turn] the flaps turn in one after another when it changes
class Flaps extends StatelessWidget {
  final String text;
  final double size;
  final bool turn;

  const Flaps({super.key, required this.text, this.size = 26, this.turn = false});

  @override
  Widget build(BuildContext context) {
    final p = PanoColors.of(context)!;
    final style = TextStyle(fontFamily: flapFont, fontWeight: FontWeight.w800, fontSize: size, height: 1, color: p.letter);
    final chars = text.characters.toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, char) in chars.indexed) ...[
          if (index > 0) const SizedBox(width: 2),
          if (char == ' ')
            SizedBox(width: size * 0.3)
          else
            _maybeTurn(
              index,
              Container(
                width: size * 0.74,
                height: size * 1.24,
                decoration: _flap(p),
                child: Stack(
                  alignment: Alignment.center,
                  children: [Text(char, style: style), _Split(p.split)],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _maybeTurn(int index, Widget flap) {
    if (!turn) return flap;
    // Keyed by the text, so a new number turns its flaps in again
    return TweenAnimationBuilder<double>(
      key: ValueKey('$text$index'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 550 + index * 22),
      curve: Interval(index * 22 / (550 + index * 22), 1, curve: const Cubic(0.3, 0.7, 0.3, 1)),
      builder: (context, t, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 1 / 160)
          ..rotateX((1 - t) * -88 * math.pi / 180),
        child: child,
      ),
      child: flap,
    );
  }
}

/// A name on one wide module
class BoardModule extends StatelessWidget {
  final String text;
  final double size;
  final bool sub;
  final Color? lit;
  final Color? color;

  const BoardModule({super.key, required this.text, this.size = 15, this.sub = false, this.lit, this.color});

  @override
  Widget build(BuildContext context) {
    final p = PanoColors.of(context)!;
    return Container(
      padding: EdgeInsets.fromLTRB(size * 0.32, size * 0.16, size * 0.32, size * 0.12),
      decoration: _flap(p, lit: lit),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Text(
            text.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: flapFont,
              fontWeight: FontWeight.w800,
              fontSize: size,
              height: 1.1,
              letterSpacing: size * 0.03,
              color: color ?? (sub ? p.muted : p.letter),
            ),
          ),
          if (!sub) _Split(p.split, opacity: 0.5),
        ],
      ),
    );
  }
}

/// A name broken into up to two lines of about [width] letters
List<String> boardLines(String text, int width) {
  final lines = [''];
  for (final word in text.toUpperCase().split(' ')) {
    final joined = '${lines.last} $word'.trim();
    if (joined.length > width && lines.last.isNotEmpty) {
      lines.add(word);
    } else {
      lines[lines.length - 1] = joined;
    }
  }
  return lines.take(2).toList();
}

/// A card: the board's panel with its title in condensed capitals
class PanoSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const PanoSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: boardLabel(context)),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      );
}

/// The board's lamp: a small round light in the page's color
class BoardLamp extends StatelessWidget {
  const BoardLamp({super.key});

  @override
  Widget build(BuildContext context) {
    final p = PanoColors.of(context)!;
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: p.lamp,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: p.lamp, blurRadius: 8)],
      ),
    );
  }
}

/// A row's lamp line, as long as its share, in its [colors]
class LampLine extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const LampLine({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: share.clamp(0.0, 1.0),
          child: Container(
            height: 3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: LinearGradient(colors: [colors.$2, colors.$1]),
            ),
          ),
        ),
      );
}

/// The hours as a grid of 24 cells lit by their plays, the shown one framed in amber, and its hour and plays under it
class BoardHours extends StatelessWidget {
  final List<int> hours;
  final int shown;
  final String label;
  final String plays;
  final ValueChanged<int> onTouch;

  const BoardHours({
    super.key,
    required this.hours,
    required this.shown,
    required this.label,
    required this.plays,
    required this.onTouch,
  });

  @override
  Widget build(BuildContext context) {
    final p = PanoColors.of(context)!;
    final most = math.max(1, hours.fold(0, math.max));
    Widget cell(int hour) {
      final lit = hours[hour] / most;
      final hot = lit > 0.55;
      return Expanded(
        child: GestureDetector(
          onTap: () => onTouch(hour),
          child: Container(
            margin: const EdgeInsets.all(1.5),
            padding: const EdgeInsets.only(top: 3, bottom: 4),
            decoration: BoxDecoration(
              color: Color.lerp(p.flapLo, p.lamp, lit),
              borderRadius: BorderRadius.circular(3),
              border: hour == shown ? Border.all(color: p.amber, width: 2) : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  children: [
                    Text(hour.toString().padLeft(2, '0'),
                        style: boardLabel(context, size: 9, color: hot ? p.hotInk : p.muted).copyWith(letterSpacing: 0.3)),
                    FittedBox(
                      child: Text('${hours[hour]}',
                          style: TextStyle(
                              fontFamily: flapFont,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              height: 1,
                              color: hot ? p.hotInk : p.letter)),
                    ),
                  ],
                ),
                _Split(Colors.black, opacity: 0.45),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final row in const [0, 12]) Row(children: [for (var hour = row; hour < row + 12; hour++) cell(hour)]),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(label.toUpperCase(), style: boardLabel(context)),
            Flaps(text: '${shown.toString().padLeft(2, '0')}:00', size: 18),
            BoardModule(text: plays, size: 14, sub: true),
          ],
        ),
      ],
    );
  }
}
