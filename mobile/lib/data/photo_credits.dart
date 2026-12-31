/// The credit Wikimedia Commons photos' licences ask for (chosen 2026-12-31), as the desktop app's api/credits.py:
/// one line under a saved share card or summary slide naming the photos on it, the photographers grouped by licence
/// so it stays short ("Photos: A, B (CC BY-SA 4.0), C (CC BY 2.0) · Wikimedia Commons"), and the photo credits page
/// (screens/photo_credits_screen.dart). Only Commons photos have a credit (Artwork.photoCredit).
library;

import 'package:flutter/widgets.dart';

import 'artwork.dart';

typedef Translate = String Function(String key, [Map<String, Object> args]);

/// The photographers by licence, each licence where it first comes, a photographer named once in each
List<(String, List<String>)> groupedCredits(Iterable<PhotoCredit> found, String unknown) {
  final groups = <String, List<String>>{};
  for (final credit in found) {
    final authors = groups.putIfAbsent(credit.license, () => []);
    final author = credit.author.isEmpty ? unknown : credit.author;
    if (!authors.contains(author)) authors.add(author);
  }
  return [for (final entry in groups.entries) (entry.key, entry.value)];
}

/// The credit line for these photos' credits, null without any
String? creditLine(List<PhotoCredit> found, Translate t) {
  if (found.isEmpty) return null;
  final parts = [
    for (final (license, authors) in groupedCredits(found, t('credits.unknown')))
      license.isEmpty ? authors.join(', ') : '${authors.join(', ')} ($license)',
  ];
  return t(found.length == 1 ? 'credits.line_one' : 'credits.line', {'credits': parts.join(', ')});
}

/// The credit line for the photos of these artists, once each photo is looked up
Future<String?> creditLineFor(Iterable<String> artists, Translate t, {Artwork? artwork}) async {
  final art = artwork ?? Artwork.instance;
  final found = await Future.wait(artists.toSet().map(art.photoCredit));
  return creditLine(found.whereType<PhotoCredit>().toList(), t);
}

/// Collects the artists whose photos are drawn below it (ArtworkImage.artist tells it as it builds), so a summary
/// slide knows whose credit goes under its saved picture, whatever its theme puts on it
class PhotoCreditScope extends InheritedWidget {
  final Set<String> artists;

  const PhotoCreditScope({super.key, required this.artists, required super.child});

  static Set<String>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PhotoCreditScope>()?.artists;

  @override
  bool updateShouldNotify(PhotoCreditScope oldWidget) => false;
}
