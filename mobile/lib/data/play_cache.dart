import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

/// The plays kept on the phone between loads, so a load fetches only the rows changed in the cloud since the last
/// one, as the desktop app's sync.pull does (years of history brought in from Spotify would otherwise come again
/// every time). One account's rows, by uid, as the cloud gives them.
class PlayCache {
  /// A row written while the previous fetch ran can carry a slightly earlier time, so fetches overlap by this much
  static const overlap = Duration(minutes: 2);

  final String user;
  final Map<String, Map<String, dynamic>> rows;

  /// The newest change time among the rows, where the next fetch starts (less [overlap])
  String? newest;

  PlayCache(this.user, [Map<String, Map<String, dynamic>>? rows, this.newest]) : rows = rows ?? {};

  /// From when the next fetch asks for changes, null for everything
  String? get since => newest == null
      ? null
      : DateTime.parse(newest!).toUtc().subtract(overlap).toIso8601String();

  /// Rows changed in the cloud: a new play is added and a changed one replaced
  void merge(Iterable<Map<String, dynamic>> changed) {
    for (final row in changed) {
      // A play deleted on a device (deleted_at) leaves the cache
      if (row['deleted_at'] != null) {
        rows.remove(row['uid'] as String);
      } else {
        rows[row['uid'] as String] = row;
      }
      final at = row['updated_at'] as String?;
      if (at != null && (newest == null || DateTime.parse(at).isAfter(DateTime.parse(newest!)))) newest = at;
    }
  }

  /// The rows newest play first, as the cloud ordered them before
  List<Map<String, dynamic>> get ordered {
    final list = rows.values.toList();
    list.sort((a, b) {
      final at = (b['played_at'] as String).compareTo(a['played_at'] as String);
      return at != 0 ? at : (a['uid'] as String).compareTo(b['uid'] as String);
    });
    return list;
  }

  Map<String, dynamic> toJson() => {'user': user, 'newest': newest, 'rows': rows.values.toList()};

  /// The cache as saved, or an empty one for [user] when there is none, it is another account's or unreadable
  static PlayCache fromJson(Object? json, String user) {
    if (json is! Map || json['user'] != user || json['rows'] is! List) return PlayCache(user);
    final cache = PlayCache(user, null, json['newest'] as String?);
    for (final row in json['rows'] as List) {
      final map = Map<String, dynamic>.from(row as Map);
      cache.rows[map['uid'] as String] = map;
    }
    return cache;
  }

  static Future<File> _file() async => File('${(await getApplicationSupportDirectory()).path}/plays.json');

  /// Read off the main thread, so a long history does not stop the screen
  static Future<PlayCache> load(String user) async {
    try {
      final file = await _file();
      if (!await file.exists()) return PlayCache(user);
      final path = file.path;
      return await Isolate.run(() => fromJson(jsonDecode(File(path).readAsStringSync()), user));
    } catch (_) {
      return PlayCache(user);
    }
  }

  Future<void> save() async {
    final file = await _file();
    final json = toJson();
    final text = await Isolate.run(() => jsonEncode(json));
    // Written aside first, so a phone switched off meanwhile keeps the previous file
    final part = File('${file.path}.part');
    await part.writeAsString(text, flush: true);
    await part.rename(file.path);
  }

  /// Logged out: the next account starts empty
  static Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
