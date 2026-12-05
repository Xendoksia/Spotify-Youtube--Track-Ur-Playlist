import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/billing.dart';

PlanOffer offer(String plan, String? id, List<int> micros) =>
    (basePlan: plan, offerId: id, phases: [for (final m in micros) (micros: m, price: m == 0 ? 'Free' : '₺$m')]);

void main() {
  // As Play lists a subscription with a monthly and a yearly base plan and the yearly trial offer
  final offers = [offer('monthly', null, [49]), offer('yearly', playTrialOffer, [0, 399]), offer('yearly', null, [399])];

  test('an account that never had a trial is sold the yearly trial offer', () {
    final chosen = chooseOffers(offers, hadTrial: false);
    expect(chosen.monthly, 0);
    expect(chosen.yearly, 1);
  });

  test('an account that had a trial in either store pays the yearly plan from the first day', () {
    expect(chooseOffers(offers, hadTrial: true).yearly, 2);
  });

  test('when Play no longer offers the trial (the Google account had it) the yearly base plan is sold', () {
    expect(chooseOffers([offers[0], offers[2]], hadTrial: false).yearly, 1);
  });

  test('a plan Play does not have is none', () {
    final chosen = chooseOffers([offers[1]], hadTrial: true);
    expect(chosen.monthly, isNull);
    expect(chosen.yearly, isNull);
  });

  test('the price shown is the one paid after the free days, and only the trial starts free', () {
    expect(recurringPrice(offers[1]), '₺399');
    expect(recurringPrice(offers[0]), '₺49');
    expect(startsFree(offers[1]), isTrue);
    expect(startsFree(offers[2]), isFalse);
  });
}
