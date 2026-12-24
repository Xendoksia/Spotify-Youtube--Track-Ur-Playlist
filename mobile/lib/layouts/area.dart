/// The pages a layout dresses: the statistics and the detail pages, as the desktop app's LayoutArea. Each takes
/// its wash in the chosen layout, Classic's MoodWash or a layout's own ground and theme.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../state/app_controller.dart';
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

/// A page's wash in the layout chosen in the settings (AppController.shownLayout)
class LayoutWash extends StatelessWidget {
  final ValueListenable<Mood?> mood;
  final Widget child;

  /// How far down Classic's wash reaches, as a share of the page
  final double reach;

  /// Another layout than the one chosen in the settings, as the home screen widget's ground draws each (widget_look.dart)
  final String? layout;

  const LayoutWash({super.key, required this.mood, required this.child, this.reach = 0.6, this.layout});

  @override
  Widget build(BuildContext context) {
    final layout = this.layout ?? AppScope.of(context).shownLayout;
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
