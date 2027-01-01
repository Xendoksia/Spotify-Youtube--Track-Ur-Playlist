/// Rows of choices whose selection mark slides to a newly chosen one instead of jumping there, as the desktop
/// app's Marker. Only the mark's transform moves.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layouts/bilet.dart';
import '../layouts/caz.dart';
import '../layouts/fanzin.dart';
import '../layouts/hifi.dart';
import '../layouts/jukebox.dart';
import '../layouts/kaset.dart';
import '../layouts/pano.dart';
import '../layouts/plak.dart';
import '../layouts/pixel.dart';
import '../layouts/synth.dart';
import '../layouts/fantazi.dart';
import '../layouts/uzay.dart';
import '../layouts/kart.dart';
import '../layouts/siber.dart';
import '../layouts/buyu.dart';
import '../layouts/cini.dart';
import '../layouts/ukiyo.dart';
import '../layouts/manga.dart';
import '../layouts/tele.dart';
import '../layouts/yama.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';

const _slide = Duration(milliseconds: 320);
const _slideCurve = Curves.easeOutCubic;

/// Equal segments in a rounded frame, with a filled thumb under the chosen one
class SlidingSegments<T> extends StatelessWidget {
  final List<T> values;

  /// The chosen one, none when null (the thumb then hides)
  final T? selected;
  final String Function(T value) label;
  final ValueChanged<T> onChanged;

  /// The thumb's color; the theme's accent by default
  final Color? color;

  /// A small icon before a segment's name (a lock on one that opens with Premium), none when null
  final IconData? Function(T value)? icon;

  /// A narrow last segment of only an icon, past a thin line (the statistics' calendar), which the thumb goes to
  /// when [endSelected]
  final IconData? endIcon;
  final String? endLabel;
  final bool endSelected;
  final VoidCallback? onEnd;

  static const _endWidth = 44.0;

