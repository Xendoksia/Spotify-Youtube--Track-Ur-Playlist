/// The rows the desktop app syncs to Supabase (see supabase/migrations in the repository).
library;

/// The same text with different case or spacing is the same artist or track, as in the desktop app's key().
String textKey(String? text) => (text ?? '').toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ');

/// Media controls sometimes list several artists in one name; the first is the main one
List<String> nameVariants(String artist) {
  final first = artist.split(RegExp(r',|&| feat\.? | ft\.? | x ', caseSensitive: false)).first.trim();
  return {artist, first}.where((name) => name.isNotEmpty).toList();
}

// Collaborations list their artists with commas (or "feat."); an ampersand is left alone, as bands such as
// "Judge & Jury" or "Simon & Garfunkel" carry one in their name
final _creditSeparators = RegExp(r',| feat\.? | ft\.? ', caseSensitive: false);

/// The artists listed in one artist name, a collaboration's in order
List<String> creditParts(String artist) => _creditParts(artist);

List<String> _creditParts(String artist) {
  final parts = artist.split(_creditSeparators).map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
  return parts.isEmpty ? [artist] : parts;
}

/// The keys of artists heard on their own or first in a collaboration, as the desktop app's known_artists
Set<String> knownArtists(Iterable<String> names) => {for (final name in names) textKey(_creditParts(name).first)};

/// The artists one artist name credits, as the desktop app's listening.credited: a collaboration such as
/// "Şanışer, Sena Şener" goes to its first artist, and to its others too when they are [known] artists themselves
List<String> credited(String artist, Set<String> known) {
  final parts = _creditParts(artist);
  return [parts.first, ...parts.skip(1).where((part) => known.contains(textKey(part)))];
}

/// A time as the desktop app writes it for syncing: UTC with microseconds, so such texts sort by time.
String utcStamp(DateTime moment) {
  final utc = moment.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  final micros = (utc.millisecond * 1000 + utc.microsecond).toString().padLeft(6, '0');
  return '${utc.year}-${two(utc.month)}-${two(utc.day)}T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}'
      '.${micros}Z';
}

class Play {
  final String uid;
  final String deviceId;
  final String? deviceName;
  final DateTime playedAt;
  final String artist;
  final String name;
  final String album;
  final int msPlayed;

  /// Where it was recorded: "android" on a phone, "local" or "spotify" by the desktop app
  final String source;

  /// The music app it was played in (data/music_apps.dart), null for the plays before apps were told apart
  final String? app;

  Play({
    required this.uid,
    required this.deviceId,
    this.deviceName,
    required this.playedAt,
    required this.artist,
    required this.name,
    required this.album,
    required this.msPlayed,
    this.source = '',
    this.app,
  });

  // Worked out once, as every statistic asks for them again and again
  late final String artistKey = textKey(artist);

  /// The artist an album belongs to: its first, so a collaboration's plays of it count with the artist's own
  late final String albumArtist = creditParts(artist).first;
  late final String albumArtistKey = textKey(albumArtist);
  late final String trackKey = '$artistKey|${textKey(name)}';

  /// The same play shown under another spelling of its artist or album (sameNames)
  Play named(String artist, String album) => Play(
        uid: uid,
        deviceId: deviceId,
        deviceName: deviceName,
        playedAt: playedAt,
        artist: artist,
        name: name,
        album: album,
        msPlayed: msPlayed,
        source: source,
        app: app,
      );

  factory Play.fromRow(Map<String, dynamic> row) => Play(
    uid: row['uid'] as String,
    deviceId: row['device_id'] as String,
    deviceName: row['device_name'] as String?,
    playedAt: DateTime.parse(row['played_at'] as String).toLocal(),
    artist: row['artist'] as String? ?? '',
    name: row['name'] as String? ?? '',
    album: row['album'] as String? ?? '',
    msPlayed: row['ms_played'] as int? ?? 0,
    source: row['source'] as String? ?? '',
    app: row['app'] as String?,
  );
}

