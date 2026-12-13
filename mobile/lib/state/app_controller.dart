import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/discover.dart';
import '../data/ignored.dart';
import '../data/plan.dart';
import '../data/repository.dart';
import '../data/releases.dart';
import '../l10n/strings.dart';
import '../layouts/layouts.dart';

const themes = {'system': ThemeMode.system, 'light': ThemeMode.light, 'dark': ThemeMode.dark};

/// The language and theme, as the desktop app's LANGUAGE and THEME settings, and the Discover page's hidden
/// suggestions and fame setting (DISCOVER_HIDDEN, DISCOVER_FAME). Kept on the phone too, so the app opens in them
/// before it reaches Supabase.
class AppController extends ChangeNotifier {
  final Repository repository;
  late SharedPreferences _prefs;
  String language = 'en';
  String theme = 'system';

  /// The statistics' layout chosen on any device (layouts/layouts.dart), kept even when the plan does not show it
  String layout = classicLayout;

  /// Raised when the Discover settings change, here or on another device, for the page to show them
  int discoverRevision = 0;

  AppController(this.repository);

  ThemeMode get themeMode => themes[theme]!;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final phone = PlatformDispatcher.instance.locale.languageCode;
    language = _prefs.getString('LANGUAGE') ?? (languages.containsKey(phone) ? phone : 'en');
    theme = _prefs.getString('THEME') ?? 'system';
    layout = _prefs.getString(layoutSetting) ?? classicLayout;
    // The hidden suggestions whose month is over come back, the ones hidden before the days were kept get today
    final hidden = jsonEncode(hiddenJson(this.hidden));
    if (hidden != (_prefs.getString(hiddenSetting) ?? '[]')) await _prefs.setString(hiddenSetting, hidden);
  }

  /// Take the settings synced from the account (after logging in and on every refresh)
  Future<void> syncSettings() async {
    final data = await repository.settings();
    await _apply(data['LANGUAGE'] as String?, data['THEME'] as String?);
    final synced = data[layoutSetting];
    if (synced is String && layoutIds.contains(synced) && synced != layout) {
      layout = synced;
      await _prefs.setString(layoutSetting, synced);
      notifyListeners();
    }
    var changed = false;
    if (data.containsKey(hiddenSetting)) {
      final hidden = jsonEncode(hiddenJson(hiddenFrom(data[hiddenSetting])));
      if (hidden != (_prefs.getString(hiddenSetting) ?? '[]')) {
        await _prefs.setString(hiddenSetting, hidden);
        changed = true;
      }
    }
    final watch = data[watchSetting];
    if (watch is List && jsonEncode(watch) != (_prefs.getString(watchSetting) ?? '[]')) {
      await _prefs.setString(watchSetting, jsonEncode(watch));
      notifyListeners();
    }
    if (data.containsKey(ignoredSetting)) {
      final ignored = jsonEncode([for (final item in ignoredFrom(data[ignoredSetting])) item.toJson()]);
      if (ignored != (_prefs.getString(ignoredSetting) ?? '[]')) {
        await _prefs.setString(ignoredSetting, ignored);
        notifyListeners();
      }
    }
    final fame = data[fameSetting];
    if (fame is String && fameBands.containsKey(fame) && fame != readFame(_prefs)) {
      await _prefs.setString(fameSetting, fame);
      changed = true;
    }
    if (changed) _discoverChanged();
  }

  /// Chosen here: shown at once and sent to the account for the other devices
  Future<void> choose({String? language, String? theme}) async {
    await _apply(language, theme);
    await _save();
  }

  /// The layout the statistics show: Classic when the chosen one is not built yet or the plan does not offer it
  String get shownLayout =>
      readyLayouts.contains(layout) && (layout == classicLayout || limits.layouts) ? layout : classicLayout;

  /// Chosen here: shown at once and sent to the account for the other devices. One the plan does not offer is not
  /// taken.
  Future<void> chooseLayout(String layout) async {
    if (!readyLayouts.contains(layout) || (layout != classicLayout && !limits.layouts) || layout == this.layout) return;
    this.layout = layout;
    await _prefs.setString(layoutSetting, layout);
    notifyListeners();
    await _save().catchError((_) {});
  }

  List<Hidden> get hidden => readHidden(_prefs);

  /// The artists and songs not counted (data/ignored.dart), the same on every device
  List<Ignored> get ignored {
    try {
      return ignoredFrom(jsonDecode(_prefs.getString(ignoredSetting) ?? '[]'));
    } catch (_) {
      return const [];
    }
  }

  /// Leave an artist or a song out of the statistics, or count it again; kept with the other devices
  Future<void> setIgnored(Ignored item, bool on) async {
    final kept = [
      for (final each in ignored)
        if (each.kind != item.kind || each.key != item.key) each,
      if (on) item,
    ];
    await _prefs.setString(ignoredSetting, jsonEncode([for (final each in kept) each.toJson()]));
    notifyListeners();
    await _save().catchError((_) {});
  }

  String get fame => readFame(_prefs);

  /// The account's plan as last read, 'free' until it is. For checking how the free plan looks on an account with
  /// Premium: --dart-define=PLAN=free
  String get plan => planLimits.containsKey(_forcedPlan) ? _forcedPlan : _prefs.getString(planSetting) ?? freePlan;

  static const _forcedPlan = String.fromEnvironment('PLAN');

  bool get premium => plan == premiumPlan;

  /// What this plan may use (data/plan.dart)
  Limits get limits => planLimits[plan] ?? planLimits[freePlan]!;

  /// The membership's dates as last read (data/membership.dart), null on the free plan or before the first read
  Map<String, dynamic>? get membership {
    final saved = _prefs.getString(membershipSetting);
    return saved == null ? null : jsonDecode(saved) as Map<String, dynamic>?;
  }

  /// This phone's id, made the first time it sends plays (NowPlaying.device)
  String? get deviceId => _prefs.getString('DEVICE_ID');

  /// Read the account's plan and its membership's dates and keep them (after logging in and on every refresh)
  Future<void> syncPlan() async {
    final found = await repository.plan();
    var changed = false;
    if ((found == 'free' || found == 'premium') && found != plan) {
      await _prefs.setString(planSetting, found);
      changed = true;
    }
    try {
      final row = jsonEncode(await repository.membership());
      if (row != _prefs.getString(membershipSetting)) {
        await _prefs.setString(membershipSetting, row);
        changed = true;
      }
    } catch (_) {
      // The dates are kept as last read
    }
    if (changed) notifyListeners();
  }

  /// Leave a suggestion out for hiddenDays days, or suggest it again
  Future<void> hide(Hidden hidden) => _setHidden([
        ...this.hidden.where((h) => h.kind != hidden.kind || h.key != hidden.key),
        (kind: hidden.kind, key: hidden.key, name: hidden.name, at: hiddenDay(DateTime.now())),
      ]);

  Future<void> show(Hidden hidden) =>
      _setHidden(this.hidden.where((h) => h.kind != hidden.kind || h.key != hidden.key).toList());

  /// A fame setting the plan does not offer is not taken
  Future<void> chooseFame(String fame) async {
    if (!limits.fame.contains(fame)) return;
    await _prefs.setString(fameSetting, fame);
    _discoverChanged();
    await _save().catchError((_) {});
  }

  /// The coming releases a notification on their day was asked for (data/releases.dart watchSetting)
  List<Map<String, dynamic>> get watched {
    try {
      return (jsonDecode(_prefs.getString(watchSetting) ?? '[]') as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Ask for a notification on a coming release's day, or no longer; kept with the other devices. Those whose day
  /// is long past leave the list.
  Future<void> watch(Release release, bool on) async {
    final oldest = isoDay(DateTime.now().subtract(const Duration(days: 3)));
    final kept = [
      for (final w in watched)
        if (w['id'] != release.id && (w['date'] as String? ?? '').compareTo(oldest) >= 0) w,
      if (on) {'id': release.id, 'title': release.title, 'artist': release.artist, 'date': release.date},
    ];
    await _prefs.setString(watchSetting, jsonEncode(kept));
    notifyListeners();
    await _save().catchError((_) {});
  }

  Future<void> _setHidden(List<Hidden> hidden) async {
    await _prefs.setString(hiddenSetting, jsonEncode(hiddenJson(hidden)));
    _discoverChanged();
    await _save().catchError((_) {});
  }

  void _discoverChanged() {
    discoverRevision++;
    notifyListeners();
  }

  /// Every synced setting, so saving one keeps the others the other devices chose
  Future<void> _save() => repository.saveSettings({
        'LANGUAGE': language,
        'THEME': theme,
        layoutSetting: layout,
        hiddenSetting: hiddenJson(hidden),
        fameSetting: fame,
        watchSetting: watched,
        ignoredSetting: [for (final item in ignored) item.toJson()],
      });

  Future<void> _apply(String? language, String? theme) async {
    var changed = false;
    if (language != null && languages.containsKey(language) && language != this.language) {
      this.language = language;
      await _prefs.setString('LANGUAGE', language);
      changed = true;
    }
    if (theme != null && themes.containsKey(theme) && theme != this.theme) {
      this.theme = theme;
      await _prefs.setString('THEME', theme);
      changed = true;
    }
    if (changed) notifyListeners();
  }
}

/// Gives the widgets below it the AppController and rebuilds them when the language or theme changes
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child})
      : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Without rebuilding on changes: for initState and button handlers
  static AppController read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
