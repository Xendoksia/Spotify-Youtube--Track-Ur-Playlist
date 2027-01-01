import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/errors.dart';
import '../data/health.dart';
import '../data/billing.dart';
import '../data/history_import.dart';
import '../data/membership.dart';
import '../data/music_apps.dart';
import '../data/now_playing.dart';
import '../data/ads.dart';
import '../data/open_in.dart';
import '../data/plan.dart';
import '../data/stats.dart';
import '../l10n/strings.dart';
import '../layouts/layouts.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import 'discover_screen.dart' show HiddenScreen;
import '../widgets/cards.dart';
import '../widgets/premium.dart';
import '../widgets/format.dart';
import '../widgets/open_in_choice.dart';
import '../layouts/area.dart';
import 'account_data_screen.dart';
import 'photo_credits_screen.dart';
import 'friends_screen.dart';
import 'play_menu.dart';
import 'recording_setup_screen.dart';

/// The profile, as the desktop app's account page (pages/Account.tsx, canvas "profil sayfası" B): who listens and how
/// much, the membership with its days left and its stops, the devices with their share of the plays, and the
/// account's links, each opening what it holds (appearance, syncing, recording on this phone, Spotify history)
class AccountScreen extends StatelessWidget {
  final DataStore store;
  final NowPlaying nowPlaying;

  const AccountScreen({super.key, required this.store, required this.nowPlaying});

  /// One of the account's links opens what it holds in a sheet from below
  void _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final palette = Palette.of(context);
    const gap = SizedBox(height: 14);
    return ListenableBuilder(
      listenable: Listenable.merge([store, nowPlaying]),
      builder: (context, _) => ListView(
        padding: pagePadding(context),
        children: [
          _ProfileCard(store: store, premium: controller.premium),
          gap,
          controller.premium
              ? _MembershipCard(view: membershipView(controller.membership, DateTime.now()))
              : PlanCard(premium: controller.premium),
          gap,
          _DevicesCard(store: store, nowPlaying: nowPlaying, ownId: controller.deviceId),
          gap,
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _Link(
                  first: true,
                  title: context.t('profile.appearance'),
                  value: '${languages[controller.language]}, ${context.t('theme.${controller.theme}').toLowerCase()}',
                  onTap: () => _sheet(context, const _AppearanceCard()),
                ),
                _Link(
                  title: context.t('account.layout'),
                  value: context.t('layout.${controller.shownLayout}'),
                  onTap: () => _sheet(context, const _LayoutCard()),
                ),
                // Where songs open from Discover and the feed, on this phone only
                ListenableBuilder(
                  listenable: OpenIn.instance,
                  builder: (context, _) => _Link(
                    title: context.t('settings.open_in'),
                    value: context.t('service.${OpenIn.instance.service}'),
                    onTap: () => _sheet(
                      context,
                      SectionCard(
                        title: context.t('settings.open_in'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const OpenInOptions(),
                            Text(context.t('settings.open_in_note'),
                                style: TextStyle(color: Palette.of(context).muted, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Where Google's consent form applies, the way to change the answer given to it
                ListenableBuilder(
                  listenable: Ads.instance,
                  builder: (context, _) => Ads.instance.privacyOptions
                      ? _Link(title: context.t('ads.privacy'), onTap: Ads.instance.showPrivacyOptions)
                      : const SizedBox.shrink(),
                ),
                _Link(
                  title: context.t('social.settings'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(child: SocialSettingsScreen()))),
                ),
                _Link(title: context.t('profile.check'), onTap: () => _sheet(context, SyncCard(store: store))),
                _Link(
                  title: context.t('profile.recording'),
                  value: nowPlaying.hasAccess ? context.t('phone.allowed') : null,
                  valueColor: palette.added,
                  onTap: () => _sheet(context, _RecordingCard(nowPlaying: nowPlaying)),
                ),
                _Link(title: context.t('profile.import'), onTap: () => _sheet(context, _ImportCard(store: store))),
                _Link(
                  title: context.t('trust.ignored_title'),
                  value: controller.ignored.isEmpty ? null : '${controller.ignored.length}',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(ground: true, child: IgnoredScreen()))),
                ),
                _Link(
                  title: context.t('discover.hidden_title'),
                  value: controller.hidden.isEmpty ? null : '${controller.hidden.length}',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(ground: true, child: HiddenScreen()))),
                ),
                _Link(
                  title: context.t('data.title'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(child: AccountDataScreen()))),
                ),
                _Link(
                  title: context.t('credits.title'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(
                        builder: (_) => LayoutScreen(ground: true, child: PhotoCreditsScreen(store: store)),
                      )),
                ),
                _Link(
                  title: context.t('account.logout'),
                  color: palette.removed,
                  onTap: () => controller.repository.logOut(),
                  arrow: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the account's links: what it is, what it holds now, and an arrow
class _Link extends StatelessWidget {
  final String title;
  final String? value;
  final Color? valueColor;
  final Color? color;
  final VoidCallback onTap;
  final bool arrow;

  /// The card's first row, with no line over it
  final bool first;

  const _Link({
    required this.title,
    this.value,
    this.valueColor,
    this.color,
    required this.onTap,
    this.arrow = true,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: first
            ? null
            : BoxDecoration(border: Border(top: BorderSide(color: palette.border.withValues(alpha: 0.6), width: 0.5))),
        // The title takes the room the value leaves, so every value and arrow ends at the right edge
        child: Row(
          children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color))),
            if (value != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: valueColor ?? palette.muted, fontSize: 13)),
              ),
            ],
            if (arrow) ...[const SizedBox(width: 6), Icon(Icons.chevron_right, color: palette.muted, size: 20)],
          ],
        ),
      ),
    );
  }
}

