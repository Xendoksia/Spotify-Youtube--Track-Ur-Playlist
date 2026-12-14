import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../l10n/strings.dart';
import '../layouts/bilet.dart';
import '../layouts/caz.dart';
import '../layouts/fanzin.dart';
import '../layouts/hifi.dart';
import '../layouts/jukebox.dart';
import '../layouts/kaset.dart';
import '../layouts/pano.dart';
import '../layouts/plak.dart';
import '../layouts/fantazi.dart';
import '../layouts/uzay.dart';
import '../layouts/kart.dart';
import '../layouts/siber.dart';
import '../layouts/buyu.dart';
import '../layouts/cini.dart';
import '../layouts/ukiyo.dart';
import '../layouts/manga.dart';
import '../layouts/pixel.dart';
import '../layouts/synth.dart';
import '../layouts/tele.dart';
import '../layouts/yama.dart';
import '../theme/palette.dart';
import 'format.dart';

const _inner = 0.35;
const _outer = 0.83;

/// The space left between two hours' slices, in radians
const _gap = 0.025;

/// The plays of the 24 hours as slices round a clock face, midnight at the top and noon at the bottom, each reaching
/// out as far as its count, in the page's color, as the desktop app's HourClock. The middle names the busiest hour,
/// or the hour a finger is on.
class HourClock extends StatefulWidget {
  final List<int> hours;

  const HourClock({super.key, required this.hours});

  @override
  State<HourClock> createState() => _HourClockState();
}

class _HourClockState extends State<HourClock> with SingleTickerProviderStateMixin {
  late final _opened = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward();
  int? _touched;

  @override
  void didUpdateWidget(HourClock old) {
    super.didUpdateWidget(old);
    if (!_same(old.hours, widget.hours)) {
      _opened.forward(from: 0);
      _touched = null;
    }
  }

  static bool _same(List<int> a, List<int> b) => a.length == b.length && a.indexed.every((e) => e.$2 == b[e.$1]);

  @override
  void dispose() {
    _opened.dispose();
    super.dispose();
  }

  /// The hour under the finger, or null in the middle and outside the face
  int? _hourAt(Offset at, double size) {
    final offset = at - Offset(size / 2, size / 2);
    final distance = offset.distance / (size / 2);
    if (distance < _inner || distance > 1) return null;
    final angle = (math.atan2(offset.dx, -offset.dy) + 2 * math.pi) % (2 * math.pi);
    return (angle / (2 * math.pi) * 24).floor() % 24;
  }

