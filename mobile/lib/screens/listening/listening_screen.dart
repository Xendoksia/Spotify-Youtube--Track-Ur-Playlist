import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../layouts/fantazi.dart';
import '../../layouts/uzay.dart';

import '../../data/errors.dart';
import '../../data/artwork.dart';
import '../../data/models.dart';
import '../../data/mood.dart';
import '../../layouts/area.dart';
import '../../layouts/bilet.dart';
import '../../layouts/caz.dart';
import '../../layouts/kaset.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import '../../widgets/hour_clock.dart';
import '../../widgets/share_card.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/sparkline.dart';
import 'collage_card.dart';
import 'music_age_card.dart';
import 'detail_screen.dart';
import 'discoveries.dart';
import 'genre_cards.dart';
import 'listening_chart.dart';
import 'period_bar.dart';
import '../../data/ignored.dart';
import '../../data/music_apps.dart';
import '../play_menu.dart';
import 'search_screen.dart';
import 'share_screen.dart';
import 'top_list_screen.dart';
import 'trends.dart';
import 'wrapped_screen.dart';

/// The statistics of the plays synced from the desktop app, by week, month, year or all time
class ListeningScreen extends StatefulWidget {
  final DataStore store;
  final Future<void> Function() onRefresh;

  /// Where the page's color is told, for the bottom bar to take it too; the page keeps its own without one
  final ValueNotifier<Mood?>? mood;

  const ListeningScreen({super.key, required this.store, required this.onRefresh, this.mood});

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  // Opens on the current week, as the desktop app does
  var _period = Period.week;
  var _offset = 0;

  /// Days picked by hand in place of the period, with Premium
  DateRange? _picked;

  /// The period's name in the texts that speak of it, "range" for days picked by hand
  String get _kind => _picked != null ? 'range' : _period.name;
  var _recentShown = recentFirst;
  var _wrappedChecked = false;

  /// Coming back to the app on another hour or day: the bell fills at 10:00 on the first and empties at midnight
  late final AppLifecycleListener _lifecycle;

  /// The plays the summaries waiting behind the bell were last looked for in
  List<Play>? _inboxOf;

  /// The color of the period's number one cover (else of the number one artist's photo), and whose: the track and
  /// the artist both, as a cover without a color leaves it to the artist, who may change while the track stays
  late final _mood = widget.mood ?? ValueNotifier<Mood?>(null);
  String? _moodOf;

  /// Where the next period's content comes from: -1 from the left (an earlier period), 1 from the right, 0 rising
  /// (another kind of period)
  var _direction = 0;