/// The edition note some apps add to the same album, "Meteora (Deluxe Edition)" on Apple Music and "(Bonus Edition)"
/// on Spotify, the clean and explicit, expanded, extended, special and fan editions, and " - Single", as
/// listening.EDITION. A remaster too, "Metallica (Remastered 2021)" and its "(Remastered Deluxe Box Set)". Other
/// notes such as "20th Anniversary Edition" or "Live" stay
const _editionName = r'(?:(?:(?:super|extended)\s+)?(?:deluxe|bonus(?:\s+track)?|expanded|fan|clean|explicit|extended|special)'
    r'(?:\s+(?:edition|version|tracks?|track\s+version))?'
    r'|(?:\d{4}\s+)?remaster(?:ed)?(?:\s+(?:\d{4}|deluxe|super|box\s+set|edition|version))*)';
final _edition = RegExp(r'\s*[(\[]\s*' + _editionName + r'\s*[)\]]\s*$|\s+-\s+(?:' + _editionName + r'|single|ep)\s*$',
    caseSensitive: false);

/// The album without its deluxe or bonus edition note, so each app's edition counts as one album
String plainAlbum(String album) {
  final plain = album.replaceFirst(_edition, '').trim();
  return plain.isEmpty ? album : plain;
}

/// The plays with one spelling for each artist and albums without their edition note, as the desktop app's counted
/// view: an artist one app writes in capitals ("LINKIN PARK" from Apple Music) takes the spelling of its other
/// plays, the most played one not all in capitals
List<Play> sameNames(List<Play> plays) {
  final spellings = <String, Map<String, int>>{};
  for (final play in plays) {
    final counts = spellings.putIfAbsent(play.artistKey, () => {});
    counts[play.artist] = (counts[play.artist] ?? 0) + 1;
  }
  bool capitals(String name) => name == name.toUpperCase() && name != name.toLowerCase();
  final names = {
    for (final MapEntry(:key, :value) in spellings.entries)
      if (value.length > 1)
        key: (value.entries.toList()
              ..sort((a, b) => capitals(a.key) != capitals(b.key)
                  ? (capitals(a.key) ? 1 : -1)
                  : b.value != a.value
                      ? b.value.compareTo(a.value)
                      : a.key.compareTo(b.key)))
            .first
            .key,
  };
  return [
    for (final play in plays)
      if ((names[play.artistKey] ?? play.artist, plainAlbum(play.album)) case (final artist, final album)
          when artist != play.artist || album != play.album)
        play.named(artist, album)
      else
        play,
  ];
}

/// A track or album title without version notes, to compare, as listening._title
String _title(String name) {
  final plain = name.split(' - ').first.replaceAll(RegExp(r'\s*(\(.*?\)|\[.*?\])'), '').trim();
  return textKey(plain.isEmpty ? name : plain);
}

/// An album a song is on again, as listening.REISSUE: a single counts under the original album before one of these
final _reissue = RegExp(
    r'anniversary|live|edition|remaster|greatest|hits|best of|collection|essentials|anthology|deluxe|version|'
    r'soundtrack|the album',
    caseSensitive: false);

/// A single may bring a few songs: an album named after one of the artist's songs is taken for a single while no
/// more of its songs than this were played, as listening.SINGLE_SONGS
const singleSongs = 3;

