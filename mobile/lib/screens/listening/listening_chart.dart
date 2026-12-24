import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../data/mood.dart';
import '../../data/stats.dart';
import '../../layouts/bilet.dart';
import '../../layouts/caz.dart';
import '../../layouts/fanzin.dart';
import '../../layouts/hifi.dart';
import '../../layouts/jukebox.dart';
import '../../layouts/kaset.dart';
import '../../layouts/pano.dart';
import '../../layouts/plak.dart';
import '../../layouts/fantazi.dart';
import '../../layouts/uzay.dart';
import '../../layouts/kart.dart';
import '../../layouts/siber.dart';
import '../../layouts/buyu.dart';
import '../../layouts/cini.dart';
import '../../layouts/ukiyo.dart';
import '../../layouts/manga.dart';
import '../../layouts/pixel.dart';
import '../../layouts/synth.dart';
import '../../layouts/tele.dart';
import '../../layouts/yama.dart';
import '../../theme/palette.dart';
import '../../widgets/format.dart';
import 'genre_cards.dart' show otherColor;

/// Minutes listened per day, month or year of the period; touching a bar shows its minutes
class ListeningChart extends StatelessWidget {
  final Period period;
  final List<Bucket> buckets;

  /// Plays instead of minutes, as on the detail pages
  final bool plays;

  /// Another name for a bar's day or month than the period's
  final String Function(BuildContext context, DateTime start)? label;

  /// The previous period's bars at the same places (null where it had no such day), drawn grey beside them
  final List<Bucket?>? previous;

  /// The names of the period and the previous one, for the legend over a comparison
  final (String, String)? legend;

  /// Each bar's number over it, drawn as the desktop app's timeline: wide columns without an axis or grid lines
  final bool values;

  /// Another line for the layouts that name the highest bar than its label and number, as the day page's hour and songs
  final String Function(BuildContext context, DateTime start, int value)? peak;

  const ListeningChart({
    super.key,
    required this.period,
    required this.buckets,
    this.plays = false,
    this.label,
    this.previous,
    this.legend,
    this.values = false,
    this.peak,
  });

  /// Shown on the detail pages: plays per day or per month
  factory ListeningChart.detail({Key? key, required List<Bucket> buckets, required bool daily}) => ListeningChart(
    key: key,
    period: daily ? Period.month : Period.year,
    buckets: buckets,
    plays: true,
    label: daily ? null : (context, start) => context.dateFormat("MMM ''yy").format(start),
  );

  String _peak(BuildContext context, int index, int value) =>
      peak?.call(context, buckets[index].start, value) ??
      '${_label(context, buckets[index].start)} · ${context.number(value)}';

  String _label(BuildContext context, DateTime start) =>
      label?.call(context, start) ??
      switch (period) {
        Period.week => context.dateFormat('E').format(start),
        Period.month => '${start.day}',
        Period.year => context.dateFormat('MMMMM').format(start),
        Period.all => '${start.year}',
      };

  /// About seven labels at most, so they do not run together
  bool _labelled(int index) {
    final every = buckets.length <= 12 && label == null ? 1 : (buckets.length / 7).ceil();
    return index % every == 0;
  }

  int _value(Bucket bucket) => plays ? bucket.plays : bucket.minutes;

  String _valueText(BuildContext context, int value) => plays ? context.plays(value) : context.minutes(value);

  /// A round step (1, 2, 5 × 10ⁿ) that splits the axis into about four parts
  static double _step(int most) {
    var step = 1.0;
    while (true) {
      for (final factor in const [1, 2, 5]) {
        if (most / (step * factor) <= 4) return step * factor;
      }
      step *= 10;
    }
  }

