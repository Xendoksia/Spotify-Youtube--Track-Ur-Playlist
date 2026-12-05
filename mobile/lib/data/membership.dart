/// The membership on the profile, as the desktop app's api/profile.py membership: its kind, the days left with the
/// part still to come for the ring, and its stops from the start through the trial to the renewal or the end. Read
/// from the account's own row of public.entitlements (none on the free plan).
library;

/// Where a paid membership is bought, as the store's webhook writes it in "source"
const membershipStores = {
  'google_play': 'Google Play',
  'paddle': 'Paddle',
  'lemon_squeezy': 'Lemon Squeezy',
  'stripe': 'Stripe',
};

/// Where a subscription bought on the phone is managed: Google Play's page of this app's subscription
const manageSubscriptionUrl =
    'https://play.google.com/store/account/subscriptions?sku=songlog_premium&package=com.songlog.app';

enum StopKind { since, trial, renew, until }

/// A stop on the membership's line; no date is "no end"
typedef MembershipStop = ({StopKind kind, DateTime? date, bool done});

class MembershipView {
  /// monthly, yearly or lifetime, null for one given to the account
  final String? period;

  /// Days to the renewal or end, null without an end
  final int? left;

  /// The part of the membership still to come, drawn green in the ring
  final double share;
  final List<MembershipStop> stops;

  /// The store it is paid through, null when it was given
  final String? store;

  const MembershipView({required this.period, required this.left, required this.share, required this.stops, this.store});
}

DateTime? _moment(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;

MembershipView membershipView(Map<String, dynamic>? row, DateTime now) {
  row ??= const {};
  final since = _moment(row['premium_since']);
  final until = _moment(row['premium_until']);
  final trial = _moment(row['trial_until']);
  final period = const {'monthly', 'yearly', 'lifetime'}.contains(row['period']) ? row['period'] as String : null;
  final renews = period == 'monthly' || period == 'yearly';
  final ends = until != null && period != 'lifetime';
  final today = DateTime(now.year, now.month, now.day);
  final left = ends ? DateTime(until.year, until.month, until.day).difference(today).inDays.clamp(0, 100000) : null;
  var share = 1.0;
  if (ends && since != null && until.isAfter(since)) {
    share = (until.difference(now).inSeconds / until.difference(since).inSeconds).clamp(0.0, 1.0);
  }
  return MembershipView(
    period: period,
    left: left,
    share: share,
    store: membershipStores[row['source']],
    stops: [
      if (since != null) (kind: StopKind.since, date: since, done: true),
      if (trial != null) (kind: StopKind.trial, date: trial, done: !trial.isAfter(now)),
      ends ? (kind: renews ? StopKind.renew : StopKind.until, date: until, done: false) : (kind: StopKind.until, date: null, done: false),
    ],
  );
}
