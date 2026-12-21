import 'package:flutter/material.dart';

import '../data/open_in.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';

/// The music apps songs can open in, the chosen one marked, as the desktop app's settings choice
class OpenInOptions extends StatelessWidget {
  /// After a choice, as closing the question
  final VoidCallback? onChosen;

  const OpenInOptions({super.key, this.onChosen});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: OpenIn.instance,
        builder: (context, _) => RadioGroup<String>(
          groupValue: OpenIn.instance.value,
          onChanged: (service) async {
            if (service == null) return;
            await OpenIn.instance.choose(service);
            onChosen?.call();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final service in openServices)
                RadioListTile<String>(
                  value: service,
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('service.$service')),
                ),
            ],
          ),
        ),
      );
}

/// Asked once on this phone after signing in, as the desktop app's OpenInQuestion: which music app the songs and
/// artists tapped in Discover and the feed open in. Closed without a choice, it asks again next time.
Future<void> askOpenIn(BuildContext context) => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.t('open_ask.title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('open_ask.lead'), style: TextStyle(color: Palette.of(context).muted)),
            const SizedBox(height: 8),
            OpenInOptions(onChosen: () => Navigator.of(dialog).pop()),
          ],
        ),
      ),
    );
