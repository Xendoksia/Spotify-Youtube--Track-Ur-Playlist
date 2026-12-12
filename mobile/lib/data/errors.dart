/// What a failed call says to the user: no connection in plain words instead of the raw SocketException or
/// ClientException text, and the server's own message otherwise.
library;

import 'dart:async' show TimeoutException;
import 'dart:io' show HandshakeException, SocketException;

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

import '../l10n/strings.dart';

final _offline = RegExp(
    r'SocketException|ClientException|Failed host lookup|Network is unreachable|Connection (refused|reset|closed|timed out)|'
    r'Software caused connection abort|HandshakeException|TimeoutException',
    caseSensitive: false);

/// Whether the call failed for having no connection (no internet, or the server out of reach or too slow), also
/// when the Supabase client wrapped it in its own exception
bool isOffline(Object error) =>
    error is SocketException ||
    error is ClientException ||
    error is HandshakeException ||
    error is TimeoutException ||
    _offline.hasMatch('$error');

/// The short reason for a failed call, for the {error} of a "could not ..." text
String errorReason(Object error, String Function(String key) t) {
  if (isOffline(error)) return t('error.offline');
  final text = switch (error) {
    AuthException(:final message) => message,
    PostgrestException(:final message) => message,
    _ => '$error'.replaceFirst(RegExp(r'^\w*Exception:\s*'), ''),
  };
  return text.length > 140 ? '${text.substring(0, 140)}…' : text;
}

extension ErrorTexts on BuildContext {
  /// errorReason in the app's current language
  String reason(Object error) => errorReason(error, t);
}