/// The plays with each single's counted under its album, as the desktop app's album_moves. A single is an album
/// named after the song ("The Emptiness Machine"), or after another of the artist's songs with at most singleSongs
/// songs played, or no album at all (a video app). Its play counts under the album the same song was played under
/// most, else under one of the artist's albums whose [tracklist] (titles, null when not looked up) has it
/// ("From Zero"), the originals before reissues. Returns the plays and the (artist, album) whose tracklist is
/// not known yet.
(List<Play>, Set<(String, String)>) singlesInAlbums(List<Play> plays, List<String>? Function(String artist, String album) tracklist) {
  final songs = <String, Set<String>>{};
  final albumSongs = <String, Set<String>>{};
  for (final play in plays) {
    songs.putIfAbsent(play.albumArtistKey, () => {}).add(_title(play.name));
    albumSongs.putIfAbsent('${play.albumArtistKey}|${play.album}', () => {}).add(_title(play.name));
  }
  bool single(Play play) {
    if (play.album.isEmpty) return true;
    final title = _title(play.album);
    return title == _title(play.name) ||
        (songs[play.albumArtistKey]!.contains(title) && albumSongs['${play.albumArtistKey}|${play.album}']!.length <= singleSongs);
  }

  final trackAlbums = <String, Map<String, int>>{};
  final artistAlbums = <String, Map<String, int>>{};
  final singles = <Play>[];
  for (final play in plays) {
    if (single(play)) {
      singles.add(play);
      continue;
    }
    final track = trackAlbums.putIfAbsent(play.trackKey, () => {});
    track[play.album] = (track[play.album] ?? 0) + 1;
    final artist = artistAlbums.putIfAbsent(play.albumArtistKey, () => {});
    artist[play.album] = (artist[play.album] ?? 0) + 1;
  }
  final found = <String, String?>{};
  final moves = <String, String>{};
  final unknown = <(String, String)>{};
  String? albumOf(Play play) {
    final albums = artistAlbums[play.albumArtistKey] ?? const <String, int>{};
    // A title track ("Disguise" on Disguise) is on an album other songs were played from
    if (albums.containsKey(play.album)) return null;
    if (trackAlbums[play.trackKey] case final found?) {
      return (found.entries.toList()
            ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : b.key.compareTo(a.key)))
          .first
          .key;
    }
    // The original albums before a reissue, live album or collection that has the song too
    final ordered = albums.entries.toList()
      ..sort((a, b) {
        final reissue = (_reissue.hasMatch(a.key) ? 1 : 0) - (_reissue.hasMatch(b.key) ? 1 : 0);
        if (reissue != 0) return reissue;
        return b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key);
      });
    for (final MapEntry(key: other) in ordered) {
      final titles = tracklist(play.albumArtist, other);
      if (titles == null) {
        unknown.add((play.albumArtist, other));
      } else if (titles.any((title) => _title(title) == _title(play.name))) {
        return other;
      }
    }
    return null;
  }

  for (final play in singles) {
    final moved = found.putIfAbsent('${play.trackKey}|${play.album}', () => albumOf(play));
    if (moved != null) moves[play.uid] = moved;
  }
  return (
    [for (final play in plays) if (moves[play.uid] case final album?) play.named(play.artist, album) else play],
    unknown,
  );
}

/// Plays of a track closer than its length plus this are one play recorded by two sources, as the desktop app's
/// listening.MATCH_MARGIN
const matchMargin = Duration(minutes: 3);

/// The plays without those another source recorded too (a song playing on the computer may also show on the
/// phone), as the desktop app keeps them: the computer's play stays and the phone's of the same track within its
/// length plus [matchMargin] is left out. The order is kept.
List<Play> withoutDuplicates(List<Play> plays) {
  // The phone's ("android") come last, so the computer's are the ones kept
  final ordered = [...plays.where((p) => p.source != 'android'), ...plays.where((p) => p.source == 'android')];
  final kept = <String, List<Play>>{};
  final dropped = <String>{};
  for (final play in ordered) {
    final window = matchMargin + Duration(milliseconds: play.msPlayed);
    final same = kept.putIfAbsent(play.trackKey, () => []);
    if (same.any((other) => other.source != play.source && other.playedAt.difference(play.playedAt).abs() <= window)) {
      dropped.add(play.uid);
    } else {
      same.add(play);
    }
  }
  return dropped.isEmpty
      ? plays
      : [
          for (final play in plays)
            if (!dropped.contains(play.uid)) play,
        ];
}
