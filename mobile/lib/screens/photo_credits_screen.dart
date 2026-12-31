import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/artwork.dart';
import '../data/models.dart' show creditParts, textKey;
import '../l10n/strings.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/artwork_image.dart';
import '../widgets/format.dart';

/// The photographer and licence of every artist photo the app shows, by licence, each licence folded so a long list
/// stays short and the one with most photos open, as the desktop app's How it works card (pages/Help.tsx
/// PhotoCredits). Only Commons photos have a credit (data/photo_credits.dart).
class PhotoCreditsScreen extends StatefulWidget {
  final DataStore store;

  const PhotoCreditsScreen({super.key, required this.store});

  @override
  State<PhotoCreditsScreen> createState() => _PhotoCreditsScreenState();
}

typedef _Row = ({String artist, PhotoCredit credit});

class _PhotoCreditsScreenState extends State<PhotoCreditsScreen> {
  late final Future<List<(String, List<_Row>)>> _groups = _load();

  /// The kept credits by licence, the licence with most photos first, each artist by its name as played
  Future<List<(String, List<_Row>)>> _load() async {
    final names = <String, String>{};
    // Each artist of a collaboration too, as a photo is kept by the artist it is of
    for (final play in widget.store.plays) {
      for (final part in [play.artist, ...creditParts(play.artist)]) {
        names.putIfAbsent(textKey(part), () => part);
      }
    }
    final groups = <String, List<_Row>>{};
    for (final kept in await Artwork.instance.keptCredits()) {
      final artist = kept.artist ?? names[kept.key] ?? kept.key;
      groups.putIfAbsent(kept.credit.license, () => []).add((artist: artist, credit: kept.credit));
    }
    final ordered = groups.entries.toList()
      ..sort((a, b) => b.value.length != a.value.length ? b.value.length - a.value.length : a.key.compareTo(b.key));
    return [
      for (final entry in ordered) (entry.key, entry.value..sort((a, b) => textKey(a.artist).compareTo(textKey(b.artist)))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('credits.title'))),
      body: FutureBuilder<List<(String, List<_Row>)>>(
        future: _groups,
        builder: (context, found) {
          final groups = found.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text(context.t('credits.summary'), style: TextStyle(color: muted, height: 1.4)),
              const SizedBox(height: 16),
              if (groups != null && groups.isEmpty)
                Text(context.t('credits.empty'), style: TextStyle(color: muted, height: 1.4)),
              for (final (index, (license, rows)) in (groups ?? const <(String, List<_Row>)>[]).indexed)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    initiallyExpanded: index == 0,
                    shape: const Border(),
                    title: Text(license.isEmpty ? context.t('credits.no_license') : license,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        rows.length == 1
                            ? context.t('credits.count_one')
                            : context.t('credits.count', {'count': context.number(rows.length)}),
                        style: TextStyle(color: muted)),
                    children: [for (final row in rows) _CreditRow(row: row)],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CreditRow extends StatelessWidget {
  final _Row row;

  const _CreditRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final author = row.credit.author.isEmpty ? context.t('credits.unknown') : row.credit.author;
    final source = Uri.tryParse(row.credit.source);
    return ListTile(
      leading: ArtworkImage.artist(artist: row.artist, size: 36),
      title: Text(row.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(context.t('credits.by', {'author': author}), maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: source == null || row.credit.source.isEmpty
          ? null
          : TextButton(
              onPressed: () => launchUrl(source, mode: LaunchMode.externalApplication),
              child: Text('${context.t('credits.source')} ›'),
            ),
    );
  }
}
