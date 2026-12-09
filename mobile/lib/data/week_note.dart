/// What the Monday notification (WeekNotice.kt) tells of the week before, written when the app loads its plays, as
/// the desktop app's music/week_notice.py works it out: on a Monday the week's plays and its most played artist
/// (WEEK_NOTE), and every time the day of the newest play (LAST_PLAY_DAY), so a phone not opened since Monday
/// began still gets a plain notification.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'releases.dart' show isoDay;
import 'stats.dart';

const weekNoteSetting = 'WEEK_NOTE';
const lastPlayDaySetting = 'LAST_PLAY_DAY';

/// The week before the Monday of [now]'s week, its plays and most played artist; null when it had no plays
Map<String, Object>? weekNote(List<Play> plays, DateTime now) {
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - DateTime.monday));
  final week = playsIn(plays, DateRange(monday.subtract(const Duration(days: 7)), monday));
  if (week.isEmpty) return null;
  final top = topArtists(week, limit: 1);
  return {'week': isoDay(monday), 'plays': week.length, 'artist': top.isEmpty ? '' : top.first.title};
}

/// Keep both for the notification; [counted] are the plays the statistics count, [all] every play
Future<void> rememberWeek(List<Play> counted, List<Play> all, DateTime now) async {
  final prefs = await SharedPreferences.getInstance();
  if (all.isNotEmpty) {
    final newest = all.map((play) => play.playedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    await prefs.setString(lastPlayDaySetting, isoDay(newest));
  }
  if (now.weekday != DateTime.monday) return;
  final note = weekNote(counted, now);
  if (note != null) await prefs.setString(weekNoteSetting, jsonEncode(note));
}
