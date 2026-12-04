import 'package:flutter/material.dart';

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
      showPremium.value++;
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('stats.collage.summary'), style: TextStyle(color: Palette.of(context).muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (albums.isEmpty)
            Text(context.t('stats.empty'), style: TextStyle(color: Palette.of(context).muted))
          else ...[
            LayoutBuilder(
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
