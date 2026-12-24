import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/now_playing.dart';
import '../l10n/strings.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/format.dart';

/// Whether the user said the maker's app launch rule is set for Songlog: the phone does not tell
const appLaunchDoneSetting = 'APP_LAUNCH_DONE';

/// Whether the page opened by itself once on a phone whose maker closes apps in the background
const recordingSetupShownSetting = 'RECORDING_SETUP_SHOWN';

/// The makers whose phones close apps in the background unless their app launch rule is set by hand (Honor's and
/// Huawei's App launch, the cause of the plays lost with the screen off)
const appLaunchMakers = {'honor', 'huawei'};

/// The Recording settings page: the settings that keep the phone from closing Songlog in the background, each with
/// whether it is right and the page to set it, and the plays this phone recorded in the last day
class RecordingSetupScreen extends StatefulWidget {
  final DataStore store;
  final NowPlaying nowPlaying;
  final String? ownId;

  const RecordingSetupScreen({super.key, required this.store, required this.nowPlaying, required this.ownId});

  @override
  State<RecordingSetupScreen> createState() => _RecordingSetupScreenState();
}

class _RecordingSetupScreenState extends State<RecordingSetupScreen> with WidgetsBindingObserver {
  var _maker = '';
  var _battery = true;
  var _launchDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from a settings page, where something may have just changed
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _read();
  }

  Future<void> _read() async {
    final maker = await NowPlaying.maker();
    final battery = await NowPlaying.batteryOk();
    var done = false;
    try {
      done = (await SharedPreferences.getInstance()).getBool(appLaunchDoneSetting) ?? false;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _maker = maker;
      _battery = battery;
      _launchDone = done;
    });
  }

  Future<void> _setDone(bool done) async {
    setState(() => _launchDone = done);
    try {
      await (await SharedPreferences.getInstance()).setBool(appLaunchDoneSetting, done);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final now = DateTime.now();
    final day = widget.store.allPlays
        .where((play) => play.deviceId == widget.ownId && now.difference(play.playedAt) <= const Duration(hours: 24))
        .length;
    final access = widget.nowPlaying.hasAccess;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('setup.entry'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(context.t('setup.title'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(context.t('setup.subtitle'), style: TextStyle(color: palette.muted)),
            const SizedBox(height: 16),
            _Step(
              ok: access,
              title: context.t('setup.access'),
              text: context.t(access ? 'setup.access.on' : 'setup.access.off'),
              action: access ? null : (context.t('setup.open'), widget.nowPlaying.openSettings),
            ),
            _Step(
              ok: _battery,
              title: context.t('setup.battery'),
              text: context.t(_battery ? 'setup.battery.on' : 'setup.battery.off'),
              action: _battery ? null : (context.t('setup.open'), NowPlaying.openBattery),
            ),
            if (appLaunchMakers.contains(_maker))
              _Step(
                ok: _launchDone,
                warn: !_launchDone,
                title: context.t('setup.launch'),
                text: context.t('setup.launch.text'),
                action: (context.t('setup.launch.open'), NowPlaying.openAppLaunch),
                done: (_launchDone, _setDone),
              ),
            _Step(
              ok: day > 0,
              warn: day == 0,
              title: context.t('setup.day'),
              text: day > 0 ? context.t('setup.day.plays', {'count': context.number(day)}) : context.t('setup.day.none'),
            ),
            const SizedBox(height: 8),
            Text(context.t('setup.makers'), style: TextStyle(color: palette.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// One setting on the page: right (a tick) or to be set (a mark), what it is, and the page that sets it
class _Step extends StatelessWidget {
  final bool ok;
  final bool warn;
  final String title;
  final String text;
  final (String, Future<void> Function())? action;

  /// The tick the user sets when the phone cannot tell
  final (bool, ValueChanged<bool>)? done;

  const _Step({required this.ok, this.warn = false, required this.title, required this.text, this.action, this.done});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = ok ? palette.added : warn ? palette.unplayable : palette.removed;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: (ok ? Theme.of(context).colorScheme.surfaceContainer : color.withValues(alpha: 0.1)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ok ? palette.border : color.withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ok ? Icons.check_circle_outline : Icons.error_outline, color: color, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(text, style: TextStyle(color: ok ? palette.muted : null, fontSize: 13)),
                    if (action != null || done != null) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (action case (final label, final open))
                            FilledButton(
                              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: open,
                              child: Text(label),
                            ),
                          if (done case (final value, final changed))
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => changed(!value),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(value: value, onChanged: (v) => changed(v ?? false)),
                                  Text(context.t('setup.launch.done')),
                                  const SizedBox(width: 8),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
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
