import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/layouts/bilet.dart';
import 'package:playlist_tracker/layouts/caz.dart';
import 'package:playlist_tracker/layouts/fanzin.dart';
import 'package:playlist_tracker/layouts/hifi.dart';
import 'package:playlist_tracker/layouts/jukebox.dart';
import 'package:playlist_tracker/layouts/kaset.dart';
import 'package:playlist_tracker/layouts/pano.dart';
import 'package:playlist_tracker/layouts/plak.dart';
import 'package:playlist_tracker/layouts/pixel.dart';
import 'package:playlist_tracker/layouts/synth.dart';
import 'package:playlist_tracker/layouts/fantazi.dart';
import 'package:playlist_tracker/layouts/kart.dart';
import 'package:playlist_tracker/layouts/siber.dart';
import 'package:playlist_tracker/layouts/buyu.dart';
import 'package:playlist_tracker/layouts/manga.dart';
import 'package:playlist_tracker/layouts/cini.dart';
import 'package:playlist_tracker/layouts/ukiyo.dart';
import 'package:playlist_tracker/layouts/uzay.dart';
import 'package:playlist_tracker/layouts/tele.dart';
import 'package:playlist_tracker/layouts/yama.dart';
import 'package:playlist_tracker/screens/listening/listening_chart.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/cards.dart';
import 'package:playlist_tracker/widgets/hour_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The layout's letters as on the phone, so a text is as wide there
Future<void> loadLayoutFonts() async {
  final pixel = FontLoader(pixelFont);
  for (final weight in ['400', '600', '700']) {
    pixel.addFont(Future.value(ByteData.sublistView(File('assets/fonts/PixelifySans-$weight.ttf').readAsBytesSync())));
  }
  await pixel.load();
  final hand = FontLoader(handFont)
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/PatrickHand-400.ttf').readAsBytesSync())));
  await hand.load();
  final print = FontLoader(printFont)
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/SairaExtraCondensed-700.ttf').readAsBytesSync())));
  await print.load();
  final dot = FontLoader(dotFont)
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Doto-800.ttf').readAsBytesSync())));
  await dot.load();
  final engrave = FontLoader(engraveFont)
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Michroma-400.ttf').readAsBytesSync())));
  await engrave.load();
  for (final (family, files) in [
    (slabFont, ['AlfaSlabOne-400']),
    (condFont, ['BarlowCondensed-500', 'BarlowCondensed-600', 'BarlowCondensed-700']),
    (serialFont, ['MartianMono-400']),
    (scriptFont, ['Shrikhand-400']),
    (heavyFont, ['ArchivoBlack-400']),
    (narrowFont, ['ArchivoNarrow-600', 'ArchivoNarrow-700']),
    (cutFont, ['Anton']),
    (markerFont, ['SedgwickAve-400']),
    (flapFont, ['BigShouldersDisplay-800']),
    (boardLabelFont, ['SairaCondensed-600']),
    (varsityFont, ['Graduate-400']),
    (metalFont, ['NewRocker-400']),
    (teleFont, ['VT323-400']),
    (tallFont, ['LeagueGothic-400']),
    (geoFont, ['Jost-400', 'Jost-600']),
    (wideFont, ['Audiowide-400']),
    (petchFont, ['ChakraPetch-400', 'ChakraPetch-600']),
    (signFont, ['Bungee-400']),
    (shopHand, ['Caveat']),
    (crawlFont, ['NewsCycle-400', 'NewsCycle-700']),
    (techFont, ['Oxanium-600']),
    (bookFont, ['Alegreya-400', 'Alegreya-500', 'Alegreya-400italic']),
    (capsFont, ['AlegreyaSC-500', 'AlegreyaSC-700']),
    (quillFont, ['Fondamento-400italic']),
    (runeFont, ['NotoSansRunic-400']),
    (cardFont, ['MarcellusSC-400']),
    (tableFont, ['Signika-400', 'Signika-600', 'Signika-700']),
    (tubeFont, ['Monoton-400']),
    (glitchFont, ['Tektur-700']),
    (dataFont, ['Rajdhani-500', 'Rajdhani-700']),
    (gothicFont, ['GrenzeGotisch-600']),
    (spectralFont, ['Spectral-400', 'Spectral-600', 'Spectral-400italic']),
    (inkFont, ['DelaGothicOne-400']),
    (roundFont, ['MPLUSRounded1c-500', 'MPLUSRounded1c-700']),
    (kufiFont, ['ReemKufi-Variable']),
    (amiriFont, ['Amiri-400', 'Amiri-700']),
    (hinaFont, ['HinaMincho-400']),
    (sawarabiFont, ['SawarabiMincho-400']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$file.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
}

const _hours = [10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 19, 29, 28, 10, 33, 81, 68, 39, 5, 33, 15, 5];
const _days = [24, 48, 4, 32, 47, 1, 20, 12, 15, 41, 54, 80, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

/// The statistics' top in a layout at the phone's width: tiles, the number one, a list, the days and the hours
Widget _statistics(Color peak, Color mid) {
  final rows = [
    const Ranked('a', 'Glass Harbor', 'Velvet Static', 15, 45),
    const Ranked('b', 'Ember Lines', 'Northern Arcs', 14, 44),
    const Ranked('c', 'Quiet Engines', 'Juniper Lane', 12, 31),
  ];
  return Builder(
      builder: (context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: StatTile.count(label: 'Çalma', name: 'plays', count: 378, format: (v) => '$v', note: '▼ %3  önceki aya göre')),
              const SizedBox(width: 10),
              Expanded(child: StatTile.count(label: 'Farklı şarkı', name: 'tracks', place: 2, count: 165, format: (v) => '$v', note: '▲ %17  önceki aya göre')),
            ],
          ),
          const SizedBox(height: 12),
          HeroCard(
            caption: 'En çok dinlenen şarkı',
            title: 'Slow Orbit',
            subtitle: 'Kestrel Bay',
            detail: '20 çalma · 1 sa 19 dk',
            change: const RankChange(ChangeKind.up, 5),
            plays: 20,
            second: 15,
            image: Container(width: 84, height: 84, color: peak),
            onTap: () {},
          ),
          const SizedBox(height: 8),
          HeroCard(
            caption: 'En çok dinlenen sanatçı',
            title: 'Kestrel Bay',
            subtitle: '9 farklı şarkı',
            detail: '41 çalma · 2 sa 30 dk',
            change: const RankChange(ChangeKind.same),
            image: Container(width: 84, height: 84, color: mid),
            round: true,
            plays: 41,
            second: 30,
            onTap: () {},
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Diğer favori şarkılar',
            side: 'A tarafı',
            meta: 'No 2–4',
            child: RankedList(rows: rows, firstRank: 2, colors: (peak, mid)),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Günlere göre çalma',
            child: ListeningChart(
              period: Period.month,
              buckets: [for (final (i, d) in _days.indexed) Bucket(DateTime(2026, 12, i + 1), d * 3, d)],
              plays: true,
              values: true,
            ),
          ),
          const SizedBox(height: 12),
          const SectionCard(title: 'Günün saatleri', child: HourClock(hours: _hours)),
        ],
      ),
  );
}