  @override
  Widget build(BuildContext context) {
    final hours = widget.hours;
    final palette = Palette.of(context);
    final most = hours.fold(0, math.max);
    if (most == 0) {
      return SizedBox(
        height: 120,
        child: Center(child: Text(context.t('stats.empty'), style: TextStyle(color: palette.muted))),
      );
    }
    final peak = hours.indexOf(most);
    final shown = _touched ?? peak;
    final color = MoodColor.of(context) ?? palette.chart;
    final text = Theme.of(context).colorScheme.onSurface;
    final pixel = PixelColors.of(context);
    final kaset = KasetColors.of(context);
    final hifi = HifiColors.of(context);
    final bilet = BiletColors.of(context);
    final jukebox = JukeboxColors.of(context);
    final zine = FanzinColors.of(context);
    final yama = YamaColors.of(context);
    // Teletext cannot draw a circle: its hours are 24 columns of blocks, a column tapped written out under them
    if (TeleColors.of(context) != null) {
      return TeleHours(
        hours: hours,
        shown: shown,
        summary: '${_touched == null ? context.t('stats.clock.peak') : ''} ${shown.toString().padLeft(2, '0')}:00  '
            '${context.plays(hours[shown])}'.trim(),
        onTouch: (hour) => setState(() => _touched = hour == _touched ? null : hour),
      );
    }
    final jazz = CazColors.of(context);
    final synth = SynthColors.of(context);
    final shop = PlakColors.of(context);
    final space = UzayColors.of(context);
    final book = FantaziColors.of(context);
    final table = KartColors.of(context);
    final city = SiberColors.of(context);
    final hall = BuyuColors.of(context);
    final tiles = CiniColors.of(context);
    final print = UkiyoColors.of(context);
    final page = MangaColors.of(context);
    // The Board layout's hours are a grid of cells, a cell tapped shown under it
    if (PanoColors.of(context) != null) {
      return BoardHours(
        hours: hours,
        shown: shown,
        label: _touched == null ? context.t('stats.clock.peak') : context.plays(hours[shown]),
        plays: context.plays(hours[shown]),
        onTouch: (hour) => setState(() => _touched = hour == _touched ? null : hour),
      );
    }
    final clock = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.maxWidth;
              void touch(Offset at) {
                final hour = _hourAt(at, size);
                if (hour != null && hour != _touched) setState(() => _touched = hour);
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => touch(d.localPosition),
                onPanStart: (d) => touch(d.localPosition),
                onPanUpdate: (d) => touch(d.localPosition),
                // A tap in the middle goes back to the busiest hour
                onTapUp: (d) {
                  if (_hourAt(d.localPosition, size) == null) setState(() => _touched = null);
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: tiles != null
                              ? ShemseClockPainter(hours: hours, shown: shown, k: tiles)
                              : print != null
                              ? JanomePainter(hours: hours, shown: shown, u: print)
                              : hall != null
                              ? AstroPainter(hours: hours, shown: shown, b: hall)
                              : page != null
                              ? SpeedPainter(hours: hours, shown: shown, m: page)
                              : city != null
                              ? NeonRingPainter(hours: hours, shown: shown, s: city)
                              : table != null
                              ? GemWheelPainter(hours: hours, shown: shown, k: table)
                              : space != null
                              ? RadarPainter(hours: hours, shown: shown, s: space)
                              : book != null
                              ? CompassPainter(hours: hours, shown: shown, f: book)
                              : synth != null
                              ? SynthClockPainter(hours: hours, shown: shown, s: synth)
                              : shop != null
                              ? VinylClockPainter(hours: hours, shown: shown, p: shop)
                              : jazz != null
                              ? JazzClockPainter(hours: hours, shown: shown, z: jazz)
                              : yama != null
                              ? PatchClockPainter(hours: hours, shown: shown, y: yama)
                              : zine != null
                              ? ZineClockPainter(hours: hours, shown: shown, z: zine)
                              : jukebox != null
                              ? SunPainter(hours: hours, shown: shown, j: jukebox)
                              : bilet != null
                              ? StampPainter(
                                  hours: hours,
                                  shown: shown,
                                  ink: bilet.ink2,
                                  rim: '${context.t('layout.bilet.stamp')} • ${context.t('stats.clock.peak')} '
                                          '${shown.toString().padLeft(2, '0')}:00 • '
                                          '${context.t('layout.bilet.stamp_plays', {'count': context.number(hours[shown])})} • '
                                      .toUpperCase(),
                                  label: (_touched == null ? context.t('stats.clock.peak') : context.plays(hours[shown]))
                                      .toUpperCase(),
                                )
                              : hifi != null
                              ? KnobPainter(hours: hours, shown: shown, f: hifi, color: hifi.mood, color2: hifi.mood2)
                              : kaset != null
                              ? ReelPainter(hours: hours, shown: shown, k: kaset, color: color)
                              : pixel != null
                              ? PixelClockPainter(
                                  hours: hours,
                                  shown: shown,
                                  peak: color,
                                  mid: pixel.mid,
                                  dim: pixel.dim,
                                  rim: pixel.edge,
                                )
                              : _ClockPainter(
                                  hours: hours,
                                  most: most,
                                  shown: shown,
                                  color: color,
                                  grid: palette.border,
                                  opened: _opened,
                                ),
                        ),
                      ),
                    ),
                    if (kaset != null)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: ReelTeethPainter(ink: kaset.ink, turn: _opened)),
                        ),
                      ),
                    if (bilet == null)
                    // The Zine layout writes its note at the foot, where the 12 would be
                    for (final hour in zine != null ? const [0, 6, 18] : const [0, 6, 12, 18])
                      Align(
                        alignment: Alignment(
                          math.sin(hour / 24 * 2 * math.pi) * (jazz != null ? 0.97 : yama != null ? 0.78 : zine != null ? 0.9 : kaset != null ? 0.92 : 0.94),
                          -math.cos(hour / 24 * 2 * math.pi) * (jazz != null ? 0.97 : yama != null ? 0.78 : zine != null ? 0.9 : kaset != null ? 0.92 : 0.94),
                        ),
                        child: Container(
                          color: pixel?.surface,
                          padding: pixel == null ? null : const EdgeInsets.symmetric(horizontal: 3),
                          child: Text(
                            hour.toString().padLeft(2, '0'),
                            style: space != null
                                ? tech(size: 11, color: space.muted)
                                : city != null
                                ? TextStyle(fontFamily: dataFont, fontSize: 11.5, fontWeight: FontWeight.w700, color: city.muted)
                                : hall != null
                                ? gothic(size: 15, color: hall.gold)
                                : tiles != null
                                ? kufi(size: 12, color: tiles.muted)
                                : print != null
                                ? hina(size: 13, color: print.muted)
                                : page != null
                                ? TextStyle(fontFamily: roundFont, fontSize: 12, fontWeight: FontWeight.w700, color: page.ink)
                                : book != null
                                ? TextStyle(fontFamily: capsFont, fontSize: 12.5, color: book.ink, fontFeatures: const [FontFeature.liningFigures()])
                                : yama != null
                                ? varsity(context, size: 12, color: yama.muted)
                                : zine != null
                                ? TextStyle(fontFamily: markerFont, fontSize: 13, color: zine.muted)
                                : hifi != null
                                ? engraved(context, size: 8.5, color: hifi.muted)
                                : TextStyle(fontSize: kaset != null ? 15 : 11, color: pixel?.ink ?? palette.muted),
                          ),
                        ),
                      ),
                    // The Hi-Fi layout's knob sits in the middle, its hour on the display under it
                    if (hifi == null && bilet == null && zine == null && book == null && hall == null) Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The Jazz layout's hole holds only the hour, tall, as the desktop app's
                        Text(
                          jazz != null ? shown.toString().padLeft(2, '0') : '${shown.toString().padLeft(2, '0')}:00',
                          style: TextStyle(
                            fontSize: jazz != null ? 30 : jukebox != null ? 15 : page != null ? 16 : kaset != null || city != null || tiles != null || print != null ? 19 : 22,
                            fontFamily: jukebox != null
                                ? heavyFont
                                : yama != null
                                ? varsityFont
                                : jazz != null
                                ? tallFont
                                : synth != null
                                ? wideFont
                                : space != null
                                ? techFont
                                : table != null
                                ? tableFont
                                : city != null
                                ? tubeFont
                                : page != null
                                ? inkFont
                                : tiles != null
                                ? kufiFont
                                : print != null
                                ? hinaFont
                                : shop != null
                                ? signFont
                                : null,
                            fontWeight: kaset != null || jukebox != null || city != null || page != null || print != null ? FontWeight.w400 : FontWeight.w600,
                            fontVariations: tiles != null ? const [FontVariation('wght', 600)] : null,
                            color: jukebox != null || shop != null ? const Color(0xFF23262C) : space != null ? screenText : text,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          _touched == null ? context.t('stats.clock.peak') : context.plays(hours[shown]),
                          style: TextStyle(fontSize: jazz != null ? 7 : kaset != null || jukebox != null || page != null || print != null ? 9 : 11, color: jukebox != null ? const Color(0xFF3A3F47) : space != null ? screenMuted : city?.neonB ?? tiles?.cobalt ?? print?.shu ?? kaset?.pencil ?? palette.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    // The Zine layout's note under its drawing, where the arrow starts, clear of the rim
    if (zine != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          clock,
          Text(
            context.t('layout.fanzin.note', {
              'hour': '${shown.toString().padLeft(2, '0')}:00',
              'count': context.number(hours[shown]),
            }),
            style: TextStyle(fontFamily: markerFont, fontSize: 15, color: zine.ink),
          ),
        ],
      );
    }
    // The Wizard school layout's busiest hour in italics under its astronomical clock
    if (hall != null) {
      return Column(
        children: [
          clock,
          const SizedBox(height: 4),
          Text(
            context.t('layout.fantazi.note', {
              'hour': '${shown.toString().padLeft(2, '0')}:00',
              'count': context.number(hours[shown]),
            }),
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: spectralFont, fontSize: 14, fontStyle: FontStyle.italic, color: hall.muted),
          ),
        ],
      );
    }
    // The High fantasy layout's busiest hour in the map's hand under its compass rose
    if (book != null) {
      return Column(
        children: [
          clock,
          const SizedBox(height: 4),
          Text(
            context.t('layout.fantazi.note', {
              'hour': '${shown.toString().padLeft(2, '0')}:00',
              'count': context.number(hours[shown]),
            }),
            textAlign: TextAlign.center,
            style: quill(size: 14.5, color: book.rubric),
          ),
        ],
      );
    }
    if (hifi == null) return clock;
    return Column(
      children: [
        clock,
        const SizedBox(height: 8),
        IntrinsicWidth(
          child: HifiDisplay(text: '${shown.toString().padLeft(2, '0')}:00 · ${context.number(hours[shown])}', size: 15),
        ),
        const SizedBox(height: 4),
        Text(
          (_touched == null ? context.t('stats.clock.peak') : context.plays(hours[shown])).toUpperCase(),
          style: engraved(context, size: 8.5),
        ),
      ],
    );
  }
}