/// Who listens: the picture in a Premium ring, the name, since when, the most played artists and the numbers
class _ProfileCard extends StatelessWidget {
  final DataStore store;
  final bool premium;

  const _ProfileCard({required this.store, required this.premium});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final user = Supabase.instance.client.auth.currentUser!;
    final metadata = user.userMetadata ?? {};
    final name = (metadata['full_name'] ?? metadata['name'] ?? '') as String;
    final avatar = (metadata['avatar_url'] ?? metadata['picture']) as String?;
    final summary = Summary.of(store.plays);
    final top = topArtists(store.plays, limit: 3);
    final card = Theme.of(context).cardColor;
    Widget number(int value, String label) => Expanded(
          child: Column(
            children: [
              Text(context.number(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(context.t(label), style: TextStyle(color: palette.muted, fontSize: 11)),
            ],
          ),
        );
    // In a layout the layout's own card, as the desktop app's layouts dress its profile-hero
    final dressed = LayoutArea.of(context) != classicLayout;
    final profile = Container(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      decoration: dressed ? null : BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
        gradient: RadialGradient(
          center: const Alignment(-0.6, -1),
          radius: 1.2,
          colors: [Color.alphaBlend(palette.added.withValues(alpha: 0.16), card), card],
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: premium ? palette.added : palette.border, width: 3),
            ),
            child: CircleAvatar(
              radius: 44,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null
                  ? Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(fontSize: 32))
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          if (name.isNotEmpty)
            Text(name,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            context.t('profile.since', {'date': context.dateFormat('d MMMM y').format(DateTime.parse(user.createdAt).toLocal())}),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
          if (premium) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: palette.added.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(context.t('profile.premium'),
                  style: TextStyle(color: palette.added, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 14),
          Row(
            children: [
              number(summary.plays, 'profile.stat.plays'),
              number(summary.tracks, 'profile.stat.tracks'),
              number(summary.artists, 'profile.stat.artists'),
              number(summary.minutes ~/ 60, 'profile.stat.hours'),
            ],
          ),
          if (top.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: 12),
            Text(context.t('profile.top_artists'), style: TextStyle(color: palette.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final artist in top)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(artist.title, style: const TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    return dressed ? Card(child: profile) : profile;
  }
}

/// The membership: the days left in a ring beside its kind and who pays, its stops along a line, and the ways to
/// manage it and change the plan
class _MembershipCard extends StatelessWidget {
  final MembershipView view;

  const _MembershipCard({required this.view});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final left = view.left;
    String stopLabel(StopKind kind) => context.t(switch (kind) {
          StopKind.since => 'profile.stop.since',
          StopKind.trial => 'profile.stop.trial',
          StopKind.renew => 'profile.stop.renew',
          StopKind.until => 'profile.stop.until',
        });
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox.square(
                  dimension: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: view.share,
                        strokeWidth: 9,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        color: palette.added,
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(left == null ? '∞' : context.number(left),
                                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1)),
                            Text(context.t(left == null ? 'profile.forever_short' : 'profile.days_left'),
                                style: TextStyle(color: palette.muted, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('profile.membership'), style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(context.t(view.period == null ? 'profile.period.premium' : 'profile.period.${view.period}'),
                          style: TextStyle(color: palette.added, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        view.store == null ? context.t('profile.given') : context.t('profile.paid_with', {'store': view.store!}),
                        style: TextStyle(color: palette.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, box) {
                final half = box.maxWidth / view.stops.length / 2;
                return Stack(
                  children: [
                    Positioned(left: half, right: half, top: 6, child: Container(height: 2, color: palette.border)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final stop in view.stops)
                          Expanded(
                            child: Column(
                              children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: stop.done ? palette.added : Theme.of(context).cardColor,
                                    border: stop.done ? null : Border.all(color: palette.muted, width: 2),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(stopLabel(stop.kind), style: TextStyle(color: palette.muted, fontSize: 12)),
                                Text(
                                  stop.date == null
                                      ? context.t('profile.forever')
                                      : context.dateFormat('d MMM y').format(stop.date!),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () async => launchUrl(
                      await Billing.instance.manageUrl(AppScope.read(context).membership?['source'] as String?),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text(context.t('profile.manage'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => openPremium(),
                    child: Text(context.t('profile.change'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A device that recorded plays: its name, whether it is a phone, how many plays and the last one
typedef _Device = ({String id, String name, bool phone, int plays, DateTime last});

/// The devices with their share of the plays: this phone (recording or waiting for access) and the others with
/// their last play
class _DevicesCard extends StatelessWidget {
  final DataStore store;
  final NowPlaying nowPlaying;
  final String? ownId;

  const _DevicesCard({required this.store, required this.nowPlaying, required this.ownId});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final found = <String, _Device>{};
    final names = <String, String>{};
    for (final play in store.plays) {
      if (play.source == NowPlaying.source && (play.deviceName?.isNotEmpty ?? false)) {
        names[play.deviceId] = play.deviceName!;
      }
    }
    // A phone with the same name is the same phone: the app installed again (or renamed) makes a new device id
    final ownName = names[ownId];
    String sameAs(String id) =>
        names[id] != null && names[id] == ownName ? ownId! : names.entries.firstWhere(
          (entry) => entry.value == names[id], orElse: () => MapEntry(id, '')).key;
    for (final play in store.plays) {
      final id = sameAs(play.deviceId);
      final before = found[id];
      found[id] = (
        id: id,
        name: (play.deviceName?.isNotEmpty ?? false) ? play.deviceName! : (before?.name ?? ''),
        phone: (before?.phone ?? false) || play.source == NowPlaying.source,
        plays: (before?.plays ?? 0) + 1,
        last: before == null || play.playedAt.isAfter(before.last) ? play.playedAt : before.last,
      );
    }
    final devices = found.values.toList()..sort((a, b) => b.plays.compareTo(a.plays));
    // Each device's plays, the not counted too, for its recording health (data/health.dart)
    final times = <String, List<DateTime>>{};
    for (final play in store.allPlays) {
      times.putIfAbsent(sameAs(play.deviceId), () => []).add(play.playedAt);
    }
    final now = DateTime.now();
    final health = {for (final device in devices) device.id: recordingHealth(times[device.id] ?? const [], now)};
    // This phone blue, another phone green and a computer purple, as the desktop app's devices
    final computer = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF9B6FE8) : const Color(0xFF8A5CD6);
    Color colorOf(_Device device) =>
        device.id == ownId ? Theme.of(context).colorScheme.primary : device.phone ? palette.added : computer;
    return SectionCard(
      title: context.t('profile.devices'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (devices.isNotEmpty)
            SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final (index, device) in devices.indexed)
                    Expanded(
                      flex: device.plays,
                      child: Container(
                        margin: EdgeInsets.only(left: index == 0 ? 0 : 3),
                        decoration: BoxDecoration(color: colorOf(device), borderRadius: BorderRadius.circular(999)),
                      ),
                    ),
                ],
              ),
            ),
          for (final device in devices) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colorOf(device).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(device.phone ? Icons.smartphone : Icons.laptop, color: colorOf(device), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.id == ownId
                              ? context.t('profile.device.this_phone')
                              : device.name.isEmpty
                                  ? context.t(device.phone ? 'profile.device.phone' : 'profile.device.computer')
                                  : device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          device.id == ownId
                              ? context.t(nowPlaying.hasAccess ? 'profile.device.recording' : 'profile.device.no_access')
                              : context.t('profile.device.last', {'time': context.dateFormat('d MMM HH:mm').format(device.last)}),
                          style: TextStyle(
                            color: device.id == ownId && !nowPlaying.hasAccess ? palette.removed : palette.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Week(week: health[device.id]!.week),
                  const SizedBox(width: 10),
                  Text(context.t('profile.device.plays', {'count': context.number(device.plays)}),
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
            if (health[device.id]!.quiet)
              _QuietNote(
                id: device.id,
                text: '${context.t('profile.health.quiet')} ${context.t(device.id == ownId ? 'profile.health.this_phone' : device.phone ? 'profile.health.phone' : 'profile.health.computer')}',
                openSetup: device.id == ownId ? () => _openSetup(context) : null,
              ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _openSetup(context),
              icon: const Icon(Icons.tune, size: 18),
              label: Text(context.t('setup.entry')),
            ),
          ),
        ],
      ),
    );
  }

  void _openSetup(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LayoutScreen(
          ground: true,
          child: RecordingSetupScreen(store: store, nowPlaying: nowPlaying, ownId: ownId),
        ),
      ));
}

/// A device's plays on each of the last seven days, oldest first, as small bars, as the desktop app's DeviceWeek
class _Week extends StatelessWidget {
  final List<int> week;

  const _Week({required this.week});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final most = week.fold(1, (a, b) => b > a ? b : a);
    return Semantics(
      label: context.t('profile.health.week'),
      child: SizedBox(
        height: 18,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (day, count) in week.indexed)
              Container(
                width: 5,
                height: count == 0 ? 3 : 4 + 14 * count / most,
                margin: EdgeInsets.only(left: day == 0 ? 0 : 3),
                decoration: BoxDecoration(
                  color: count == 0 ? palette.border : palette.chart,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A device that went quiet: what to look at, this phone's Recording settings a tap away, and "I did not listen"
/// to put it away for a week (kept on the phone), as the desktop app's QuietNote
class _QuietNote extends StatefulWidget {
  final String id;
  final String text;
  final VoidCallback? openSetup;

  const _QuietNote({required this.id, required this.text, this.openSetup});

  @override
  State<_QuietNote> createState() => _QuietNoteState();
}

class _QuietNoteState extends State<_QuietNote> {
  String get _setting => 'HEALTH_SNOOZED_${widget.id}';
  var _hidden = true;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      final until = DateTime.tryParse(prefs.getString(_setting) ?? '');
      if (mounted) setState(() => _hidden = until != null && until.isAfter(DateTime.now()));
    }, onError: (_) {
      if (mounted) setState(() => _hidden = false);
    });
  }

  Future<void> _snooze() async {
    setState(() => _hidden = true);
    try {
      await (await SharedPreferences.getInstance())
          .setString(_setting, DateTime.now().add(const Duration(days: healthSnoozeDays)).toIso8601String());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final palette = Palette.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8, left: 48),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
      decoration: BoxDecoration(
        color: palette.unplayable.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.unplayable.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(widget.text, style: const TextStyle(fontSize: 13)),
          ),
          Wrap(
            spacing: 4,
            children: [
              if (widget.openSetup != null)
                TextButton(onPressed: widget.openSetup, child: Text(context.t('profile.health.open'))),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: palette.muted),
                onPressed: _snooze,
                child: Text(context.t('profile.health.snooze')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The language and theme, the same on all devices
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return SectionCard(
      title: context.t('account.appearance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Choice(
            label: context.t('account.language'),
            value: controller.language,
            options: languages,
            onChanged: (language) => controller.choose(language: language),
          ),
          _Choice(
            label: context.t('account.theme'),
            value: controller.theme,
            options: {for (final key in themes.keys) key: context.t('theme.$key')},
            onChanged: (theme) => controller.choose(theme: theme),
          ),
          const SizedBox(height: 4),
          Text(context.t('account.synced_note'), style: TextStyle(color: Palette.of(context).muted, fontSize: 13)),
        ],
      ),
    );
  }
}

/// The statistics' layouts as small pictures of the statistics, each with its name (layouts/layouts.dart). A Premium
/// one opens the offer on the free plan, one not built yet waits as coming soon. The same on all devices.
class _LayoutCard extends StatelessWidget {
  const _LayoutCard();

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final palette = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    return SectionCard(
      title: context.t('account.layout'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('account.layout_note'), style: TextStyle(color: palette.muted, fontSize: 13)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: 240 / 374 * 0.86,
            children: [
              for (final id in layoutIds)
                _LayoutPick(
                  id: id,
                  dark: dark,
                  selected: id == controller.shownLayout,
                  ready: readyLayouts.contains(id),
                  locked: id != classicLayout && !controller.limits.layouts,
                  accent: accent,
                  onTap: () {
                    if (id != classicLayout && !controller.limits.layouts) {
                      Navigator.of(context).pop();
                      openPremium('layouts');
                    } else {
                      controller.chooseLayout(id);
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LayoutPick extends StatelessWidget {
  final String id;
  final bool dark;
  final bool selected;
  final bool ready;
  final bool locked;
  final Color accent;
  final VoidCallback onTap;

  const _LayoutPick({
    required this.id,
    required this.dark,
    required this.selected,
    required this.ready,
    required this.locked,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final name = context.t('layout.$id');
    final soon = context.t('layout.soon');
    return Semantics(
      button: true,
      selected: selected,
      enabled: ready,
      label: ready ? name : '$name, $soon',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: ready ? onTap : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: selected ? accent : palette.border, width: selected ? 3 : 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Opacity(
                      opacity: ready ? 1 : 0.5,
                      child: Image.asset(layoutPreview(id, dark), fit: BoxFit.cover, cacheWidth: 240),
                    ),
                  ),
                  if (!ready)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(soon,
                            style: TextStyle(color: palette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Flexible(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
                if (locked && ready) ...[
                  const SizedBox(width: 3),
                  Icon(Icons.lock, size: 12, color: palette.muted),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Recording the songs played on this phone: what it does, and the way to the notification access
class _RecordingCard extends StatelessWidget {
  final NowPlaying nowPlaying;

  const _RecordingCard({required this.nowPlaying});

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    return ListenableBuilder(
      listenable: nowPlaying,
      builder: (context, _) => SectionCard(
        title: context.t('phone.title'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('phone.lead'), style: TextStyle(color: muted, fontSize: 13)),
            if (nowPlaying.hasAccess) ...[
              const SizedBox(height: 6),
              Text(context.t('phone.battery'), style: TextStyle(color: muted, fontSize: 13)),
            ],
            const SizedBox(height: 8),
            nowPlaying.hasAccess
                ? TextButton.icon(
                    onPressed: nowPlaying.openSettings,
                    icon: Icon(Icons.check_circle, color: Palette.of(context).added),
                    label: Text(context.t('phone.allowed')),
                  )
                : FilledButton.icon(
                    onPressed: nowPlaying.openSettings,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: Text(context.t('phone.allow')),
                  ),
            const SizedBox(height: 12),
            Text(context.t('apps.title'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(context.t('apps.lead'), style: TextStyle(color: muted, fontSize: 13)),
            const _RecordedApps(),
          ],
        ),
      ),
    );
  }
}

/// A switch for each music app, on unless the user turned it off (data/music_apps.dart, read by MusicApps.kt)
class _RecordedApps extends StatefulWidget {
  const _RecordedApps();

  @override
  State<_RecordedApps> createState() => _RecordedAppsState();
}

class _RecordedAppsState extends State<_RecordedApps> {
  Set<String>? _on;

  @override
  void initState() {
    super.initState();
    recordedApps().then((apps) {
      if (mounted) setState(() => _on = apps);
    });
  }

  @override
  Widget build(BuildContext context) {
    final on = _on;
    if (on == null) return const SizedBox(height: 8);
    return Column(
      children: [
        for (final MapEntry(key: id, value: name) in musicApps.entries)
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            value: on.contains(id),
            onChanged: (value) async {
              setState(() => value ? on.add(id) : on.remove(id));
              await setRecorded(id, value);
            },
          ),
      ],
    );
  }
}

/// Spotify's extended streaming history brought in (data/history_import.dart): where to ask for it, the file, and
/// what came in, as the desktop app's settings card
class _ImportCard extends StatefulWidget {
  final DataStore store;

  const _ImportCard({required this.store});

  @override
  State<_ImportCard> createState() => _ImportCardState();
}

class _ImportCardState extends State<_ImportCard> {
  /// What is happening now (reading, sending), null when idle
  String? _working;
  String? _message;
  String? _detail;

  Future<void> _choose() async {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['zip', 'json']);
    final files = [for (final file in picked) (file.name, await file.readAsBytes())];
    if (files.isEmpty || !mounted) return;
    setState(() {
      _working = context.t('import.reading');
      _message = _detail = null;
    });
    final existing = [for (final play in widget.store.plays) (play.trackKey, play.playedAt)];
    // Off the screen's thread: years of history are a long read
    final plan = await Isolate.run(() => newPlays(historyPlays(files), existing));
    if (!mounted) return;
    String month(String at) => context.dateFormat('MMMM y').format(DateTime.parse(at).toLocal());
    try {
      if (plan.fresh.isNotEmpty) {
        final count = context.number(plan.fresh.length);
        await widget.store.repository.importPlays(plan.fresh, (sent) {
          if (!mounted) return;
          setState(() => _working = context.t('import.sending', {'sent': context.number(sent), 'count': count}));
        });
        await widget.store.refresh();
      }
      if (!mounted) return;
      setState(() {
        _message = plan.found == 0
            ? context.t('import.empty')
            : plan.fresh.isEmpty
            ? context.t('import.none')
            : context.t('import.done', {
                'count': context.number(plan.fresh.length),
                'first': month(plan.fresh.first.playedAt),
                'last': month(plan.fresh.last.playedAt),
              });
        _detail = plan.fresh.isNotEmpty && plan.known > 0
            ? context.t('import.known', {'count': context.number(plan.known)})
            : null;
      });
    } catch (error) {
      if (mounted) setState(() => _message = context.t('import.failed', {'error': context.reason(error)}));
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    return SectionCard(
      title: context.t('import.title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('import.note'), style: TextStyle(color: muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (!AppScope.of(context).limits.importHistory)
            PremiumLock(text: context.t('import.locked'), feature: 'import')
          else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('https://www.spotify.com/account/privacy/'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(context.t('import.ask'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _working == null ? _choose : null,
                    icon: _working == null
                        ? const Icon(Icons.file_open_outlined, size: 18)
                        : const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    label: Text(context.t('import.choose'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
            if (_working ?? _message case final text?) ...[
              const SizedBox(height: 10),
              Text(text, style: TextStyle(fontWeight: _working == null ? FontWeight.w600 : null)),
            ],
            if (_working == null && _detail != null) ...[Text(_detail!, style: TextStyle(color: muted, fontSize: 13))],
          ],
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  const _Choice({required this.label, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        DropdownButton<String>(
          value: value,
          underline: const SizedBox.shrink(),
          items: [
            for (final MapEntry(:key, value: text) in options.entries) DropdownMenuItem(value: key, child: Text(text)),
          ],
          onChanged: (chosen) {
            if (chosen != null) onChanged(chosen);
          },
        ),
      ],
    );
  }
}

/// How the phone and the cloud stand: the plays in the cloud (and those two devices recorded together, counted
/// once), what this phone still has to send and when the plays were last loaded, with a button to send and load now
class SyncCard extends StatefulWidget {
  final DataStore store;

  const SyncCard({super.key, required this.store});

  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  late Future<int> _pending = NowPlaying.pendingPlays();
  var _busy = false;

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      await NowPlaying.send();
      await widget.store.refresh();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pending = NowPlaying.pendingPlays();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cloud = store.repository.cloudPlays;
        final twice = cloud - store.plays.length;
        final at = store.loadedAt;
        return SectionCard(
          title: context.t('account.sync'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('account.cloud_plays', {'count': context.number(cloud)})),
              if (twice > 0)
                Text(
                  context.t(twice == 1 ? 'account.twice_one' : 'account.twice', {'count': context.number(twice)}),
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
              const SizedBox(height: 6),
              FutureBuilder<int>(
                future: _pending,
                builder: (context, pending) {
                  final count = pending.data ?? 0;
                  return Text(
                    count == 0
                        ? context.t('account.all_sent')
                        : context.t('account.pending', {'count': context.number(count)}),
                    style: TextStyle(color: count == 0 ? palette.added : palette.removed, fontWeight: FontWeight.w600),
                  );
                },
              ),
              if (at != null)
                Text(
                  context.t('account.refreshed_at', {'time': context.dateFormat('HH:mm').format(at)}),
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _syncNow,
                icon: _busy
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync),
                label: Text(context.t('account.sync_now')),
              ),
            ],
          ),
        );
      },
    );
  }
}
