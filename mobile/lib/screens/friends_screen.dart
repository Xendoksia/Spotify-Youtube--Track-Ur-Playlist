import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/errors.dart';
import '../data/friends.dart';
import '../data/social.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/ad_card.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cards.dart';
import '../widgets/format.dart';
import '../layouts/area.dart';
import '../layouts/layouts.dart';
import 'friend_pages.dart';

/// Friends, as the desktop app's pages/Friends.tsx (canvas "Sosyal · arkadaşlar", layout B chosen 2026-12-06). The
/// first time it is the setup: the name friends see, the username they find you by, checked as it is typed, and the
/// switches of what they may see, all on. The same form opens again from the tab's gear and the account page, with
/// the blocked people. Then the best match, the friends over the cover of what they play now or last, finding and
/// asking people, a friend's page and the compare page (screens/friend_pages.dart).
class FriendsScreen extends StatefulWidget {
  final DataStore store;

  /// The tab is the one shown: the profile is read again
  final bool active;

  const FriendsScreen({super.key, required this.store, required this.active});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _social = Social();
  final _friends = Friends();
  SocialProfile? _profile;
  FriendsOverview? _overview;
  var _loaded = false;
  var _failed = false;
  var _friendsFailed = false;

  /// What friends play changes while the tab is open
  Timer? _ticking;

  @override
  void initState() {
    super.initState();
    _social.cached().then((kept) {
      if (!mounted) return;
      setState(() {
        _profile = kept;
        _loaded = kept != null;
      });
      if (widget.active) _read();
    });
    _ticking = Timer.periodic(const Duration(minutes: 1), (_) {
      if (widget.active && _profile != null) _read();
    });
  }

  @override
  void dispose() {
    _ticking?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(FriendsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _read();
  }

  Future<void> _read() async {
    try {
      final found = await _social.read();
      FriendsOverview? overview;
      var friendsFailed = false;
      if (found != null) {
        try {
          overview = await _friends.overview();
        } catch (_) {
          friendsFailed = true;
        }
      }
      if (mounted) {
        setState(() {
          _profile = found;
          _overview = overview ?? _overview;
          _friendsFailed = friendsFailed && _overview == null;
          _loaded = true;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _failed = _profile == null;
        });
      }
    }
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<SocialProfile>(
      MaterialPageRoute(builder: (_) => LayoutScreen(child: SocialSettingsScreen(profile: _profile))),
    );
    if (saved == null || !mounted) return;
    setState(() => _profile = saved);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('social.saved'))));
  }

  bool get _full {
    final limit = AppScope.read(context).limits.friends;
    return limit != null && (_overview?.taken ?? 0) >= limit;
  }

  Future<void> _add({bool requests = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LayoutScreen(
          child: AddFriendsScreen(
            username: _profile!.username,
            overview: _overview ?? const FriendsOverview([], [], []),
            full: _full,
            requests: requests,
          ),
        ),
      ),
    );
    if (mounted) await _read();
  }

  Future<void> _open(FriendRow friend) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LayoutScreen(child: FriendScreen(id: friend.id, store: widget.store)),
      ),
    );
    if (mounted) await _read();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final requests = _overview?.incoming.length ?? 0;
    return RefreshIndicator(
      onRefresh: _read,
      child: ListView(
        padding: pagePadding(context),
        children: [
          OnGround.builder(builder: (context) => Row(
            children: [
              // Four buttons beside it on a 360 wide phone: the title shrinks rather than breaks
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.t('social.title'),
                    maxLines: 1,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (profile != null) ...[
                if (_overview?.friends case final friends? when friends.isNotEmpty) ...[
                  IconButton.outlined(
                    tooltip: context.t('social.list'),
                    onPressed: () => showFriendsPanel(context, friends, _open),
                    icon: const Icon(Icons.view_list_outlined),
                  ),
                  const SizedBox(width: 4),
                ],
                Badge(
                  isLabelVisible: requests > 0,
                  label: Text('$requests'),
                  child: IconButton.outlined(
                    tooltip: requests > 0
                        ? context.t('social.requests.count', {'count': requests})
                        : context.t('social.requests'),
                    onPressed: () => _add(requests: true),
                    icon: const Icon(Icons.inbox_outlined),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: context.t('social.add'),
                  onPressed: _add,
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                ),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: context.t('social.edit'),
                  onPressed: _edit,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ],
          )),
          const SizedBox(height: 16),
          if (!_loaded)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_failed || _friendsFailed)
            MessageView(
              icon: Icons.cloud_off,
              text: context.t('social.offline'),
              action: context.t('social.retry'),
              onAction: _read,
            )
          else if (profile == null)
            SocialForm(
              first: true,
              onSaved: (saved) {
                setState(() => _profile = saved);
                // A new profile's summaries go at once, so friends see them
                if (widget.store.loaded) _social.pushSnapshots(widget.store.plays, force: true).catchError((_) => 0);
                _read();
              },
            )
          else if ((_overview?.friends ?? const []).isEmpty)
            _Empty(profile: profile, onAdd: _add)
          else
            FriendsHome(profile: profile, overview: _overview!, open: _open),
        ],
      ),
    );
  }
}

