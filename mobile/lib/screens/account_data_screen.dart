/// The account's data and the account itself, opened from the account page: the legal texts, a copy of the data to
/// take away and the account's deletion, as the desktop app's account page (components/AccountData.tsx).
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/errors.dart';
import '../data/account_data.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';
import '../widgets/cards.dart';
import 'legal_screen.dart';

/// Where Google Play's subscriptions are managed
final playSubscriptions = Uri.parse('https://play.google.com/store/account/subscriptions');

class AccountDataScreen extends StatefulWidget {
  final AccountData? data;

  const AccountDataScreen({super.key, this.data});

  @override
  State<AccountDataScreen> createState() => _AccountDataScreenState();
}

class _AccountDataScreenState extends State<AccountDataScreen> {
  late final _data = widget.data ?? AccountData();
  var _exporting = false;

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final now = DateTime.now();
      final json = await _data.export(now);
      final saved = await FilePicker.saveFile(
        fileName: AccountData.fileName(now),
        bytes: Uint8List.fromList(utf8.encode(json)),
        mimeType: 'application/json',
      );
      if (saved != null && mounted) _say(context.t('data.exported'));
    } catch (error) {
      if (mounted) _say(context.t('data.export_failed', {'error': context.reason(error)}));
    }
    if (mounted) setState(() => _exporting = false);
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(context: context, builder: (_) => const _ConfirmDelete()) ?? false;
    if (!yes || !mounted) return;
    final controller = AppScope.read(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 20),
            Expanded(child: Text(dialog.t('data.deleting'))),
          ],
        ),
      ),
    );
    try {
      await _data.delete();
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _say(context.t('data.delete_failed', {'error': context.reason(error)}));
      return;
    }
    // The account is gone: the phone forgets it and the login screen comes back
    await controller.repository.logOut();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final premium = AppScope.of(context).premium;
    Widget text(String key) => Text(context.t(key), style: TextStyle(color: palette.muted, height: 1.4));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('data.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (document, key) in [
                  ('terms', 'consent.terms_link'),
                  ('privacy', 'consent.privacy_link'),
                  ('transfer', 'consent.transfer_link'),
                ])
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(context.t(key)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => LegalScreen.open(context, document),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: context.t('data.export_title'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text('data.export_lead'),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : _export,
                  icon: _exporting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download_outlined),
                  label: Text(context.t(_exporting ? 'data.exporting' : 'data.export')),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: context.t('data.delete_title'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text('data.delete_lead'),
                if (premium) ...[
                  const SizedBox(height: 10),
                  Text(context.t('data.subscription'), style: TextStyle(color: palette.removed, height: 1.4)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => launchUrl(playSubscriptions, mode: LaunchMode.externalApplication),
                      child: Text(context.t('data.manage')),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _exporting ? null : _delete,
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: Text(context.t('data.delete')),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: palette.removed,
                    foregroundColor: theme.colorScheme.onError,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The last question before the account goes: what is lost, and a box to tick before the button wakes
class _ConfirmDelete extends StatefulWidget {
  const _ConfirmDelete();

  @override
  State<_ConfirmDelete> createState() => _ConfirmDeleteState();
}

class _ConfirmDeleteState extends State<_ConfirmDelete> {
  var _sure = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return AlertDialog(
      title: Text(context.t('data.confirm_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('data.confirm_text')),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _sure,
            onChanged: (value) => setState(() => _sure = value ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.t('data.confirm_check')),
          ),
        ],
      ),
      // One above the other across the dialog, as the long action does not fit beside Cancel on a phone
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _sure ? () => Navigator.pop(context, true) : null,
              style: FilledButton.styleFrom(backgroundColor: palette.removed),
              child: Text(context.t('data.delete')),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('data.cancel'))),
          ],
        ),
      ],
    );
  }
}
