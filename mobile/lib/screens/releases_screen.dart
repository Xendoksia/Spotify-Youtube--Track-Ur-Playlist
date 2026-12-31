import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/cover_policy.dart';
import '../data/musicbrainz.dart' show deezerOn;
import '../data/open_in.dart';
import '../data/plan.dart' show openPremium;
import '../data/preview.dart';
import '../data/releases.dart';
import '../data/stats.dart' show DetailTarget;
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cards.dart';
import '../widgets/format.dart';
import '../widgets/premium.dart';
import '../widgets/skeleton.dart';
import 'discover_screen.dart' show PreviewButton, openSong;
import 'listening/detail_screen.dart';


/// The last week's releases are new, and the largest of them leads the page
const _freshDays = 7;

/// An album before an EP before a single, for the release on top
const _kindOrder = {'album': 0, 'ep': 1, 'single': 2};
const _viewSetting = 'RELEASES_VIEW';
const _filters = ['all', 'albums', 'singles', 'unheard'];

/// The Feed tab, as the desktop app's New releases section (pages/Releases.tsx): what the artists played put out in
/// the last month and what they will, as a list or as a calendar. The list leads with the week's main release, then
/// the coming ones with the days left and the rest by week and month. Without Premium only the most played
/// artists' releases show, and the coming ones of the next month. Looked up on Deezer at most once a day.
class ReleasesScreen extends StatefulWidget {
  final DataStore store;
  final Future<void> Function() onRefresh;

  /// Whether the tab is the one on display: it looks the releases up then
  final bool active;

  const ReleasesScreen({super.key, required this.store, required this.onRefresh, required this.active});

  @override
  State<ReleasesScreen> createState() => _ReleasesScreenState();
}

