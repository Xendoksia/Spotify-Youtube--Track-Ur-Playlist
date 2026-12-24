import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models.dart';
import '../../data/moments.dart';
import '../../data/plan.dart' show openPremium;
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../theme/palette.dart';
import '../../widgets/format.dart';
import '../../widgets/moments_card.dart';
import '../../widgets/share_card.dart';

/// What a period's share card shows, from [all] the plays counted: its time and counts, its top songs and artists
/// and its moments
ShareCardData shareCardOf(BuildContext context, List<Play> all, DateRange range,
    {required String caption, required String period}) {
  final plays = playsIn(all, range);
  final summary = Summary.of(plays);
  return ShareCardData(
    caption: caption,
    period: period,
    time: context.minutes(summary.minutes),
    hours: summary.minutes ~/ 60,
    plays: summary.plays,
    tracks: summary.tracks,
    artists: summary.artists,
    songs: topTracks(plays, limit: 5),
    topArtists: topArtists(plays, limit: 9),
    mark: AppScope.read(context).limits.wrappedMark,
    moments: momentTexts(context, momentsOf(all, range)),
  );
}

/// A week as the share card names it, by its days: "14 Dec – 20 Dec 2026"
String weekCardPeriod(BuildContext context, DateRange range) {
  final last = range.end.subtract(const Duration(days: 1));
  return '${context.dateFormat('d MMM').format(range.start)} – ${context.dateFormat('d MMM y').format(last)}';
}

/// Last week's share card, opened on its moments
void shareLastWeek(BuildContext context, List<Play> all, DateRange week) => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShareScreen(
          data: shareCardOf(context, all, week, caption: context.t('share.caption.week'), period: weekCardPeriod(context, week)),
          initial: 'moments',
        ),
      ),
    );

/// A period's share card, as the desktop app's share window (pages/Share.tsx): the six designs to pick from, the card
/// as it will look, and its 1080 x 1920 picture saved to the gallery or handed to the phone's share sheet. Without
/// Premium only the list design opens.
class ShareScreen extends StatefulWidget {
  final ShareCardData data;

  /// The design it opens on
  final String initial;

  const ShareScreen({super.key, required this.data, this.initial = 'list'});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _shot = GlobalKey();
  late var _design = widget.initial;
  var _sharing = false;

  void _tell(String key) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  Future<void> _share({required bool save}) async {
    if (_sharing) return;
    _sharing = true;
    try {
      final boundary = _shot.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      // The card is 360 x 640, so three times its size is 1080 x 1920
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      final name = 'songlog-$_design';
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
          ShareParams(files: [XFile.fromData(bytes, mimeType: 'image/png')], fileNameOverrides: ['$name.png']),
        );
      }
    } finally {
      _sharing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = AppScope.of(context).limits.shareDesigns;
    final palette = Palette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('share.title'))),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  for (final design in shareDesigns)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        showCheckmark: false,
                        avatar: open.contains(design) ? null : Icon(Icons.lock_outline, size: 16, color: palette.muted),
                        label: Text(context.t('share.design.$design')),
                        selected: _design == design,
                        onSelected: (_) => open.contains(design) ? setState(() => _design = design) : openPremium('share'),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: FittedBox(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: RepaintBoundary(key: _shot, child: ShareCard(data: widget.data, design: _design)),
                  ),
                ),
              ),
            ),
            if (open.length < shareDesigns.length)
              Text(context.t('share.locked'), style: TextStyle(color: palette.muted, fontSize: 13)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _share(save: true),
                      icon: const Icon(Icons.download),
                      label: Text(context.t('share.save')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _share(save: false),
                      icon: const Icon(Icons.share_outlined),
                      label: Text(context.t('share.button')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
