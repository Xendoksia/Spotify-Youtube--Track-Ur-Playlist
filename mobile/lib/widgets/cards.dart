import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../data/stats.dart';
import '../l10n/strings.dart';
import '../layouts/bilet.dart';
import '../layouts/buyu.dart';
import '../layouts/caz.dart';
import '../layouts/cini.dart';
import '../layouts/fantazi.dart';
import '../layouts/fanzin.dart';
import '../layouts/hifi.dart';
import '../layouts/jukebox.dart';
import '../layouts/kart.dart';
import '../layouts/kaset.dart';
import '../layouts/manga.dart';
import '../layouts/pano.dart';
import '../layouts/plak.dart';
import '../layouts/pixel.dart';
import '../layouts/siber.dart';
import '../layouts/synth.dart';
import '../layouts/tele.dart';
import '../layouts/ukiyo.dart';
import '../layouts/uzay.dart';
import '../layouts/yama.dart';
import '../theme/palette.dart';
import 'format.dart';
import 'sparkline.dart';

/// A card with a title, the building block of every page
class SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  /// The side of the tape a list is on in the Cassette layout ("A tarafı"), shown only there
  final String? side;

  /// The numbers a list's tickets run through in the Ticket layout ("No 2–10"), shown only there
  final String? meta;

  const SectionCard({super.key, required this.title, required this.child, this.trailing, this.side, this.meta});

  @override
  Widget build(BuildContext context) {
    if (PixelColors.of(context) != null) return PixelSection(title: title, trailing: trailing, child: child);
    if (KasetColors.of(context) != null) return KasetSection(title: title, side: side, trailing: trailing, child: child);
    if (HifiColors.of(context) != null) return HifiSection(title: title, trailing: trailing, child: child);
    if (BiletColors.of(context) != null) return BiletSection(title: title, meta: meta, trailing: trailing, child: child);
    if (JukeboxColors.of(context) != null) return JukeboxSection(title: title, trailing: trailing, child: child);
    if (FanzinColors.of(context) != null) return FanzinSection(title: title, trailing: trailing, child: child);
    if (PanoColors.of(context) != null) return PanoSection(title: title, trailing: trailing, child: child);
    if (TeleColors.of(context) != null) return TeleSection(title: title, trailing: trailing, child: child);
    if (KartColors.of(context) != null) return KartSection(title: title, trailing: trailing, child: child);
    if (SiberColors.of(context) != null) return SiberSection(title: title, trailing: trailing, child: child);
    if (CiniColors.of(context) != null) return CiniSection(title: title, trailing: trailing, child: child);
    if (UkiyoColors.of(context) != null) return UkiyoSection(title: title, trailing: trailing, child: child);
    if (BuyuColors.of(context) != null) return BuyuSection(title: title, trailing: trailing, child: child);
    if (MangaColors.of(context) != null) return MangaSection(title: title, trailing: trailing, child: child);
    if (UzayColors.of(context) != null) return UzaySection(title: title, trailing: trailing, child: child);
    if (FantaziColors.of(context) != null) return FantaziSection(title: title, trailing: trailing, child: child);
    if (SynthColors.of(context) != null) return SynthSection(title: title, trailing: trailing, child: child);
    if (PlakColors.of(context) != null) return PlakSection(title: title, trailing: trailing, child: child);
    if (CazColors.of(context) != null) return CazSection(title: title, trailing: trailing, child: child);
    if (YamaColors.of(context) != null) return YamaSection(title: title, trailing: trailing, child: child);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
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

/// A number with its label, e.g. 128 plays
class StatTile extends StatelessWidget {
  final String label;
  final String value;

  /// A number counting from the one shown before to [count] (formatted by [format])
  final int? count;
  final String Function(int value)? format;

  /// The change against the previous period, under the number
  final String? note;

  /// The value per day (or month) of the period, drawn as a line under it
  final List<TrendPoint>? trend;

  const StatTile({super.key, required this.label, required this.value, this.note, this.place = 0, this.name = ''})
    : count = null,
      format = null,
      trend = null;

  /// The tile's place in its row of tiles, which some layouts color by (the Jazz layout's blocks)
  final int place;

  /// What the tile counts (plays, time, tracks, artists, first, last), which the Woodblock print layout writes in
  /// Japanese
  final String name;

  const StatTile.count({
    super.key,
    required this.label,
    required int this.count,
    required this.format,
    this.note,
    this.trend,
    this.place = 0,
    this.name = '',
  }) : value = '';

  @override
  Widget build(BuildContext context) {
    final kaset = KasetColors.of(context);
    // The Cassette layout writes the number in ballpoint on ruled stock, under its printed label
    final style = kaset != null
        ? TextStyle(fontFamily: handFont, fontSize: 34, height: 1.1, color: kaset.ink)
        : Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600);
    final pixel = PixelColors.of(context) != null;
    final share = pixel && note != null ? previousShare(note!) : null;
    if (HifiColors.of(context) case final hifi?) return _hifi(context, hifi);
    if (BiletColors.of(context) case final bilet?) return _bilet(context, bilet);
    if (JukeboxColors.of(context) != null) return _jukebox(context);
    if (FanzinColors.of(context) case final zine?) return _fanzin(context, zine);
    if (PanoColors.of(context) case final board?) return _pano(context, board);
    if (TeleColors.of(context) case final tt?) return _tele(context, tt);
    if (KartColors.of(context) case final table?) return _kart(context, table);
    if (SiberColors.of(context) case final city?) return _siber(context, city);
    if (CiniColors.of(context) case final tiles?) return _cini(context, tiles);
    if (UkiyoColors.of(context) case final print?) return _ukiyo(context, print);
    if (BuyuColors.of(context) case final hall?) return _buyu(context, hall);
    if (MangaColors.of(context) case final page?) return _manga(context, page);
    if (UzayColors.of(context) case final space?) return _uzay(context, space);
    if (FantaziColors.of(context) case final book?) return _fantazi(context, book);
    if (SynthColors.of(context) case final synth?) return _synth(context, synth);
    if (PlakColors.of(context) case final shop?) return _plak(context, shop);
    if (CazColors.of(context) case final jazz?) return _caz(context, jazz);
    if (YamaColors.of(context) case final yama?) return _yama(context, yama);
    final content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (kaset != null)
              Padding(
                padding: const EdgeInsets.only(right: 34),
                child: Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: printStyle(context)),
              )
            else
              Text(
                pixel ? label.toUpperCase() : label,
                style: TextStyle(color: Palette.of(context).muted, fontSize: pixel ? 11 : 13, letterSpacing: pixel ? 0.5 : null),
              ),
            const SizedBox(height: 4),
            if (count == null)
              // One line in every tile, a long date shrinking to fit instead of wrapping and growing its tile
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: style, maxLines: 1, softWrap: false),
              )
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, shown, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(format!(shown.round()), style: style, maxLines: 1, softWrap: false),
                ),
              ),
            if (share != null) PixelMeter(share: share),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(pixel ? note!.toUpperCase() : note!,
                  style: kaset != null
                      ? TextStyle(color: kaset.pencil, fontSize: 14)
                      : TextStyle(color: Palette.of(context).muted, fontSize: pixel ? 10 : 12)),
            ],
            if (trend != null) Sparkline(points: trend!),
          ],
        ),
      );
    return Card(child: kaset != null ? KasetStock(child: content) : content);
  }
}

