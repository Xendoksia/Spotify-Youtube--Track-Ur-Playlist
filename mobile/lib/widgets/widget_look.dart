import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import '../data/mood.dart';
import '../layouts/area.dart';
import '../layouts/layouts.dart';
import '../theme/palette.dart';

/// The home screen widgets' sizes the grounds are drawn at, in logical pixels: Songlog 4 x 2 and Today 2 x 2
const widgetMainSize = Size(336, 168);
const widgetTodaySize = Size(168, 168);

/// The grounds are drawn at this many pixels a logical pixel (a 4 x 2 widget at 840 x 420)
const widgetPixelRatio = 2.5;

/// The card's corner, as the widgets' own (res/drawable/widget_ground.xml)
const widgetCorner = 24.0;

/// The colors a layout gives its cards: the ground, a card, its text, the muted text and the accent
class WidgetColors {
  final Color ground;
  final Color box;
  final Color text;
  final Color muted;
  final Color accent;

  const WidgetColors(this.ground, this.box, this.text, this.muted, this.accent);

  /// As the layout's page sets them (each layout's Theme: its card color, onSurface, Palette.muted and chart). A card
  /// seen through is laid over the ground, as the widget's boxes are opaque.
  factory WidgetColors.of(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final ground = theme.scaffoldBackgroundColor;
    final card = theme.cardTheme.color ?? theme.colorScheme.surfaceContainer;
    return WidgetColors(ground, Color.alphaBlend(card, ground), theme.colorScheme.onSurface, palette.muted, palette.chart);
  }

  Map<String, int> toMap() =>
      {'ground': ground.toARGB32(), 'box': box.toARGB32(), 'text': text.toARGB32(), 'muted': muted.toARGB32(), 'accent': accent.toARGB32()};
}

final _noMood = ValueNotifier<Mood?>(null);

/// A widget's ground in [layout]: its page drawn at the widget's [size] with the widget's rounded corners, as the
/// statistics page stands on it, and its colors told to [colors] as it builds
class WidgetGround extends StatelessWidget {
  final String layout;
  final Size size;
  final ValueChanged<WidgetColors>? colors;

  const WidgetGround({super.key, required this.layout, required this.size, this.colors});

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widgetCorner),
          child: ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: LayoutWash(
              mood: _noMood,
              layout: layout,
              child: Builder(builder: (context) {
                final found = WidgetColors.of(context);
                colors?.call(found);
                // A veil in the card's color from the left, where the song's words stand, so a busy ground (the
                // synthwave sun, the tiles, the map) leaves them readable
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [found.box.withValues(alpha: 0.72), found.box.withValues(alpha: 0.0)],
                      stops: const [0.0, 0.8],
                    ),
                  ),
                  child: const SizedBox.expand(),
                );
              }),
            ),
          ),
        ),
      );
}

/// The look the widgets take in the layout chosen: its colors and its two grounds as picture files, the Classic
/// layout without pictures (its plain card). Drawn once off screen, under [context]'s overlay, and only again when the
/// layout or the theme's brightness changes.
class WidgetLook {
  final String layout;
  final bool dark;
  final WidgetColors colors;
  final String mainGround;
  final String todayGround;

  const WidgetLook(this.layout, this.dark, this.colors, this.mainGround, this.todayGround);

  Map<String, Object?> toMap() => {
        'layout': layout,
        'colors': colors.toMap(),
        'mainGround': mainGround,
        'todayGround': todayGround,
      };

  static WidgetLook? _last;
  static Future<WidgetLook?>? _drawing;

  /// The look for [layout] in the current brightness, drawn when it is not the one drawn last
  static Future<WidgetLook?> of(BuildContext context, String layout) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final last = _last;
    if (last != null && last.layout == layout && last.dark == dark) return SynchronousFuture(last);
    return _drawing ??= _draw(context, layout, dark).then((look) {
      _drawing = null;
      if (look != null) _last = look;
      return look;
    }, onError: (Object _) {
      _drawing = null;
      return null;
    });
  }

  static Future<WidgetLook?> _draw(BuildContext context, String layout, bool dark) async {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final mainKey = GlobalKey();
    final todayKey = GlobalKey();
    WidgetColors? colors;
    // Off the screen's edge: laid out and painted, never seen
    final entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -4000,
              top: 0,
              child: RepaintBoundary(
                key: mainKey,
                child: WidgetGround(layout: layout, size: widgetMainSize, colors: (found) => colors = found),
              ),
            ),
            Positioned(
              left: -4000,
              top: widgetMainSize.height + 40,
              child: RepaintBoundary(key: todayKey, child: WidgetGround(layout: layout, size: widgetTodaySize)),
            ),
          ],
        ),
      ),
    );
    overlay.insert(entry);
    try {
      // Two frames: the grounds painted once into pictures (PaintedOnce) are ready by the second
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      final found = colors;
      if (found == null) return null;
      final folder = Directory('${(await getApplicationSupportDirectory()).path}/widget');
      await folder.create(recursive: true);
      Future<String> save(GlobalKey key, String name) async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: widgetPixelRatio);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        // A new name for each look, so the widget does not keep an old picture it read before
        final file = File('${folder.path}/$name-$layout-${dark ? 'dark' : 'light'}.png');
        await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
        return file.path;
      }

      if (layout == classicLayout) return WidgetLook(layout, dark, found, '', '');
      return WidgetLook(layout, dark, found, await save(mainKey, 'main'), await save(todayKey, 'today'));
    } finally {
      entry.remove();
    }
  }
}
