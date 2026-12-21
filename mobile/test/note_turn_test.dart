import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/note.dart';

void main() {
  test("the note's wording turns with its day, as the desktop app's note_turn counts it", () {
    expect(noteTurn(DateTime(2026, 1, 5)), 0);
    expect(noteTurn(DateTime(2026, 12, 21)), 350);
    // Weekly notes on Mondays still go through every wording
    expect({for (var week = 0; week < 3; week++) noteTurn(DateTime(2026, 12, 7 + 7 * week)) % 3}, {0, 1, 2});
    expect({for (var week = 0; week < 2; week++) noteTurn(DateTime(2026, 12, 7 + 7 * week)) % 2}, {0, 1});
  });

  test('every wording of the note is written in both languages', () {
    final source = File('lib/l10n/strings.dart').readAsStringSync();
    for (final key in ['note.top.0', 'note.top.1', 'note.top.2', 'note.new.0', 'note.new.1', 'note.new_one.0', 'note.new_one.1']) {
      expect(RegExp("^    '${RegExp.escape(key)}':", multiLine: true).allMatches(source).length, 2, reason: key);
    }
  });
}
