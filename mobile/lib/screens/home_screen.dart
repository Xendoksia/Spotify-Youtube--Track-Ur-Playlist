import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/ads.dart';
import '../data/artwork.dart';
import '../data/billing.dart';
import '../data/messages.dart';
import '../data/discover.dart' hide topTracks;
import '../data/friends.dart';
import '../data/mood.dart';
import '../l10n/strings.dart';
import '../data/now_playing.dart';
import '../data/open_in.dart';
import '../data/week_note.dart';
import '../data/plan.dart';
import '../data/social.dart';
import '../data/stats.dart' show DateRange, playsIn, streakOf, topTracks;
import '../layouts/area.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../widgets/mini_player.dart';
import '../widgets/open_in_choice.dart';
import '../widgets/sliding.dart';
import '../widgets/widget_look.dart';
import 'account_screen.dart';
import 'discover_screen.dart';
import 'friend_pages.dart' show noticeText;
import 'friends_screen.dart';
import 'releases_screen.dart';
import 'recording_setup_screen.dart';
import 'offer_screen.dart';
import 'listening/listening_screen.dart';
import 'listening/wrapped_screen.dart' show WrappedNotice;

/// Counted up by a page that leads to the account tab (the time machine's way to the history import)
final accountAsked = ValueNotifier<int>(0);