  const SlidingSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.color,
    this.icon,
    this.endIcon,
    this.endLabel,
    this.endSelected = false,
    this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final thumb = color ?? theme.colorScheme.primary;
    final index = endSelected || selected == null ? -1 : values.indexOf(selected as T);
    final end = endIcon == null ? 0.0 : _endWidth;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - end) / values.length;
          // Under the end segment the thumb narrows to it
          final (left, thumbWidth) = endSelected ? (values.length * width, end) : (index * width, width);
          return Stack(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: thumbWidth),
                duration: _slide,
                curve: _slideCurve,
                builder: (context, thumbWidth, child) => TweenAnimationBuilder<double>(
                  tween: Tween(end: left),
                  duration: _slide,
                  curve: _slideCurve,
                  builder: (context, at, child) => Transform.translate(offset: Offset(at, 0), child: child),
                  child: Container(
                    width: thumbWidth,
                    decoration: BoxDecoration(color: thumb, borderRadius: BorderRadius.circular(17)),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, value) in values.indexed)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(17),
                        onTap: i == index ? null : () => onChanged(value),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: _slide,
                            style: theme.textTheme.labelLarge!.copyWith(
                              color: i == index ? Colors.white : theme.colorScheme.onSurface,
                              fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                            ),
                            child: switch (icon?.call(value)) {
                              final symbol? => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(symbol, size: 14, color: theme.colorScheme.onSurfaceVariant),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      label(value),
                                      maxLines: 1,
                                      overflow: TextOverflow.fade,
                                      softWrap: false,
                                    ),
                                  ),
                                ],
                              ),
                              null => Text(label(value), maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
                            },
                          ),
                        ),
                      ),
                    ),
                  if (endIcon case final symbol?) ...[
                    // A thin line before it, hidden while the thumb is on either side of it
                    AnimatedOpacity(
                      duration: _slide,
                      opacity: endSelected || index == values.length - 1 ? 0 : 1,
                      child: Container(width: 1, height: 18, color: palette.border),
                    ),
                    SizedBox(
                      width: end - 1,
                      child: Semantics(
                        button: true,
                        selected: endSelected,
                        label: endLabel,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: onEnd,
                          child: Center(
                            child: Icon(
                              symbol,
                              size: 18,
                              color: endSelected ? Colors.white : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class BarItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// The icon's name in a layout that draws its own (layouts/pixel.dart pixelIcons)
  final String name;

  const BarItem(this.icon, this.selectedIcon, this.label, [this.name = '']);
}

/// The bottom bar: a capsule floating above the page's foot, the chosen page's icon widening into a pill with its
/// name, the others only icons
class SlidingNavigationBar extends StatelessWidget {
  final List<BarItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  /// The page's color (the statistics' number one cover), which the chosen icon, its pill and the edge take at once,
  /// as the page's wash does (a color tween cannot end on no color, which left the bar an error box)
  final Color? color;

  const SlidingNavigationBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final surface = theme.colorScheme.surfaceContainer;
    final neutral = Color.lerp(surface, theme.colorScheme.onSurface, 0.07)!;
    final pill = color == null ? neutral : Color.lerp(neutral, color, 0.18)!;
    final edge = color == null ? palette.border : Color.lerp(palette.border, color, 0.45)!;
    // Five tabs (with Friends) sit closer, so the chosen one's label still fits a 360 wide phone
    final crowded = items.length > 4;
    // The Pixel layout draws the bar square, in a pixel frame, with pixel icons and letters
    final layout = context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier?.shownLayout;
    final pixel = layout == 'pixel';
    // The Cassette layout writes the chosen page's name by hand
    final kaset = layout == 'kaset';
    // The Hi-Fi layout engraves it
    final hifi = layout == 'hifi';
    // The Ticket layout prints it in condensed capitals
    final bilet = layout == 'bilet';
    // The Jukebox layout writes it in its script
    final jukebox = layout == 'jukebox';
    // The Zine layout writes it in marker
    final zine = layout == 'fanzin';
    // The Board layout on its flap letters, the Patch layout in collegiate letters
    final board = layout == 'pano';
    final patch = layout == 'yama';
    // The Teletext layout in its screen's letters, the Jazz layout in small lowercase
    final teletext = layout == 'tele';
    final jazz = layout == 'caz';
    // The Synthwave layout in wide letters, the Record Shop layout on its signs
    final synth = layout == 'synth';
    final shop = layout == 'plak';
    // The Space opera layout in the crawl's capitals, the High fantasy layout in the book's small capitals
    final space = layout == 'uzay';
    final book = layout == 'fantazi';
    final table = layout == 'kart';
    // The Cyberpunk layout in narrow spaced capitals
    final city = layout == 'siber';
    // The Wizard school layout in book letters, the Manga layout in rounded ones
    final hall = layout == 'buyu';
    final page = layout == 'manga';
    // The Tiles and marbling layout in kufi letters, the Woodblock print layout in the print's
    final tiles = layout == 'cini';
    final print = layout == 'ukiyo';
    final pixelEdge = Color.lerp(theme.colorScheme.onSurface, color ?? palette.chart, 0.35)!;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: pixel
              ? ShapeDecoration(
                  color: surface,
                  shape: PixelBorder(color: pixelEdge, inner: edge),
                  shadows: const [BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 8))],
                )
              : BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: edge),
                  boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 8))],
                ),
          // What is left for the chosen tab's name once every icon and padding has its room: a wide layout's
          // letters (the Hi-Fi layout's engraved capitals) are shrunk to it rather than overflow a 360 wide phone
          child: LayoutBuilder(builder: (context, box) {
            final icon = pixel ? 20.0 : 22.0;
            final others = (items.length - 1) * ((crowded ? 8 : 13) * 2 + icon + 2);
            final room = math.max(0.0, box.maxWidth - others - ((crowded ? 12 : 16) * 2 + icon + 2 + 8) - 2);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (i, item) in items.indexed)
                  Semantics(
                    button: true,
                    selected: i == selected,
                    label: item.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => onSelected(i),
                      child: AnimatedContainer(
                        duration: _slide,
                        curve: _slideCurve,
                        height: 48,
                        padding: EdgeInsets.symmetric(horizontal: i == selected ? (crowded ? 12 : 16) : (crowded ? 8 : 13)),
                        decoration: BoxDecoration(
                          color: i == selected ? pill : pill.withValues(alpha: 0),
                          borderRadius: BorderRadius.circular(pixel ? 0 : 24),
                          border: Border.all(color: i == selected ? edge : edge.withValues(alpha: 0)),
                        ),
                        child: AnimatedSize(
                          duration: _slide,
                          curve: _slideCurve,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (pixel)
                                PixelIcon(name: item.name, color: i == selected ? color ?? palette.chart : palette.muted)
                              else
                                Icon(
                                  i == selected ? item.selectedIcon : item.icon,
                                  color: i == selected ? color ?? palette.chart : palette.muted,
                                  size: 22,
                                ),
                              if (i == selected) ...[
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: room),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      hifi || bilet || board || patch || synth || space || city ? item.label.toUpperCase() : jazz ? item.label.toLowerCase() : item.label,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: pixel ? pixelFont : kaset ? handFont : hifi ? engraveFont : bilet ? condFont : jukebox ? scriptFont : zine ? markerFont : board ? flapFont : patch ? varsityFont : teletext ? teleFont : jazz ? geoFont : synth ? wideFont : shop ? signFont : space ? crawlFont : book ? capsFont : table ? cardFont : city ? dataFont : hall ? spectralFont : page ? roundFont : tiles ? kufiFont : print ? hinaFont : null,
                                        fontSize: kaset || bilet || board ? 16 : hifi ? 10 : patch || synth || shop || space ? 12 : teletext ? 19 : book ? 15 : 14,
                                        letterSpacing: hifi || bilet || city ? 1 : null,
                                        fontWeight: space || city || page ? FontWeight.w700 : kaset || hifi || jukebox || zine || patch || synth || shop || book ? FontWeight.w400 : bilet ? FontWeight.w700 : board ? FontWeight.w800 : FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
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
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