extension on StatTile {
  /// The Tiles and marbling layout's tile: a glazed tile, its label in small capitals over the number in kufi letters
  Widget _cini(BuildContext context, CiniColors k) => GlazedTile(
    child: Column(
      children: [
        Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: TextStyle(fontFamily: amiriFont, fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: k.cobalt)),
        const SizedBox(height: 2),
        _counted((text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false, style: kufi(size: 27, color: k.ink)))),
        if (note != null)
          Text(note!, maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontFamily: amiriFont, fontSize: 12.5, color: k.muted, height: 1.2)),
      ],
    ),
  );

  /// The Woodblock print layout's tile: a shoji screen, its word in Japanese on a vermilion slip in the corner
  Widget _ukiyo(BuildContext context, UkiyoColors u) => ShojiFrame(
    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: sawarabiFont, fontSize: 13, color: u.muted)),
              const SizedBox(height: 2),
              _counted(
                (text) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(text, maxLines: 1, softWrap: false, style: hina(size: 28, color: u.sumi)),
                ),
              ),
              if (note != null) Text(note!, maxLines: 2, style: TextStyle(fontFamily: sawarabiFont, fontSize: 12, color: u.muted, height: 1.2)),
            ],
          ),
        ),
        if (kanji[name] case final word?) ...[const SizedBox(width: 6), KanjiSlip(text: word)],
      ],
    ),
  );

  Widget _counted(Widget Function(String text) shown) => count == null
      ? shown(value)
      : TweenAnimationBuilder<double>(
          tween: Tween(end: count!.toDouble()),
          duration: changeDuration,
          curve: changeCurve,
          builder: (context, value, _) => shown(format!(value.round())),
        );

  /// The Wizard school layout's tile: a banner in the color of its place, its sign over the label
  Widget _buyu(BuildContext context, BuyuColors b) => HallBanner(
    place: place,
    label: label,
    note: note,
    value: _counted(
      (text) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1, softWrap: false, style: gothic(size: 27, color: const Color(0xFFFFF7E6))),
      ),
    ),
  );

  /// The Manga layout's tile: an ink panel with screen tone, two of them cut on the slant, the label in a caption box
  Widget _manga(BuildContext context, MangaColors m) => MangaPanel(
    toned: true,
    slant: place % 4 == 1 ? 1 : place % 4 == 2 ? 2 : 0,
    padding: EdgeInsets.fromLTRB(place % 4 == 1 ? 24 : 14, 12, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CaptionBox(text: label),
        const SizedBox(height: 6),
        _counted(
          (text) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(text, maxLines: 1, softWrap: false, style: heavy(size: 28, color: m.ink)),
          ),
        ),
        if (note != null) Text(note!, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w700, color: m.ink)),
      ],
    ),
  );

  /// The Cyberpunk layout's tile: a glass panel, the number glitching in cyan and magenta, its hexadecimal under it
  Widget _siber(BuildContext context, SiberColors s) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(text, style: glitched(s), maxLines: 1, softWrap: false),
          ),
        );
    return SiberPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: dataCaps(color: s.neonB)),
          const SizedBox(height: 4),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (count != null)
            Text(hexOf(count!), style: glitch(size: 10.5, color: s.neonA.withValues(alpha: 0.8)).copyWith(fontWeight: FontWeight.w600, letterSpacing: 1)),
          if (note != null) Text(note!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: s.muted)),
        ],
      ),
    );
  }

  /// The Card game layout's tile: a card frame with a gem in the page's color on its corner
  Widget _kart(BuildContext context, KartColors k) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: TextStyle(fontFamily: tableFont, fontSize: 26, fontWeight: FontWeight.w600, color: k.text), maxLines: 1, softWrap: false),
        );
    return KartFrame(
      gem: true,
      padding: const EdgeInsets.fromLTRB(14, 12, 30, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: cardName(size: 13, color: k.gold)),
          const SizedBox(height: 4),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (note != null) Text(note!, style: TextStyle(fontSize: 12, color: k.muted)),
        ],
      ),
    );
  }

  /// The Space opera layout's tile: a console panel, the number in screen letters, a row of lights under it
  Widget _uzay(BuildContext context, UzayColors s) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: tech(size: 26, color: s.text), maxLines: 1, softWrap: false),
        );
    final share = note == null ? null : previousShare(note!);
    return UzayPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: caps(color: s.holo)),
          const SizedBox(height: 4),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (share != null) ConsoleLights(share: share),
          if (note != null) Text(note!, style: tech(size: 11.5, color: s.muted)),
        ],
      ),
    );
  }

  /// The High fantasy layout's tile: a map legend, its label in red small capitals over the number in the book's
  /// old style figures
  Widget _fantazi(BuildContext context, FantaziColors f) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: TextStyle(fontFamily: bookFont, fontSize: 31, height: 1.1, fontWeight: FontWeight.w500, color: f.ink),
            maxLines: 1,
            softWrap: false,
          ),
        );
    return FantaziFrame(
      padding: const EdgeInsets.fromLTRB(12, 15, 12, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: smallCaps(size: 12.5, color: f.rubric)),
          const SizedBox(height: 2),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (note != null)
            Text(
              note!,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: bookFont, fontStyle: FontStyle.italic, fontSize: 13.5, color: f.ink2),
            ),
        ],
      ),
    );
  }

  /// The Synthwave layout's tile: a panel with a neon top edge, the number in chrome
  Widget _synth(BuildContext context, SynthColors s) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: chrome(s, 26), maxLines: 1, softWrap: false),
        );
    // A rounded box takes one color of edge, so its neon top is a strip of its own inside it
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: s.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: s.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 2, color: s.neon),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: wide(size: 9.5, color: s.muted)),
                const SizedBox(height: 4),
                if (count == null)
                  shown(value)
                else
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: count!.toDouble()),
                    duration: changeDuration,
                    curve: changeCurve,
                    builder: (context, value, _) => shown(format!(value.round())),
                  ),
                if (note != null) Text(note!, style: TextStyle(fontSize: 12, color: s.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The Record Shop layout's tile: a price tag, the number handwritten
  Widget _plak(BuildContext context, PlakColors p) {
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: shopHandwriting(size: 38, color: p.text), maxLines: 1, softWrap: false),
        );
    return PriceTag(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sign(size: 10, color: p.text)),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (note != null) Text(note!, style: shopHandwriting(color: p.muted, weight: FontWeight.w400)),
        ],
      ),
    );
  }

  /// The Teletext layout's tile: a cyan label, the number in double height in the page's teletext color
  Widget _tele(BuildContext context, TeleColors t) {
    Widget shown(String text) => DoubleHeight(text, style: tele(size: 26, color: t.tt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tele(color: teleCyan)),
        if (count == null)
          shown(value)
        else
          TweenAnimationBuilder<double>(
            tween: Tween(end: count!.toDouble()),
            duration: changeDuration,
            curve: changeCurve,
            builder: (context, value, _) => shown(format!(value.round())),
          ),
        if (note != null) Text(note!, style: tele(size: 17)),
      ],
    );
  }

  /// The Jazz layout's tile: a block of the page's color, black, the second color or white in a frame, by its place
  Widget _caz(BuildContext context, CazColors z) {
    final (ground, ink, framed) = z.tile(place);
    final style = tall(46, color: ink);
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        );
    return Container(
      constraints: const BoxConstraints(minHeight: 108),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: ground, border: framed ? Border.all(color: z.text, width: 3) : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label.toLowerCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: spaced(color: ink.withValues(alpha: 0.85))),
          const SizedBox(height: 6),
          if (count == null)
            shown(value)
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: count!.toDouble()),
              duration: changeDuration,
              curve: changeCurve,
              builder: (context, value, _) => shown(format!(value.round())),
            ),
          if (note != null) Text(note!, style: TextStyle(fontSize: 11.5, color: ink.withValues(alpha: 0.85))),
        ],
      ),
    );
  }

  /// The Board layout's tile: a condensed label over the number on flaps that turn in when it changes
  Widget _pano(BuildContext context, PanoColors p) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: boardLabel(context)),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: count == null ? BoardModule(text: value, size: 20) : Flaps(text: format!(count!), turn: true),
              ),
              if (note != null) ...[
                const SizedBox(height: 4),
                Text(note!.toUpperCase(), style: boardLabel(context, size: 11)),
              ],
            ],
          ),
        ),
      );

  /// The Patch layout's tile: an embroidered patch, its thread by its label, the number in collegiate letters
  Widget _yama(BuildContext context, YamaColors y) {
    final style = varsity(context, size: 24).copyWith(letterSpacing: 0);
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        );
    return Patch(
      thread: y.thread(label.codeUnits.fold(0, (sum, unit) => sum + unit)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: varsity(context, size: 11)),
            const SizedBox(height: 4),
            if (count == null)
              shown(value)
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, value, _) => shown(format!(value.round())),
              ),
            if (note != null) Text(note!, style: TextStyle(color: y.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  /// The Zine layout's tile: taped paper, its label cut out words, a big cut number underlined in marker
  Widget _fanzin(BuildContext context, FanzinColors z) {
    final style = TextStyle(fontFamily: cutFont, fontSize: 38, height: 1.05, color: z.ink);
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        );
    return TapedPaper(
      seed: label,
      tape: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CutWords(text: label, size: 12),
            const SizedBox(height: 4),
            if (count == null)
              shown(value)
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, value, _) => shown(format!(value.round())),
              ),
            FractionallySizedBox(
              widthFactor: 0.72,
              child: SizedBox(height: 9, child: CustomPaint(painter: MarkerLine(z.mood, seedOf(label)))),
            ),
            if (note != null) Text(note!, style: TextStyle(fontFamily: markerFont, fontSize: 13, color: z.muted)),
          ],
        ),
      ),
    );
  }

  /// The Jukebox layout's tile: lit glass in the page's color behind a chrome edge
  Widget _jukebox(BuildContext context) {
    const style = TextStyle(fontFamily: heavyFont, fontSize: 26, height: 1.2, color: Colors.white);
    Widget shown(String text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: style, maxLines: 1, softWrap: false));
    return JukeboxGlass(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          children: [
            Text(label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontFamily: narrowFont, fontWeight: FontWeight.w700, fontSize: 11.5, letterSpacing: 1.4, color: Color(0xD9FFFFFF))),
            if (count == null)
              shown(value)
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, value, _) => shown(format!(value.round())),
              ),
            if (note != null)
              Text(note!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xD9FFFFFF))),
          ],
        ),
      ),
    );
  }

  /// The Ticket layout's tile: a small ticket, its number the serial on its stub
  Widget _bilet(BuildContext context, BiletColors b) {
    final style = TextStyle(fontFamily: slabFont, fontSize: 22, height: 1.15, color: b.ink);
    Widget shown(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        );
    final serial = 'No ${((count ?? 0) % 10000).toString().padLeft(4, '0')}';
    return SmallTicket(
      serial: serial,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: printed(context)),
            if (count == null)
              shown(value)
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, value, _) => shown(format!(value.round())),
              ),
            if (note != null) Text(note!, style: TextStyle(color: b.muted, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  /// The Hi-Fi layout's tile: an engraved label, the number on a display glass and the change with a small LED
  Widget _hifi(BuildContext context, HifiColors f) {
    Widget display(String text) => HifiDisplay(text: text);
    final up = note?.contains('▲') ?? false;
    final down = note?.contains('▼') ?? false;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: engraved(context)),
            const SizedBox(height: 6),
            if (count == null)
              display(value)
            else
              TweenAnimationBuilder<double>(
                tween: Tween(end: count!.toDouble()),
                duration: changeDuration,
                curve: changeCurve,
                builder: (context, shown, _) => display(format!(shown.round())),
              ),
            if (note != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  if (up || down) ...[HifiLed(color: up ? f.added : f.removed), const SizedBox(width: 5)],
                  Expanded(
                    child: Text(note!.replaceAll(RegExp('[▲▼]'), '').trim(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: f.muted, fontSize: 11.5)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A share as a rounded bar that grows to it, in one color or running from [colors].$1 into [colors].$2
class ShareBar extends StatelessWidget {
  final double share;
  final double height;
  final Color color;
  final (Color, Color)? colors;
  final Color background;

  const ShareBar({
    super.key,
    required this.share,
    required this.color,
    required this.background,
    this.colors,
    this.height = 4,
  });

  @override
  Widget build(BuildContext context) {
    if (PixelColors.of(context) != null) return PixelBar(share: share, colors: colors ?? (color, color));
    if (KasetColors.of(context) != null) return KasetBar(share: share, color: colors?.$1 ?? color);
    if (HifiColors.of(context) case final hifi?) return HifiLadder(share: share, colors: colors ?? (color, hifi.mood2));
    if (BiletColors.of(context) != null) return BiletBar(share: share, colors: colors ?? (color, color));
    if (PanoColors.of(context) != null) return LampLine(share: share, colors: colors ?? (color, color));
    if (TeleColors.of(context) != null) return BlockBar(share: share, color: nearestTeletext(colors?.$1 ?? color));
    if (UzayColors.of(context) != null) return BladeBar(share: share, colors: colors ?? (color, color));
    if (SiberColors.of(context) case final city?) return DataBar(share: share, colors: colors ?? (color, city.neonB));
    if (CiniColors.of(context) != null) return TileStrip(share: share, color: colors?.$1 ?? color);
    if (UkiyoColors.of(context) != null) return KasuriBar(share: share, colors: colors ?? (color, color));
    if (BuyuColors.of(context) case final hall?) return ScoreTube(share: share, colors: colors ?? (color, hall.gold));
    if (MangaColors.of(context) != null) return ToneBar(share: share, color: colors?.$1 ?? color);
    if (FantaziColors.of(context) != null) return PennantBar(share: share, colors: colors ?? (color, color));
    if (SynthColors.of(context) != null) return NeonBar(share: share, colors: colors ?? (color, color));
    if (CazColors.of(context) != null) {
      return TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: share.clamp(0.0, 1.0), child: Container(height: 10, color: colors?.$1 ?? color)),
        ),
      );
    }
    if (YamaColors.of(context) != null) return SatinBar(share: share, color: colors?.$1 ?? color);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => Container(
          height: height,
          color: background,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: share.clamp(0.0, 1.0),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors == null ? color : null,
                gradient: colors == null ? null : LinearGradient(colors: [colors!.$2, colors!.$1]),
                borderRadius: BorderRadius.circular(height / 2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A numbered top list with a bar showing each row's plays against the first's
class RankedList extends StatelessWidget {
  final List<Ranked> rows;

  /// The row's move against the previous period, shown under its number
  final RankChange? Function(String key, int rank)? change;

  /// The row's cover or photo, between its number and its title
  final Widget Function(Ranked row)? image;

  /// Opens the row's page
  final void Function(Ranked row)? onTap;

  /// The first row's number: 2 under a card showing the number one
  final int firstRank;

  /// The bars' two colors on a page with a picture (its first and second), else the charts' green
  final (Color, Color)? colors;

  /// The address of the row's cover or photo, whose two colors its own bar takes
  final Future<String?> Function(Ranked row)? picture;

  /// A list of artists: the B side of the tape in the Cassette layout, the other lists its A side
  final bool round;

  const RankedList({
    super.key,
    required this.rows,
    this.change,
    this.image,
    this.onTap,
    this.firstRank = 1,
    this.colors,
    this.picture,
    this.round = false,
  });

  @override
  Widget build(BuildContext context) => Column(children: [for (var index = 0; index < rows.length; index++) row(context, index)]);

  /// The row at [index], for a page that builds only the rows on screen (SliverList)
  Widget row(BuildContext context, int index) {
    final palette = Palette.of(context);
    final kaset = KasetColors.of(context);
    final hifi = HifiColors.of(context);
    final bilet = BiletColors.of(context);
    final zine = FanzinColors.of(context) != null;
    final most = rows.isEmpty ? 1 : rows.first.plays;
    final row = rows[index];
    if (JukeboxColors.of(context) != null) return _jukeboxRow(context, row, index, palette, most);
    // The Ticket layout tears its rows apart along perforated lines
    if (bilet != null && index < rows.length - 1) {
      return CustomPaint(
        key: ValueKey(row.key),
        foregroundPainter: BottomPerforation(bilet.perf),
        child: _row(context, row, index, palette, kaset, hifi, bilet, most),
      );
    }
    if (zine) return _row(context, row, index, palette, kaset, hifi, bilet, most, zine: true);
    return _row(context, row, index, palette, kaset, hifi, bilet, most);
  }

  /// The Jukebox layout's row: the rank on a chrome key, a title strip in the row's colors and its plays
  Widget _jukeboxRow(BuildContext context, Ranked row, int index, Palette palette, int most) {
    final share = row.plays / most;
    return InkWell(
      key: ValueKey(row.key),
      onTap: onTap == null ? null : () => onTap!(row),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ChromeKey(rank: index + firstRank),
            const SizedBox(width: 10),
            Expanded(
              child: picture != null && colors == null
                  ? _PictureBar(share: share, name: row.key, picture: () => picture!(row), strip: (row.title, row.subtitle))
                  : TitleStrip(title: row.title, subtitle: row.subtitle, share: share, colors: colors ?? (palette.chart, palette.chart)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(context.number(row.plays), style: const TextStyle(fontFamily: heavyFont, fontSize: 15)),
                if (change?.call(row.key, index + firstRank) case final moved?) ChangePill(change: moved),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Ranked row, int index, Palette palette, KasetColors? kaset, HifiColors? hifi,
      BiletColors? bilet, int most, {bool zine = false}) {
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(row.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: zine ? const TextStyle(fontWeight: FontWeight.w700) : null),
        if (row.subtitle.isNotEmpty)
          Text(
            row.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
      ],
    );
    return InkWell(
      key: ValueKey(row.key),
      onTap: onTap == null ? null : () => onTap!(row),
      borderRadius: BorderRadius.circular(kaset == null ? 8 : 0),
      child: Container(
        // The Cassette layout's rows sit on the inlay's ruled lines
        decoration: kaset == null ? null : BoxDecoration(border: Border(bottom: BorderSide(color: kaset.rule))),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (KartColors.of(context) case final table?)
                    RankGem(rank: index + firstRank, color: colors?.$1 ?? table.gem)
                  else if (UzayColors.of(context) case final space?)
                    Text((index + firstRank).toString().padLeft(2, '0'), style: tech(size: 13, color: space.rank))
                  else if (SiberColors.of(context) case final city?)
                    Text('${index + firstRank}', style: glitch(size: 14, color: city.neonA))
                  else if (BuyuColors.of(context) case final hall?)
                    Text('${index + firstRank}', style: gothic(size: 17, color: hall.gold))
                  else if (CiniColors.of(context) != null)
                    RankLozenge(rank: index + firstRank)
                  else if (UkiyoColors.of(context) case final print?)
                    Text('${index + firstRank}', style: hina(size: 18, color: print.shu))
                  else if (MangaColors.of(context) != null)
                    RankDisc(rank: index + firstRank)
                  else if (FantaziColors.of(context) case final book?)
                    // Red Roman numerals while they stay short
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        index + firstRank <= romanRanks ? roman(index + firstRank) : '${index + firstRank}',
                        style: smallCaps(size: 14, color: book.rubric, weight: FontWeight.w700, spacing: 0.02),
                      ),
                    )
                  else if (SynthColors.of(context) case final synth?)
                    Text('${index + firstRank}', style: wide(size: 13, color: synth.neon, spacing: 0))
                  else if (PlakColors.of(context) case final shop?)
                    Text('${index + firstRank}', style: sign(size: 12, color: shop.muted))
                  else if (TeleColors.of(context) != null)
                    Text('${index + firstRank}', style: tele(color: teleYellow))
                  else if (CazColors.of(context) case final jazz?)
                    Text('${index + firstRank}', style: tall(30, color: jazz.text))
                  else if (PanoColors.of(context) != null)
                    Flaps(text: (index + firstRank).toString().padLeft(2, '0'), size: 15)
                  else if (YamaColors.of(context) case final yama?)
                    Text('${index + firstRank}', style: varsity(context, size: 15, color: yama.text))
                  else if (zine)
                    Text('${index + firstRank}', style: const TextStyle(fontFamily: cutFont, fontSize: 20))
                  else if (bilet != null)
                    Text('${index + firstRank}', style: TextStyle(fontFamily: slabFont, fontSize: 17, color: bilet.ink))
                  else if (hifi != null)
                    Text((index + firstRank).toString().padLeft(2, '0'),
                        style: TextStyle(fontFamily: dotFont, fontWeight: FontWeight.w800, fontSize: 15, color: hifi.text))
                  else if (kaset != null)
                    Text('${round ? 'B' : 'A'}${index + firstRank}', style: printStyle(context, size: 14, color: kaset.ink))
                  else
                    Text(
                      '${index + firstRank}',
                      style: TextStyle(color: palette.muted, fontWeight: FontWeight.w600),
                    ),
                  if (change?.call(row.key, index + firstRank) case final moved?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: ChangePill(change: moved),
                    ),
                ],
              ),
            ),
            if (image != null) ...[
              // The Record Shop layout's covers in a crate, the record's edge showing behind them
              if (PlakColors.of(context) != null)
                CrateCover(cover: image!(row), label: colors?.$1 ?? palette.chart)
              else
                image!(row),
              const SizedBox(width: 12),
            ],
            // The Zine layout's bar is a highlighter stroke behind the names
            if (zine)
              Expanded(
                child: picture != null && colors == null
                    ? _PictureBar(share: row.plays / most, name: row.key, picture: () => picture!(row), behind: names)
                    : Highlighter(share: row.plays / most, color: colors?.$1 ?? palette.chart, seed: seedOf(row.key), child: names),
              )
            else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  names,
                  const SizedBox(height: 4),
                  if (picture != null && colors == null)
                    _PictureBar(
                      share: row.plays / most,
                      name: row.key,
                      picture: () => picture!(row),
                    )
                  else
                    ShareBar(
                      share: row.plays / most,
                      color: palette.chart,
                      colors: colors,
                      background: palette.border,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (PanoColors.of(context) != null)
                  Flaps(text: context.number(row.plays), size: 15)
                else if (PlakColors.of(context) != null)
                  PriceSticker(text: context.number(row.plays), color: colors?.$1 ?? palette.chart)
                else if (KartColors.of(context) case final table?)
                  Text('×${context.number(row.plays)}', style: TextStyle(fontFamily: tableFont, fontSize: 15, fontWeight: FontWeight.w700, color: table.gold))
                else if (SiberColors.of(context) case final city?)
                  Text(context.number(row.plays), style: glitch(size: 15, color: city.text))
                else if (MangaColors.of(context) case final page?)
                  Text(context.number(row.plays), style: heavy(size: 14, color: page.ink))
                else if (CiniColors.of(context) case final tiles?)
                  Text(context.number(row.plays), style: kufi(size: 15, color: tiles.ink))
                else if (UkiyoColors.of(context) case final print?)
                  Text(context.number(row.plays), style: hina(size: 16, color: print.sumi))
                else if (TeleColors.of(context) != null)
                  Text(context.plays(row.plays), style: tele(color: teleGreen))
                else if (CazColors.of(context) != null)
                  Text(context.number(row.plays), style: tall(26))
                else
                  Text(context.plays(row.plays)),
                // Plays stored without a length have none to show, as in the desktop app
                if (row.minutes > 0)
                  Text(context.minutes(row.minutes), style: TextStyle(color: palette.muted, fontSize: 13)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A ranked row's bar in the two colors of its cover or photo, as on the desktop app: the charts' green until they
/// are known, and two greys for a picture without any color, which would look odd in green among colored bars
class _PictureBar extends StatefulWidget {
  final double share;

  /// The row's key, under which its colors are kept for the next time it is shown
  final String name;
  final Future<String?> Function() picture;

  /// The row's title and subtitle for the Jukebox layout's title strip, drawn in place of the bar
  final (String, String)? strip;

  /// The row's names for the Zine layout's highlighter stroke behind them, drawn in place of the bar
  final Widget? behind;

  const _PictureBar({required this.share, required this.name, required this.picture, this.strip, this.behind});

  /// The colors found so far, by row (null for a picture without any), so a row shown again is colored at once
  static final _known = <String, Mood?>{};

  @override
  State<_PictureBar> createState() => _PictureBarState();
}

class _PictureBarState extends State<_PictureBar> {
  @override
  void initState() {
    super.initState();
    if (!_PictureBar._known.containsKey(widget.name)) _find();
  }

  Future<void> _find() async {
    final url = await widget.picture();
    if (url == null) return;
    final colors = await paletteOf(url);
    _PictureBar._known[widget.name] = colors;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    final known = _PictureBar._known.containsKey(widget.name);
    final colors = _PictureBar._known[widget.name];
    if (widget.behind case final names?) {
      return Highlighter(
        share: widget.share,
        color: colors == null ? palette.chart : colors.color(brightness),
        seed: seedOf(widget.name),
        child: names,
      );
    }
    if (widget.strip case (final title, final subtitle)) {
      return TitleStrip(
        title: title,
        subtitle: subtitle,
        share: widget.share,
        colors: colors == null ? (palette.chart, palette.chart) : (colors.color(brightness), colors.color2(brightness)),
      );
    }
    return ShareBar(
      share: widget.share,
      color: palette.chart,
      colors: !known
          ? null
          : colors == null
          ? (palette.muted, Color.lerp(palette.muted, palette.border, 0.6)!)
          : (colors.color(brightness), colors.color2(brightness)),
      background: palette.border,
    );
  }
}

/// A message in the middle of a page: nothing to show yet, or an error with a way to try again
class MessageView extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  const MessageView({super.key, required this.icon, required this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Palette.of(context).muted),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), FilledButton(onPressed: onAction, child: Text(action!))],
        ],
      ),
    );
  }
}

/// A rank change as a small pill tinted in its color, with a chevron or a return arrow and the count, as the
/// desktop app's Change
class ChangePill extends StatelessWidget {
  final RankChange change;

  const ChangePill({super.key, required this.change});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = switch (change.kind) {
      ChangeKind.up => palette.added,
      ChangeKind.down => palette.removed,
      ChangeKind.fresh => palette.playable,
      ChangeKind.same || ChangeKind.back => palette.muted,
    };
    final icon = switch (change.kind) {
      ChangeKind.up => Icons.keyboard_arrow_up_rounded,
      ChangeKind.down => Icons.keyboard_arrow_down_rounded,
      ChangeKind.back => Icons.replay_rounded,
      _ => null,
    };
    final label = switch (change.kind) {
      ChangeKind.up || ChangeKind.down => '${change.count}',
      ChangeKind.same => '–',
      ChangeKind.fresh => context.t('stats.change.new'),
      ChangeKind.back => '',
    };
    // The Patch layout's changes are enamel pins with a gold rim
    if (YamaColors.of(context) case final yama?) {
      return EnamelPin(
        color: switch (change.kind) {
          ChangeKind.up => const Color(0xFF2E8A4E),
          ChangeKind.down => const Color(0xFFB0303A),
          ChangeKind.fresh => yama.mood,
          _ => const Color(0xFF6B6F78),
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 13),
            if (label.isNotEmpty) Text(label),
          ],
        ),
      );
    }
    return Container(
      height: 18,
      constraints: const BoxConstraints(minWidth: 24),
      padding: EdgeInsets.symmetric(horizontal: icon == null ? 6 : 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(PixelColors.of(context) == null ? 9 : 0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) Icon(icon, size: 13, color: color),
          if (label.isNotEmpty)
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

/// What a number one's rank change means, beside its pill ("#3 in the previous period")
String changeNote(BuildContext context, RankChange change, int rank) => switch (change.kind) {
  ChangeKind.same => context.t('stats.change.same'),
  ChangeKind.fresh => context.t('stats.change.new_long'),
  ChangeKind.back => context.t('stats.change.back_long'),
  ChangeKind.up || ChangeKind.down => context.t('stats.change.was', {
    'rank': rank + (change.kind == ChangeKind.up ? change.count : -change.count),
  }),
};

/// The number one track or artist of the period, large with its picture, as the desktop app's hero cards
class HeroCard extends StatelessWidget {
  final String caption;
  final String title;
  final String subtitle;
  final String detail;

  /// The move against the previous period, shown as a pill with what it means
  final RankChange? change;
  final Widget image;
  final VoidCallback onTap;

  /// The number one artist: on an opened inlay in the Cassette layout, the number one song on a cassette
  final bool round;

  /// The number one's plays and the second's, for the Hi-Fi layout's VU meter
  final int? plays;
  final int second;

  const HeroCard({
    super.key,
    required this.caption,
    required this.title,
    required this.subtitle,
    required this.detail,
    this.change,
    required this.image,
    required this.onTap,
    this.round = false,
    this.plays,
    this.second = 0,
  });

  /// A number one's move under its names: the pill and what it means
  Widget? _moved(BuildContext context, Color muted, {TextStyle? style}) => switch (change) {
    final moved? => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          ChangePill(change: moved),
          const SizedBox(width: 8),
          Expanded(child: Text(changeNote(context, moved, 1), maxLines: 2, style: style ?? TextStyle(color: muted, fontSize: 12))),
        ],
      ),
    ),
    null => null,
  };

  /// The number one in the Card game layout as a trading card: the song legendary, the artist epic
  Widget _kart(BuildContext context, KartColors k) {
    final parts = detail.split('·');
    return InkWell(
      onTap: onTap,
      child: KartFrame(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            TradingCard(
              image: image,
              title: title,
              type: context.t(round ? 'layout.kart.artist' : 'layout.kart.track'),
              time: parts.length > 1 ? parts.last.trim() : '',
              plays: plays ?? 0,
              epic: round,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(caption, style: cardName(size: 12.5, color: k.gold)),
                  const SizedBox(height: 2),
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardName(size: 21, color: k.text).copyWith(height: 1.1)),
                  if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(detail, style: TextStyle(fontSize: 13, color: k.muted)),
                  Rarity(text: context.t(round ? 'layout.kart.epic' : 'layout.kart.legend'), epic: round),
                  ?_moved(context, k.muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The number one in the Tiles and marbling layout: the song in a pointed window arch, the artist in a shemse
  Widget _cini(BuildContext context, CiniColors k) => InkWell(
        onTap: onTap,
        child: CiniFrame(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              round ? Shemse(image: image) : ArchWindow(image: image),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption.toUpperCase(), style: TextStyle(fontFamily: amiriFont, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: k.turq)),
                    const SizedBox(height: 2),
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: kufi(size: 20, color: k.ink)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: amiriFont, fontSize: 15, color: k.ink)),
                    Text(detail, style: TextStyle(fontFamily: amiriFont, fontSize: 13.5, color: k.muted)),
                    ?_moved(context, k.muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Woodblock print layout: the song a print with a cherry sprig and the seal 一番, the
  /// artist on an open fan
  Widget _ukiyo(BuildContext context, UkiyoColors u) => InkWell(
        onTap: onTap,
        child: ShojiFrame(
          padding: EdgeInsets.fromLTRB(round ? 12 : 26, 24, 16, 20),
          child: Row(
            children: [
              round ? Fan(image: image) : Print(image: image),
              SizedBox(width: round ? 14 : 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption, style: TextStyle(fontFamily: sawarabiFont, fontSize: 12.5, letterSpacing: 0.6, color: u.shu)),
                    const SizedBox(height: 2),
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: hina(size: 21, color: u.sumi)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: sawarabiFont, fontSize: 14.5, color: u.sumi)),
                    Text(detail, style: TextStyle(fontFamily: sawarabiFont, fontSize: 13, color: u.muted)),
                    ?_moved(context, u.muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Wizard school layout: the song a portrait in a gilt frame, the artist on a newspaper's
  /// front page
  Widget _buyu(BuildContext context, BuyuColors b) => InkWell(
        onTap: onTap,
        child: BuyuFrame(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Row(
            children: [
              round ? NightPost(image: image, title: title) : GiltPortrait(image: image),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption.toUpperCase(), style: TextStyle(fontFamily: spectralFont, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: b.gold)),
                    const SizedBox(height: 2),
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: gothic(size: 24, color: b.text)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontStyle: FontStyle.italic, color: b.text)),
                    Text(detail, style: TextStyle(fontSize: 13, color: b.muted)),
                    ?_moved(context, b.muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Manga layout: focus lines at its picture, its sound effect, the words in a white box
  Widget _manga(BuildContext context, MangaColors m) => InkWell(
        onTap: onTap,
        child: MangaPanel(
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: FocusLines(seed: round ? 5 : 3, center: const Offset(62, 74), inner: round ? 52 : 56),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 30, 24, 16),
                child: Row(
                  children: [
                    MangaPicture(image: image, round: round),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                        color: m.paper,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CaptionBox(text: caption, inverted: true),
                            const SizedBox(height: 4),
                            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: heavy(size: 20, color: m.ink)),
                            if (subtitle.isNotEmpty)
                              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: m.ink)),
                            Text(detail, style: TextStyle(fontSize: 13, color: m.muted)),
                            ?_moved(context, m.muted),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Cyberpunk layout: the song on a neon sign mirrored on the wet street, the artist on an ID
  /// card
  Widget _siber(BuildContext context, SiberColors s) => InkWell(
        onTap: onTap,
        child: SiberPanel(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            children: [
              round ? IdCard(image: image, title: title) : NeonSign(image: image),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption.toUpperCase(), style: dataCaps(color: s.neonB)),
                    const SizedBox(height: 3),
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: glitch(size: 19, color: s.text).copyWith(height: 1.12)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: s.text)),
                    Text(detail, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: s.muted)),
                    ?_moved(context, s.muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Space opera layout: the song over a hologram projector, the artist a ringed planet
  Widget _uzay(BuildContext context, UzayColors s) => InkWell(
        onTap: onTap,
        child: UzayPanel(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              round ? Planet(image: image) : Hologram(image: image),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption.toUpperCase(), style: caps(color: s.holo)),
                    const SizedBox(height: 3),
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: crawlFont, fontWeight: FontWeight.w700, fontSize: 19, height: 1.15, color: s.text)),
                    if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: s.text)),
                    Text(detail, style: tech(size: 12, color: s.muted)),
                    ?_moved(context, s.muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the High fantasy layout: the song in a gilt frame under the page's wax seal, the artist in a
  /// medallion lettered in runes
  Widget _fantazi(BuildContext context, FantaziColors f) => InkWell(
        onTap: onTap,
        child: FantaziFrame(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            children: [
              round
                  ? Medallion(image: image, name: title)
                  : Padding(padding: const EdgeInsets.only(right: 6, bottom: 6), child: GiltFrame(image: image)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption, style: smallCaps(size: 12.5, color: f.rubric)),
                    const SizedBox(height: 2),
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: smallCaps(size: 20, weight: FontWeight.w700, color: f.ink, spacing: 0.01, name: true).copyWith(height: 1.12)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: bookFont, fontStyle: FontStyle.italic, fontSize: 15.5, color: f.ink)),
                    Text(detail, style: TextStyle(fontFamily: bookFont, fontSize: 14.5, color: f.ink2)),
                    ?_moved(context, f.ink2, style: TextStyle(fontFamily: bookFont, fontStyle: FontStyle.italic, fontSize: 13, color: f.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// The number one in the Synthwave layout before a small striped sun, its title in chrome
  Widget _synth(BuildContext context, SynthColors s) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  height: 104,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 4,
                        top: 0,
                        width: 104,
                        height: 104,
                        child: CustomPaint(painter: _SmallSun(s)),
                      ),
                      Positioned(
                        left: 24,
                        bottom: 0,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: round ? BoxShape.circle : BoxShape.rectangle,
                            borderRadius: round ? null : BorderRadius.circular(4),
                            boxShadow: [BoxShadow(color: s.neon, spreadRadius: 2), BoxShadow(color: s.neon.withValues(alpha: 0.5), blurRadius: 10)],
                          ),
                          child: SizedBox.square(dimension: 64, child: FittedBox(child: image)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(caption.toUpperCase(), style: wide(size: 9.5, color: s.muted)),
                      const SizedBox(height: 2),
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: chrome(s, 18)),
                      if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(detail, style: TextStyle(fontSize: 13, color: s.muted)),
                      if (change case final moved?) Padding(padding: const EdgeInsets.only(top: 4), child: ChangePill(change: moved)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  /// The number one in the Record Shop layout: the song half out of its sleeve with a shelf note, the artist behind a
  /// divider with their initial
  Widget _plak(BuildContext context, PlakColors p) {
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption, style: sign(size: 10, color: p.muted)),
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (round) Text(detail, style: TextStyle(fontSize: 13, color: p.muted)),
        if (change case final moved?) Padding(padding: const EdgeInsets.only(top: 4), child: ChangePill(change: moved)),
        if (!round)
          Transform.rotate(
            angle: -2 * math.pi / 180,
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
              decoration: BoxDecoration(
                color: p.talk,
                boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 2), blurRadius: 3)],
              ),
              child: Text('${context.t('layout.plak.talk')}\n$detail', style: shopHandwriting(size: 19, color: const Color(0xFF2A2520))),
            ),
          ),
      ],
    );
    return Material(
      color: p.card,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: round
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 64,
                      alignment: Alignment.center,
                      color: p.mood,
                      child: Text(title.trim().isEmpty ? '' : title.trim().characters.first.toUpperCase(),
                          style: sign(size: 44, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Center(child: SizedBox.square(dimension: 76, child: FittedBox(child: image))),
                    const SizedBox(width: 14),
                    Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: names)),
                    const SizedBox(width: 12),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Sleeve(cover: image),
                    const SizedBox(width: 14),
                    Expanded(child: names),
                  ],
                ),
              ),
      ),
    );
  }

  /// The number one in the Teletext layout as a page: the caption in a band, the picture as it is, the title in double
  /// height
  Widget _tele(BuildContext context) => InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeleBand(caption),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(dimension: 96, child: FittedBox(child: image)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DoubleHeight(title, style: tele(size: 21, color: teleYellow)),
                      if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: tele(color: teleCyan)),
                      Text(detail, style: tele(size: 18)),
                      if (change case final moved?) Padding(padding: const EdgeInsets.only(top: 4), child: ChangePill(change: moved)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  /// The number one in the Jazz layout as a record sleeve: the picture as it is on a block of the page's color, a
  /// tall title and the month's catalog number
  Widget _caz(BuildContext context, CazColors z) => Material(
        color: z.surface,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 132,
                  alignment: Alignment.center,
                  color: round ? null : z.block,
                  child: round
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.translate(
                              offset: const Offset(-10, -8),
                              child: Container(width: 104, height: 104, decoration: BoxDecoration(color: z.block, shape: BoxShape.circle)),
                            ),
                            SizedBox.square(dimension: 104, child: FittedBox(child: image)),
                          ],
                        )
                      : SizedBox.square(dimension: 104, child: FittedBox(child: image)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(caption.toLowerCase(), style: spaced(color: z.muted)),
                        const SizedBox(height: 4),
                        Text(title.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: tall(34, color: z.text)),
                        if (subtitle.isNotEmpty)
                          Text(subtitle.toLowerCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 0.8, color: z.text)),
                        Text(detail, style: TextStyle(fontSize: 13, color: z.muted)),
                        if (change case final moved?) Padding(padding: const EdgeInsets.only(top: 4), child: ChangePill(change: moved)),
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.only(top: 5),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: z.text, width: 2))),
                          child: Text('${CazCatalog.of(context)} · ${round ? 'B' : 'A'}1', style: spaced(color: z.muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  /// The number one in the Board layout as the board's first line: a lamp, the picture split across its middle, the
  /// name on modules and the fields on flaps
  Widget _pano(BuildContext context, PanoColors p) {
    final parts = detail.split('·');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BoardLamp(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${context.t('layout.pano.first')} · $caption'.toUpperCase(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: boardLabel(context)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox.square(
                    dimension: 74,
                    child: Stack(
                      children: [
                        Positioned.fill(child: FittedBox(child: image)),
                        Center(child: Container(height: 2, color: p.split)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in boardLines(title, 17)) ...[
                          BoardModule(text: line, size: 22),
                          const SizedBox(height: 3),
                        ],
                        if (subtitle.isNotEmpty) BoardModule(text: subtitle, size: 15, sub: true),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  for (final (name, value) in [
                    (context.t('layout.bilet.plays'), Flaps(text: context.number(plays!), size: 19, turn: true) as Widget),
                    (context.t('layout.bilet.time'), BoardModule(text: parts.length > 1 ? parts.last.trim() : '–', size: 17)),
                    (context.t('layout.pano.status'), change == null ? const BoardModule(text: '–', size: 17) : ChangePill(change: change!)),
                  ])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name.toUpperCase(), style: boardLabel(context, size: 10.5)),
                        const SizedBox(height: 3),
                        value,
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The number one in the Patch layout: the song on a back patch with its name in a band's lettering, the artist as
  /// a round patch sewn straight onto the denim
  Widget _yama(BuildContext context, YamaColors y) {
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption.toUpperCase(), style: varsity(context, size: 11, color: round ? y.onDenim.withValues(alpha: 0.8) : y.muted)),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: round
              ? varsity(context, size: 22, color: y.onDenim).copyWith(
                  letterSpacing: 0, shadows: const [Shadow(color: Color(0x59000000), offset: Offset(0, 2))])
              : TextStyle(
                  fontFamily: metalFont,
                  fontSize: 26,
                  height: 1.05,
                  color: y.dark ? y.mood : Color.lerp(y.mood, Colors.black, 0.2),
                ),
        ),
        if (subtitle.isNotEmpty)
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: round ? y.onDenim : y.text)),
        Text(detail, style: TextStyle(fontSize: 13, color: round ? y.onDenim.withValues(alpha: 0.8) : y.muted)),
        if (change case final moved?) Padding(padding: const EdgeInsets.only(top: 6), child: ChangePill(change: moved)),
      ],
    );
    if (round) {
      return InkWell(
        onTap: onTap,
        child: Row(
          children: [
            RoundPatch(
              picture: image,
              thread: y.mood,
              ring: '$caption • ${BiletPeriod.of(context)} • '.toUpperCase(),
            ),
            const SizedBox(width: 14),
            Expanded(child: names),
          ],
        ),
      );
    }
    return Patch(
      thread: y.mood,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              image,
              const SizedBox(width: 16),
              Expanded(child: names),
            ],
          ),
        ),
      ),
    );
  }

  /// The number one in the Zine layout: taped paper, the picture as it is in a photocopied frame, the names in cut
  /// letters and "#1" circled in marker in the corner
  Widget _fanzin(BuildContext context, FanzinColors z) => TapedPaper(
        seed: title,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 56, 16),
                child: Row(
                  children: [
                    DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(color: z.ink, width: 2),
                        shape: round ? BoxShape.circle : BoxShape.rectangle,
                      ),
                      child: SizedBox.square(dimension: 92, child: FittedBox(child: image)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(caption.toLowerCase(), style: TextStyle(fontFamily: markerFont, fontSize: 14, color: z.muted)),
                          Text(title.toUpperCase(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: cutFont, fontSize: 26, height: 1.05, color: z.ink)),
                          if (subtitle.isNotEmpty)
                            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(detail, style: const TextStyle(fontFamily: markerFont, fontSize: 14)),
                          if (change case final moved?)
                            Padding(padding: const EdgeInsets.only(top: 4), child: ChangePill(change: moved)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(top: 6, right: 10, child: CircledOne()),
            ],
          ),
        ),
      );

  /// The number one in the Jukebox layout under an arch: the song spinning as a 45, the artist in a chrome porthole
  Widget _jukebox(BuildContext context, JukeboxColors j) => Card(
        clipBehavior: Clip.antiAlias,
        shape: ChromeBorder(
          chrome: j.chrome,
          radius: const BorderRadius.vertical(top: Radius.elliptical(150, 110), bottom: Radius.circular(22)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              children: [
                if (round) ChromePorthole(picture: image) else SpinningDisc(label: image),
                const SizedBox(height: 18),
                Text(caption, style: TextStyle(fontFamily: scriptFont, fontSize: 16, color: j.titleInk)),
                Text(title.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: heavyFont, fontSize: 19, color: j.text)),
                if (subtitle.isNotEmpty)
                  Text(subtitle.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.4)),
                Text(detail, style: TextStyle(color: j.muted)),
                if (change case final moved?) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ChangePill(change: moved),
                      const SizedBox(width: 8),
                      Flexible(child: Text(changeNote(context, moved, 1), style: TextStyle(color: j.muted, fontSize: 12))),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );

  /// The number one in the Ticket layout: a whole ticket with the fields of plays, time and rank
  Widget _bilet(BuildContext context) {
    final parts = detail.split('·');
    return Card(
      shape: const StubNotchBorder(stub: 64, notch: 9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ticket(
          caption: caption,
          title: title,
          subtitle: subtitle,
          picture: image,
          rankLabel: context.t('layout.bilet.rank'),
          fields: [
            (context.t('layout.bilet.plays'), Text('${plays ?? ''}')),
            (context.t('layout.bilet.time'), Text(parts.length > 1 ? parts.last.trim() : '–')),
            (context.t('layout.bilet.rank'), change == null ? const Text('–') : Align(alignment: Alignment.centerLeft, child: ChangePill(change: change!))),
          ],
        ),
      ),
    );
  }

  /// The number one in the Hi-Fi layout: a VU meter whose needle is at its plays and whose red zone starts at the
  /// second's, the title on the display glass under it
  Widget _hifi(BuildContext context, HifiColors f) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HifiMeter(
                  plays: plays!,
                  second: second,
                  label: context.t(round ? 'layout.hifi.artist' : 'layout.hifi.track'),
                  secondLabel: context.t('layout.hifi.second'),
                  playsLabel: context.t('layout.hifi.plays'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox.square(dimension: 52, child: FittedBox(child: image)),
                    const SizedBox(width: 10),
                    Expanded(child: HifiDisplay(text: title, size: 17, second: subtitle, ghost: false)),
                    if (change case final moved?) ...[const SizedBox(width: 10), ChangePill(change: moved)],
                  ],
                ),
                const SizedBox(height: 8),
                Text('$caption · $detail'.toUpperCase(), style: engraved(context, size: 8.5)),
              ],
            ),
          ),
        ),
      );

  /// The number one in the Cassette layout: the song on a cassette whose reels show how far the period has gone,
  /// the artist on an opened inlay with the numbers on its flap
  Widget _kaset(BuildContext context, KasetColors k) {
    final moved = change == null
        ? null
        : Row(
            children: [
              ChangePill(change: change!),
              const SizedBox(width: 8),
              Flexible(
                child: Text(changeNote(context, change!, 1),
                    maxLines: 2, style: TextStyle(color: k.pencil, fontSize: 14)),
              ),
            ],
          );
    final caption = Text(this.caption.toUpperCase(), style: printStyle(context));
    final detail = Text(this.detail, style: TextStyle(color: k.pencil, fontSize: 15));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: round
            ? CassetteCard(
                title: title,
                image: image,
                flap: [
                  caption,
                  const SizedBox(height: 4),
                  if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 15.5)),
                  detail,
                  if (moved != null) ...[const SizedBox(height: 6), moved],
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Cassette(
                      title: title,
                      artist: subtitle,
                      image: image,
                      progress: KasetProgress.of(context),
                      dayText: (passed, days) =>
                          context.t('layout.kaset.day', {'passed': context.number(passed), 'days': context.number(days)}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 4,
                      children: [caption, detail],
                    ),
                    if (moved != null) ...[const SizedBox(height: 6), moved],
                  ],
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final mood = MoodColor.of(context);
    if (KasetColors.of(context) case final k?) return _kaset(context, k);
    if (HifiColors.of(context) case final f? when plays != null) return _hifi(context, f);
    if (BiletColors.of(context) != null && plays != null) return _bilet(context);
    if (JukeboxColors.of(context) case final j?) return _jukebox(context, j);
    if (FanzinColors.of(context) case final z?) return _fanzin(context, z);
    if (PanoColors.of(context) case final p? when plays != null) return _pano(context, p);
    if (TeleColors.of(context) != null) return _tele(context);
    if (KartColors.of(context) case final table?) return _kart(context, table);
    if (SiberColors.of(context) case final city?) return _siber(context, city);
    if (CiniColors.of(context) case final tiles?) return _cini(context, tiles);
    if (UkiyoColors.of(context) case final print?) return _ukiyo(context, print);
    if (BuyuColors.of(context) case final hall?) return _buyu(context, hall);
    if (MangaColors.of(context) case final page?) return _manga(context, page);
    if (UzayColors.of(context) case final space?) return _uzay(context, space);
    if (FantaziColors.of(context) case final book?) return _fantazi(context, book);
    if (SynthColors.of(context) case final synth?) return _synth(context, synth);
    if (PlakColors.of(context) case final shop?) return _plak(context, shop);
    if (CazColors.of(context) case final jazz?) return _caz(context, jazz);
    if (YamaColors.of(context) case final y?) return _yama(context, y);
    return Card(
      clipBehavior: Clip.antiAlias,
      // The edge takes the color of the number one's cover, in a layout its own edge
      shape: mood == null || PixelColors.of(context) != null || HifiColors.of(context) != null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Color.lerp(palette.border, mood, 0.45)!),
            ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              image,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caption.toUpperCase(),
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.muted),
                      ),
                    const SizedBox(height: 4),
                    Text(detail, style: const TextStyle(fontSize: 13)),
                    if (change case final moved?)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            ChangePill(change: moved),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                changeNote(context, moved, 1),
                                maxLines: 2,
                                style: TextStyle(color: palette.muted, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The small striped sun behind the Synthwave layout's number ones
class _SmallSun extends CustomPainter {
  final SynthColors s;

  _SmallSun(this.s);

  @override
  void paint(Canvas canvas, Size size) => paintStripedSun(canvas, Offset.zero & size, s.sunA, s.sunB, from: 0.48);

  @override
  bool shouldRepaint(_SmallSun old) => old.s != s;
}