/// [content] dressed as the layout dresses the statistics on the phone, given the layout's two accents
Widget dressPage(String layout, Brightness brightness, Widget Function(Color peak, Color mid) content) {
  Widget page(Widget Function(Widget child) dress, Color peak, Color mid) => dress(content(peak, mid));
  const mood = Mood(195.7, 0.1, hue2: 30, chroma2: 0.12);
  final pixel = PixelColors.from(mood, brightness);
  final kaset = KasetColors.from(mood, brightness);
  final hifi = HifiColors.from(mood, brightness);
  final bilet = BiletColors.from(mood, brightness);
  final jukebox = JukeboxColors.from(mood, brightness);
  final zine = FanzinColors.from(mood, brightness);
  final board = PanoColors.from(mood, brightness);
  final yama = YamaColors.from(mood, brightness);
  final teletext = TeleColors.from(mood);
  final jazz = CazColors.from(mood, brightness);
  final synth = SynthColors.from(mood, brightness);
  final shop = PlakColors.from(mood, brightness);
  final space = UzayColors.from(mood, brightness);
  final book = FantaziColors.from(mood, brightness);
  final table = KartColors.from(mood, brightness);
  final city = SiberColors.from(mood, brightness);
  final hall = BuyuColors.from(mood, brightness);
  final inked = MangaColors.from(mood, brightness);
  final tiles = CiniColors.from(mood, brightness);
  final print = UkiyoColors.from(mood, brightness);
  fantaziPlaces.value = const ['Aralık Denizi', 'Kestrel Bay Dağları', 'Velvet Static Ormanı', 'Northern Arcs Gölü', 'Juniper Lane Kıyısı'];
  return layout == 'cini'
      ? page((child) => CiniPage(colors: tiles, child: child), tiles.mood, tiles.turq)
      : layout == 'ukiyo'
      ? page((child) => UkiyoPage(colors: print, child: child), print.wave, print.ochre)
      : layout == 'buyu'
      ? page((child) => BuyuPage(colors: hall, child: child), hall.mood, hall.gold)
      : layout == 'manga'
      ? page((child) => MangaPage(colors: inked, child: child), inked.spot, inked.ink)
      : layout == 'siber'
      ? page((child) => SiberPage(colors: city, child: child), city.sign, city.neonB)
      : layout == 'kart'
      ? page((child) => KartPage(colors: table, child: child), table.gem, gilt)
      : layout == 'uzay'
      ? page((child) => UzayPage(colors: space, child: child), space.bracket, space.holo)
      : layout == 'fantazi'
      ? page((child) => FantaziPage(colors: book, child: child), book.tint, book.seal2)
      : layout == 'pixel'
      ? page((child) => PixelPage(colors: pixel, child: child), pixel.peak, pixel.mid)
      : layout == 'synth'
      ? page((child) => SynthPage(colors: synth, child: child), synth.neon, synth.neon2)
      : layout == 'plak'
      ? page((child) => PlakPage(colors: shop, child: child), shop.mood, shop.mood2)
      : layout == 'tele'
      ? page((child) => TelePage(colors: teletext, child: child), teletext.tt, teleCyan)
      : layout == 'caz'
      ? CazCatalog(number: 'SNG-1226', child: page((child) => CazPage(colors: jazz, child: child), jazz.block, jazz.block2))
      : layout == 'pano'
      ? page((child) => PanoPage(colors: board, child: child), board.lamp, board.mood2)
      : layout == 'yama'
      ? BiletPeriod(
          title: '1–31 Aralık 2026',
          child: page((child) => YamaPage(colors: yama, child: child), yama.mood, yama.mood2),
        )
      : layout == 'fanzin'
      ? page((child) => FanzinPage(colors: zine, child: child), zine.mood, zine.grid)
      : layout == 'jukebox'
      ? page((child) => JukeboxPage(colors: jukebox, child: child), jukebox.mood, jukebox.mood2)
      : layout == 'bilet'
      ? BiletPeriod(
          title: '1–31 Aralık 2026',
          child: page((child) => BiletPage(colors: bilet, child: child), bilet.mood, bilet.mood2),
        )
      : layout == 'hifi'
      ? page((child) => HifiPage(colors: hifi, child: child), hifi.mood, hifi.mood2)
      : KasetProgress(
          progress: (passed: 13, days: 31),
          child: page((child) => KasetPage(colors: kaset, child: child), kaset.mood, kaset.mood2),
        );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadLayoutFonts();
  });

  for (final (layout, brightness) in [for (final l in ['pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'synth', 'plak', 'uzay', 'fantazi', 'kart', 'siber', 'buyu', 'manga', 'cini', 'ukiyo']) for (final b in Brightness.values) (l, b)]) {
    testWidgets('the $layout layout draws the statistics on a phone (${brightness.name})', (tester) async {
      SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr'});
      final controller = AppController(Repository());
      await controller.load();
      tester.view.physicalSize = const Size(360 * 2, 1500 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final page = dressPage(layout, brightness, _statistics);
      final shot = GlobalKey();
      await tester.pumpWidget(AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildTheme(brightness),
          locale: const Locale('tr'),
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: RepaintBoundary(key: shot, child: page)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // LAYOUT_SHOTS=<folder> saves the picture to look at
      final folder = Platform.environment['LAYOUT_SHOTS'];
      if (folder != null) {
        await tester.runAsync(() async {
          final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$folder/$layout-${brightness.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    });
  }
}