  @override
  void initState() {
    super.initState();
    WrappedNotice.listen();
    WrappedNotice.tapped.addListener(_noticeTapped);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_inboxOf != null) WrappedInbox.instance.update(widget.store.plays, DateTime.now());
      },
    );
  }

  @override
  void dispose() {
    WrappedNotice.tapped.removeListener(_noticeTapped);
    _lifecycle.dispose();
    if (widget.mood == null) _mood.dispose();
    super.dispose();
  }

  /// The summary notification tapped while the app was open
  void _noticeTapped() {
    final month = WrappedNotice.tapped.value;
    if (month == null || !widget.store.loaded) return;
    WrappedNotice.tapped.value = null;
    openWrapped(context, widget.store, month);
  }

  /// The summary of the notification the app was opened from, never one by itself
  void _checkWrapped() {
    if (_wrappedChecked) return;
    _wrappedChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final plays = widget.store.plays;
      final now = DateTime.now();
      await WrappedNotice.remember(plays, now);
      final tapped = WrappedNotice.tapped.value;
      WrappedNotice.tapped.value = null;
      final month = tapped ?? await WrappedNotice.takeTapped();
      // After the summary of the notification was marked as seen
      await WrappedInbox.instance.update(plays, now);
      _inboxOf = plays;
      if (!mounted) return;
      if (month != null) {
        openWrapped(context, widget.store, month);
      } else {
        // Not over the summary
        WrappedNotice.askPermission();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        if (!store.loaded) {
          if (store.error == null) {
            return ListView(padding: pagePadding(context), children: const [ListeningSkeleton()]);
          }
          return Center(
            child: MessageView(
              icon: isOffline(store.error!) ? Icons.wifi_off : Icons.cloud_off,
              text: isOffline(store.error!)
                  ? context.t('load.offline')
                  : context.t('load.failed', {'error': context.reason(store.error!)}),
              action: context.t('load.retry'),
              onAction: widget.onRefresh,
            ),
          );
        }
        if (store.plays.isNotEmpty) _checkWrapped();
        // New plays (a month's first, after a refresh) can bring a summary
        if (_inboxOf != null && !identical(_inboxOf, store.plays)) {
          _inboxOf = store.plays;
          WrappedInbox.instance.update(store.plays, DateTime.now());
        }
        final list = RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: ListView(
            padding: pagePadding(context),
            children: store.plays.isEmpty
                ? [MessageView(icon: Icons.headphones, text: context.t('stats.none_yet'))]
                : _content(context, store.plays),
          ),
        );
        // The page's accents glide to the new number one's color; a soft wash of it comes down from the top
        // The Cassette layout's number one cassette winds on as far as the period has gone
        final progress = _picked != null ? null : periodProgress(_period, _offset, DateTime.now());
        // The Ticket layout prints the period on its number ones' tickets
        final title = _cardPeriod(context, _picked ?? periodRange(_period, _offset, DateTime.now()));
        return LayoutWash(
          mood: _mood,
          child: KasetProgress(
            progress: progress,
            child: BiletPeriod(
              title: title,
              child: CazCatalog(number: catalogOf(_period, _offset, DateTime.now()), child: list),
            ),
          ),
        );
      },
    );
  }

  /// The period as the share card names it, by its days as on the desktop app: "30 Nov – 6 Dec 2026", "November
  /// 2026", "2026"
  String _cardPeriod(BuildContext context, DateRange range) {
    if (_picked == null && _period == Period.all) return context.t('period.all');
    if (_picked == null && _period == Period.year) return '${range.start.year}';
    if (_picked == null && _period == Period.month) return context.dateFormat('MMMM y').format(range.start);
    final last = range.end.subtract(const Duration(days: 1));
    return '${context.dateFormat('d MMM').format(range.start)} – ${context.dateFormat('d MMM y').format(last)}';
  }

  List<Widget> _content(BuildContext context, List<Play> played) {
    final now = DateTime.now();
    // Without Premium the statistics reach the last 12 months
    final floor = historyFloor(AppScope.of(context).limits.historyDays, now);
    final all = withinReach(played, floor);
    final range = _picked ?? periodRange(_period, _offset, now);
    // Days picked by hand are drawn as the period their length is like
    final drawn = _picked != null ? drawnAs(_picked!) : _period;
    final plays = playsIn(all, range);
    final summary = Summary.of(plays);
    final previous = previousSummary(all, _period, _offset, now, picked: _picked);
    final tracks = topTracks(plays);
    final artists = topArtists(plays);
    final trackChange = rankChanges(all, _period, _offset, now, trackKeyOf, picked: _picked);
    final artistChange = rankChanges(all, _period, _offset, now, artistKeyOf, picked: _picked);
    final days = trend(drawn, range, plays, now);
    // Days picked by hand longer than two months stand alone, as on the desktop app
    final previousTimeline = drawn == Period.all || (_picked != null && drawn == Period.year)
        ? null
        : previousBuckets(all, _period, _offset, now, picked: _picked);
    final previousRange = _picked != null
        ? before(_picked!)
        : _period == Period.all
        ? null
        : periodRange(_period, _offset + 1, now);
    final yearAgo = yearAgoMonth(now);
    final yearAgoPlays = playsIn(all, yearAgo);
    _findMood(tracks.firstOrNull, artists.firstOrNull);
    const gap = SizedBox(height: 12);
    final layout = AppScope.of(context).shownLayout;
    // The High fantasy layout's map is named after the period's number one song and its first artists
    if (layout == 'fantazi') _namePlaces(tracks, artists);
    final periodBar = PeriodBar(
        period: _period,
        offset: _offset,
        range: range,
        floor: floor,
        picked: _picked,
        canPick: AppScope.of(context).limits.customRange,
        onPick: (days) => setState(() {
          _direction = 0;
          _picked = days;
        }),
        // The period as a picture to share (share_screen.dart)
        action: IconButton(
          tooltip: context.t('share.button'),
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.ios_share),
          onPressed: plays.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ShareScreen(
                      data: ShareCardData(
                        caption: context.t('share.caption.${_picked != null ? 'range' : _period.name}'),
                        period: _cardPeriod(context, range),
                        time: context.minutes(summary.minutes),
                        hours: summary.minutes ~/ 60,
                        plays: summary.plays,
                        tracks: summary.tracks,
                        artists: summary.artists,
                        songs: topTracks(plays, limit: 5),
                        topArtists: topArtists(plays, limit: 9),
                        mark: AppScope.read(context).limits.wrappedMark,
                      ),
                    ),
                  ),
                ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: context.t('search.placeholder'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.search),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchScreen(store: widget.store))),
            ),
            WrappedInboxButton(store: widget.store),
          ],
        ),
        onPeriod: (period) => setState(() {
          _direction = 0;
          _period = period;
          _offset = 0;
          _picked = null;
        }),
        onOffset: (offset) => setState(() {
          _direction = offset > _offset ? -1 : 1;
          _offset = offset;
        }),
      );
    return [
      // On the High fantasy layout's map the period's bar sits in a legend of its own
      if (layout == 'fantazi') FantaziBanner(child: periodBar) else periodBar,
      gap,
      if (layout == 'uzay' && tracks.isNotEmpty && artists.isNotEmpty) ...[
        _crawl(context, summary, tracks.first, artists.first, trackChange),
        gap,
      ],
      // Rows rather than a grid with a fixed aspect ratio, so the tiles grow with the phone's font size
      Row(
        children: [
          Expanded(
            child: _tile(context, 'stats.plays', summary.plays, previous?.plays, context.number, days, (s) => s.plays),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _tile(
              context,
              'stats.time',
              summary.minutes,
              previous?.minutes,
              context.minutes,
              days,
              (s) => s.minutes,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _tile(
              context,
              'stats.tracks',
              summary.tracks,
              previous?.tracks,
              context.number,
              days,
              (s) => s.tracks,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _tile(
              context,
              'stats.artists',
              summary.artists,
              previous?.artists,
              context.number,
              days,
              (s) => s.artists,
            ),
          ),
        ],
      ),
      gap,
      // The tiles count to the new numbers; the cards under them change with the period, each by itself:
      // straight in the list rather than in one column, so only the cards on the screen are built when the period
      // changes
      for (final (index, card)
          in (plays.isEmpty
                  ? [MessageView(icon: Icons.music_off, text: context.t('stats.empty'))]
                  : [
                      _trackHero(context, tracks.first, tracks.length > 1 ? tracks[1].plays : 0, trackChange),
                      const SizedBox(height: 8),
                      _artistHero(context, artists.first, artists.length > 1 ? artists[1].plays : 0, plays, artistChange),
                      if (tracks.length > 1) ...[
                        gap,
                        SectionCard(
                          title: context.t('stats.top_tracks'),
                          side: context.t('layout.kaset.side_a'),
                          meta: 'No 2–${tracks.length}',
                          child: Column(
                            children: [
                              RankedList(
                                rows: tracks.sublist(1),
                                firstRank: 2,
                                change: trackChange,
                                picture: (row) => Artwork.instance.cover(row.artist, row.album, row.title),
                                image: (row) => ArtworkImage.cover(
                                  artist: row.artist,
                                  album: row.album,
                                  name: row.title,
                                  hero: heroTag(DetailKind.track, row.key, 1),
                                ),
                                onTap: (row) =>
                                    openDetail(context, widget.store, DetailTarget.ranked(DetailKind.track, row)),
                              ),
                              ListMoreButton(
                                store: widget.store,
                                kind: ListKind.tracks,
                                period: _period,
                                offset: _offset,
                                picked: _picked,
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (artists.length > 1) ...[
                        gap,
                        SectionCard(
                          title: context.t('stats.top_artists'),
                          side: context.t('layout.kaset.side_b'),
                          meta: 'No 2–${artists.length}',
                          child: Column(
                            children: [
                              RankedList(
                                rows: artists.sublist(1),
                                firstRank: 2,
                                change: artistChange,
                                round: true,
                                picture: (row) => Artwork.instance.artistPhoto(row.artist),
                                image: (row) => ArtworkImage.artist(
                                  artist: row.artist,
                                  hero: heroTag(DetailKind.artist, row.key, 1),
                                ),
                                onTap: (row) =>
                                    openDetail(context, widget.store, DetailTarget.ranked(DetailKind.artist, row)),
                              ),
                              ListMoreButton(
                                store: widget.store,
                                kind: ListKind.artists,
                                period: _period,
                                offset: _offset,
                                picked: _picked,
                              ),
                            ],
                          ),
                        ),
                      ],
                      gap,
                      SectionCard(
                        title: context.t('stats.top_albums'),
                        child: Column(
                          children: [
                            RankedList(
                              rows: topAlbums(plays),
                              picture: (row) => Artwork.instance.albumCover(row.artist, row.album),
                              image: (row) => ArtworkImage.album(
                                artist: row.artist,
                                album: row.album,
                                hero: heroTag(DetailKind.album, row.key, 1),
                              ),
                              onTap: (row) =>
                                  openDetail(context, widget.store, DetailTarget.ranked(DetailKind.album, row)),
                            ),
                            ListMoreButton(
                              store: widget.store,
                              kind: ListKind.albums,
                              period: _period,
                              offset: _offset,
                              picked: _picked,
                            ),
                          ],
                        ),
                      ),
                      gap,
                      SectionCard(
                        // Plays, as on the desktop app: per day of a week or month, per month of a year, per year of all
                        title: context.t(switch (drawn) {
                          Period.week || Period.month => 'stats.per_day',
                          Period.year => 'stats.per_month',
                          Period.all => 'stats.per_year',
                        }),
                        child: ListeningChart(
                          period: drawn,
                          plays: true,
                          buckets: buckets(drawn, range, plays),
                          values: true,
                          previous: previousTimeline,
                          legend: previousTimeline == null
                              ? null
                              : (context.t('stats.this.$_kind'), context.t('stats.previous.$_kind')),
                        ),
                      ),
                      gap,
                      SectionCard(
                        title: context.t('stats.hours'),
                        child: HourClock(hours: playsPerHour(plays)),
                      ),
                      gap,
                      Discoveries(store: widget.store, period: drawn, range: range, plays: plays),
                      gap,
                      DiversityCard(store: widget.store, previous: previousRange, range: range, plays: plays),
                      gap,
                      StreakCard(store: widget.store),
                      gap,
                      if (yearAgoPlays.isNotEmpty) ...[
                        YearAgoCard(
                          store: widget.store,
                          month: yearAgo.start,
                          plays: yearAgoPlays,
                          thisMonth: playsIn(all, periodRange(Period.month, 0, now)),
                        ),
                        gap,
                      ],
                      MilestonesCard(store: widget.store, range: range),
                      gap,
                      GenresCard(
                        all: all,
                        plays: plays,
                        kind: _kind,
                        previous: previousRange == null ? null : playsIn(all, previousRange),
                      ),
                      gap,
                      GenreShiftCard(period: drawn, range: range, plays: plays),
                      gap,
                      CollageCard(store: widget.store, plays: plays, period: _period, offset: _offset, picked: _picked),
                      gap,
                      MusicAgeCard(
                        store: widget.store,
                        plays: plays,
                        period: _period,
                        offset: _offset,
                        range: range,
                        picked: _picked != null,
                      ),
                    ])
              .indexed)
        card is SizedBox
            ? card
            : _Appear(
                key: ValueKey('$_period/$_offset/${_picked?.start}/${_picked?.end}/$index'),
                direction: _direction,
                child: card,
              ),
      gap,
      SectionCard(
        title: context.t('stats.recent'),
        // Every play, also those not counted, each with its menu when held (play_menu.dart)
        child: _RecentPlays(
          plays: withinReach(widget.store.allPlays, floor),
          ignored: widget.store.ignored,
          shown: _recentShown,
          onMore: () => setState(() => _recentShown += recentStep),
          onTap: (play) => openDetail(context, widget.store, DetailTarget.track(play)),
          onHold: (play) => showPlayMenu(context, widget.store, play),
        ),
      ),
    ];
  }

  StatTile _tile(
    BuildContext context,
    String label,
    int value,
    int? before,
    String Function(int) format,
    Trend days,
    int Function(Summary) of,
  ) {
    // Its place in the row of tiles, which the Jazz layout colors by
    const order = ['stats.plays', 'stats.time', 'stats.tracks', 'stats.artists'];
    final change = before == null ? null : percentChange(value, before);
    String? note;
    if (change != null) {
      final arrow = change > 0
          ? '▲'
          : change < 0
          ? '▼'
          : '=';
      note = '$arrow ${context.t('stats.percent', {'value': change.abs()})}  ${context.t('stats.vs.$_kind')}';
    }
    final when = context.dateFormat(switch (days.unit) {
      TrendUnit.day => 'd MMM',
      TrendUnit.month => 'MMM y',
      TrendUnit.year => 'y',
    });
    return StatTile.count(
      place: order.indexOf(label),
      label: context.t(label),
      count: value,
      format: format,
      note: note,
      trend: [
        for (final (index, start) in days.starts.indexed)
          TrendPoint(of(days.values[index]), '${when.format(start)}  ·  ${format(of(days.values[index]))}'),
      ],
    );
  }

  /// Looks up the color of the number one's cover once per number one; grey covers keep the usual colors
  void _findMood(Ranked? track, Ranked? artist) {
    final which = track == null && artist == null ? null : 'track|${track?.key}|artist|${artist?.key}';
    if (which == _moodOf) return;
    _moodOf = which;
    if (which == null) {
      // After this build: the home screen's bottom bar listens to the color too, and may not be rebuilt meanwhile
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _moodOf == null) _mood.value = null;
      });
      return;
    }
    () async {
      Mood? found;
      final cover = track == null ? null : await Artwork.instance.cover(track.artist, track.album, track.title);
      if (cover != null) found = await moodOf(cover);
      if (found == null && artist != null) {
        final photo = await Artwork.instance.artistPhoto(artist.artist);
        if (photo != null) found = await moodOf(photo);
      }
      if (mounted && _moodOf == which) _mood.value = found;
    }();
  }

  /// The Space opera layout's crawl: the episode, the number one song as its title and the period's numbers
  Widget _crawl(BuildContext context, Summary summary, Ranked track, Ranked artist, RankChange? Function(String, int) change) {
    final name = shortTitle(track.title);
    final moved = change(track.key, 1);
    final last = moved?.kind == ChangeKind.up
        ? context.t('layout.uzay.climb', {'track': name, 'count': context.number(moved!.count)})
        : moved?.kind == ChangeKind.same
        ? context.t('layout.uzay.kept', {'track': name})
        : context.t('layout.uzay.first', {'track': name, 'count': context.number(track.plays)});
    final episode = _picked == null ? episodeOf(_period.name, _offset, DateTime.now()) : null;
    return UzayCrawl(
      play: '${_period.name}:$_offset:${_picked?.start}',
      episode: episode == null ? null : context.t('layout.uzay.episode', {'number': roman(episode)}),
      title: name.toUpperCase(),
      text: '${context.t('layout.uzay.crawl', {
        'plays': context.number(summary.plays),
        'tracks': context.number(summary.tracks),
        'artist': artist.title,
        'count': context.number(artist.plays),
      })} $last',
    );
  }

  /// Names the High fantasy layout's map after the period, once this frame is built
  void _namePlaces(List<Ranked> tracks, List<Ranked> artists) {
    final places = [
      tracks.isEmpty ? '' : shortTitle(tracks.first.title),
      for (var index = 0; index < 4; index++) index < artists.length ? artists[index].title : '',
    ];
    final names = placeNames((key, values) => context.t(key, values), places);
    if (listEquals(names, fantaziPlaces.value)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => fantaziPlaces.value = names);
  }

  String _detail(BuildContext context, Ranked row) =>
      [context.plays(row.plays), if (row.minutes > 0) context.minutes(row.minutes)].join('  ·  ');

  Widget _trackHero(BuildContext context, Ranked top, int second, RankChange? Function(String, int) change) => HeroCard(
    caption: context.t('stats.hero.track'),
    title: top.title,
    subtitle: top.artist,
    detail: _detail(context, top),
    change: change(top.key, 1),
    plays: top.plays,
    second: second,
    image: ArtworkImage.cover(
      artist: top.artist,
      album: top.album,
      name: top.title,
      size: 88,
      // A sticker on the Cassette layout's label, square
      corner: AppScope.of(context).shownLayout == 'kaset' ? 0 : null,
      hero: heroTag(DetailKind.track, top.key, 1),
    ),
    onTap: () => openDetail(context, widget.store, DetailTarget.ranked(DetailKind.track, top)),
  );

  Widget _artistHero(
      BuildContext context, Ranked top, int second, List<Play> plays, RankChange? Function(String, int) change) {
    final tracks = plays.where((p) => p.artistKey == top.key).map((p) => p.trackKey).toSet().length;
    return HeroCard(
      caption: context.t('stats.hero.artist'),
      title: top.title,
      subtitle: tracks == 1
          ? context.t('stats.different_tracks_one')
          : context.t('stats.different_tracks', {'count': context.number(tracks)}),
      detail: _detail(context, top),
      change: change(top.key, 1),
      // The Cassette layout puts the photo on the inlay's front, square
      image: ArtworkImage.artist(
        artist: top.artist,
        size: 88,
        hero: heroTag(DetailKind.artist, top.key, 1),
        round: AppScope.of(context).shownLayout != 'kaset',
      ),
      round: true,
      plays: top.plays,
      second: second,
      onTap: () => openDetail(context, widget.store, DetailTarget.ranked(DetailKind.artist, top)),
    );
  }
}