class _ClockPainter extends CustomPainter {
  final List<int> hours;
  final int most;
  final int shown;
  final Color color;
  final Color grid;
  final Animation<double> opened;

  _ClockPainter({
    required this.hours,
    required this.most,
    required this.shown,
    required this.color,
    required this.grid,
    required this.opened,
  }) : super(repaint: opened);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final inner = radius * _inner;
    final outer = radius * _outer;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = grid;
    canvas.drawCircle(center, outer, ring);
    final t = Curves.easeOutCubic.transform(opened.value);
    final step = 2 * math.pi / hours.length;
    canvas.save();
    // Opens out from a little smaller and turned back, as on the desktop app
    canvas.translate(center.dx, center.dy);
    canvas.rotate((t - 1) * 0.35);
    canvas.scale(0.85 + 0.15 * t);
    canvas.translate(-center.dx, -center.dy);
    for (final (hour, count) in hours.indexed) {
      final reach = count == 0 ? inner + 1.5 : inner + 3 + (outer - inner - 3) * count / most;
      // Angles from the top, clockwise, as Flutter's arcs start at three o'clock
      final a0 = hour * step + _gap - math.pi / 2;
      final sweep = step - 2 * _gap;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: center, radius: reach), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: center, radius: inner), a0 + sweep, -sweep, false)
        ..close();
      final opacity = hour == shown ? 1.0 : 0.35 + 0.5 * count / most;
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: opacity * t));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClockPainter old) =>
      old.shown != shown || old.color != color || old.most != most || old.hours != hours || old.grid != grid;
}