class _ReleasesScreenState extends State<ReleasesScreen> {
  ReleaseCache? _cache;
  var _artists = <FollowedArtist>[];
  var _found = Releases.empty;
  var _ready = false;
  var _working = false;
  var _plays = -1;
  var _view = 'list';
  var _filter = 'all';
  DateTime? _month;
  String? _picked;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_update);
    SharedPreferences.getInstance().then((prefs) {
      if (mounted && prefs.getString(_viewSetting) == 'calendar') setState(() => _view = 'calendar');
    });
    _update();
  }

  @override
  void didUpdateWidget(ReleasesScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _update();
    if (!widget.active && old.active) Preview.instance.stop();
  }

  @override
  void dispose() {
    widget.store.removeListener(_update);
    super.dispose();
  }

  /// The plays the background check's artists were last told for
  var _remembered = -1;

  Future<void> _update() async {
    final store = widget.store;
    if (store.loaded && store.plays.length != _remembered) {
      // Told whether the tab is shown or not, so the notifications come without opening it
      _remembered = store.plays.length;
      final cache = _cache ??= await ReleaseCache.load();
      if (!mounted) return;
      await rememberAlertArtists(cache, followedArtists(store.plays), on: AppScope.read(context).limits.releaseAlerts);
    }
    if (!widget.active || !store.loaded || (store.plays.length == _plays && _ready)) return;
    _plays = store.plays.length;
    final cache = _cache ??= await ReleaseCache.load();
    final now = DateTime.now();
    _artists = followedArtists(store.plays);
    if (!mounted) return;
    setState(() {
      _found = releasesOf(cache, _artists, store.plays, now);
      _ready = true;
    });
    final ahead = AppScope.read(context).limits.releaseAheadDays;
    if (_working || !releasesStale(cache, _artists, now, ahead: ahead)) return;
    setState(() => _working = true);
    // The tab fills as the artists come, at most every second
    var shownAt = DateTime(0);
    void show() {
      if (!mounted || DateTime.now().difference(shownAt) < const Duration(seconds: 1)) return;
      shownAt = DateTime.now();
      setState(() => _found = releasesOf(cache, _artists, widget.store.plays, DateTime.now()));
    }
    try {
      await refreshReleases(cache, _artists, now, ahead: ahead, found: show);
      if (mounted) await rememberAlertArtists(cache, _artists, on: AppScope.read(context).limits.releaseAlerts);
    } finally {
      if (mounted) {
        setState(() {
          _found = releasesOf(cache, _artists, widget.store.plays, DateTime.now());
          _working = false;
        });
      }
    }
  }

  Future<void> _setView(String view) async {
    setState(() => _view = view);
    (await SharedPreferences.getInstance()).setString(_viewSetting, view);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final limits = AppScope.of(context).limits;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Without Premium only the most played artists, and only the next month ahead
    final most = limits.releaseArtists;
    final open = {for (final a in most == null ? _artists : _artists.take(most)) a.key};
    final last = isoDay(today.add(Duration(days: limits.releaseAheadDays)));
    final out = [for (final r in _found.out) if (open.contains(r.artistKey)) r];
    final coming = [
      for (final r in _found.coming)
        if (open.contains(r.artistKey) && r.date.compareTo(last) <= 0) r,
    ];
    final versions = [
      for (final r in _found.versions)
        if (open.contains(r.artistKey) && r.date.compareTo(last) <= 0) r,
    ];
    final lockedArtists = _found.out.length - out.length;
    final lockedAhead = _found.coming.where((r) => open.contains(r.artistKey)).length - coming.length;
    final empty = _ready && !_working && out.isEmpty && coming.isEmpty && lockedArtists == 0 && lockedAhead == 0;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: pagePadding(context),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.t('nav.releases'),
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              _ViewToggle(view: _view, onChanged: _setView),
            ],
          ),
          const SizedBox(height: 2),
          Text(context.t('releases.intro'), style: TextStyle(color: palette.muted)),
          const SizedBox(height: 16),
          if (_working)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Flexible(child: Text(context.t('releases.loading'), style: TextStyle(color: palette.muted))),
                ],
              ),
            ),
          if (!_ready || (_working && out.isEmpty && coming.isEmpty)) ...[
            const CardSkeleton(),
            const SizedBox(height: 12),
            const CardSkeleton(),
          ] else if (_artists.isEmpty)
            MessageView(icon: Icons.album_outlined, text: context.t('releases.no_artists'))
          else if (empty)
            MessageView(icon: Icons.album_outlined, text: context.t('releases.empty'))
          else if (_view == 'calendar')
            ..._calendar(context, out, coming, today, last, lockedAhead)
          else
            ..._list(context, out, coming, versions, today, lockedArtists, lockedAhead),
        ],
      ),
    );
  }

  List<Widget> _list(BuildContext context, List<Release> out, List<Release> coming, List<Release> versions,
      DateTime today, int lockedArtists, int lockedAhead) {
    final palette = Palette.of(context);
    final fresh = [for (final r in out) if (today.difference(r.day).inDays < _freshDays) r];
    fresh.sort((a, b) {
      final kind = _kindOrder[a.kind]!.compareTo(_kindOrder[b.kind]!);
      if (kind != 0) return kind;
      final rank = a.rank.compareTo(b.rank);
      return rank != 0 ? rank : b.date.compareTo(a.date);
    });
    final hero = fresh.firstOrNull;
    final shown = [
      for (final r in out)
        if (r != hero && _shown(r)) r,
    ];
    // By week, then by month
    final groups = <(String, List<Release>)>[];
    for (final r in shown) {
      final title = today.difference(r.day).inDays < _freshDays
          ? context.t('releases.this_week')
          : context.dateFormat('MMMM').format(r.day);
      if (groups.isEmpty || groups.last.$1 != title) groups.add((title, []));
      groups.last.$2.add(r);
    }
    final outVersions = [for (final v in versions) if (!v.day.isAfter(today)) v];
    final comingVersions = [for (final v in versions) if (v.day.isAfter(today)) v];
    return [
      if (hero != null) ...[_Hero(release: hero, today: today, store: widget.store), const SizedBox(height: 16)],
      if (coming.isNotEmpty) ...[
        _SectionTitle(context.t('releases.coming')),
        _ComingGrid(releases: coming, today: today),
        if (comingVersions.isNotEmpty)
          _Versions(title: context.t('releases.versions_coming'), versions: comingVersions, today: today),
        const SizedBox(height: 16),
      ],
      if (lockedAhead > 0) ...[
        PremiumLock(text: context.t('releases.locked_ahead', {'count': context.number(lockedAhead)}), feature: 'releases'),
        const SizedBox(height: 16),
      ],
      if (out.length > (hero == null ? 0 : 1)) ...[
        // One row of filters, sliding sideways where a narrow screen has no room for the last one
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, filter) in _filters.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(context.t('releases.filter.$filter')),
                  selected: _filter == filter,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (groups.isEmpty && out.length > (hero == null ? 0 : 1))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(context.t('releases.filter_empty'), style: TextStyle(color: palette.muted)),
        ),
      for (final (title, rows) in groups) ...[
        _SectionTitle(title.toUpperCase(), small: true),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final (index, r) in rows.indexed) ...[
                  if (index > 0) Divider(height: 1, color: palette.border),
                  _Row(release: r, today: today, store: widget.store),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (outVersions.isNotEmpty) ...[
        _Versions(title: context.t('releases.versions_out'), versions: outVersions, today: today),
        const SizedBox(height: 16),
      ],
      if (lockedArtists > 0)
        PremiumLock(text: context.t('releases.locked_artists', {'count': context.number(lockedArtists)}), feature: 'releases'),
    ];
  }

  bool _shown(Release r) => switch (_filter) {
        'albums' => r.kind != 'single',
        'singles' => r.kind == 'single',
        'unheard' => !r.heard,
        _ => true,
      };

  List<Widget> _calendar(BuildContext context, List<Release> out, List<Release> coming, DateTime today, String last,
      int lockedAhead) {
    final palette = Palette.of(context);
    final all = [...out, ...coming];
    final byDay = <String, List<Release>>{};
    for (final r in all) {
      byDay.putIfAbsent(r.date, () => []).add(r);
    }
    final month = _month ?? DateTime(today.year, today.month);
    final firstMonth = DateTime(today.year, today.month).subtract(const Duration(days: recentDays));
    final canBack = month.isAfter(DateTime(firstMonth.year, firstMonth.month));
    final lastDay = DateTime.parse(last);
    final canForward = month.isBefore(DateTime(lastDay.year, lastDay.month));
    final inMonth = [
      for (final r in all)
        if (r.day.year == month.year && r.day.month == month.month) r,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final todayIso = isoDay(today);
    final picked = _picked != null && _picked!.startsWith(isoDay(month).substring(0, 7))
        ? _picked
        : byDay.containsKey(todayIso) && today.month == month.month
            ? todayIso
            : inMonth.lastOrNull?.date;
    final chosen = picked == null ? const <Release>[] : byDay[picked] ?? const <Release>[];
    // From the Monday on or before the 1st, five or six weeks
    final start = month.subtract(Duration(days: (month.weekday + 6) % 7));
    var cells = [for (var i = 0; i < 42; i++) DateTime(start.year, start.month, start.day + i)];
    if (!cells.skip(35).any((d) => d.month == month.month)) cells = cells.take(35).toList();
    final weekdays = [for (var i = 0; i < 7; i++) context.dateFormat('E').format(DateTime(2026, 11, 30 + i))];
    final heard = inMonth.where((r) => r.heard).length;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: context.t('releases.calendar.previous'),
                    onPressed: canBack ? () => setState(() => _month = DateTime(month.year, month.month - 1)) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(context.dateFormat('MMMM y').format(month),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(context.t('releases.calendar.summary',
                                {'count': context.number(inMonth.length), 'heard': context.number(heard)}),
                            style: TextStyle(fontSize: 12, color: palette.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('releases.calendar.next'),
                    onPressed: canForward ? () => setState(() => _month = DateTime(month.year, month.month + 1)) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final name in weekdays)
                    Expanded(
                      child: Text(name,
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: palette.muted)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                mainAxisSpacing: 5,
                crossAxisSpacing: 5,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final day in cells)
                    _DayCell(
                      day: day,
                      inMonth: day.month == month.month,
                      releases: day.month == month.month ? byDay[isoDay(day)] ?? const [] : const [],
                      picked: isoDay(day) == picked,
                      today: isoDay(day) == todayIso,
                      now: today,
                      onTap: () => setState(() => _picked = isoDay(day)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (picked != null) ...[
        _SectionTitle(context.dateFormat('d MMMM, EEEE').format(DateTime.parse(picked))),
        if (chosen.isEmpty)
          Text(context.t('releases.calendar.day_empty'), style: TextStyle(color: palette.muted))
        else
          for (final r in chosen) ...[_DayRelease(release: r, today: today), const SizedBox(height: 10)],
        const SizedBox(height: 6),
      ],
      if (inMonth.isNotEmpty) ...[
        _SectionTitle(context.t('releases.calendar.month').toUpperCase(), small: true),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final (index, r) in inMonth.indexed) ...[
                  if (index > 0) Divider(height: 1, color: palette.border),
                  InkWell(
                    onTap: () => setState(() => _picked = r.date),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text('${r.day.day}',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.muted)),
                          ),
                          const SizedBox(width: 8),
                          _Cover(release: r, size: 44, today: today),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text('${r.artist} · ${_kindText(context, r)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: palette.muted)),
                              ],
                            ),
                          ),
                          if (r.heard) Icon(Icons.check, size: 18, color: palette.added),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (lockedAhead > 0)
        PremiumLock(text: context.t('releases.locked_ahead', {'count': context.number(lockedAhead)}), feature: 'releases'),
    ];
  }
}

/// "Album · 12 songs": an album's or EP's kind with its songs once out, a single's alone
String _kindText(BuildContext context, Release r) {
  final kind = context.t('releases.kind.${r.kind}');
  if (r.kind == 'single' || r.songs == 0) return kind;
  return '$kind · ${context.t('releases.songs', {'count': context.number(r.songs)})}';
}

/// "Yesterday", "22 November"
String _dateText(BuildContext context, Release r, DateTime today) {
  final days = today.difference(r.day).inDays;
  if (days == 0) return context.t('releases.today');
  if (days == 1) return context.t('releases.yesterday');
  return context.dateFormat('d MMMM').format(r.day);
}

/// "13 days ago", past yesterday
String? _ago(BuildContext context, Release r, DateTime today) {
  final days = today.difference(r.day).inDays;
  return days > 1 ? context.t('releases.ago', {'count': context.number(days)}) : null;
}

String _daysLeft(BuildContext context, Release r, DateTime today) {
  final days = r.day.difference(today).inDays;
  return days == 1 ? context.t('releases.tomorrow') : context.t('releases.days_left', {'count': context.number(days)});
}

void _openArtist(BuildContext context, DataStore store, Release r) =>
    openDetail(context, store, DetailTarget.artist(r.artist));

/// Ask for a notification on a coming release's day, or no longer; with Premium, else its offer
class _WatchButton extends StatelessWidget {
  final Release release;

  const _WatchButton({required this.release});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final palette = Palette.of(context);
    final locked = !controller.limits.releaseAlerts;
    final on = !locked && controller.watched.any((w) => w['id'] == release.id);
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: on ? palette.added : null,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 36),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: () => locked ? openPremium('releases') : AppScope.read(context).watch(release, !on),
      icon: Icon(locked ? Icons.lock_outline : on ? Icons.notifications_active : Icons.notifications_none, size: 18),
      label: Text(context.t(on ? 'releases.watching' : 'releases.watch'),
          maxLines: 2, style: const TextStyle(fontSize: 12)),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  final String view;
  final ValueChanged<String> onChanged;

  const _ViewToggle({required this.view, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    Widget button(String name, IconData icon) {
      final selected = view == name;
      return Tooltip(
        message: context.t('releases.view.${name == 'list' ? 'feed' : 'calendar'}'),
        child: Material(
          color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onChanged(name),
            child: SizedBox(
              width: 44,
              height: 36,
              child: Icon(icon, size: 20, color: selected ? accent : palette.muted),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [button('list', Icons.view_agenda_outlined), button('calendar', Icons.calendar_month_outlined)],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final bool small;

  const _SectionTitle(this.text, {this.small = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: small
              ? TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Palette.of(context).muted)
              : const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      );
}

/// A release's cover, or before it has one the artist's photo, dimmed while it is not out
class _Cover extends StatelessWidget {
  final Release release;
  final double size;
  final DateTime today;
  final double corner;

  const _Cover({required this.release, required this.size, required this.today, this.corner = 8});

  @override
  Widget build(BuildContext context) {
    // Not while covers are off or this one is blocked (cover_policy.dart): the artist's photo stands in
    final cover = CoverPolicy.instance.allowsRelease(release.id) ? release.cover : null;
    final image = ArtworkImage(
      find: (artwork) async => cover ?? await artwork.artistPhoto(release.artist),
      which: cover != null ? 'release:${release.id}' : 'release-artist:${release.artistKey}',
      name: release.title,
      size: size,
      corner: corner,
      // A cover that cannot be loaded now gives its place to the artist's photo, tried again on the next visit
      fallback: cover == null
          ? null
          : ArtworkImage(
              find: (artwork) => artwork.artistPhoto(release.artist),
              which: 'release-artist:${release.artistKey}',
              name: release.title,
              size: size,
              corner: corner,
            ),
    );
    if (!release.day.isAfter(today)) return image;
    return Stack(
      children: [
        image,
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(corner),
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  final Release release;
  final DateTime today;
  final DataStore store;

  const _Hero({required this.release, required this.today, required this.store});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final days = today.difference(release.day).inDays;
    final when = days == 0
        ? context.t('releases.out.today')
        : days == 1
            ? context.t('releases.out.yesterday')
            : context.t('releases.out.days', {'count': context.number(days)});
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, box) => _Cover(release: release, size: box.maxWidth, today: today, corner: 12),
            ),
            const SizedBox(height: 14),
            Text('$when · ${_kindText(context, release)}'.toUpperCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: palette.added)),
            const SizedBox(height: 4),
            Text(release.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15)),
            const SizedBox(height: 4),
            InkWell(
              onTap: () => _openArtist(context, store, release),
              child: Text(
                  '${release.artist} · ${context.t('releases.rank', {'rank': context.number(release.rank)})}',
                  style: TextStyle(fontSize: 14, color: palette.muted)),
            ),
            if (release.singles > 0) ...[
              const SizedBox(height: 2),
              Text(context.t('releases.singles', {'count': context.number(release.singles)}),
                  style: TextStyle(fontSize: 13, color: palette.muted)),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: OpenIn.instance,
                    builder: (context, _) => FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: OpenIn.instance.color, minimumSize: const Size(0, 44)),
                      onPressed: () => openSong(release.artist, release.title),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(context.t(OpenIn.instance.labelKey)),
                    ),
                  ),
                ),
                if (deezerOn) ...[
                  const SizedBox(width: 10),
                  PreviewButton(artist: release.artist, title: release.firstTrack, size: 44),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComingGrid extends StatelessWidget {
  final List<Release> releases;
  final DateTime today;

  const _ComingGrid({required this.releases, required this.today});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final r in releases)
            SizedBox(
              width: width,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openSong(r.artist, r.title),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            _Cover(release: r, size: width - 20, today: today),
                            Text(_daysLeft(context, r, today),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, height: 1.1)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(r.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(r.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: palette.muted)),
                        Text('${context.t('releases.kind.${r.kind}')} · ${context.dateFormat('d MMMM').format(r.day)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: palette.muted)),
                        _WatchButton(release: r),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// A release in the list: its cover, then the title, the artist, the kind and day and how long ago, on lines of
/// their own so none of it is cut
class _Row extends StatelessWidget {
  final Release release;
  final DateTime today;
  final DataStore store;

  const _Row({required this.release, required this.today, required this.store});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final r = release;
    final ago = _ago(context, r, today);
    return InkWell(
      onTap: () => openSong(r.artist, r.title),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Cover(release: r, size: 64, today: today),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25)),
                  const SizedBox(height: 2),
                  GestureDetector(
                    onTap: () => _openArtist(context, store, r),
                    child: Text(r.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.muted)),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(_kindText(context, r),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                      Text(_dateText(context, r, today), style: TextStyle(fontSize: 12, color: palette.muted)),
                    ],
                  ),
                  if (ago != null) Text(ago, style: TextStyle(fontSize: 12, color: palette.muted)),
                  if (r.singles > 0)
                    Text(context.t('releases.singles', {'count': context.number(r.singles)}),
                        style: TextStyle(fontSize: 12, color: palette.muted)),
                  if (r.heard || today.difference(r.day).inDays < _freshDays) ...[
                    const SizedBox(height: 4),
                    r.heard
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check, size: 14, color: palette.added),
                              const SizedBox(width: 4),
                              Text(context.t('releases.heard'), style: TextStyle(fontSize: 12, color: palette.added)),
                            ],
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration:
                                BoxDecoration(color: palette.added, borderRadius: BorderRadius.circular(10)),
                            child: Text(context.t('releases.new'),
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF16181D))),
                          ),
                  ],
                ],
              ),
            ),
            PreviewButton(artist: r.artist, title: r.firstTrack),
          ],
        ),
      ),
    );
  }
}

