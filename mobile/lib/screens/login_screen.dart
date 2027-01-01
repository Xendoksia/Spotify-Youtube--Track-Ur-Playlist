import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/errors.dart';
import '../data/legal.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';
import 'legal_screen.dart';

/// Log in with Google in the browser, or with a code e-mailed to the address, with the same account as the desktop app,
/// once the terms and the consent to keep data abroad are ticked: an account is made on its first login, so the
/// consent comes before it (data/legal.dart sends it once logged in)
class LoginScreen extends StatefulWidget {
  /// False when the app was built without the Supabase settings: it says how to add them instead
  final bool configured;

  const LoginScreen({super.key, this.configured = true});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _error;
  var _terms = false;
  var _transfer = false;

  bool get _agreed => _terms && _transfer;

  void _tick({bool? terms, bool? transfer}) {
    setState(() {
      _terms = terms ?? _terms;
      _transfer = transfer ?? _transfer;
    });
    Consents.remember(agreed: _agreed, language: AppScope.read(context).language);
  }

  Future<void> _logIn() async {
    setState(() => _error = null);
    try {
      await AppScope.read(context).repository.logIn();
    } catch (e) {
      if (mounted) setState(() => _error = context.t('login.failed', {'error': context.reason(e)}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(Icons.queue_music_rounded, size: 72, color: serviceColors['spotify']),
                const SizedBox(height: 16),
                Text(context.t('app.title'), style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(
                  context.t(widget.configured ? 'login.lead' : 'login.not_configured'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted),
                ),
                if (widget.configured) ...[
                  const SizedBox(height: 24),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: ConsentChecks(
                      terms: _terms,
                      transfer: _transfer,
                      onTerms: (value) => _tick(terms: value),
                      onTransfer: (value) => _tick(transfer: value),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _agreed ? _logIn : null,
                    icon: const Icon(Icons.login),
                    label: Text(context.t('login.google')),
                    style: FilledButton.styleFrom(minimumSize: const Size(260, 48)),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Palette.of(context).removed),
                  ),
                ],
                if (widget.configured && !_agreed) ...[
                  const SizedBox(height: 10),
                  Text(context.t('consent.needed'), textAlign: TextAlign.center, style: TextStyle(color: muted)),
                ],
                if (widget.configured && emailLoginShown) ...[const SizedBox(height: 28), EmailLogin(enabled: _agreed)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The e-mailed code is left off the login screen until the project has a mail sender of its own (Supabase's built in
/// one sends only a few mails an hour): Google only for now, the desktop app's EMAIL_LOGIN_SHOWN the same
const emailLoginShown = false;

/// An address worth sending a code to; Supabase checks the rest
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Supabase sends one code a minute to an address
const _resendSeconds = 60;

/// Logging in with a code e-mailed to the address, as the desktop app's EmailLogin: first the address, then the code.
/// The app opens the account once the code is right (app.dart's auth gate)
class EmailLogin extends StatefulWidget {
  /// False until the login screen's boxes are ticked
  final bool enabled;

  const EmailLogin({super.key, this.enabled = true});

  @override
  State<EmailLogin> createState() => _EmailLoginState();
}

class _EmailLoginState extends State<EmailLogin> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  String? _error;
  var _busy = false;
  var _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send(String address) async {
    final email = address.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = context.t('login.bad_email'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.read(context).repository.sendCode(email);
      if (!mounted) return;
      _code.clear();
      _sentTo = email;
      _wait = _resendSeconds;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _wait <= 1) timer.cancel();
        if (mounted) setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
      });
    } on AuthException catch (e) {
      if (mounted) {
        _error = e.statusCode == '429'
            ? context.t('login.too_soon')
            : context.t('login.send_failed', {'error': context.reason(e)});
      }
    } catch (e) {
      if (mounted) _error = context.t('login.send_failed', {'error': context.reason(e)});
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.read(context).repository.verifyCode(_sentTo!, _code.text);
    } on AuthException catch (e) {
      if (mounted) _error = isOffline(e) ? context.t('login.failed', {'error': context.reason(e)}) : context.t('login.bad_code');
    } catch (e) {
      if (mounted) _error = context.t('login.failed', {'error': context.reason(e)});
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    final sentTo = _sentTo;
    final children = sentTo == null
        ? [
            Text(context.t('login.or'), style: TextStyle(color: muted)),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(labelText: context.t('login.email'), border: const OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              onSubmitted: _busy || !widget.enabled ? null : _send,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy || !widget.enabled || _email.text.trim().isEmpty ? null : () => _send(_email.text),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(context.t('login.send_code')),
            ),
          ]
        : [
            Text(
              context.t('login.code_sent', {'email': sentTo}),
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8),
              decoration: InputDecoration(hintText: context.t('login.code'), border: const OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _busy || _code.text.length < 6 ? null : _verify(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || _code.text.length < 6 ? null : _verify,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(context.t('login.verify')),
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _wait > 0 || _busy ? null : () => _send(sentTo),
                  child: Text(_wait > 0 ? context.t('login.resend_in', {'seconds': _wait}) : context.t('login.resend')),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _sentTo = null;
                          _error = null;
                        }),
                  child: Text(context.t('login.change_email')),
                ),
              ],
            ),
          ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.of(context).removed),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