/// The logged-in app: listening, the feed of new releases, discover, friends and the account, along the bottom
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final DataStore _store;
  late final AppController _controller;

  void _ignoredChanged() {
    _store.ignore(_controller.ignored);
    if (_asked) Ads.instance.follow(_controller.limits.ads);
  }

  /// The questions after logging in are answered, so Google's ad consent form may come after them
  var _asked = false;
  final _nowPlaying = NowPlaying();

  /// The statistics page's color, which the bottom bar takes while that page is shown
  final _mood = ValueNotifier<Mood?>(null);

  /// No page color, for the pages a layout dresses without one
  final _plain = ValueNotifier<Mood?>(null);

  /// Sends the phone's plays while the app is open; they are also sent on every refresh
  Timer? _sending;
  var _recorded = false;
  var _page = 0;

  /// The Discover suggestions and the alike-songs models, readied a little after the app opens
  Timer? _ahead;

  /// The page chosen along the bottom fades in, rising a little
  late final _shown = AnimationController(vsync: this, duration: const Duration(milliseconds: 250), value: 1);
  late final _fade = CurvedAnimation(parent: _shown, curve: Curves.easeOut);
  late final _rise = Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(_fade);

  /// What the home screen widgets show (SonglogWidget.kt): today's plays of both devices with their uids, so the
  /// phone's plays not sent yet are added once, the streak, the last play, yesterday's most played song, the language
  /// and the theme. Nothing before the plays have come.
  Future<void> _pushWidget() async {
    if (!mounted || _store.allPlays.isEmpty) return;
    // The layout's look at the widgets' sizes, drawn again only when the layout, the brightness, the language or a
    // widget's size changed
    final sizes = WidgetLook.sizesOf(await NowPlaying.widgetSizes());
    if (!mounted) return;
    final look = await WidgetLook.of(context, _controller.shownLayout, _controller.language, sizes);
    if (!mounted) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String day(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final plays = playsIn(_store.plays, DateRange(today, DateTime(now.year, now.month, now.day + 1)));
    final slices = List.filled(6, 0);
    for (final play in plays) {
      slices[play.playedAt.hour ~/ 4]++;
    }
    final streak = streakOf(_store.plays, now);
    final yesterday = topTracks(playsIn(_store.plays, DateRange(DateTime(now.year, now.month, now.day - 1), today)), limit: 1);
    final last = _store.allPlays.reduce((a, b) => b.playedAt.isAfter(a.playedAt) ? b : a);
    // The last play's cover as the app finds it (the phone's own, the catalog's), for a play the widget has no picture of
    String? lastCover;
    try {
      lastCover = await Artwork.instance.cover(last.artist, last.album, last.name).timeout(const Duration(seconds: 6));
    } catch (_) {}
    if (!mounted) return;
    NowPlaying.updateWidget({
      'date': day(today),
      'plays': plays.length,
      'ms': plays.fold<int>(0, (sum, play) => sum + play.msPlayed),
      'slices': slices,
      'uids': [for (final play in plays) play.uid],
      'streak': streak.current,
      'streakThrough': streak.current == 0 ? '' : day(streak.today ? today : DateTime(now.year, now.month, now.day - 1)),
      'yesterdayTop': yesterday.isEmpty ? '' : yesterday.first.title,
      'lastTitle': last.name,
      'lastArtist': last.artist,
      'lastAlbum': last.album,
      'lastCover': lastCover ?? '',
      'lastAt': last.playedAt.add(Duration(milliseconds: last.msPlayed)).millisecondsSinceEpoch,
      'language': _controller.language,
      'dark': Theme.of(context).brightness == Brightness.dark,
      if (look != null) 'look': look.toMap(),
    });
  }

  // The phone's light or dark theme changed: the widgets take the layout's look in it
  Brightness? _widgetBrightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (brightness == _widgetBrightness) return;
    _widgetBrightness = brightness;
    WidgetsBinding.instance.addPostFrameCallback((_) => _pushWidget());
  }

  /// The Recording settings page, once on an Honor or Huawei phone with notification access, where Songlog is
  /// closed in the background unless the maker's app launch rule is set by hand
  Future<void> _showRecordingSetup() async {
    if (!_nowPlaying.hasAccess || !appLaunchMakers.contains(await NowPlaying.maker())) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(recordingSetupShownSetting) ?? false) return;
      await prefs.setBool(recordingSetupShownSetting, true);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LayoutScreen(
        ground: true,
        child: RecordingSetupScreen(store: _store, nowPlaying: _nowPlaying, ownId: _controller.deviceId),
      ),
    ));
  }

  @override
  void initState() {
    super.initState();
    final controller = AppScope.read(context);
    _store = DataStore(controller.repository,
        tracklists: (artist, album, {required fetch}) => Artwork.instance.titles(artist, album, fetch: fetch));
    // What is not counted, from here or another device's settings, reaches the statistics at once
    _controller = controller;
    // An artist's photo is looked up only for the artist whose albums and songs were heard (artwork.dart)
    Artwork.instance.heard = (artistKey) => {
          for (final play in _store.allPlays)
            if (play.artistKey == artistKey) ...[play.name, play.album],
        };
    _store.ignore(controller.ignored);
    controller.addListener(_ignoredChanged);
    // The home screen widgets take the fresh numbers each time the plays change, and a new look with the layout
    _store.addListener(_pushWidget);
    controller.addListener(_pushWidget);
    _sending = Timer.periodic(const Duration(minutes: 1), (_) => _sendPlays());
    _nowPlaying.addListener(_songChanged);
    WidgetsBinding.instance.addObserver(this);
    showPremium.addListener(_openOffer);
    // Play's purchases are listened to from here, as one can finish while the app was closed, and each one the
    // server saves reads the plan again
    Billing.instance.onPlanChanged = controller.syncPlan;
    Billing.instance.start();
    refresh().whenComplete(_readySoon);
    // Then, once on this phone, which music app songs open in from Discover and the feed
    _askAccess().whenComplete(() async {
      if (mounted && OpenIn.instance.value == null) await askOpenIn(context);
      // Then once, on a phone whose maker closes apps in the background, the Recording settings page
      if (mounted) await _showRecordingSetup();
      // The free plan's ads, Google's consent form first where the law asks for one
      _asked = true;
      if (mounted) Ads.instance.follow(_controller.limits.ads);
    });
    // A new release's notification opens the Feed
    WrappedNotice.feedTapped.addListener(_openFeed);
    WrappedNotice.takeFeed().then((tapped) {
      if (tapped) _openFeed();
    });
    // A friend's notification opens Friends, and what is new with friends is looked at every few minutes
    WrappedNotice.friendsTapped.addListener(_openFriends);
    WrappedNotice.takeFriends().then((tapped) {
      if (tapped) _openFriends();
    });
    _friendNews = Timer.periodic(const Duration(minutes: 3), (_) {
      _tellFriendNews();
      _tellMessages();
    });
    // Messages from Songlog: in the bell from the start, a new one told in a notification
    _tellMessages();
    // The week in review's notification opens Discover, where the week's note stands on top
    WrappedNotice.discoverTapped.addListener(_openDiscover);
    accountAsked.addListener(_openAccount);
    WrappedNotice.takeDiscover().then((tapped) {
      if (tapped) _openDiscover();
    });
  }

  void _openDiscover() {
    if (!mounted || _page == 2) return;
    setState(() => _page = 2);
    _shown.forward(from: 0);
  }

  void _openAccount() {
    if (!mounted || _page == 4) return;
    setState(() => _page = 4);
    _shown.forward(from: 0);
  }

  Timer? _friendNews;

  void _openFriends() {
    if (!mounted || _page == 3) return;
    setState(() => _page = 3);
    _shown.forward(from: 0);
  }

  Future<void> _tellFriendNews() async {
    if (await _social.cached() == null || !mounted) return;
    final found = await Friends().notices().catchError((_) => <(String, String, String)>[]);
    if (!mounted) return;
    for (final notice in found) {
      await WrappedNotice.notifyFriend(
          context.t('social.notice.title'), noticeText(context, notice), context.t('social.notice.title'));
    }
  }

  Future<void> _tellMessages() async {
    final fresh = await Messages.instance.load().catchError((_) => <Message>[]);
    if (!mounted) return;
    for (final message in fresh) {
      await WrappedNotice.notifyMessage(message.title, message.body, context.t('messages.channel'));
    }
  }

  void _openFeed() {
    if (!mounted || _page == 1) return;
    setState(() => _page = 1);
    _shown.forward(from: 0);
  }

  /// A few seconds after the app opens, once the first page is drawn, the day's Discover suggestions are worked
  /// out on a background isolate and then the models of the track pages loaded, one after the other not to hold
  /// both at once, so that neither the Discover page nor a page's alike songs keep anyone waiting
  void _readySoon() {
    _ahead?.cancel();
    _ahead = Timer(const Duration(seconds: 4), () async {
      if (!mounted || !_store.loaded) return;
      await discover(_store.plays, limits: AppScope.read(context).limits).then((_) {}, onError: (_) {});
      if (mounted) await ModelWorker.instance.warm().catchError((_) {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inFront = state == AppLifecycleState.resumed;
    ModelWorker.instance.inFront(inFront);
    // Back after a while: a new day's suggestions, or the models let go in the background
    if (inFront) _readySoon();
  }

  /// After logging in, offer Android's notification access page, without which nothing played on the phone is
  /// recorded in the background; asked once per login, later it is in the account page
  Future<void> _askAccess() async {
    await _nowPlaying.checked;
    final prefs = await SharedPreferences.getInstance();
    if (_nowPlaying.hasAccess || (prefs.getBool('ACCESS_ASKED') ?? false) || !mounted) return;
    await prefs.setBool('ACCESS_ASKED', true);
    if (!mounted) return;
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: Text(context.t('phone.ask')),
        content: Text(context.t('phone.ask_text')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('phone.later'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t('phone.allow'))),
        ],
      ),
    );
    if (allow ?? false) await _nowPlaying.openSettings();
  }

  /// Send the phone's plays, then load the data and the settings chosen on other devices
  Future<void> refresh() async {
    final controller = AppScope.read(context);
    await _nowPlaying.sendPlays().catchError((_) => 0);
    await Future.wait([
      _store.refresh(),
      controller.syncSettings().catchError((_) {}),
      controller.syncPlan().catchError((_) {}),
    ]);
    // Friends read a summary of the plays, sent when the user has a friends profile
    if (_store.loaded) await _social.pushSnapshots(_store.plays).catchError((_) => 0);
    // What the Monday notification tells of the week before (WeekNotice.kt)
    if (_store.loaded) await rememberWeek(_store.plays, _store.allPlays, DateTime.now()).catchError((_) {});
    await _tellFriendNews();
  }

  final _social = Social();

  /// A lock card asked for the Premium card: the account page shows it
  /// The offer page over whatever shows, once (a second lock while it is open leaves it as it is)
  var _offerOpen = false;

  Future<void> _openOffer() async {
    if (_offerOpen || !mounted) return;
    _offerOpen = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OfferScreen(feature: premiumFeature)));
    _offerOpen = false;
  }

  /// A song just recorded shows in the lists at once
  void _songChanged() {
    final song = _nowPlaying.song;
    if (song != null && song.playing) _social.sendNowPlaying(song).catchError((_) {});
    final recorded = _nowPlaying.song?.recorded ?? false;
    if (recorded && !_recorded) _sendPlays();
    _recorded = recorded;
  }

  Future<void> _sendPlays() async {
    final sent = await _nowPlaying.sendPlays().catchError((_) => 0);
    if (sent > 0 && mounted) await _store.refresh();
  }

  @override
  void dispose() {
    _store.removeListener(_pushWidget);
    _controller.removeListener(_pushWidget);
    _controller.removeListener(_ignoredChanged);
    WidgetsBinding.instance.removeObserver(this);
    showPremium.removeListener(_openOffer);
    WrappedNotice.feedTapped.removeListener(_openFeed);
    WrappedNotice.friendsTapped.removeListener(_openFriends);
    WrappedNotice.discoverTapped.removeListener(_openDiscover);
    accountAsked.removeListener(_openAccount);
    _friendNews?.cancel();
    _ahead?.cancel();
    _store.dispose();
    _sending?.cancel();
    _nowPlaying.removeListener(_songChanged);
    _nowPlaying.dispose();
    _fade.dispose();
    _shown.dispose();
    _mood.dispose();
    _plain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      ListeningScreen(store: _store, onRefresh: refresh, mood: _mood),
      // The feed and Discover are dressed in the layout too, on its ground without a page color
      LayoutWash(mood: _plain, child: ReleasesScreen(store: _store, onRefresh: refresh, active: _page == 1)),
      LayoutWash(mood: _plain, child: DiscoverScreen(store: _store, onRefresh: refresh, active: _page == 2)),
      // The friends and the account too, as the desktop app dresses them
      LayoutWash(mood: _plain, child: FriendsScreen(store: _store, active: _page == 3)),
      LayoutWash(mood: _plain, child: AccountScreen(store: _store, nowPlaying: _nowPlaying)),
    ];
    return Scaffold(
      // The pages run on behind the floating bottom bar and mini player (their lists pad with pagePadding)
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _rise,
            child: IndexedStack(index: _page, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MiniPlayer(nowPlaying: _nowPlaying, store: _store),
          ValueListenableBuilder<Mood?>(
            valueListenable: _mood,
            builder: (context, mood, _) => SlidingNavigationBar(
              selected: _page,
              color: _page == 0 ? mood?.color(Theme.of(context).brightness) : null,
              onSelected: (page) {
                if (page == _page) return;
                setState(() => _page = page);
                _shown.forward(from: 0);
              },
              items: [
                BarItem(Icons.bar_chart_outlined, Icons.bar_chart, context.t('nav.listening'), 'stats'),
                BarItem(Icons.album_outlined, Icons.album, context.t('nav.releases'), 'disc'),
                BarItem(Icons.explore_outlined, Icons.explore, context.t('nav.discover'), 'discover'),
                BarItem(Icons.group_outlined, Icons.group, context.t('nav.friends'), 'friends'),
                BarItem(Icons.person_outline, Icons.person, context.t('nav.account'), 'account'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
