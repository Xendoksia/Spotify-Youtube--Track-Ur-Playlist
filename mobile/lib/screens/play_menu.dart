/// What can be done with a play from Recently played, as the desktop app's play menu (pages/Recent.tsx): delete it,
/// or leave its song or artist out of the statistics, and the page listing what is not counted (data/ignored.dart).
library;

import 'package:flutter/material.dart';

import '../data/errors.dart';
import '../data/ignored.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';

/// A sheet from below with the play's three actions, opened by holding the play
Future<void> showPlayMenu(BuildContext context, DataStore store, Play play) async {
  final controller = AppScope.read(context);
  final ignored = controller.ignored;
  final trackOff = ignored.any((item) => item.kind == 'track' && item.key == play.trackKey);
  final artistOff = ignored.any((item) => item.kind == 'artist' && item.key == play.artistKey);
  final palette = Palette.of(context);
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(play.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(play.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.visibility_off_outlined),
            title: Text(sheet.t(trackOff ? 'trust.count_track' : 'trust.ignore_track')),
            onTap: () => Navigator.pop(sheet, 'track'),
          ),
          ListTile(
            leading: const Icon(Icons.person_off_outlined),
            title: Text(sheet.t(artistOff ? 'trust.count_artist' : 'trust.ignore_artist')),
            onTap: () => Navigator.pop(sheet, 'artist'),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: palette.removed),
            title: Text(sheet.t('trust.delete_play'), style: TextStyle(color: palette.removed)),
            onTap: () => Navigator.pop(sheet, 'delete'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (picked) {
    case 'track':
      await controller.setIgnored(Ignored('track', play.trackKey, '${play.artist} – ${play.name}'), !trackOff);
    case 'artist':
      await controller.setIgnored(Ignored('artist', play.artistKey, play.artist), !artistOff);
    case 'delete':
      final yes =
          await showDialog<bool>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: Text(dialog.t('trust.confirm_title')),
              content: Text(dialog.t('trust.confirm_text', {'title': play.name})),
              // One above the other across the dialog, as the long action does not fit beside Cancel on a phone
              actions: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      style: FilledButton.styleFrom(backgroundColor: palette.removed),
                      child: Text(dialog.t('trust.delete_play')),
                    ),
                    const SizedBox(height: 4),
                    TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(dialog.t('data.cancel'))),
                  ],
                ),
              ],
            ),
          ) ??
          false;
      if (!yes || !context.mounted) return;
      try {
        await store.deletePlay(play);
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('trust.delete_failed', {'error': context.reason(error)}))));
        }
      }
  }
}

/// The artists and songs not counted, each counted again with its button
class IgnoredScreen extends StatelessWidget {
  const IgnoredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final muted = Palette.of(context).muted;
    final items = controller.ignored;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('trust.ignored_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(context.t('trust.ignored_note'), style: TextStyle(color: muted, height: 1.4)),
          const SizedBox(height: 16),
          if (items.isEmpty) Text(context.t('trust.ignored_empty'), style: TextStyle(color: muted, height: 1.4)),
          for (final item in items)
            Card(
              child: ListTile(
                leading: Icon(item.kind == 'artist' ? Icons.person_off_outlined : Icons.visibility_off_outlined),
                title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(context.t(item.kind == 'artist' ? 'trust.kind_artist' : 'trust.kind_track')),
                trailing: TextButton(
                  onPressed: () => controller.setIgnored(item, false),
                  child: Text(context.t('trust.count_again')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
