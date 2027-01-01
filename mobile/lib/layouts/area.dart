/// The pages a layout dresses: the statistics and the detail pages, as the desktop app's LayoutArea. Each takes
/// its wash in the chosen layout, Classic's MoodWash or a layout's own ground and theme.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';
import 'bilet.dart';
import 'buyu.dart';
import 'caz.dart';
import 'cini.dart';
import 'fantazi.dart';
import 'kart.dart';
import 'fanzin.dart';
import 'hifi.dart';
import 'jukebox.dart';
import 'kaset.dart';
import 'layouts.dart';
import 'manga.dart';
import 'pano.dart';
import 'plak.dart';
import 'pixel.dart';
import 'siber.dart';
import 'synth.dart';
import 'tele.dart';
import 'ukiyo.dart';
import 'uzay.dart';
import 'yama.dart';

/// The layout of the page a part is on, for the parts a layout draws in its own way: Classic outside the pages a
/// layout dresses
class LayoutArea extends InheritedWidget {
  final String layout;

  const LayoutArea({super.key, required this.layout, required super.child});

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayoutArea>()?.layout ?? classicLayout;

  @override
  bool updateShouldNotify(LayoutArea old) => old.layout != layout;
}

/// A screen opened over the tabs (a friend's page, the account's data) in the chosen layout: its wash behind a
/// see-through Scaffold and app bar, as the detail pages lie on theirs. Wrapped round the route's screen, so the
/// screen reads the layout's theme and palette from its own context.
class LayoutScreen extends StatelessWidget {
  final Widget child;

  /// A screen whose words lie on the ground with no card between (the photo credits, the not counted list), all
  /// taking the ground's ink (OnGround)
  final bool ground;

  const LayoutScreen({super.key, required this.child, this.ground = false});

  // A page of its own color has none here, so every screen shares one that never changes
  static final _plain = ValueNotifier<Mood?>(null);

  @override
  Widget build(BuildContext context) => LayoutWash(
        mood: _plain,
        child: Builder(builder: (context) {
          final theme = Theme.of(context);
          return Theme(
            data: theme.copyWith(
              scaffoldBackgroundColor: Colors.transparent,
              appBarTheme: theme.appBarTheme.copyWith(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                titleTextStyle: switch (groundHalo(context)) {
                  final halo? => (theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge)?.copyWith(shadows: halo),
                  null => theme.appBarTheme.titleTextStyle,
                },
              ),
            ),
            child: ground ? OnGround(child: child) : child,
          );
        }),
      );
}

/// Words right on a layout's ground between its cards (a page's title, a section's label, a friend's name): the
/// High fantasy map by night is dark sepia under light parchment cards, so these take the ground's ink there, as
/// the desktop app's fantazi.css gives its ground-page. Every other layout writes its ground and cards in one ink.
class OnGround extends StatelessWidget {
  final WidgetBuilder builder;

  OnGround({super.key, required Widget child}) : builder = ((_) => child);

  /// Built from the ground's theme, for words that read their colors from the context
  const OnGround.builder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    // The Tiles and marbling layout's ebru at the top: a halo of its glaze keeps the words apart from its colors
    if (groundHalo(context) case final halo?) {
      return DefaultTextStyle.merge(style: TextStyle(shadows: halo), child: Builder(builder: builder));
    }
    final f = FantaziColors.of(context);
    if (f == null || f.groundInk == f.ink) return builder(context);
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(bodyColor: f.groundInk, displayColor: f.groundInk),
        colorScheme: theme.colorScheme.copyWith(
          onSurface: f.groundInk,
          onSurfaceVariant: f.groundInk2,
          surfaceContainer: Color.lerp(f.paper, f.groundInk, 0.08),
          surfaceContainerHighest: Color.lerp(f.paper, f.groundInk, 0.14),
        ),
        iconTheme: theme.iconTheme.copyWith(color: f.groundInk),
        extensions: [
          ...theme.extensions.values.where((extension) => extension is! Palette),
          Palette(
            muted: f.groundInk2,
            border: palette.border,
            chart: palette.chart,
            added: palette.added,
            removed: palette.removed,
            unplayable: palette.unplayable,
            playable: palette.playable,
            initial: palette.initial,
          ),
        ],
      ),
      child: DefaultTextStyle.merge(style: TextStyle(color: f.groundInk), child: Builder(builder: builder)),
    );
  }
}