/// The tab (layout B): the best match, the friends over the cover of what they play now or last, and the limit
class FriendsHome extends StatelessWidget {
  final SocialProfile profile;
  final FriendsOverview overview;
  final ValueChanged<FriendRow> open;

  const FriendsHome({super.key, required this.profile, required this.overview, required this.open});

  @override
  Widget build(BuildContext context) {
    final best = overview.best;
    final limit = AppScope.of(context).limits.friends;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (best != null) _BestCard(profile: profile, best: best, onTap: () => open(best)),
        const SizedBox(height: 18),
        groundLabel(context.t('social.friends_heading')),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final friend in overview.friends)
                  SizedBox(
                    width: width,
                    height: 196,
                    child: _FriendTile(friend: friend, onTap: () => open(friend)),
                  ),
              ],
            );
          },
        ),
        if (limit != null) ...[
          const SizedBox(height: 12),
          OnGround.builder(
            builder: (context) => Text(
              context.t('social.limit', {'count': context.number(overview.taken), 'limit': context.number(limit)}),
              textAlign: TextAlign.center,
              style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
            ),
          ),
        ],
        // The free plan's ad, under the friends
        if (AppScope.of(context).limits.ads) const AdCard(slot: 'friends', gap: SizedBox(height: 18)),
        if (overview.board.length > 1) ...[
          const SizedBox(height: 18),
          groundLabel(context.t(overview.lastWeek ? 'social.board.last_week' : 'social.board.title')),
          const SizedBox(height: 10),
          Podium(board: overview.board),
        ],
        if (overview.weekTop case final top?) ...[
          const SizedBox(height: 12),
          WeekCards(top: top, lastWeek: overview.lastWeek),
        ],
        if (overview.reactions.isNotEmpty) ...[
          const SizedBox(height: 18),
          groundLabel(context.t('social.reactions.title')),
          const SizedBox(height: 10),
          ReactionStrip(
            reactions: overview.reactions,
            names: overview.names,
            open: (id) {
              // A reaction from someone no longer a friend opens nothing
              for (final friend in overview.friends) {
                if (friend.id == id) return open(friend);
              }
            },
          ),
        ],
      ],
    );
  }
}

/// The friend with the highest score: both faces, the score and the shared artists that make it
class _BestCard extends StatelessWidget {
  final SocialProfile profile;
  final FriendRow best;
  final VoidCallback onTap;

