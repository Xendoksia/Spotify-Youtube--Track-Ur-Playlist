/// The free plan's ads, native cards in the app's own lists (2026-12-22: two in the statistics, one in Discover between
/// the song lists and one under the friends, each labelled with a way to remove it with Premium, never in Wrapped, a
/// detail page or between one list's rows). Google AdMob serves them, after
/// Google's consent form where the law asks for one (the EEA, the UK and Switzerland), and only ads that are not
/// personalized are asked for. Premium never starts any of this, so nothing goes to AdMob on that plan.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The native ad unit, given when the app is built (config.json ADMOB_NATIVE_ID). Without one Google's test unit
/// shows test ads, which is what every build uses until the AdMob account is made
const nativeAdUnit = String.fromEnvironment('ADMOB_NATIVE_ID', defaultValue: testNativeAdUnit);
const testNativeAdUnit = 'ca-app-pub-3940256099942544/2247696110';

/// How long one ad stays before a page drawn again asks for a new one
const adRefresh = Duration(seconds: 90);

/// The colors an ad is drawn in, from the app's card; a new look asks for a new ad, as the colors are fixed when it
/// loads. The ground is solid, since the template draws white where it is given a clear one
typedef AdLook = ({Color ground, Color text, Color soft, Color button, Color onButton});

class Ads extends ChangeNotifier {
  static final instance = Ads();

  var _wanted = false;
  var _started = false;
  var _allowed = false;
  var _privacyOptions = false;

  /// Each place's own ad: the pages stay built side by side, and one ad shows in one place at a time
  final _slots = <String, _Slot>{};

  /// May ads be asked for: the plan shows them, the consent step is done and it allowed them
  bool get allowed => _wanted && _allowed;

  /// The ad to draw in a place, null until one has loaded
  NativeAd? ad(String slot) => allowed ? _slots[slot]?.ad : null;

  /// Google's consent form says the user may change their choice later (shown in the account tab)
  bool get privacyOptions => _wanted && _privacyOptions;

  /// Follow the plan: start the consent step and the ads on the free plan, drop them on Premium
  Future<void> follow(bool show) async {
    _wanted = show;
    if (!show) {
      _drop();
      notifyListeners();
      return;
    }
    if (_started) {
      notifyListeners();
      return;
    }
    _started = true;
    await _consent();
    if (_allowed) await MobileAds.instance.initialize().catchError((_) => InitializationStatus({}));
    notifyListeners();
  }

  /// Google's form, shown only where it is required; ads are asked for when it is done or not needed
  Future<void> _consent() async {
    final updated = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => updated.complete(),
      (_) => updated.complete(),
    );
    await updated.future;
    final shown = Completer<void>();
    await ConsentForm.loadAndShowConsentFormIfRequired((_) => shown.complete());
    await shown.future;
    _allowed = await ConsentInformation.instance.canRequestAds().catchError((_) => false);
    _privacyOptions = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus()
        .then((status) => status == PrivacyOptionsRequirementStatus.required)
        .catchError((_) => false);
  }

  /// The privacy options form, from the account tab; the answer can stop the ads or let them in
  Future<void> showPrivacyOptions() async {
    final closed = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) => closed.complete());
    await closed.future;
    final allowed = await ConsentInformation.instance.canRequestAds().catchError((_) => false);
    if (allowed && !_allowed) await MobileAds.instance.initialize().catchError((_) => InitializationStatus({}));
    _allowed = allowed;
    if (!allowed) _drop();
    notifyListeners();
  }

  /// A place's card asks for an ad in its colors: the one loaded is kept while it is fresh and in the same look,
  /// otherwise a new one is loaded and takes its place once it is ready
  void want(String slot, AdLook look) {
    final place = _slots.putIfAbsent(slot, _Slot.new);
    if (!allowed || place.loading) return;
    final fresh = place.loadedAt != null && DateTime.now().difference(place.loadedAt!) < adRefresh;
    if (place.ad != null && fresh && look == place.look) return;
    place.loading = true;
    late final NativeAd next;
    next = NativeAd(
      adUnitId: nativeAdUnit,
      request: const AdRequest(nonPersonalizedAds: true),
      nativeTemplateStyle: _style(look),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          place.loading = false;
          if (!allowed) {
            next.dispose();
            return;
          }
          final old = place.ad;
          place
            ..ad = next
            ..look = look
            ..loadedAt = DateTime.now();
          notifyListeners();
          // The old ad's view leaves the tree on the next frame, then it can go
          if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        },
        onAdFailedToLoad: (ad, _) {
          place.loading = false;
          ad.dispose();
        },
      ),
    );
    next.load().catchError((_) => place.loading = false);
  }

  void _drop() {
    final old = [for (final place in _slots.values) ?place.ad];
    _slots.clear();
    if (old.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final ad in old) {
          ad.dispose();
        }
      });
    }
  }

  static NativeTemplateStyle _style(AdLook look) => NativeTemplateStyle(
        templateType: TemplateType.small,
        mainBackgroundColor: look.ground,
        cornerRadius: 8,
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: look.onButton,
          backgroundColor: look.button,
          style: NativeTemplateFontStyle.bold,
          size: 14,
        ),
        primaryTextStyle: NativeTemplateTextStyle(textColor: look.text, style: NativeTemplateFontStyle.bold, size: 15),
        secondaryTextStyle: NativeTemplateTextStyle(textColor: look.soft, size: 13),
        tertiaryTextStyle: NativeTemplateTextStyle(textColor: look.soft, size: 13),
      );
}

class _Slot {
  NativeAd? ad;
  AdLook? look;
  DateTime? loadedAt;
  var loading = false;
}