/// The halo round words on a busy layout ground (the ebru of Tiles and marbling), as the desktop app's cini.css gives
/// the titles over it; null on the other layouts
List<Shadow>? groundHalo(BuildContext context) {
  final cini = CiniColors.of(context);
  if (cini == null) return null;
  return [
    Shadow(color: cini.glaze, blurRadius: 2),
    Shadow(color: cini.glaze, blurRadius: 8),
    Shadow(color: cini.glaze, blurRadius: 14),
  ];
}

/// A page's wash in the layout chosen in the settings (AppController.shownLayout)
class LayoutWash extends StatelessWidget {
  final ValueListenable<Mood?> mood;
  final Widget child;

  /// How far down Classic's wash reaches, as a share of the page
  final double reach;

  const LayoutWash({super.key, required this.mood, required this.child, this.reach = 0.6});

  @override
  Widget build(BuildContext context) {
    final layout = AppScope.of(context).shownLayout;
    final page = LayoutArea(layout: layout, child: child);
    final brightness = Theme.of(context).brightness;
    if (layout == 'uzay') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = UzayColors.from(mood, brightness);
          return MoodColor(color: colors.bracket, child: UzayPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'cini') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = CiniColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: CiniPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'ukiyo') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = UkiyoColors.from(mood, brightness);
          return MoodColor(color: colors.wave, child: UkiyoPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'buyu') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = BuyuColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: BuyuPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'manga') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = MangaColors.from(mood, brightness);
          return MoodColor(color: colors.spot, child: MangaPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'siber') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = SiberColors.from(mood, brightness);
          return MoodColor(color: colors.sign, child: SiberPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'kart') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = KartColors.from(mood, brightness);
          return MoodColor(color: colors.gem, child: KartPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'fantazi') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = FantaziColors.from(mood, brightness);
          return MoodColor(color: colors.tint, child: FantaziPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'synth') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = SynthColors.from(mood, brightness);
          return MoodColor(color: colors.neon, child: SynthPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'plak') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = PlakColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: PlakPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'tele') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = TeleColors.from(mood);
          return MoodColor(color: colors.tt, child: TelePage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'caz') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = CazColors.from(mood, brightness);
          return MoodColor(color: colors.block, child: CazPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'pano') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = PanoColors.from(mood, brightness);
          return MoodColor(color: colors.lamp, child: PanoPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'yama') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = YamaColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: YamaPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'fanzin') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = FanzinColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: FanzinPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'jukebox') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = JukeboxColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: JukeboxPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'bilet') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = BiletColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: BiletPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'hifi') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = HifiColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: HifiPage(colors: colors, child: child!));
        },
      );
    }
    if (layout == 'kaset') {
      return ValueListenableBuilder<Mood?>(
        valueListenable: mood,
        child: RepaintBoundary(child: page),
        builder: (context, mood, child) {
          final colors = KasetColors.from(mood, brightness);
          return MoodColor(color: colors.mood, child: KasetPage(colors: colors, child: child!));
        },
      );
    }
    if (layout != 'pixel') return MoodWash(mood: mood, reach: reach, child: page);
    return ValueListenableBuilder<Mood?>(
      valueListenable: mood,
      child: RepaintBoundary(child: page),
      builder: (context, mood, child) {
        final colors = PixelColors.from(mood, brightness);
        // The accents in the layout's lightness for the page's color
        return MoodColor(
          color: colors.peak,
          child: PixelPage(colors: colors, child: child!),
        );
      },
    );
  }
}
