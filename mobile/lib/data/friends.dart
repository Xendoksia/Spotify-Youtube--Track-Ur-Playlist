/// Friends from the database (supabase/migrations/20261206140000_social.sql and 20261207120000_friends_overview.sql):
/// the friends with their match scores and songs, finding and asking people, the requests, blocking, a friend's page
/// and the compare page. The desktop app's api/social.py reads the same.
library;

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart' show songKeyOf;
import 'social.dart';

/// What a friend plays shows as live this long after their phone last told it
const liveFor = Duration(minutes: 10);

/// The periods a friend is compared on
const friendPeriods = ['week', 'month', 'year', 'all'];

/// What send_friend_request and answer_friend_request answer
const friendAnswers = [
  'sent', 'accepted', 'friend', 'already_sent', 'self', 'limit', 'no_profile', 'not_found', 'declined', //
];

class Person {
  final String id;
  final String username;
  final String displayName;

  const Person({required this.id, required this.username, required this.displayName});

  factory Person.fromRow(Map<String, dynamic> row) => Person(
    id: row['user_id'] as String,
    username: row['username'] as String? ?? '',
    displayName: row['display_name'] as String? ?? '',
  );

  String get initial => displayName.trim().isEmpty ? '?' : displayName.trim().characters.first.toUpperCase();
}

/// A song with its artist and album
typedef FriendSong = ({String name, String artist, String album});

class FriendRow extends Person {
  final int? score;
  final int shared;
  final List<String> topShared;

  /// The song played now (live) or last, null when they share neither
  final FriendSong? song;
  final bool live;

  /// When the last song was played, null for a live one
  final DateTime? playedAt;

  const FriendRow({
    required super.id,
    required super.username,
    required super.displayName,
    required this.score,
    required this.shared,
    required this.topShared,
    required this.song,
    required this.live,
    required this.playedAt,
  });

  factory FriendRow.fromRow(Map<String, dynamic> row, DateTime now) {
    final playing = DateTime.tryParse('${row['now_at']}');
    final live = playing != null && now.difference(playing) < liveFor && row['now_name'] != null;
    final prefix = live ? 'now' : 'last';
    final name = row['${prefix}_name'] as String?;
    return FriendRow(
      id: row['user_id'] as String,
      username: row['username'] as String? ?? '',
      displayName: row['display_name'] as String? ?? '',
      score: row['score'] as int?,
      shared: row['shared'] as int? ?? 0,
      topShared: [for (final name in row['top_shared'] as List? ?? const []) '$name'],
      song: name == null
          ? null
          : (name: name, artist: '${row['${prefix}_artist'] ?? ''}', album: '${row['${prefix}_album'] ?? ''}'),
      live: live,
      playedAt: live ? null : DateTime.tryParse('${row['last_at']}'),
    );
  }
}

/// Ready made reactions to a friend's song
const reactionKinds = ['fire', 'heart', 'same'];

/// How each reaction shows
const reactionIcons = {'fire': '\u{1F525}', 'heart': '\u2764\uFE0F', 'same': '\u{1F3A7}'};

/// How many need to have played in a week for its podium to show, as the desktop app's api/social.py BOARD_LEAST
const boardLeast = 2;

/// How many on a week_board answer played that week
int playedOn(List board) => board.where((row) => (((row as Map)['ms'] as num?) ?? 0) > 0).length;

/// A place on the week's podium (public.week_board)
class BoardRow {
  final String id;
  final String displayName;
  final int ms;
  final bool me;

  const BoardRow({required this.id, required this.displayName, required this.ms, required this.me});
}

/// A reaction a friend sent to the user
class Reaction {
  final int id;
  final String from;
  final String kind;
  final String song;
  final String artist;
  final DateTime? at;

  const Reaction({
    required this.id,
    required this.from,
    required this.kind,
    required this.song,
    this.artist = '',
    this.at,
  });

  factory Reaction.fromRow(Map<String, dynamic> row) => Reaction(
    id: row['id'] as int,
    from: row['from_user'] as String,
    kind: reactionKinds.contains(row['kind']) ? row['kind'] as String : 'fire',
    song: '${row['name'] ?? ''}',
    artist: '${row['artist'] ?? ''}',
    at: DateTime.tryParse('${row['created_at']}'),
  );
}

