/// Messages from Songlog sent from the desktop admin panel (supabase/migrations/20270101120000_admin_panel.sql
/// my_announcements): they wait in the bell, each new until opened, and a new one is told once in a notification while
/// the app runs. And the offer page's "Have a code?": a promotion code that gives Premium for some months.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Message {
  final int id;
  final String title;
  final String body;
  final DateTime at;
  final bool read;

  const Message(this.id, this.title, this.body, this.at, this.read);

  factory Message.fromRow(Map<String, dynamic> row) => Message((row['id'] as num).toInt(), '${row['title']}',
      '${row['body']}', DateTime.parse('${row['at']}').toLocal(), row['read'] == true);
}

/// The ids already told in a notification, so a message is told once on this phone
const toldSetting = 'MESSAGES_TOLD';

/// The messages behind the bell
class Messages extends ChangeNotifier {
  static final instance = Messages._();

  Messages._();

  SupabaseClient get _db => Supabase.instance.client;

  var items = const <Message>[];

  int get unread => items.where((message) => !message.read).length;

  /// Read again from the account; the new ones not told yet come back, to be told in a notification. Nothing
  /// logged out or offline
  Future<List<Message>> load() async {
    if (_db.auth.currentUser == null) {
      if (items.isNotEmpty) {
        items = const [];
        notifyListeners();
      }
      return const [];
    }
    final rows = (await _db.rpc('my_announcements') as List).cast<Map<String, dynamic>>();
    items = [for (final row in rows) Message.fromRow(row)];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final told = (prefs.getStringList(toldSetting) ?? const []).toSet();
    final fresh = untold(items, told);
    if (fresh.isNotEmpty) {
      // Only the ids still in the bell are kept
      await prefs.setStringList(toldSetting, {...told, for (final m in fresh) '${m.id}'}
          .where((id) => items.any((m) => '${m.id}' == id)).toList());
    }
    return fresh;
  }

  /// Opened in the bell: no longer new here and in the admin panel's count
  Future<void> read(Message message) async {
    if (message.read) return;
    items = [for (final m in items) m.id == message.id ? Message(m.id, m.title, m.body, m.at, true) : m];
    notifyListeners();
    try {
      await _db.rpc('read_announcement', params: {'p_id': message.id});
    } catch (_) {
      // Read again as new next time
    }
  }
}

/// The messages not opened and not told in a notification yet
List<Message> untold(List<Message> items, Set<String> told) =>
    [for (final m in items) if (!m.read && !told.contains('${m.id}')) m];

/// A promotion code's answer: the day Premium now runs to, or why it was not taken (limit, unknown, closed,
/// expired, used_up, used, premium)
typedef PromoResult = ({DateTime? until, String? reason});

/// "song 7kxq m4tp", "SONG-7KXQ-M4TP" and "7KXQM4TP" are the same code, as the server's redeem_promo reads it
String promoCode(String typed) {
  var letters = typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  if (letters.startsWith('SONG')) letters = letters.substring(4);
  if (letters.length != 8) return typed.trim();
  return 'SONG-${letters.substring(0, 4)}-${letters.substring(4)}';
}

Future<PromoResult> redeemPromo(String typed) async {
  final answer = await Supabase.instance.client.rpc('redeem_promo', params: {'p_code': promoCode(typed)});
  final row = answer is Map ? answer : const {};
  if (row['ok'] == true) return (until: DateTime.parse('${row['until']}').toLocal(), reason: null);
  return (until: null, reason: '${row['reason'] ?? 'unknown'}');
}