class _Versions extends StatelessWidget {
  final String title;
  final List<Release> versions;
  final DateTime today;

  const _Versions({required this.title, required this.versions, required this.today});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '$title: ${versions.map((v) => context.t('releases.version', {
                'title': v.title,
                'artist': v.artist,
                'day': _dateText(context, v, today),
              })).join(' · ')}',
          style: TextStyle(fontSize: 13, color: Palette.of(context).muted),
        ),
      );
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool inMonth;
  final List<Release> releases;
  final bool picked;
  final bool today;

  /// Today, to dim the coming ones
  final DateTime now;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.releases,
    required this.picked,
    required this.today,
    required this.now,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final first = releases.firstOrNull;
    return LayoutBuilder(builder: (context, box) {
      return GestureDetector(
        onTap: releases.isEmpty ? null : onTap,
        child: Container(
          decoration: BoxDecoration(
            color: inMonth ? palette.border.withValues(alpha: 0.45) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: picked
                ? Border.all(color: palette.added, width: 2)
                : today
                    ? Border.all(color: palette.muted)
                    : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (first != null)
                _Cover(release: first, size: box.maxWidth, today: now, corner: 0),
              Positioned(
                left: 4,
                top: 2,
                child: Text('${day.day}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: first != null ? Colors.white : (inMonth ? null : palette.muted.withValues(alpha: 0.5)),
                      shadows: first != null ? const [Shadow(blurRadius: 3)] : null,
                    )),
              ),
              if (releases.length > 1)
                Positioned(
                  right: 3,
                  bottom: 1,
                  child: Text('+${releases.length - 1}',
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(blurRadius: 3)])),
                ),
            ],
          ),
        ),
      );
    });
  }
}

/// The picked day's release, large
class _DayRelease extends StatelessWidget {
  final Release release;
  final DateTime today;

  const _DayRelease({required this.release, required this.today});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final r = release;
    final coming = r.day.isAfter(today);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            _Cover(release: r, size: 96, today: today, corner: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_kindText(context, r).toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: palette.muted)),
                  Text(r.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  Text(r.artist, style: TextStyle(fontSize: 13, color: palette.muted)),
                  if (coming) Text(_daysLeft(context, r, today), style: TextStyle(fontSize: 13, color: palette.added)),
                  if (coming) _WatchButton(release: r),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ListenableBuilder(
                        listenable: OpenIn.instance,
                        builder: (context, _) => FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: OpenIn.instance.color,
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 14)),
                          onPressed: () => openSong(r.artist, r.title),
                          child: Text(context.t(OpenIn.instance.labelKey)),
                        ),
                      ),
                      if (!coming) PreviewButton(artist: r.artist, title: r.firstTrack),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
