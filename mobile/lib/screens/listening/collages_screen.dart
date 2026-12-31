import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/format.dart';
import 'collage_card.dart';
import 'detail_screen.dart';
import 'period_bar.dart';

/// The collages page's layouts, in the order they are offered, as the desktop app's COLLAGE_LAYOUTS
enum CollageLayout { podium, treemap, shelf, polaroid, film, fan, orbit, spotlight }

/// The most albums one layout shows (the orbit's), as the desktop app's COLLAGE_COUNT
const collageCount = 17;

/// The side every layout was drawn on: each is scaled from it to the width there is, as on the desktop app
const _drawn = 332.0;

/// The collages page "More layouts" opens (on every plan), as the desktop app's pages/Collages.tsx: the period's most
/// played albums in the layout picked, each cover opening its album, saved to the gallery or shared as a picture
class CollagesScreen extends StatefulWidget {
  final DataStore store;
  final Period period;
  final int offset;
  final DateRange? picked;

  const CollagesScreen({super.key, required this.store, required this.period, required this.offset, this.picked});

  @override
  State<CollagesScreen> createState() => _CollagesScreenState();
}

class _CollagesScreenState extends State<CollagesScreen> {
  /// The layout picked last, kept while the app runs
  static var _last = CollageLayout.podium;

  late var _period = widget.period;
  late var _offset = widget.offset;
  late var _picked = widget.picked;
  var _layout = _last;
  List<Ranked>? _albums;
  var _keys = '';
  final _shot = GlobalKey();
  var _sharing = false;

  void _load(List<Ranked> albums) {
    final keys = albums.map((a) => a.key).join('\n');
    if (keys == _keys) return;
    _keys = keys;
    _albums = null;
    distinctCovers(albums, collageCount).then((kept) {
      if (mounted && keys == _keys) setState(() => _albums = kept);
    });
  }

