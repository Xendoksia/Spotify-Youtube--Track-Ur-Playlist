import 'package:flutter/material.dart';

import '../../data/artwork.dart';
import '../../data/genres.dart';
import '../../data/models.dart';
import '../../data/mood.dart';
import '../../data/stats.dart';
import '../../data/time_machine.dart';
import '../../l10n/strings.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import '../../widgets/sliding.dart';
import '../home_screen.dart' show accountAsked;
import 'detail_screen.dart';
import 'genre_cards.dart' show otherColor, seriesColors;
import 'listening_chart.dart';

/// The time machine on the all time page, as the desktop app's TimeMachine card (data/time_machine.dart): the
/// years side by side, or the months while there are not two years yet, a picked one's board beside another one
/// when asked, and the artists that stayed
class TimeMachineCard extends StatefulWidget {
  final DataStore store;

  /// The plays the plan reaches
  final List<Play> all;

  const TimeMachineCard({super.key, required this.store, required this.all});

  @override
  State<TimeMachineCard> createState() => _TimeMachineCardState();
}

class _TimeMachineCardState extends State<TimeMachineCard> {
  String? _pick;
  String? _compare;
  var _tab = timeMachineTabs.first;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Genres.instance,
        builder: (context, _) {
          final texts = TimeMachineTexts(
            t: context.t,
            number: context.number,
            monthName: (month, short) => context.dateFormat(short ? 'MMM' : 'MMMM').format(DateTime(2000, month)),
          );
          final card = TimeMachine.of(widget.all, DateTime.now(),
              pick: _pick, compare: _compare, genreOf: Genres.instance.mainGenre, texts: texts);
          return SectionCard(
            title: context.t('stats.time_machine'),
            child: card.waiting != null ? _wait(context, card.waiting!) : _machine(context, card),
          );
        },
      );

  Color _accent(BuildContext context) => MoodColor.of(context) ?? Theme.of(context).colorScheme.primary;

  /// A faint fill over the card's own color, in every layout's colors
  Color _raised(BuildContext context) => Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06);

  void _choose(String key, TimeMachine card) => setState(() {
        _pick = key;
        if (key == card.compare) _compare = null;
      });

  Widget _wait(BuildContext context, TimeMachineWait wait) {
    final palette = Palette.of(context);
    final accent = _accent(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 96,
              child: CustomPaint(painter: _Rings(progress: wait.progress, line: palette.border, fill: accent)),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(wait.text)),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: palette.border)),
                FractionallySizedBox(widthFactor: wait.progress, child: ColoredBox(color: accent)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(wait.days, style: TextStyle(color: palette.muted, fontSize: 12)),
        const SizedBox(height: 12),
        Divider(height: 1, color: palette.border),
        const SizedBox(height: 12),
        Text(context.t('stats.time_machine.wait.import'), style: TextStyle(color: palette.muted, fontSize: 13)),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: _ink(accent)),
          onPressed: () => accountAsked.value++,
          child: Text(context.t('stats.time_machine.wait.action')),
        ),
      ],
    );
  }

  static Color _ink(Color color) => color.computeLuminance() > 0.45 ? Colors.black : Colors.white;

  Widget _machine(BuildContext context, TimeMachine card) {
    final palette = Palette.of(context);
    final board = card.board!;
    final muted = TextStyle(color: palette.muted, fontSize: 12);
    final accent = _accent(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(card.summary, style: TextStyle(color: palette.muted, fontSize: 13)),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, unit) in card.units.indexed) ...[
                if (index > 0) const SizedBox(width: 10),
                _unit(context, unit, card),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: palette.border),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(board.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2)),
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(board.note, textAlign: TextAlign.right, style: muted)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 28,
          child: Row(
            children: [
              Expanded(
                child: Text(context.t('stats.time_machine.compare_with'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
              ),
              if (card.compare != null)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => setState(() => _compare = null),
                  child: Text(context.t('stats.time_machine.compare.close')),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final unit in card.units)
              if (unit.key != card.pick) _chip(context, unit, card),
          ],
        ),
        const SizedBox(height: 12),
        if (board.rows != null)
          _Rise(key: ValueKey('${card.pick}|${card.compare}'), child: _comparison(context, board))
        else
          _Rise(key: ValueKey(card.pick), child: _figures(context, board)),
        const SizedBox(height: 14),
        SlidingSegments<String>(
          values: timeMachineTabs,
          selected: _tab,
          label: (tab) => context.t('stats.time_machine.tab.$tab'),
          onChanged: (tab) => setState(() => _tab = tab),
          color: accent,
        ),
        const SizedBox(height: 10),
        _Rise(
          key: ValueKey('$_tab|${card.pick}|${card.compare}'),
          lift: 4,
          child: switch (_tab) {
            'songs' => _list(context, board.songs, board.songsDrop, artists: false),
            'artists' => _list(context, board.artists, board.artistsDrop, artists: true),
            'genres' => _genres(context, board),
            _ => _hours(context, board),
          },
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: palette.border),
        const SizedBox(height: 12),
        _matrix(context, card),
      ],
    );
  }

  Widget _unit(BuildContext context, StripUnit unit, TimeMachine card) {
    final palette = Palette.of(context);
    final accent = _accent(context);
    final selected = unit.key == card.pick;
    final compared = unit.key == card.compare;
    final body = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: 96,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: selected ? _raised(context) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? accent : Colors.transparent, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(unit.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              // The unit still going on has a dot in the mood's color before its hours
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (unit.current)
                    Semantics(
                      label: context.t('stats.time_machine.ongoing'),
                      child: Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                      ),
                    ),
                  Text(unit.hours, style: TextStyle(color: palette.muted, fontSize: 12)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          ArtworkImage.cover(artist: unit.song.artist, album: unit.song.album, name: unit.song.name, size: 80, corner: 8),
          const SizedBox(height: 5),
          Text(unit.song.name,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Text(unit.song.artist,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
          if (unit.genre.isNotEmpty)
            Text(unit.genre,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: _Press(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _choose(unit.key, card),
          child: compared ? CustomPaint(foregroundPainter: _Dashed(color: accent), child: body) : body,
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, StripUnit unit, TimeMachine card) {
    final accent = _accent(context);
    final text = Theme.of(context).colorScheme.onSurface;
    final on = unit.key == card.compare;
    return Semantics(
      button: true,
      selected: on,
      child: _Press(
        scale: 0.93,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _compare = on ? null : unit.key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
            decoration: BoxDecoration(
              color: on ? accent : _raised(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? accent : text.withValues(alpha: 0.3)),
              boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 2, offset: Offset(0, 1))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.compare_arrows, size: 15, color: (on ? _ink(accent) : text).withValues(alpha: on ? 1 : 0.75)),
                const SizedBox(width: 6),
                Text(unit.label,
                    style: TextStyle(fontSize: 13, color: on ? _ink(accent) : text, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _figures(BuildContext context, TimeMachineBoard board) {
    final palette = Palette.of(context);
    Widget figure((String, String) item) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: _raised(context), borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(item.$2, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
                Text(item.$1,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
              ],
            ),
          ),
        );
    return Column(
      children: [
        for (var row = 0; row < board.figures.length; row += 2) ...[
          if (row > 0) const SizedBox(height: 8),
          Row(children: [figure(board.figures[row]), const SizedBox(width: 8), figure(board.figures[row + 1])]),
        ],
      ],
    );
  }

  Color _changeColor(BuildContext context, String kind) {
    final palette = Palette.of(context);
    return kind == 'up'
        ? palette.added
        : kind == 'down'
        ? palette.removed
        : palette.muted;
  }

  Widget _comparison(BuildContext context, TimeMachineBoard board) {
    final palette = Palette.of(context);
    Widget cell(String text, double width, TextStyle style) => SizedBox(
          width: width,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(text, maxLines: 1, style: style),
          ),
        );
    final head = board.head!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(board.sentence!),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: _raised(context), borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              SizedBox(
                height: 28,
                child: Row(
                  children: [
                    const Spacer(),
                    cell(head[0], 58, const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    cell(head[1], 58, TextStyle(fontSize: 12, color: palette.muted)),
                    const SizedBox(width: 6),
                    cell(head[2], 54, TextStyle(fontSize: 12, color: palette.muted)),
                  ],
                ),
              ),
              for (final row in board.rows!)
                Container(
                  height: 30,
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: palette.border))),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(row.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                      ),
                      cell(row.a, 58, const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      cell(row.b, 58, TextStyle(fontSize: 13, color: palette.muted)),
                      const SizedBox(width: 6),
                      cell(row.diff, 54,
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _changeColor(context, row.kind))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, List<BoardRow> rows, String? drop, {required bool artists}) {
    final palette = Palette.of(context);
    final changes = {for (final row in rows) row.row.key: row.change};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RankedList(
          rows: [for (final row in rows) row.row],
          round: artists,
          change: changes.values.any((change) => change != null) ? (key, _) => changes[key] : null,
          image: (row) => artists
              ? ArtworkImage.artist(artist: row.artist)
              : ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title),
          picture: (row) =>
              artists ? Artwork.instance.artistPhoto(row.artist) : Artwork.instance.cover(row.artist, row.album, row.title),
          onTap: (row) => openDetail(
            context,
            widget.store,
            artists ? DetailTarget.artist(row.artist) : DetailTarget.ranked(DetailKind.track, row),
          ),
        ),
        if (drop != null) ...[
          const SizedBox(height: 6),
          Text(drop, style: TextStyle(color: palette.muted, fontSize: 12)),
        ],
      ],
    );
  }

  List<Color> _seriesColors(BuildContext context) => [
        ...seriesColors(context),
        Theme.of(context).brightness == Brightness.dark ? const Color(0xFF9B6FE8) : const Color(0xFF8A5CD6),
      ];

  Widget _genres(BuildContext context, TimeMachineBoard board) {
    final palette = Palette.of(context);
    if (board.genreBars.isEmpty) {
      return Text(context.t('stats.genres.none'), style: TextStyle(color: palette.muted));
    }
    final colors = _seriesColors(context);
    Color color(int series) => series < 0 ? otherColor(context) : colors[series % colors.length];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final bar in board.genreBars)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(width: 44, child: Text(bar.label, style: TextStyle(color: palette.muted, fontSize: 12))),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: SizedBox(
                      height: 14,
                      child: Row(
                        children: [
                          for (final (index, (series, share)) in bar.parts.indexed) ...[
                            if (index > 0) const SizedBox(width: 2),
                            Expanded(flex: (share * 1000).round().clamp(1, 1000), child: ColoredBox(color: color(series))),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final entry in board.genreLegend)
                SizedBox(
                  width: (constraints.maxWidth - 14) / 2,
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: color(entry.series), borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                      ),
                      Text(entry.share, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      if (entry.delta != null)
                        SizedBox(
                          width: 30,
                          child: Text(entry.delta!,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600, color: _changeColor(context, entry.kind))),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (board.genreText.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(board.genreText),
        ],
      ],
    );
  }

  Widget _hours(BuildContext context, TimeMachineBoard board) {
    List<Bucket> buckets(List<int> hours) => [for (final (hour, plays) in hours.indexed) Bucket(DateTime(2000, 1, 1, hour), 0, plays)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListeningChart(
          period: Period.month,
          plays: true,
          buckets: buckets(board.hours),
          label: (context, start) => start.hour.toString().padLeft(2, '0'),
          previous: board.otherHours == null ? null : buckets(board.otherHours!),
          legend: board.hourLegend,
        ),
        const SizedBox(height: 8),
        Text(board.hourText),
      ],
    );
  }

  Widget _matrix(BuildContext context, TimeMachine card) {
    final palette = Palette.of(context);
    final matrix = card.matrix!;
    final accent = _accent(context);
    final dot = MoodColor.of(context) ?? palette.chart;
    Color? band(MatrixHead head) => head.selected
        ? _raised(context)
        : head.compared
        ? accent.withValues(alpha: 0.12)
        : null;
    const cell = 28.0;
    double size(int? rank) => rank == null
        ? 9
        : rank == 1
        ? 18
        : rank <= 3
        ? 14
        : rank <= 5
        ? 10
        : 7;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(matrix.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(matrix.summary, style: TextStyle(color: palette.muted, fontSize: 12)),
        const SizedBox(height: 8),
        Row(
          children: [
            const SizedBox(width: 36),
            const Spacer(),
            for (final head in matrix.heads)
              GestureDetector(
                onTap: () => _choose(head.key, card),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: cell,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: band(head),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(head.label,
                        style: TextStyle(
                          fontSize: 11,
                          color: head.selected ? null : palette.muted,
                          fontWeight: head.selected ? FontWeight.w700 : FontWeight.w400,
                        )),
                  ),
                ),
              ),
          ],
        ),
        for (final row in matrix.rows)
          InkWell(
            onTap: () => openDetail(context, widget.store, DetailTarget.artist(row.name)),
            child: Row(
              children: [
                ArtworkImage.artist(artist: row.name, size: 28),
                const SizedBox(width: 8),
                Expanded(child: Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                for (final (index, rank) in row.ranks.indexed)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: cell,
                    height: 36,
                    alignment: Alignment.center,
                    color: band(matrix.heads[index]),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      width: size(rank),
                      height: size(rank),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: rank == null ? null : dot,
                        border: rank == null ? Border.all(color: palette.border, width: 1.5) : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (matrix.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(matrix.text, style: const TextStyle(fontSize: 13)),
        ],
      ],
    );
  }
}

/// The comparison coming in: a short fade and lift, no height change (small parts only, as the animation rule says)
class _Rise extends StatelessWidget {
  final Widget child;
  final double lift;

  const _Rise({super.key, required this.child, this.lift = 6});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 240),
        curve: const Cubic(0.16, 1, 0.3, 1),
        child: child,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(offset: Offset(0, -lift * (1 - value)), child: child),
        ),
      );
}

