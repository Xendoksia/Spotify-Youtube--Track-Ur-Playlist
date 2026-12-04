import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/history_import.dart';
import '../data/now_playing.dart';
import '../data/stats.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/cards.dart';
import '../widgets/premium.dart';
import '../widgets/format.dart';

/// The logged-in user, the devices that recorded plays, the language and theme (shared by all devices), log out
class AccountScreen extends StatelessWidget {
  final DataStore store;
  final NowPlaying nowPlaying;

  const AccountScreen({super.key, required this.store, required this.nowPlaying});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final user = Supabase.instance.client.auth.currentUser!;
    final metadata = user.userMetadata ?? {};
    final name = (metadata['full_name'] ?? metadata['name'] ?? '') as String;
    final avatar = (metadata['avatar_url'] ?? metadata['picture']) as String?;
    final muted = Palette.of(context).muted;
    const gap = SizedBox(height: 12);
    return ListView(
      padding: pagePadding(context),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundImage: avatar != null ? NetworkImage(avatar) : null,
                  child: avatar == null ? Text(name.isEmpty ? '?' : name[0].toUpperCase()) : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name.isNotEmpty) Text(name, style: Theme.of(context).textTheme.titleMedium),
                      Text(user.email ?? '', style: TextStyle(color: muted)),
                      Text(
                        context.t('account.member_since', {
                          'date': context.dateFormat('yMMMd').format(DateTime.parse(user.createdAt).toLocal()),
                        }),
                        style: TextStyle(color: muted, fontSize: 13),
                      ),
                      if (controller.premium)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            color: Palette.of(context).added.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            context.t('account.plan.premium'),
                            style: TextStyle(
                              color: Palette.of(context).added,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        gap,
        PlanCard(premium: controller.premium),
        gap,
        ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final phones = {
              for (final play in store.plays)
                if (play.source == NowPlaying.source) play.deviceName ?? '',
            };
            return SectionCard(
              title: context.t('account.devices'),
              child: Column(
                children: [
                  for (final MapEntry(key: device, value: count) in playsPerDevice(store.plays))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(phones.contains(device) ? Icons.smartphone : Icons.computer),
                      title: Text(device.isEmpty ? context.t('account.device_unknown') : device),
                      trailing: Text(context.plays(count)),
                    ),
                ],
              ),
            );
          },
        ),
        gap,
        SyncCard(store: store),
        gap,
        ListenableBuilder(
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
              ],
            ),
          ),
        ),
        gap,
        SectionCard(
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
              Text(context.t('account.synced_note'), style: TextStyle(color: muted, fontSize: 13)),
            ],
          ),
        ),
        gap,
        _ImportCard(store: store),
        gap,
        OutlinedButton.icon(
          onPressed: () => controller.repository.logOut(),
          icon: const Icon(Icons.logout),
          label: Text(context.t('account.logout')),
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
      if (mounted) setState(() => _message = context.t('import.failed', {'error': error}));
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
            PremiumLock(text: context.t('import.locked'))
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