/// The song and the artist the friends played most this week (public.friends_week_top)
typedef WeekTop = ({
  FriendSong? song,
  int songPlays,
  int songPeople,
  String? artist,
  int artistPlays,
  int artistPeople,
});

/// The tab's people: friends (the best match first), requests to the user and the ones they sent, the week's podium
/// and top, and the last reactions to the user
class FriendsOverview {
  final List<FriendRow> friends;
  final List<(Person, DateTime?)> incoming;
  final List<Person> sent;
  final List<BoardRow> board;
  final WeekTop? weekTop;

  /// The podium and the top are last week's, as fewer than two played this week yet
  final bool lastWeek;
  final List<Reaction> reactions;

  /// Names of everyone the user is connected to, by id
  final Map<String, String> names;

  const FriendsOverview(
    this.friends,
    this.incoming,
    this.sent, {
    this.board = const [],
    this.weekTop,
    this.lastWeek = false,
    this.reactions = const [],
    this.names = const {},
  });

  FriendRow? get best {
    final scored = friends.where((friend) => friend.score != null).toList();
    if (scored.isEmpty) return null;
    return scored.reduce((a, b) => b.score! > a.score! ? b : a);
  }

  /// Friends and sent requests together, as the free plan's limit counts them
  int get taken => friends.length + sent.length;
}

/// A period's numbers and lists of a friend, with the plays and songs played here to mark the shared ones
class FriendPage {
  final Person person;
  final DateTime? since;
  final FriendSong? now;
  final Map<String, dynamic>? match;
  final bool statsHidden;
  final Map<String, dynamic>? summary;
  final List<Map<String, dynamic>> recent;
  final List<Map<String, dynamic>> allTracks;

  const FriendPage({
    required this.person,
    required this.since,
    required this.now,
    required this.match,
    required this.statsHidden,
    required this.summary,
    required this.recent,
    required this.allTracks,
  });
}

/// How a score reads: high, good, some or low (as api/social.py _band)
String matchBand(int? score) {
  if (score == null || score < 30) return 'low';
  if (score >= 75) return 'high';
  return score >= 50 ? 'good' : 'some';
}

class Friends {
  SupabaseClient get _db => Supabase.instance.client;

  Future<FriendsOverview> overview() async {
    final now = DateTime.now();
    final rows = await _db.rpc('friends_overview') as List;
    final people = (await _db.rpc('social_list') as List).cast<Map<String, dynamic>>();
    final friends = [for (final row in rows) FriendRow.fromRow(row as Map<String, dynamic>, now)];
    var week = periodKey('week', now);
    Future<List> boardOf(String week) async => await _db.rpc('week_board', params: {'week': week}) as List;
    var board = friends.isEmpty ? const [] : await boardOf(week);
    // Until two have played this week, as on a Monday morning, last week's podium and top show instead
    var lastWeek = false;
    if (friends.isNotEmpty && playedOn(board) < boardLeast) {
      final before = await boardOf(lastWeekKey(now));
      if (playedOn(before) >= boardLeast) {
        board = before;
        week = lastWeekKey(now);
        lastWeek = true;
      }
    }
    final top = friends.isEmpty
        ? null
        : await _db.rpc('friends_week_top', params: {'week': week}) as Map<String, dynamic>?;
    final song = top?['track'] as Map<String, dynamic>?;
    final artist = top?['artist'] as Map<String, dynamic>?;
    return FriendsOverview(
      friends,
      [
        for (final row in people)
          if (row['state'] == 'received') (Person.fromRow(row), DateTime.tryParse('${row['since']}')),
      ],
      [
        for (final row in people)
          if (row['state'] == 'sent') Person.fromRow(row),
      ],
      board: [
        for (final row in board.cast<Map<String, dynamic>>())
          if (((row['ms'] as num?) ?? 0) > 0 || row['me'] == true)
            BoardRow(
              id: row['user_id'] as String,
              displayName: '${row['display_name'] ?? ''}',
              ms: ((row['ms'] as num?) ?? 0).toInt(),
              me: row['me'] == true,
            ),
      ],
      weekTop: song == null && artist == null
          ? null
          : (
              song: song == null ? null : (name: '${song['name']}', artist: '${song['artist']}', album: ''),
              songPlays: (song?['plays'] as num?)?.toInt() ?? 0,
              songPeople: (song?['people'] as num?)?.toInt() ?? 0,
              artist: artist?['name'] as String?,
              artistPlays: (artist?['plays'] as num?)?.toInt() ?? 0,
              artistPeople: (artist?['people'] as num?)?.toInt() ?? 0,
            ),
      lastWeek: lastWeek,
      reactions: await received(),
      names: {for (final row in people) row['user_id'] as String: '${row['display_name'] ?? ''}'},
    );
  }

