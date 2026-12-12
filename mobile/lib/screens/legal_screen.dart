/// The legal texts on the phone: a page that shows one of them, the boxes the login screen asks to tick (the terms and
/// the consent to keep data abroad, with the privacy notice only linked, as KVKK asks it not to be agreed to) and the
/// gate that asks an account again when its agreement is missing or older than the texts (data/legal.dart).
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/errors.dart';
import '../data/legal.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';

/// One of legal/*.json in the app's language
class LegalScreen extends StatefulWidget {
  final String document;

  const LegalScreen({super.key, required this.document});

  static Future<void> open(BuildContext context, String document) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => LegalScreen(document: document)));

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late final _text = legalText(widget.document, AppScope.read(context).language);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Palette.of(context).muted;
    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder<LegalText>(
        future: _text,
        builder: (context, snapshot) {
          final text = snapshot.data;
          if (text == null) return const Center(child: CircularProgressIndicator());
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Text(text.title, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(text.updated, style: TextStyle(color: muted)),
                for (final section in text.sections) ...[
                  const SizedBox(height: 20),
                  Text(section.heading, style: theme.textTheme.titleMedium),
                  for (final paragraph in section.paragraphs) ...[
                    const SizedBox(height: 8),
                    Text(paragraph, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A sentence with one tappable part: the text's {link} placeholder becomes the link, which opens the document
class _LinkedText extends StatefulWidget {
  final String sentence;
  final String link;
  final String document;
  final TextStyle? style;

  const _LinkedText({required this.sentence, required this.link, required this.document, this.style});

  @override
  State<_LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<_LinkedText> {
  late final _tap = TapGestureRecognizer()..onTap = () => LegalScreen.open(context, widget.document);

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.sentence.split('{link}');
    final accent = Theme.of(context).colorScheme.primary;
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          TextSpan(text: parts.first),
          TextSpan(
            text: widget.link,
            recognizer: _tap,
            style: TextStyle(color: accent, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
          ),
          if (parts.length > 1) TextSpan(text: parts[1]),
        ],
      ),
    );
  }
}

/// The two boxes to tick before an account is made or opened, and the privacy notice to read
class ConsentChecks extends StatelessWidget {
  final bool terms;
  final bool transfer;
  final ValueChanged<bool> onTerms;
  final ValueChanged<bool> onTransfer;

  const ConsentChecks({
    super.key,
    required this.terms,
    required this.transfer,
    required this.onTerms,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final muted = Palette.of(context).muted;
    Widget box(bool value, ValueChanged<bool> changed, String sentence, String link, String document) => InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => changed(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(value: value, onChanged: (ticked) => changed(ticked ?? false)),
            const SizedBox(width: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _LinkedText(sentence: sentence, link: link, document: document, style: style),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        box(terms, onTerms, context.t('consent.terms'), context.t('consent.terms_link'), 'terms'),
        box(transfer, onTransfer, context.t('consent.transfer'), context.t('consent.transfer_link'), 'transfer'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
          child: _LinkedText(
            sentence: context.t('consent.privacy'),
            link: context.t('consent.privacy_link'),
            document: 'privacy',
            style: style?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}

/// The app once the signed in account agreed to the current texts, else a page that asks for it
class ConsentGate extends StatefulWidget {
  final Widget child;
  final Consents? consents;

  const ConsentGate({super.key, required this.child, this.consents});

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  late final _consents = widget.consents ?? Consents();
  ({List<String> missing, bool before})? _state;

  @override
  void initState() {
    super.initState();
    _consents.check().then((state) {
      if (mounted) setState(() => _state = state);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return const Scaffold(body: SizedBox.shrink());
    if (state.missing.isEmpty) return widget.child;
    return ConsentScreen(
      again: state.before,
      consents: _consents,
      onDone: () => setState(() => _state = (missing: const <String>[], before: true)),
    );
  }
}

/// Asked of an account that has not agreed to the current texts: the same boxes as the login screen
class ConsentScreen extends StatefulWidget {
  /// True when the account agreed to older texts, so it is told they changed
  final bool again;
  final Consents consents;
  final VoidCallback onDone;

  const ConsentScreen({super.key, required this.again, required this.consents, required this.onDone});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  var _terms = false;
  var _transfer = false;
  var _busy = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.consents.send(language: AppScope.read(context).language);
      widget.onDone();
    } catch (error) {
      if (mounted) setState(() => _error = context.t('consent.failed', {'error': context.reason(error)}));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Palette.of(context).muted;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.verified_user_outlined, size: 56, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    context.t(widget.again ? 'consent.changed_title' : 'consent.title'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.t(widget.again ? 'consent.changed_lead' : 'consent.lead'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                  const SizedBox(height: 20),
                  ConsentChecks(
                    terms: _terms,
                    transfer: _transfer,
                    onTerms: (value) => setState(() => _terms = value),
                    onTransfer: (value) => setState(() => _transfer = value),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy || !_terms || !_transfer ? null : _accept,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: Text(context.t('consent.accept')),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => AppScope.read(context).repository.logOut(),
                    child: Text(context.t('consent.log_out')),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Palette.of(context).removed)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