  /// The numbers shown over all the bars at once, as tooltips without a box. Compared, a day has one label over
  /// the taller of its two bars: with few bars its number above the previous period's grey one, with many (a
  /// month's days) its own number alone and smaller, so neighbours do not run together.
  BarTouchData _numbers(BuildContext context, Color muted, {required bool small}) {
    final text = Theme.of(context).colorScheme.onSurface;
    final size = small ? 8.0 : 10.0;
    return BarTouchData(
      enabled: false,
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (_) => Colors.transparent,
        tooltipPadding: EdgeInsets.zero,
        tooltipMargin: 2,
        fitInsideHorizontally: true,
        getTooltipItem: (group, _, rod, rodIndex) {
          final style = TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: text);
          final rods = group.barRods;
          if (previous == null || small) return BarTooltipItem(context.number(rods.last.toY.round()), style);
          return BarTooltipItem(
            context.number(rods.last.toY.round()),
            style,
            children: [
              TextSpan(
                text: '\n${context.number(rods.first.toY.round())}',
                style: TextStyle(fontSize: size, fontWeight: FontWeight.w400, color: muted),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The cover color of the page it is on (MoodWash), else the green
    final bars = MoodColor.of(context) ?? palette.chart;
    final previous = this.previous;
    final other = otherColor(context);
    var most = buckets.fold<int>(0, (m, b) => _value(b) > m ? _value(b) : m);
    for (final bucket in previous ?? const <Bucket?>[]) {
      if (bucket != null && _value(bucket) > most) most = _value(bucket);
    }
    int previousValue(int index) =>
        previous != null && index < previous.length && previous[index] != null ? _value(previous[index]!) : 0;
    final step = _step(most);
    final top = most == 0 ? step : (most / step).ceil() * step;
    // With the numbers on it, the chart looks as the desktop app's: wide columns with their numbers over them and
    // no axis or grid lines
    final look = values;
    // The numbers only where the desktop app shows them: a month's days are touched for theirs
    final numbered = values && buckets.length <= 12;
    const small = false;
    final stacked = previous != null;
    final pixel = PixelColors.of(context) != null;
    final kaset = KasetColors.of(context) != null;
    final hifi = HifiColors.of(context);
    final bilet = BiletColors.of(context) != null;
    final jukebox = JukeboxColors.of(context) != null;
    final zine = FanzinColors.of(context);
    final board = PanoColors.of(context) != null;
    final teletext = TeleColors.of(context) != null;
    final synth = SynthColors.of(context) != null;
    final shop = PlakColors.of(context) != null;
    final jazz = CazColors.of(context) != null;
    final yama = YamaColors.of(context) != null;
    final space = UzayColors.of(context);
    final book = FantaziColors.of(context);
    // The High fantasy layout's days are a mountain range, without the previous period
    if (book != null) {
      return MountainRange(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    // The Tiles and marbling layout's days are a wall of tiles, the Woodblock print layout's waves
    if (CiniColors.of(context) != null) {
      return TileWall(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    if (UkiyoColors.of(context) != null) {
      return Waves(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    // The Wizard school layout's days are candles, the Manga layout's screen toned columns
    if (BuyuColors.of(context) != null) {
      return Candles(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    if (MangaColors.of(context) != null) {
      return MangaColumns(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakValue: (value) => context.number(value),
      );
    }
    // The Cyberpunk layout's days are towers on a wet street
    if (SiberColors.of(context) != null) {
      return Skyline(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    // The Card game layout's days are stacks of cards
    if (KartColors.of(context) != null) {
      return CardStacks(
        values: [for (final bucket in buckets) _value(bucket)],
        labels: [for (final (index, bucket) in buckets.indexed) _labelled(index) ? _label(context, bucket.start) : null],
        peakLabel: (index, value) => _peak(context, index, value),
      );
    }
    // The Space opera layout locks on the busiest day in yellow
    final busiest = buckets.fold<int>(0, (m, b) => _value(b) > m ? _value(b) : m);
    const height = 180.0;
    // The plot's height under the day labels, and the room its tallest label needs over the bars
    const plot = height - 26;
    final room = stacked ? 28.0 : 14.0;
    Widget chart = SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = constraints.maxWidth / buckets.length;
          // Columns 3 apart, a compared day's two 2 apart, as on the desktop app; the detail pages keep theirs
          final width = !look
              ? (previous == null ? (buckets.length > 12 ? 6.0 : 16.0) : (buckets.length > 12 ? 3.5 : 9.0))
              : ((previous == null ? slot - 3 : (slot - 5) / 2).clamp(2.0, 40.0));
          final radius = look
              ? const BorderRadius.vertical(top: Radius.circular(4), bottom: Radius.circular(2))
              : const BorderRadius.vertical(top: Radius.circular(3));
          final maxY = !look
              ? top
              : most == 0
              ? 1.0
              : numbered
              ? most / (1 - room / plot)
              : most.toDouble();
          // A layout's columns are one rod each with their pattern as a gradient of hard stops, [lit] px of
          // [color] every [period] px from the bottom, the top one in [top]: as stacked pieces fl_chart clipped each
          // of them (hundreds a month), which held up every frame a chart came on screen
          BarChartRodData patterned(double toY, Color color, double period, double lit,
              {Color? top, Color gap = Colors.transparent, BorderSide? side, BackgroundBarChartRodData? back}) {
            final height = maxY == 0 ? 0.0 : toY / maxY * plot;
            final colors = <Color>[];
            final stops = <double>[];
            // Without a top of its own, one piece and its gap repeated up the column
            if (height > 0 && top == null) {
              return BarChartRodData(
                toY: toY,
                width: width,
                borderRadius: BorderRadius.zero,
                borderSide: side,
                backDrawRodData: back,
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment(0, 1 - 2 * period / height),
                  tileMode: TileMode.repeated,
                  colors: [color, color, gap, gap],
                  stops: [0, lit / period, lit / period, 1],
                ),
              );
            }
            if (height > 0) {
              for (var from = 0.0; from < height; from += period) {
                final last = from + period >= height;
                final shade = last && top != null ? top : color;
                final upto = math.min(from + lit, height);
                colors.addAll([shade, shade]);
                stops.addAll([from / height, upto / height]);
                if (upto < height) {
                  colors.addAll([gap, gap]);
                  stops.addAll([upto / height, math.min(from + period, height) / height]);
                }
              }
            }
            return BarChartRodData(
              toY: toY,
              width: width,
              borderRadius: BorderRadius.zero,
              borderSide: side,
              backDrawRodData: back,
              color: colors.isEmpty ? Colors.transparent : null,
              gradient: colors.isEmpty
                  ? null
                  : LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: colors, stops: stops),
            );
          }

          // The Hi-Fi layout's unlit LEDs up to the top behind each column
          final unlit = hifi == null
              ? null
              : BackgroundBarChartRodData(
                  show: true,
                  toY: maxY,
                  // One LED and its gap, repeated up the column: four stops instead of four for every LED
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment(0, 1 - 2 * 5 / plot),
                    tileMode: TileMode.repeated,
                    colors: [hifi.ledOff, hifi.ledOff, Colors.transparent, Colors.transparent],
                    stops: const [0, 0.6, 0.6, 1],
                  ),
                );
          BarChartRodData rod(double toY, Color color) => space != null
              // Wireframe columns on the targeting display, the previous period's dim
              ? () {
                  final peak = color == bars && toY > 0 && toY == busiest;
                  final line = peak ? crawlYellow : color == bars ? space.screenMood : const Color(0x598FD8FF);
                  return BarChartRodData(
                    toY: toY,
                    width: width,
                    borderRadius: BorderRadius.zero,
                    color: peak ? crawlYellow.withValues(alpha: 0.72) : line.withValues(alpha: color == bars ? 0.16 : 0.05),
                    borderSide: BorderSide(color: line, width: 1),
                  );
                }()
              : synth
              // A column fading down from a glowing top line 2 px high
              ? BarChartRodData(
                  toY: toY,
                  width: width,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                  gradient: () {
                    final top = maxY == 0 || toY == 0 ? 1.0 : (1 - 2 / (toY / maxY * plot)).clamp(0.0, 1.0);
                    return LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [color.withValues(alpha: 0.08), color.withValues(alpha: 0.55), color, color],
                      stops: [0, top, top, 1],
                    );
                  }(),
                )
              : shop
              // Records on the shelf: light at the left
              ? BarChartRodData(
                  toY: toY,
                  width: width,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  gradient: LinearGradient(colors: [Color.lerp(color, Colors.white, 0.2)!, color]),
                )
              : teletext
              // Separated blocks
              ? patterned(toY, color, 7, 5)
              : jazz
              // Thick square blocks
              ? BarChartRodData(toY: toY, color: color, width: width, borderRadius: BorderRadius.zero)
              : board
              // Small stacks of flaps
              ? patterned(toY, color, 9, 7)
              : yama
              // Threads
              ? BarChartRodData(
                  toY: toY,
                  width: width,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                  gradient: satin(color),
                )
              : zine != null
              // Inked columns
              ? BarChartRodData(
                  toY: toY,
                  color: color,
                  width: width,
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: zine.ink, width: 1.3),
                )
              : jukebox
              // A lit tube: light at its left edge, dark at its right, rounded at the top
              ? BarChartRodData(
                  toY: toY,
                  width: width,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(width / 2), bottom: const Radius.circular(2)),
                  gradient: LinearGradient(
                    colors: [Color.lerp(color, Colors.white, 0.4)!, color, Color.lerp(color, Colors.black, 0.3)!],
                    stops: const [0, 0.45, 1],
                  ),
                )
              : bilet
              // A roll of tickets, torn every 10 px
              ? patterned(toY, color, 10, 9)
              : hifi != null
              // A spectrum analyser: LEDs 3 px high, 2 apart, the top one in the page's second color
              ? patterned(toY, color, 5, 3, top: color == bars ? hifi.mood2 : null, back: unlit)
              : kaset
              // Shaded in ballpoint: a line every 4 px in an outline
              ? patterned(toY, color, 4, 1.5, gap: color.withValues(alpha: 0.06), side: BorderSide(color: color, width: 1.4))
              : pixel
              // Blocks 6 px high, 2 apart
              ? patterned(toY, color, 8, 6)
              : BarChartRodData(toY: toY, color: color, width: width, borderRadius: radius);
          return BarChart(
            duration: changeDuration,
            curve: changeCurve,
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              borderData: FlBorderData(show: false),
              gridData: look
                  ? const FlGridData(show: false)
                  : FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: step,
                      getDrawingHorizontalLine: (_) => FlLine(color: palette.border, strokeWidth: 1),
                    ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: look
                    ? const AxisTitles()
                    : AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: step,
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(
                              context.number(value.round()),
                              style: TextStyle(fontSize: 11, color: space != null ? screenMuted : palette.muted),
                            ),
                          ),
                        ),
                      ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= buckets.length || !_labelled(index)) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          _label(context, buckets[index].start),
                          style: TextStyle(fontSize: 11, color: space != null ? screenMuted : palette.muted),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: numbered
                  ? _numbers(context, palette.muted, small: small)
                  : BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, _, rod, rodIndex) {
                          final names = legend;
                          final value = _valueText(context, rod.toY.round());
                          final day = _label(context, buckets[group.x].start);
                          // Compared, the grey bar comes first: the day and both values under it
                          final text = previous == null || names == null
                              ? '$day\n$value'
                              : rodIndex == 0
                              ? '$day\n${names.$2}: $value'
                              : '${names.$1}: $value';
                          return BarTooltipItem(text, const TextStyle(color: Colors.white, fontSize: 12));
                        },
                      ),
                    ),
              barGroups: [
                for (final (index, bucket) in buckets.indexed)
                  BarChartGroupData(
                    x: index,
                    barsSpace: 2,
                    showingTooltipIndicators: !numbered
                        ? const []
                        : previous == null
                        ? const [0]
                        // A month's day shows only its own number, so it stands over its own bar
                        : [!small && previousValue(index) > _value(bucket) ? 0 : 1],
                    barRods: [
                      if (previous != null) rod(previousValue(index).toDouble(), other),
                      rod(_value(bucket).toDouble(), bars),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
    final names = legend;
    if (space != null) chart = TargetingScreen(child: chart);
    if (previous == null || names == null) return chart;
    Widget swatch(Color color, String name) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(name, style: TextStyle(fontSize: 12, color: palette.muted)),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 16, children: [swatch(bars, names.$1), swatch(other, names.$2)]),
        const SizedBox(height: 12),
        chart,
      ],
    );
  }
}