  /// The last reactions friends sent to the user, as many as the tab's strip shows
  Future<List<Reaction>> received({int limit = 10}) async {
    final rows = await _db
        .from('reactions')
        .select('id,from_user,kind,name,artist,created_at')
        .eq('to_user', _db.auth.currentUser!.id)
        .order('id', ascending: false)
        .limit(limit);
    return [for (final row in rows) Reaction.fromRow(row)];
  }

  /// The reactions the user sent to a friend's song
  Future<List<String>> sentTo(String id, String key) async {
    final rows = await _db
        .from('reactions')
        .select('kind')
        .eq('from_user', _db.auth.currentUser!.id)
        .eq('to_user', id)
        .eq('track_key', key);
    return [for (final row in rows) '${row['kind']}'];
  }

  /// Send a reaction to a friend's song, or take it back when it was sent; the kinds sent now
  Future<List<String>> react(String id, String kind, FriendSong song) async {
    final key = songKey(song);
    final sent = await sentTo(id, key);
    if (sent.contains(kind)) {
      await _db
          .from('reactions')
          .delete()
          .eq('from_user', _db.auth.currentUser!.id)
          .eq('to_user', id)
          .eq('track_key', key)
          .eq('kind', kind);
      return [...sent]..remove(kind);
    }
    await _db.from('reactions').insert({
      'to_user': id,
      'kind': kind,
      'track_key': key,
      'name': song.name,
      'artist': song.artist,
    });
    return [...sent, kind];
  }

  /// What is new since the last look, each told once: requests to the user, their requests accepted, reactions to
  /// them, as (kind, name, song) for the texts. The first look only remembers what is there (as the desktop app's
  /// api/social.py notices)
  Future<List<(String, String, String)>> notices() async {
    final user = _db.auth.currentUser?.id;
    if (user == null) return const [];
    final people = (await _db.rpc('social_list') as List).cast<Map<String, dynamic>>();
    final reactions = await received(limit: 20);
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(socialSeenSetting);
    var seen = saved == null ? null : jsonDecode(saved) as Map<String, dynamic>;
    if (seen != null && seen['user'] != user) seen = null;
    final names = {for (final row in people) row['user_id'] as String: '${row['display_name'] ?? ''}'};
    Set<String> ids(String state) => {
      for (final row in people)
        if (row['state'] == state) row['user_id'] as String,
    };
    final received0 = ids('received');
    final sent = ids('sent');
    final friends = ids('friend');
    final last = (seen?['reaction'] as num?)?.toInt() ?? 0;
    final found = <(String, String, String)>[];
    if (seen != null) {
      final before = {for (final id in seen['received'] as List) '$id'};
      final asked = {for (final id in seen['sent'] as List) '$id'};
      found.addAll([for (final id in received0.difference(before)) ('request', names[id] ?? '', '')]);
      found.addAll([for (final id in friends.intersection(asked)) ('accepted', names[id] ?? '', '')]);
      final fresh = reactions.where((reaction) => reaction.id > last).toList();
      if (fresh.length > reactionsTold) {
        found.add(('reactions', '${fresh.length}', ''));
      } else {
        found.addAll([for (final reaction in fresh) (reaction.kind, names[reaction.from] ?? '', reaction.song)]);
      }
    }
    final newest = [last, ...reactions.map((reaction) => reaction.id)].reduce((a, b) => a > b ? a : b);
    await prefs.setString(
      socialSeenSetting,
      jsonEncode({'user': user, 'received': received0.toList(), 'sent': sent.toList(), 'reaction': newest}),
    );
    return found;
  }

