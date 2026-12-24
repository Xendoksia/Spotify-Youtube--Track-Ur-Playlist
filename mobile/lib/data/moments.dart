/// A period's moments (chosen 2026-12-24), as the desktop app's music/moments.py: at most three things that really
/// happened in it, in this order. Its biggest milestone (the whole count first, then an artist's, then a song's, the
/// larger first), the artist first heard in it and played most, at least [discoveryPlays] times, and the device most
/// of it was played on, when both a phone and a computer were used and one had at least [deviceShare] percent. Both
/// apps are tested by tests/moments.json.
library;

import 'models.dart';
import 'stats.dart';

const discoveryPlays = 5;
const deviceShare = 60;
const _milestoneOrder = {MilestoneKind.total: 0, MilestoneKind.artist: 1, MilestoneKind.track: 2};
const _phoneSources = {'android'};
const _computerSources = {'local', 'spotify'};

enum MomentKind { milestone, discovery, device }

class Moment {
  final MomentKind kind;

  /// A milestone's kind and count, the artist or song it is of and when it came
  final MilestoneKind? type;
  final int count;
  final String name;
  final String artist;
  final DateTime? at;

  /// A device moment's device ('phone' or 'computer') and its share of the plays in percent
  final String where;
  final int share;

  const Moment(this.kind,
      {this.type, this.count = 0, this.name = '', this.artist = '', this.at, this.where = '', this.share = 0});
}

/// The moments of [range] among [all] the plays counted
List<Moment> momentsOf(List<Play> all, DateRange range) {
  final found = <Moment>[];
  final stones = [
    for (final stone in milestones(all))
      if (_milestoneOrder.containsKey(stone.kind) && range.contains(stone.at)) stone,
  ];
  if (stones.isNotEmpty) {
    stones.sort((a, b) => _milestoneOrder[a.kind] != _milestoneOrder[b.kind]
        ? _milestoneOrder[a.kind]!.compareTo(_milestoneOrder[b.kind]!)
        : b.count.compareTo(a.count));
    final best = stones.first;
    found.add(Moment(MomentKind.milestone,
        type: best.kind, count: best.count, name: best.name, artist: best.artist, at: best.at));
  }
  final fresh = [for (final artist in newArtists(all, range)) if (artist.row.plays >= discoveryPlays) artist];
  if (fresh.isNotEmpty) found.add(Moment(MomentKind.discovery, name: fresh.first.row.title, count: fresh.first.row.plays));
  var phone = 0, computer = 0;
  for (final play in all) {
    if (!range.contains(play.playedAt)) continue;
    if (_phoneSources.contains(play.source)) phone++;
    if (_computerSources.contains(play.source)) computer++;
  }
  if (phone > 0 && computer > 0) {
    final (where, plays) = phone >= computer ? ('phone', phone) : ('computer', computer);
    final share = (plays * 100 / (phone + computer)).round();
    if (share >= deviceShare) found.add(Moment(MomentKind.device, where: where, share: share, count: plays));
  }
  return found;
}