  void _tell(String key) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  /// The collage with its mark, as a picture saved to the gallery or handed to the phone's share sheet
  Future<void> _share({required bool save}) async {
    if (_sharing) return;
    _sharing = true;
    try {
      final boundary = _shot.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      final name = 'songlog-${_layout.name}';
      if (save) {
        try {
          if (!await Gal.hasPermission()) await Gal.requestPermission();
          await Gal.putImageBytes(bytes, name: name);
          _tell('wrapped.share.saved');
        } on GalException {
          _tell('wrapped.share.failed');
        }
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png')],
            fileNameOverrides: ['$name.png'],
          ),
        );
      }
    } finally {
      _sharing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('collage.title')),
        actions: [
          IconButton(
            tooltip: context.t('wrapped.share.save'),
            icon: const Icon(Icons.download_outlined),
            onPressed: _albums == null || _albums!.isEmpty ? null : () => _share(save: true),
          ),
          IconButton(
            tooltip: context.t('wrapped.share.send'),
            icon: const Icon(Icons.share_outlined),
            onPressed: _albums == null || _albums!.isEmpty ? null : () => _share(save: false),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final now = DateTime.now();
          final range = _picked ?? periodRange(_period, _offset, now);
          // Without Premium the statistics reach the last 12 months
          final floor = historyFloor(AppScope.of(context).limits.historyDays, now);
          final plays = playsIn(withinReach(widget.store.plays, floor), range);
          _load(topAlbums(plays, limit: collageCount * 2));
          final albums = _albums;
          final name = context.t('collage.layout.${_layout.name}');
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              PeriodBar(
                period: _period,
                offset: _offset,
                range: range,
                floor: floor,
                picked: _picked,
                canPick: AppScope.of(context).limits.customRange,
                onPick: (days) => setState(() => _picked = days),
                onPeriod: (period) => setState(() {
                  _period = period;
                  _offset = 0;
                  _picked = null;
                }),
                onOffset: (offset) => setState(() => _offset = offset),
              ),
              const SizedBox(height: 8),
              // The layouts in a row that scrolls sideways, as the desktop app's tabs
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final layout in CollageLayout.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(context.t('collage.layout.${layout.name}')),
                          selected: layout == _layout,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _layout = _last = layout),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.t('collage.layout.${_layout.name}.summary'),
                style: TextStyle(color: palette.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (albums == null)
                const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
              else if (albums.isEmpty)
                Text(context.t('stats.empty'), style: TextStyle(color: palette.muted))
              else
                RepaintBoundary(
                  key: _shot,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final side = constraints.maxWidth;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _CollageView(layout: _layout, albums: albums, side: side, store: widget.store),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                const Text('Songlog', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                const SizedBox(width: 12),
                                // All the room after the name, not half of it beside a Spacer
                                Expanded(
                                  child: Text(
                                    '$name · ${periodName(context, _period, _offset, range, _picked)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.end,
                                    style: TextStyle(color: palette.muted, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One layout of the albums at [side] wide, every size drawn on [_drawn] and scaled
class _CollageView extends StatelessWidget {
  final CollageLayout layout;
  final List<Ranked> albums;
  final double side;
  final DataStore store;

  const _CollageView({required this.layout, required this.albums, required this.side, required this.store});

  double get k => side / _drawn;

  /// A cover [w] by [h], cut to that shape, opening its album
  Widget _cover(BuildContext context, Ranked album, double w, [double? h, double corner = 0]) {
    final height = h ?? w;
    final most = math.max(w, height);
    return GestureDetector(
      onTap: () => openDetail(context, store, DetailTarget.ranked(DetailKind.album, album)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(corner),
        child: SizedBox(
          width: w,
          height: height,
          child: OverflowBox(
            maxWidth: most,
            maxHeight: most,
            child: ArtworkImage.album(artist: album.artist, album: album.album, size: most, corner: 0),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, {double size = 11}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: const Color(0xC70C0D10), borderRadius: BorderRadius.circular(999)),
    child: Text(
      text,
      style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w700),
    ),
  );

  Widget _medal(int place, double size) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const [Color(0xFFF2C14E), Color(0xFFC9CED6), Color(0xFFD08A52)][place - 1],
    ),
    child: Text(
      '$place',
      style: TextStyle(color: const Color(0xFF1B1C1F), fontSize: size * 0.48, fontWeight: FontWeight.w800),
    ),
  );

  @override
  Widget build(BuildContext context) => switch (layout) {
    CollageLayout.podium => _podium(context),
    CollageLayout.treemap => _treemap(context),
    CollageLayout.shelf => _shelf(context),
    CollageLayout.polaroid => _polaroids(context),
    CollageLayout.film => _film(context),
    CollageLayout.fan => _fan(context),
    CollageLayout.orbit => _orbit(context),
    CollageLayout.spotlight => _spotlight(context),
  };

  /// 1 big, 2 and 3 middling, 4 to 9 small, on a six column grid
  Widget _podium(BuildContext context) {
    const gap = 3.0;
    final cell = (side - 5 * gap) / 6;
    final step = cell + gap;
    final spots = [
      (0.0, 0.0, 4 * cell + 3 * gap),
      (4 * step, 0.0, 2 * cell + gap),
      (4 * step, 2 * step, 2 * cell + gap),
      for (var i = 0; i < 6; i++) (i * step, 4 * step, cell),
    ];
    final shown = albums.take(spots.length).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: side,
        height: 5 * cell + 4 * gap,
        child: Stack(
          children: [
            for (final (i, album) in shown.indexed)
              Positioned(
                left: spots[i].$1,
                top: spots[i].$2,
                child: Stack(
                  children: [
                    _cover(context, album, spots[i].$3),
                    if (i < 3)
                      Positioned(left: 7 * k + 3, top: 7 * k + 3, child: _medal(i + 1, (i == 0 ? 30 : 24) * k)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Each cover as big as its plays, as the desktop app's squarify
  Widget _treemap(BuildContext context) {
    final shown = albums.take(10).toList();
    final rects = squarify([for (final a in shown) a.plays.toDouble()], side, side);
    return SizedBox(
      width: side,
      height: side,
      child: Stack(
        children: [
          for (final (i, album) in shown.indexed)
            Positioned(
              left: rects[i].left + 1.5,
              top: rects[i].top + 1.5,
              child: Stack(
                children: [
                  _cover(context, album, rects[i].width - 3, rects[i].height - 3, 4),
                  Positioned(left: 6, bottom: 6, child: _badge(context.plays(album.plays))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The records on three shelves, each half out of its sleeve, the cover as its label
  Widget _shelf(BuildContext context) {
    final rows = [
      for (var r = 0; r < 3; r++)
        if (albums.length > r * 3) albums.skip(r * 3).take(3).toList(),
    ];
    final record = 82 * k;
    return Column(
      children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) SizedBox(height: 10 * k),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4 * k),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (i, album) in row.indexed)
                  SizedBox(
                    width: 104 * k,
                    height: 88 * k,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 22 * k,
                          top: 2 * k,
                          child: Container(
                            width: record,
                            height: record,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: const [
                                  Color(0xFF101113),
                                  Color(0xFF101113),
                                  Color(0xFF1C1D21),
                                  Color(0xFF1C1D21),
                                ],
                                stops: const [0, 0.5, 0.5, 1],
                                radius: 3 / 82,
                                tileMode: TileMode.repeated,
                              ),
                              boxShadow: const [
                                BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 2)),
                              ],
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0C0D0F)),
                              child: ClipOval(
                                child: ArtworkImage.album(
                                  artist: album.artist,
                                  album: album.album,
                                  size: 26 * k,
                                  corner: 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 2 * k,
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              boxShadow: [BoxShadow(color: Color(0x8C000000), blurRadius: 8, offset: Offset(3, 3))],
                            ),
                            child: _cover(context, album, record, record, 2),
                          ),
                        ),
                        Positioned(left: 4 * k, top: 6 * k, child: _badge('${r * 3 + i + 1}', size: 10)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            height: 8 * k,
            decoration: BoxDecoration(
              color: const Color(0xFF6B4F3A),
              borderRadius: BorderRadius.circular(2),
              border: const Border(top: BorderSide(color: Color(0xFF8A6A50))),
              boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 6, offset: Offset(0, 4))],
            ),
          ),
        ],
      ],
    );
  }

  /// Photos scattered on a table, drawn from the back: number one last, on top and bigger
  Widget _polaroids(BuildContext context) {
    const spots = [
      (82.0, 60.0, 168.0, -2.0),
      (0.0, 0.0, 120.0, -8.0),
      (214.0, 4.0, 112.0, 6.0),
      (218.0, 188.0, 108.0, 8.0),
      (112.0, 202.0, 108.0, -4.0),
      (4.0, 196.0, 108.0, 5.0),
    ];
    final shown = albums.take(spots.length).toList();
    return SizedBox(
      width: side,
      height: 340 * k,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, album) in shown.indexed.toList().reversed)
            Positioned(
              left: spots[i].$1 * k,
              top: spots[i].$2 * k,
              child: Transform.rotate(
                angle: spots[i].$4 * math.pi / 180,
                child: Container(
                  width: spots[i].$3 * k,
                  padding: EdgeInsets.fromLTRB(7 * k, 7 * k, 7 * k, 0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F1EA),
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _cover(context, album, (spots[i].$3 - 14) * k),
                      SizedBox(
                        height: 28 * k,
                        child: Center(
                          child: Text(
                            i == 0
                                ? '${context.t('collage.first')} · ${context.plays(album.plays)}'
                                : '#${i + 1} · ${album.plays}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Caveat',
                              fontWeight: FontWeight.w600,
                              fontSize: (i == 0 ? 18 : 15) * k,
                              color: const Color(0xFF2B2B2B),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Three strips of four frames, each with its place and plays in the film's edge code
  Widget _film(BuildContext context) {
    const turns = [-2.0, 1.5, -1.0];
    final frame = (side - 16 * k - 18 * k) / 4;
    return Column(
      children: [
        for (var s = 0; s < 3 && albums.length > s * 4; s++) ...[
          if (s > 0) SizedBox(height: 8 * k),
          Transform.rotate(
            angle: turns[s] * math.pi / 180,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8 * k),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0B0D),
                borderRadius: BorderRadius.circular(3),
                boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 5))],
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 14 * k,
                    width: double.infinity,
                    child: CustomPaint(painter: _Holes(k)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (i, album) in albums.skip(s * 4).take(4).indexed)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _cover(context, album, frame, frame, 2),
                            SizedBox(height: 2 * k),
                            Text(
                              '${'${s * 4 + i + 1}'.padLeft(2, '0')} ▸ ${album.plays}x',
                              style: TextStyle(
                                fontFamily: 'Courier Prime',
                                fontWeight: FontWeight.w700,
                                fontSize: 9 * k,
                                letterSpacing: 0.8 * k,
                                color: const Color(0xFFE8A33D),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  SizedBox(
                    height: 14 * k,
                    width: double.infinity,
                    child: CustomPaint(painter: _Holes(k)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// A hand of cards: the lower places at the ends, number one last, in the middle and bigger
  Widget _fan(BuildContext context) {
    const spots = [
      (6, -30.0, 112.0),
      (5, 30.0, 112.0),
      (4, -20.0, 116.0),
      (3, 20.0, 116.0),
      (2, -10.0, 120.0),
      (1, 10.0, 120.0),
      (0, 0.0, 132.0),
    ];
    final top = albums.first;
    return Column(
      children: [
        SizedBox(
          width: side,
          height: 270 * k,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (index, turn, size) in spots)
                if (index < albums.length)
                  Positioned(
                    left: (166 - size / 2) * k,
                    top: 74 * k,
                    child: Transform.rotate(
                      angle: turn * math.pi / 180,
                      // Turned about a point well under the card, as the desktop app's transform-origin 50% 240%
                      alignment: const Alignment(0, 3.8),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F1EA),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 8))],
                        ),
                        padding: const EdgeInsets.all(3),
                        child: _cover(context, albums[index], size * k - 6, null, 6),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        Text(top.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        Text(
          '${top.artist} · ${context.plays(top.plays)}',
          style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
        ),
      ],
    );
  }

  /// Number one in the middle, places 2 to 7 on the near ring, 8 to 17 on the far one
  Widget _orbit(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surfaceContainer;
    List<(double, double, double)> ring(int count, double radius, double size, double turn) => [
      for (var i = 0; i < count; i++)
        (
          166 + radius * math.cos(-math.pi / 2 + turn + 2 * math.pi * i / count) - size / 2,
          166 + radius * math.sin(-math.pi / 2 + turn + 2 * math.pi * i / count) - size / 2,
          size,
        ),
    ];
    final spots = [(104.0, 104.0, 124.0), ...ring(6, 112, 62, 0), ...ring(10, 150, 32, math.pi / 10)];
    return SizedBox(
      width: side,
      height: side,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _Rings(k, Palette.of(context).border))),
          for (final (i, album) in albums.take(spots.length).indexed)
            Positioned(
              left: spots[i].$1 * k,
              top: spots[i].$2 * k,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: surface, width: 3),
                  boxShadow: i == 0 ? [BoxShadow(color: const Color(0xFFF2C14E), spreadRadius: 2 * k + 1)] : null,
                ),
                child: ClipOval(child: _cover(context, album, spots[i].$3 * k - 6)),
              ),
            ),
        ],
      ),
    );
  }

  /// Number one on a two by two square with its name, the next five around it
  Widget _spotlight(BuildContext context) {
    const gap = 3.0;
    final cell = (side - 2 * gap) / 3;
    final step = cell + gap;
    final top = albums.first;
    final around = [(2, 0), (2, 1), (0, 2), (1, 2), (2, 2)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: side,
        height: side,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: Stack(
                children: [
                  _cover(context, top, 2 * cell + gap),
                  Positioned(
                    left: 10 * k,
                    right: 10 * k,
                    bottom: 10 * k,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xC70C0D10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            '1',
                            style: TextStyle(color: Color(0xFFF2C14E), fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  top.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${top.artist} · ${context.plays(top.plays)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Color(0xFFB8BEC8), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final (i, album) in albums.skip(1).take(around.length).indexed)
              Positioned(
                left: around[i].$1 * step,
                top: around[i].$2 * step,
                child: Stack(
                  children: [
                    _cover(context, album, cell),
                    Positioned(left: 6, top: 6, child: _badge('${i + 2}')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rectangles for the values in a box, each as big as its share, kept as square as can be (the desktop app's
/// squarify in pages/Collages.tsx)
List<Rect> squarify(List<double> values, double width, double height) {
  final rects = <Rect>[];
  if (values.isEmpty) return rects;
  final scale = width * height / values.reduce((a, b) => a + b);
  var x = 0.0, y = 0.0, w = width, h = height, i = 0;
  double worst(List<double> row, double side) {
    final s = row.reduce((a, b) => a + b) * scale;
    final most = row.reduce(math.max) * scale, least = row.reduce(math.min) * scale;
    return math.max(side * side * most / (s * s), s * s / (side * side * least));
  }

  while (i < values.length) {
    final side = math.min(w, h);
    final row = [values[i++]];
    while (i < values.length && worst([...row, values[i]], side) <= worst(row, side)) {
      row.add(values[i++]);
    }
    final s = row.reduce((a, b) => a + b) * scale;
    if (w >= h) {
      final across = s / h;
      var at = y;
      for (final v in row) {
        rects.add(Rect.fromLTWH(x, at, across, v * scale / across));
        at += v * scale / across;
      }
      x += across;
      w -= across;
    } else {
      final down = s / w;
      var at = x;
      for (final v in row) {
        rects.add(Rect.fromLTWH(at, y, v * scale / down, down));
        at += v * scale / down;
      }
      y += down;
      h -= down;
    }
  }
  return rects;
}

/// A film strip's sprocket holes along its edge
class _Holes extends CustomPainter {
  final double k;

  const _Holes(this.k);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFD9D2BF);
    for (var x = 4 * k; x + 7 * k <= size.width; x += 16 * k) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, (size.height - 6 * k) / 2, 7 * k, 6 * k), Radius.circular(1.5 * k)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Holes old) => old.k != k;
}

/// The orbit's two dashed rings
class _Rings extends CustomPainter {
  final double k;
  final Color color;

  const _Rings(this.k, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final middle = Offset(166 * k, 166 * k);
    for (final radius in [112 * k, 150 * k]) {
      final dashes = (2 * math.pi * radius / 6).floor();
      for (var i = 0; i < dashes; i += 2) {
        canvas.drawArc(
          Rect.fromCircle(center: middle, radius: radius),
          2 * math.pi * i / dashes,
          2 * math.pi / dashes,
          false,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.k != k || old.color != color;
}
