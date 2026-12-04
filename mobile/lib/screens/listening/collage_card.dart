import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/artwork.dart';
import '../../data/models.dart';
import '../../data/plan.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import 'collages_screen.dart';
import 'detail_screen.dart';
import 'period_bar.dart';

/// A single and the album it is from often share their cover: the later one of the same artist is left out, up to
/// [count] albums. Different artists are never compared, as the desktop app does.
Future<List<Ranked>> distinctCovers(List<Ranked> albums, int count) async {
  final covers = await Future.wait(albums.map((a) => Artwork.instance.albumCover(a.artist, a.album)));
  final seen = <String>{};
  final kept = <Ranked>[];
  for (final (index, album) in albums.indexed) {
    final cover = covers[index];
    if (cover != null && !seen.add('${textKey(album.artist)}|$cover')) continue;
    kept.add(album);
    if (kept.length == count) break;
  }
  return kept;
}

/// A collage's picture with the mark under it, as the collages page's: Songlog on the left, [note] on the right, on
/// [background]. Drawn here rather than shown on the card, which stays as it is
Future<Uint8List?> markedPicture(
  ui.Image image, {
  required String note,
  required Color background,
  required Color text,
  required Color muted,
}) async {
  const scale = 3.0;
  const pad = 16 * scale, foot = 40 * scale;
  final width = image.width + 2 * pad, height = image.height + pad + foot;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, width, height), Paint()..color = background);
  canvas.drawImage(image, const Offset(pad, pad), Paint());
  final mark = TextPainter(
    text: TextSpan(
      text: 'Songlog',
      style: TextStyle(color: text, fontSize: 14 * scale, fontWeight: FontWeight.w700),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final words = TextPainter(
    text: TextSpan(
      text: note,
      style: TextStyle(color: muted, fontSize: 12 * scale),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: (width - 2 * pad - mark.width - 12 * scale).clamp(0, width));
  final line = image.height + pad + (foot - mark.height) / 2;
  mark.paint(canvas, Offset(pad, line));
  words.paint(canvas, Offset(width - pad - words.width, line + (mark.height - words.height) / 2));
  final picture = await recorder.endRecording().toImage(width.round(), height.round());
  final data = await picture.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  return data?.buffer.asUint8List();
}

/// The period's most played album covers in a grid, as the desktop app's collage; a cover opens its album, and
/// "More layouts" the collages page (with Premium, else a lock that leads to Premium)
class CollageCard extends StatefulWidget {
  static const columns = 3;
  static const gap = 4.0;

  final DataStore store;

  /// The period's plays
  final List<Play> plays;

  /// The period on display, for the collages page
  final Period period;
  final int offset;
  final DateRange? picked;

  const CollageCard({
    super.key,
    required this.store,
    required this.plays,
    required this.period,
    required this.offset,
    this.picked,
  });

  @override
  State<CollageCard> createState() => _CollageCardState();
}

class _CollageCardState extends State<CollageCard> {
  static const _count = CollageCard.columns * CollageCard.columns;

  /// Twice as many as fit, as some are left out for sharing a cover with another
  var _albums = <Ranked>[];
  List<Ranked>? _kept;
  var _keys = '';
  final _grid = GlobalKey();
  var _sharing = false;

  /// The grid with its mark, saved to the gallery or handed to the phone's share sheet, with or without Premium
  Future<void> _share({required bool save}) async {
    if (_sharing) return;
    _sharing = true;
    final colors = Theme.of(context).colorScheme;
    final muted = Palette.of(context).muted;
    final range = widget.picked ?? periodRange(widget.period, widget.offset, DateTime.now());
    final note =
        '${context.t('stats.collage')} · ${periodName(context, widget.period, widget.offset, range, widget.picked)}';
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.t('wrapped.share.saved'), failed = context.t('wrapped.share.failed');
    try {
      final boundary = _grid.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await markedPicture(
        image,
        note: note,
        background: colors.surfaceContainer,
        text: colors.onSurface,
        muted: muted,
      );
      image.dispose();
      if (bytes == null) return;
      if (save) {
        try {
          if (!await Gal.hasPermission()) await Gal.requestPermission();
          await Gal.putImageBytes(bytes, name: 'songlog-collage');
          messenger.showSnackBar(SnackBar(content: Text(saved)));
        } on GalException {
          messenger.showSnackBar(SnackBar(content: Text(failed)));
        }
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png')],
            fileNameOverrides: ['songlog-collage.png'],
          ),
        );
      }
    } finally {
      _sharing = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(CollageCard old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    _albums = topAlbums(widget.plays, limit: _count * 2);
    final keys = _albums.map((a) => a.key).join('\n');
    if (keys == _keys) return;
    _keys = keys;
    _kept = null;
    distinctCovers(_albums, _count).then((kept) {
      if (mounted && keys == _keys) setState(() => _kept = kept);
    });
  }

  void _more(BuildContext context) {
    if (!AppScope.of(context).limits.collageLayouts) {
      openPremium('collage');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            CollagesScreen(store: widget.store, period: widget.period, offset: widget.offset, picked: widget.picked),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final albums = (_kept ?? _albums).take(_count).toList();
    final locked = !AppScope.of(context).limits.collageLayouts;
    return SectionCard(
      title: context.t('stats.collage'),
      trailing: albums.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.t('wrapped.share.save'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.download_outlined, size: 20),
                  onPressed: () => _share(save: true),
                ),
                IconButton(
                  tooltip: context.t('wrapped.share.send'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onPressed: () => _share(save: false),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('stats.collage.summary'), style: TextStyle(color: Palette.of(context).muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (albums.isEmpty)
            Text(context.t('stats.empty'), style: TextStyle(color: Palette.of(context).muted))
          else ...[
            RepaintBoundary(
              key: _grid,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const columns = CollageCard.columns;
                  final side = (constraints.maxWidth - CollageCard.gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: CollageCard.gap,
                    runSpacing: CollageCard.gap,
                    children: [
                      for (final album in albums)
                        GestureDetector(
                          onTap: () => openDetail(context, widget.store, DetailTarget.ranked(DetailKind.album, album)),
                          child: ArtworkImage.album(artist: album.artist, album: album.album, size: side),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: () => _more(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locked) ...[const Icon(Icons.lock_outline, size: 18), const SizedBox(width: 6)],
                    Text(context.t('collage.more'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
