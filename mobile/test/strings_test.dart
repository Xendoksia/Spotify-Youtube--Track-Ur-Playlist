import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The keys of one language's table in lib/l10n/strings.dart, read from the source
Set<String> _keys(String source, String language) {
  final start = source.indexOf("  '$language': {");
  final end = source.indexOf('\n  },', start);
  return RegExp(r"^    '([^']+)':", multiLine: true).allMatches(source.substring(start, end)).map((m) => m[1]!).toSet();
}

void main() {
  test('every text key the screens name is written in both languages', () {
    // The Feed's Notify me button showed the raw key releases.watch, as only the desktop had its texts
    final source = File('lib/l10n/strings.dart').readAsStringSync();
    final en = _keys(source, 'en');
    final tr = _keys(source, 'tr');
    expect(en, isNotEmpty);
    final used = <String>{};
    final call = RegExp(r"\bt\(([^()]*)");
    final key = RegExp(r"'([a-z0-9_]+(?:\.[a-z0-9_]+)+)'");
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      // Every whole key inside a t(...), also a choice such as t(on ? 'releases.watching' : 'releases.watch'). One
      // built from a variable (a period's or a filter's name) is left to the tests of its screen
      for (final match in call.allMatches(file.readAsStringSync())) {
        used.addAll(key.allMatches(match[1]!).map((m) => m[1]!));
      }
    }
    expect(used.difference(en), isEmpty, reason: 'missing in English');
    expect(used.difference(tr), isEmpty, reason: 'missing in Turkish');
  });
}
