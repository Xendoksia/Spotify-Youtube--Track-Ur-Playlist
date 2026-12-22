/// The free plan's one ad, a native card among the statistics (decided 2026-12-03: once a page, labelled, with a
/// way to remove it with Premium, never in Wrapped, Discover or a detail page). Google AdMob serves it, after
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

/// The colors an ad is drawn in, from the card it sits in; a new look asks for a new ad, as the colors are fixed
/// when it loads
typedef AdLook = ({Color text, Color soft, Color button, Color onButton});

class Ads extends ChangeNotifier {
  static final instance = Ads();

  var _wanted = false;
  var _started = false;
  var _allowed = false;
  var _privacyOptions = false;

  NativeAd? _ad;
  AdLook? _look;
  DateTime? _loadedAt;
  var _loading = false;

  /// May ads be asked for: the plan shows them, the consent step is done and it allowed them
  bool get allowed => _wanted && _allowed;

  /// The ad to draw, null until one has loaded
  NativeAd? get ad => allowed ? _ad : null;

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

  /// A card asks for an ad in its colors: the one loaded is kept while it is fresh and in the same look, otherwise
  /// a new one is loaded and takes its place once it is ready
  void want(AdLook look) {
    if (!allowed || _loading) return;
    final fresh = _loadedAt != null && DateTime.now().difference(_loadedAt!) < adRefresh;
    if (_ad != null && fresh && look == _look) return;
    _loading = true;
    late final NativeAd next;
    next = NativeAd(
      adUnitId: nativeAdUnit,
      request: const AdRequest(nonPersonalizedAds: true),
      nativeTemplateStyle: _style(look),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          _loading = false;
          if (!allowed) {
            next.dispose();
            return;
          }
          final old = _ad;
          _ad = next;
          _look = look;
          _loadedAt = DateTime.now();
          notifyListeners();
          // The old ad's view leaves the tree on the next frame, then it can go
          if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        },
        onAdFailedToLoad: (ad, _) {
          _loading = false;
          ad.dispose();
        },
      ),
    );
    next.load().catchError((_) => _loading = false);
  }

  void _drop() {
    final old = _ad;
    _ad = null;
    _look = null;
    _loadedAt = null;
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  static NativeTemplateStyle _style(AdLook look) => NativeTemplateStyle(
        templateType: TemplateType.small,
        mainBackgroundColor: Colors.transparent,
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
