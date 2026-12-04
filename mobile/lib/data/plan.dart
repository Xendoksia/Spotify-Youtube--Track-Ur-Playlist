/// What each plan may use, the same table as the desktop app's core/plan.py LIMITS (decided 2026-12-03). null means
/// no limit. Everything not named here is open to all.
library;

import 'package:flutter/foundation.dart';

typedef Limits = ({
  int discoverDays,
  int discoverArtists,
  int discoverSongs,
  List<String> fame,
  int alike,
  bool collageLayouts,
  int? topRows,
  int? historyDays,
  bool customRange,
  bool importHistory,
  int? playlists,
  int checkHours,
  bool wrappedMark,
  int wrappedScale,
  bool wrappedAll,
  int wrappedAgain,
  bool ads,
  int aiDays,
});

const freePlan = 'free';
const premiumPlan = 'premium';

const Map<String, Limits> planLimits = {
  freePlan: (
    discoverDays: 7,
    discoverArtists: 5,
    discoverSongs: 5,
    fame: ['known', 'balanced'],
    alike: 3,
    collageLayouts: false,
    topRows: 10,
    historyDays: 365,
    customRange: false,
    importHistory: false,
    playlists: 3,
    checkHours: 24,
    wrappedMark: true,
    wrappedScale: 1,
    wrappedAll: false,
    wrappedAgain: 0,
    ads: true,
    aiDays: 7,
  ),
  premiumPlan: (
    discoverDays: 1,
    discoverArtists: 11,
    discoverSongs: 10,
    fame: ['known', 'balanced', 'lesser'],
    alike: 12,
    collageLayouts: true,
    topRows: null,
    historyDays: null,
    customRange: true,
    importHistory: true,
    playlists: null,
    checkHours: 1,
    wrappedMark: false,
    wrappedScale: 2,
    wrappedAll: true,
    wrappedAgain: 3,
    ads: false,
    aiDays: 1,
  ),
};

/// What Premium adds, as the account page lists it (as the desktop app's plan.BENEFITS)
const premiumBenefits = ['history', 'discover', 'lesser', 'lists', 'range', 'import', 'playlists', 'wrapped', 'alike', 'ads'];

/// Raised by a lock card to open the account page, where the Premium card is
final showPremium = ValueNotifier<int>(0);
