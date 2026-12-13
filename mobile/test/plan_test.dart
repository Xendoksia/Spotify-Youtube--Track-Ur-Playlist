import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/plan.dart';

/// A plan's limits as the desktop app's core/plan.py writes them
Map<String, Object?> _asJson(Limits limits) => {
      'discover_days': limits.discoverDays,
      'discover_artists': limits.discoverArtists,
      'discover_songs': limits.discoverSongs,
      'fame': limits.fame,
      'alike': limits.alike,
      'collage_layouts': limits.collageLayouts,
      'top_rows': limits.topRows,
      'history_days': limits.historyDays,
      'custom_range': limits.customRange,
      'import_history': limits.importHistory,
      'release_artists': limits.releaseArtists,
      'release_ahead_days': limits.releaseAheadDays,
      'release_alerts': limits.releaseAlerts,
      'share_designs': limits.shareDesigns,
      'wrapped_mark': limits.wrappedMark,
      'wrapped_scale': limits.wrappedScale,
      'wrapped_all': limits.wrappedAll,
      'wrapped_again': limits.wrappedAgain,
      'ads': limits.ads,
      'ai_days': limits.aiDays,
      'friends': limits.friends,
      'friend_periods': limits.friendPeriods,
      'friend_discover': limits.friendDiscover,
      'layouts': limits.layouts,
      'backdrops': limits.backdrops,
    };

void main() {
  test('the plans are the same as on the desktop', () {
    // The table both apps hold, checked by the desktop app's tests/test_plan.py too
    final shared = jsonDecode(File('../tests/plan_limits.json').readAsStringSync()) as Map<String, dynamic>;
    expect({for (final MapEntry(:key, :value) in planLimits.entries) key: _asJson(value)}, shared);
  });
}