  const _BestCard({required this.profile, required this.best, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final accent = palette.chart;
    final surface = theme.colorScheme.surface;
    final names = best.topShared.take(2).toList();
    final shown = best.topShared.take(4).toList();
    final more = best.shared - shown.length;
    final me = Person(id: '', username: profile.username, displayName: profile.displayName);
    // In a layout the layout's own card, as the desktop app's layouts dress its friend-best
    final dressed = LayoutArea.of(context) != classicLayout;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: dressed
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Color.lerp(palette.border, accent, 0.4)!),
            ),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: dressed ? null : BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(surface, accent, 0.14)!, Color.lerp(surface, const Color(0xFF8A5CD6), 0.12)!],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t('social.best.title').toUpperCase(),
                style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 96,
                    height: 56,
                    child: Stack(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: surface, width: 3),
                          ),
                          child: Text(
                            me.initial,
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Positioned(
                          left: 40,
                          child: FriendFace(person: best, size: 56, border: surface),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${best.score}',
                                style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, height: 1),
                              ),
                              TextSpan(
                                text: '/100',
                                style: TextStyle(fontSize: 16, color: palette.muted),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          context.t('social.compare.title', {'name': best.displayName}),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (names.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '${context.t('social.best.reason', {'artists': names.join(context.t('social.and'))})}, '
                  '${context.t('social.best.shared', {'count': context.number(best.shared)})}',
                  style: TextStyle(color: palette.muted, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final name in shown)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ArtworkImage.artist(artist: name, size: 36),
                      ),
                    if (more > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text('+$more', style: const TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A friend over the cover of what they play now (live) or played last, with the score
class _FriendTile extends StatelessWidget {
  final FriendRow friend;
  final VoidCallback onTap;

  const _FriendTile({required this.friend, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final song = friend.song;
    final when = friend.live
        ? '● ${context.t('social.live')}'
        : friend.playedAt == null || song == null
        ? ''
        : context.ago(friend.playedAt!);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              if (song != null)
                ArtworkImage.cover(
                  artist: song.artist,
                  album: song.album,
                  name: song.name,
                  size: math.max(box.maxWidth, box.maxHeight),
                  corner: 0,
                  opacity: friend.live ? 0.9 : 0.45,
                ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.3, 1],
                      colors: [Color(0x0D000000), Color(0xD9000000)],
                    ),
                  ),
                ),
              ),
              Positioned(left: 10, top: 10, child: FriendFace(person: friend, size: 36)),
              if (friend.score != null)
                Positioned(
                  right: 10,
                  top: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(13)),
                    child: Text(
                      '${friend.score}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    if (when.isNotEmpty)
                      Text(
                        when,
                        style: TextStyle(
                          color: friend.live ? palette.added : Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (song != null)
                      Text(
                        '${song.name} · ${song.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Before any friend: the faces, the username to give friends and the way to add one
class _Empty extends StatelessWidget {
  final SocialProfile profile;
  final VoidCallback onAdd;

  const _Empty({required this.profile, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          SocialFaces(initial: profile.displayName),
          const SizedBox(height: 14),
          Text(
            context.t('social.empty.title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('social.empty.lead', {'username': profile.username}),
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.of(context).muted),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.person_add_alt_1),
            label: Text(context.t('social.add')),
          ),
        ],
      ),
    );
  }
}

/// The user's face with two friends' beside it
class SocialFaces extends StatelessWidget {
  final String initial;

  const SocialFaces({super.key, required this.initial});

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    Widget face(Color color, String letter, double left) => Positioned(
      left: left,
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: background, width: 3),
        ),
        child: Text(
          letter,
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return SizedBox(
      width: 128,
      height: 52,
      child: Stack(
        children: [
          face(const Color(0xFF4F8A5B), '', 76),
          face(const Color(0xFFC0587E), '', 38),
          face(
            Theme.of(context).colorScheme.primary,
            initial.isEmpty ? '?' : initial.characters.first.toUpperCase(),
            0,
          ),
        ],
      ),
    );
  }
}

/// The profile and what friends see, from the tab's gear and the account page
class SocialSettingsScreen extends StatefulWidget {
  /// The profile as known, null to read it here
  final SocialProfile? profile;

  const SocialSettingsScreen({super.key, this.profile});

  @override
  State<SocialSettingsScreen> createState() => _SocialSettingsScreenState();
}

class _SocialSettingsScreenState extends State<SocialSettingsScreen> {
  final _social = Social();
  late SocialProfile? _profile = widget.profile;
  late var _loaded = widget.profile != null;

  @override
  void initState() {
    super.initState();
    if (_loaded) return;
    _social.cached().then((kept) async {
      if (mounted && kept != null) {
        setState(() {
          _profile = kept;
          _loaded = true;
        });
      }
      final found = await _social.read().catchError((_) => kept);
      if (mounted) {
        setState(() {
          _profile = found;
          _loaded = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('social.settings'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                SocialForm(
                  key: ValueKey(_profile?.username),
                  saved: _profile,
                  first: _profile == null,
                  onSaved: (saved) => Navigator.of(context).pop(saved),
                ),
                if (_profile != null) const BlockedCard(),
              ],
            ),
    );
  }
}

/// The name friends see, the username, checked as it is typed, and the switches of what friends see
/// Each privacy switch's icon, as the desktop app's SWITCH_ICONS
const _switchIcons = {
  'share_now': Icons.music_note_outlined,
  'share_recent': Icons.history,
  'share_stats': Icons.bar_chart,
  'share_board': Icons.star_outline,
  'discoverable': Icons.search,
};

class SocialForm extends StatefulWidget {
  final SocialProfile? saved;
  final bool first;
  final ValueChanged<SocialProfile> onSaved;

  /// The account's name the first values are made of, the logged-in user's when not given
  final String? accountName;
  final Social? social;

  const SocialForm({super.key, this.saved, required this.first, required this.onSaved, this.accountName, this.social});

  @override
  State<SocialForm> createState() => _SocialFormState();
}

class _SocialFormState extends State<SocialForm> {
  static const _checkDelay = Duration(milliseconds: 400);

  late final _social = widget.social ?? Social();
  late final _shown = TextEditingController();
  late final _name = TextEditingController();
  late final Map<String, bool> _switches = {for (final key in socialSwitches) key: widget.saved?.switches[key] ?? true};
  Timer? _waiting;

  /// The username's state: null while it is checked, else whether it is free, with the reason when it is not
  bool? _free;
  String? _problem;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final saved = widget.saved;
    final full = widget.accountName ?? accountName();
    _shown.text = saved?.displayName ?? (full.isEmpty ? '' : full.split(' ').first);
    _name.text = saved?.username ?? suggestUsername(full);
    _check(_name.text);
  }

  @override
  void dispose() {
    _waiting?.cancel();
    _shown.dispose();
    _name.dispose();
    super.dispose();
  }

  void _check(String typed) {
    _waiting?.cancel();
    final name = cleanUsername(typed);
    if (name.isEmpty) {
      return setState(() {
        _free = null;
        _problem = null;
      });
    }
    if (name == widget.saved?.username) {
      return setState(() {
        _free = true;
        _problem = null;
      });
    }
    final problem = usernameProblem(name);
    if (problem != null) {
      return setState(() {
        _free = false;
        _problem = 'social.username.$problem';
      });
    }
    setState(() {
      _free = null;
      _problem = null;
    });
    _waiting = Timer(_checkDelay, () async {
      final free = await _social.free(name).then<bool?>((free) => free, onError: (_) => null);
      if (!mounted || cleanUsername(_name.text) != name) return;
      setState(() {
        _free = free;
        _problem = free == false ? 'social.username.taken' : null;
      });
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await _social.save(
        SocialProfile(
          username: cleanUsername(_name.text),
          displayName: _shown.text.trim(),
          switches: Map.of(_switches),
        ),
      );
      widget.onSaved(saved);
    } on UsernameTaken {
      if (mounted) {
        setState(() {
          _free = false;
          _problem = 'social.username.taken';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = context.t('social.save_failed', {'error': context.reason(error)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final empty = _name.text.trim().isEmpty;
    final status = empty
        ? context.t('social.username.rules')
        : _problem != null
        ? context.t(_problem!)
        : _free == true
        ? context.t(cleanUsername(_name.text) == widget.saved?.username ? 'social.username.yours' : 'social.username.free')
        : _free == null
        ? context.t('social.username.checking')
        : context.t('social.username.rules');
    final ready = !_busy && _free == true && _shown.text.trim().isNotEmpty && !empty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The profile's part lies on the page's ground, the switches in a card
        OnGround.builder(builder: (context) {
          final theme = Theme.of(context);
          final palette = Palette.of(context);
          final statusColor = _free == true
              ? palette.added
              : _free == false
              ? palette.removed
              : palette.muted;
          final heading = TextStyle(color: palette.muted, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.first) ...[
                Center(child: SocialFaces(initial: _shown.text.trim())),
                const SizedBox(height: 12),
                Text(
                  context.t('social.intro.title'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  context.t('social.intro.lead'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.muted),
                ),
                const SizedBox(height: 20),
              ],
              Text(context.t('social.profile.title').toUpperCase(), style: heading),
              const SizedBox(height: 8),
              // As friends see the user, changing as it is typed (the desktop app's social-preview)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                      child: Text(
                        _shown.text.trim().isEmpty ? '?' : _shown.text.trim().characters.first.toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _shown.text.trim().isEmpty ? context.t('social.display_name') : _shown.text.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '@${empty ? '…' : _name.text.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(context.t('social.profile.preview'), style: TextStyle(color: palette.muted, fontSize: 12)),
              const SizedBox(height: 16),
              TextField(
                controller: _shown,
                maxLength: displayNameLength,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: context.t('social.display_name'), counterText: ''),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                maxLength: 21,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: context.t('social.username'),
                  prefixText: '@',
                  counterText: '',
                  suffixIcon: _free == true ? Icon(Icons.check_circle, color: palette.added) : null,
                  helperText: status,
                  helperMaxLines: 2,
                  helperStyle: TextStyle(color: statusColor),
                  enabledBorder: _free == null ? null : OutlineInputBorder(borderSide: BorderSide(color: statusColor)),
                ),
                onChanged: _check,
              ),
              const SizedBox(height: 22),
              Text(context.t('social.sees').toUpperCase(), style: heading),
              const SizedBox(height: 8),
            ],
          );
        }),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (index, key) in socialSwitches.indexed)
                Container(
                  decoration: index == 0
                      ? null
                      : BoxDecoration(
                          border: Border(top: BorderSide(color: palette.border.withValues(alpha: 0.6), width: 0.5)),
                        ),
                  child: SwitchListTile(
                    value: _switches[key]!,
                    onChanged: (on) => setState(() => _switches[key] = on),
                    // What each one shares at a glance, lit when it is on
                    secondary: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: _switches[key]!
                            ? palette.added.withValues(alpha: 0.16)
                            : theme.colorScheme.surfaceContainerHighest,
                      ),
                      child: Icon(
                        _switchIcons[key] ?? Icons.tune,
                        size: 18,
                        color: _switches[key]! ? palette.added : palette.muted,
                      ),
                    ),
                    title: Text(context.t('social.$key'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      context.t('social.$key.detail'),
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OnGround.builder(builder: (context) {
          final palette = Palette.of(context);
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 20, color: palette.added),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.t('social.privacy_note'),
                    style: TextStyle(color: palette.muted, fontSize: 12, height: 1.45),
                  ),
                ),
              ],
            ),
          );
        }),
        if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: palette.removed))],
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: ready ? _save : null,
          child: Text(context.t(widget.first ? 'social.start' : 'social.save')),
        ),
      ],
    );
  }
}
