import 'dart:async';

import 'package:flutter/material.dart';

import '../data/social.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import '../widgets/cards.dart';

/// Friends, as the desktop app's pages/Friends.tsx (canvas "Sosyal · arkadaşlar", layout B chosen 2026-12-06). The
/// first time it is the setup: the name friends see, the username they find you by, checked as it is typed, and the
/// switches of what they may see, all on. The same form opens again from the tab's gear and the account page. Friends
/// themselves, the match cards and the week's podium come in the next parts.
class FriendsScreen extends StatefulWidget {
  /// The tab is the one shown: the profile is read again
  final bool active;

  const FriendsScreen({super.key, required this.active});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _social = Social();
  SocialProfile? _profile;
  var _loaded = false;
  var _failed = false;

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
  }

  @override
  void didUpdateWidget(FriendsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _read();
  }

  Future<void> _read() async {
    try {
      final found = await _social.read();
      if (mounted) {
        setState(() {
          _profile = found;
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
    final saved = await Navigator.of(context)
        .push<SocialProfile>(MaterialPageRoute(builder: (_) => SocialSettingsScreen(profile: _profile)));
    if (saved == null || !mounted) return;
    setState(() => _profile = saved);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('social.saved'))));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = _profile;
    return RefreshIndicator(
      onRefresh: _read,
      child: ListView(
        padding: pagePadding(context),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t('social.title'),
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (profile != null)
                IconButton.outlined(
                  tooltip: context.t('social.edit'),
                  onPressed: _edit,
                  icon: const Icon(Icons.settings_outlined),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_loaded)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_failed)
            MessageView(
              icon: Icons.cloud_off,
              text: context.t('social.offline'),
              action: context.t('social.retry'),
              onAction: _read,
            )
          else if (profile == null)
            SocialForm(first: true, onSaved: (saved) => setState(() => _profile = saved))
          else
            _Empty(profile: profile),
        ],
      ),
    );
  }
}

/// Before any friend: the faces, and the username to give friends
class _Empty extends StatelessWidget {
  final SocialProfile profile;

  const _Empty({required this.profile});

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
              ],
            ),
    );
  }
}

/// The name friends see, the username, checked as it is typed, and the switches of what friends see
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
      if (mounted) setState(() => _error = context.t('social.save_failed', {'error': '$error'}));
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
        ? context.t('social.username.free')
        : _free == null
        ? context.t('social.username.checking')
        : context.t('social.username.rules');
    final statusColor = _free == true
        ? palette.added
        : _free == false
        ? palette.removed
        : palette.muted;
    final ready = !_busy && _free == true && _shown.text.trim().isNotEmpty && !empty;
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
        Text(
          context.t('social.sees').toUpperCase(),
          style: TextStyle(color: palette.muted, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1),
        ),
        const SizedBox(height: 8),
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
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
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
        ),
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