/// The compared unit's dashed ring
class _Dashed extends CustomPainter {
  final Color color;

  const _Dashed({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)).deflate(1));
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 9) {
        canvas.drawPath(metric.extractPath(at, at + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

/// The waiting card's rings: the first one filling as the month goes
class _Rings extends CustomPainter {
  final double progress;
  final Color line;
  final Color fill;

  const _Rings({required this.progress, required this.line, required this.fill});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final scale = size.width / 96;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * scale
      ..color = line;
    canvas.drawCircle(center, 16 * scale, paint);
    for (final radius in [28.0, 40.0]) {
      final ring = Path()..addOval(Rect.fromCircle(center: center, radius: radius * scale));
      for (final metric in ring.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 9 * scale) {
          canvas.drawPath(metric.extractPath(at, at + 4 * scale), paint);
        }
      }
    }
    canvas.drawArc(Rect.fromCircle(center: center, radius: 16 * scale), -1.5708, 6.2832 * progress, false,
        paint..color = fill);
  }

  @override
  bool shouldRepaint(_Rings old) => old.progress != progress || old.line != line || old.fill != fill;
}

/// Sinks a little while pressed and springs back when let go, as the desktop app's :active
class _Press extends StatefulWidget {
  final Widget child;
  final double scale;

  const _Press({required this.child, this.scale = 0.95});

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  var _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}
