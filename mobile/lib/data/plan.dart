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
  int? releaseArtists,
  int releaseAheadDays,
  bool releaseAlerts,
  List<String> shareDesigns,
  bool wrappedMark,
  int wrappedScale,
  bool wrappedAll,
  int wrappedAgain,
  bool ads,
  int aiDays,
  int? friends,
  List<String> friendPeriods,
  bool friendDiscover,
  bool layouts,
  List<String> backdrops,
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
    collageLayouts: true,
    topRows: 10,
    historyDays: 365,
    customRange: false,
    importHistory: false,
    releaseArtists: 10,
    releaseAheadDays: 30,
    releaseAlerts: false,
    shareDesigns: ['list', 'grid', 'polaroid', 'moments'],
    wrappedMark: true,
    wrappedScale: 1,
    wrappedAll: false,
    wrappedAgain: 0,
    ads: true,
    aiDays: 7,
    friends: 10,
    friendPeriods: ['week'],
    friendDiscover: false,
    layouts: false,
    backdrops: ['a', 'b'],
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
    releaseArtists: null,
    releaseAheadDays: 150,
    releaseAlerts: true,
    shareDesigns: ['list', 'receipt', 'grid', 'poster', 'cassette', 'polaroid', 'moments'],
    wrappedMark: false,
    wrappedScale: 2,
    wrappedAll: true,
    wrappedAgain: 3,
    ads: false,
    aiDays: 1,
    friends: null,
    friendPeriods: ['week', 'month', 'year', 'all'],
    friendDiscover: true,
    layouts: true,
    backdrops: ['a', 'b', 'e', 'h'],
  ),
};

/// What Premium adds, as the account page lists it (as the desktop app's plan.BENEFITS)
const premiumBenefits = [
  'history', 'discover', 'lesser', 'lists', 'range', 'import', 'releases', 'share', 'wrapped', 'alike', 'friends',
  'layouts', 'ads',
];

/// Raised to open the offer page (screens/offer_screen.dart), which the home screen pushes
final showPremium = ValueNotifier<int>(0);

/// The line of the offer page's Premium box the last lock asked to mark (its premiumLines key)
String? premiumFeature;

/// Opens the offer page, with the line of what was locked marked
void openPremium([String? feature]) {
  premiumFeature = feature;
  showPremium.value++;
}