  /// Findable people whose username starts with what was typed, each with how they stand: none, friend, sent or
  /// received
  Future<List<(Person, String)>> search(String q) async {
    if (cleanUsername(q).length < 2) return const [];
    final rows = await _db.rpc('search_profiles', params: {'q': q}) as List;
    return [for (final row in rows.cast<Map<String, dynamic>>()) (Person.fromRow(row), '${row['state']}')];
  }

  Future<String> _answer(String fn, Map<String, dynamic> params) async {
    final state = '${await _db.rpc(fn, params: params)}';
    return friendAnswers.contains(state) ? state : 'not_found';
  }

  /// Ask someone by username; the answer as one of [friendAnswers]
  Future<String> request(String name) => _answer('send_friend_request', {'name': cleanUsername(name)});

  Future<String> answer(String id, bool accept) => _answer('answer_friend_request', {'other': id, 'accept': accept});

  /// Unfriend, take back a sent request or turn down a received one
  Future<void> remove(String id) => _db.rpc('remove_friend', params: {'other': id});

  Future<void> block(String id) => _db.rpc('block_user', params: {'other': id});

  Future<void> unblock(String id) => _db.rpc('unblock_user', params: {'other': id});

  Future<List<Person>> blocked() async {
    final rows = await _db.rpc('blocked_list') as List;
    return [for (final row in rows.cast<Map<String, dynamic>>()) Person.fromRow(row)];
  }

  /// A friend's page for a period; null when they are no longer a friend
  Future<FriendPage?> page(String id, String period, DateTime now) async {
    final profile = await _db.from('profiles').select(_profileColumns).eq('user_id', id).maybeSingle();
    if (profile == null) return null;
    final key = periodKey(period, now);
    final snaps = await _db
        .from('social_snapshots')
        .select('period,period_key,data')
        .eq('user_id', id)
        .or('and(period.eq.$period,period_key.eq.$key),period.eq.recent,period.eq.all');
    final playing = await _db
        .from('now_playing')
        .select('name,artist,album,updated_at')
        .eq('user_id', id)
        .maybeSingle();
    final match = await _db.rpc('compare_with', params: {'other': id}) as Map<String, dynamic>?;
    final people = await _db.rpc('social_list') as List;
    final by = {for (final row in snaps) row['period'] as String: row['data'] as Map<String, dynamic>};
    final at = DateTime.tryParse('${playing?['updated_at']}');
    final since = people.cast<Map<String, dynamic>>().where((row) => row['user_id'] == id).firstOrNull?['since'];
    return FriendPage(
      person: Person(id: id, username: profile['username'] as String, displayName: profile['display_name'] as String),
      since: DateTime.tryParse('$since'),
      now: playing != null && at != null && now.difference(at) < liveFor && playing['name'] != null
          ? (name: '${playing['name']}', artist: '${playing['artist'] ?? ''}', album: '${playing['album'] ?? ''}')
          : null,
      match: match,
      statsHidden: profile['share_stats'] != true,
      summary: by[period],
      recent: [for (final play in by['recent']?['plays'] as List? ?? const []) play as Map<String, dynamic>],
      allTracks: [for (final track in by['all']?['tracks'] as List? ?? const []) track as Map<String, dynamic>],
    );
  }

  /// The compare page's data (public.compare_detail), null when either has no summary for the period
  Future<Map<String, dynamic>?> compare(String id, String period, DateTime now) async =>
      await _db.rpc('compare_detail', params: {'other': id, 'which': period, 'pkey': periodKey(period, now)})
          as Map<String, dynamic>?;

  /// The score of each of the last 8 weeks, the oldest first, null for a week either has no summary for
  Future<List<int?>> matchLine(String id, DateTime now) async {
    final rows = await _db.rpc('match_history', params: {'other': id, 'weeks': lastWeeks(now)}) as List;
    return [for (final row in rows.cast<Map<String, dynamic>>()) row['score'] as int?];
  }
}

/// What was already told of, as JSON {user, received, sent, reaction}
const socialSeenSetting = 'SOCIAL_SEEN';

/// More new reactions than this are told as one notice
const reactionsTold = 3;

/// A song's key, as the desktop app's track_key ("linkin park|numb")
String songKey(FriendSong song) => songKeyOf(song.artist, song.name);

const _profileColumns = 'username,display_name,share_now,share_recent,share_stats,share_board,discoverable';
