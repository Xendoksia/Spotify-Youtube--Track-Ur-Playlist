/// Each layout's home screen widgets (WİDGET TEMA PLANI v2), Classic keeping the plain card the widget code draws
library;

import 'designs_epic.dart';
import 'designs_neon.dart';
import 'designs_retro.dart';
import 'spec.dart';

/// The layouts whose widgets are drawn as pictures
const designedLayouts = ['kart', 'uzay', 'fantazi', 'pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'plak', 'synth', 'siber', 'manga', 'ukiyo', 'cini', 'buyu'];

/// A layout's widgets for the theme's brightness and the app's language, none for Classic
WidgetDesign? widgetDesign(String layout, bool dark, String language) => switch (layout) {
      'kart' => KartWidget(dark, language),
      'uzay' => UzayWidget(dark, language),
      'fantazi' => FantaziWidget(dark, language),
      'pixel' => PixelWidget(dark, language),
      'kaset' => KasetWidget(dark, language),
      'hifi' => HifiWidget(dark, language),
      'bilet' => BiletWidget(dark, language),
      'jukebox' => JukeboxWidget(dark, language),
      'fanzin' => FanzinWidget(dark, language),
      'pano' => PanoWidget(dark, language),
      'tele' => TeleWidget(dark, language),
      'caz' => CazWidget(dark, language),
      'plak' => PlakWidget(dark, language),
      'synth' => SynthWidget(dark, language),
      'siber' => SiberWidget(dark, language),
      'manga' => MangaWidget(dark, language),
      'ukiyo' => UkiyoWidget(dark, language),
      'cini' => CiniWidget(dark, language),
      'buyu' => BuyuWidget(dark, language),
      _ => null,
    };