/// A card of a period, sliding in from the side of the arrow that was tapped, or rising in for another kind of
/// period; only the card moves, never the whole page
class _Appear extends StatefulWidget {
  final int direction;
  final Widget child;

  const _Appear({super.key, required this.direction, required this.child});

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))..forward();
  late final _curve = CurvedAnimation(parent: _shown, curve: Curves.easeOutCubic);
  late final _slide = Tween(
    begin: widget.direction == 0 ? const Offset(0, 0.06) : Offset(0.2 * widget.direction, 0),
    end: Offset.zero,
  ).animate(_curve);

  @override
  void dispose() {
    _curve.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curve,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}

/// How many recent plays show at first, and how many more each tap on "Show more" adds
const recentFirst = 5;
const recentStep = 10;

/// The latest plays of any period, under their day
class _RecentPlays extends StatelessWidget {
  final List<Play> plays;

  /// How many of the latest plays show; [onMore] shows more
  final int shown;
  final VoidCallback onMore;
  final void Function(Play play) onTap;
  final void Function(Play play) onHold;

  /// What is not counted: those plays are drawn faint with a word saying so
  final List<Ignored> ignored;

  const _RecentPlays({
    required this.plays,
    required this.ignored,
    required this.shown,
    required this.onMore,
    required this.onTap,
    required this.onHold,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: day, value: dayPlays) in byDay(plays, limit: shown)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              context.day(day),
              style: TextStyle(color: muted, fontWeight: FontWeight.w600),
            ),
          ),
          for (final play in dayPlays)
            InkWell(
              onTap: () => onTap(play),
              onLongPress: () => onHold(play),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Opacity(
                  opacity: isIgnored(play, ignored) ? 0.5 : 1,
                  child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(context.time(play.playedAt), style: TextStyle(color: muted)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(play.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(
                            [play.artist, ?appName(play.app)].join('  ·  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    if (isIgnored(play, ignored))
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(context.t('trust.not_counted'), style: TextStyle(color: muted, fontSize: 12)),
                      ),
                  ],
                  ),
                ),
              ),
            ),
        ],
        if (plays.length > shown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(onPressed: onMore, child: Text(context.t('stats.recent_more'))),
          ),
      ],
    );
  }
}
