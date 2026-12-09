/// The terms of use, the privacy notice and the consent to keep data on servers abroad (assets/legal, copies of the
/// repository's legal/*.json, as the desktop app's), and what the user agreed to: the boxes ticked on the login
/// screen are kept on the phone until the login, then sent to public.consents with the version of each text. An
/// account whose rows are missing or older than the texts is asked again (ConsentGate).
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The texts by their file name: the two agreed to with a box and the notice that is only shown
const legalDocuments = ['terms', 'transfer', 'privacy'];

/// What was ticked before the login, sent once logged in
const consentPendingSetting = 'CONSENT_PENDING';

/// The account and versions the server already has, so a known account opens without asking the server
const consentDoneSetting = 'CONSENT_DONE';

class LegalSection {
  final String heading;
  final List<String> paragraphs;

  const LegalSection(this.heading, this.paragraphs);
}

class LegalText {
  final String version;
  final String title;
  final String updated;
  final List<LegalSection> sections;

  const LegalText({required this.version, required this.title, required this.updated, required this.sections});

  /// One language of a legal/*.json file, English when the language is not in it
  factory LegalText.fromJson(Map<String, dynamic> json, String language) {
    final shown = (json[language] ?? json['en']) as Map<String, dynamic>;
    return LegalText(
      version: json['version'] as String,
      title: shown['title'] as String,
      updated: shown['updated'] as String,
      sections: [
        for (final section in shown['sections'] as List)
          LegalSection(section['h'] as String, [for (final p in section['p'] as List) p as String]),
      ],
    );
  }
}

final _texts = <String, Map<String, dynamic>>{};

/// A legal/*.json file, read once
Future<Map<String, dynamic>> _read(String document) async => _texts[document] ??=
    jsonDecode(await rootBundle.loadString('assets/legal/$document.json')) as Map<String, dynamic>;

Future<LegalText> legalText(String document, String language) async =>
    LegalText.fromJson(await _read(document), language);

/// The version of each text, as the files have them now
Future<Map<String, String>> legalVersions() async => {
  for (final document in legalDocuments) document: (await _read(document))['version'] as String,
};

/// The texts whose current version the user has not agreed to, out of the rows the server has for them
List<String> missingConsents(Map<String, String> versions, Iterable<Map<String, dynamic>> rows) => [
  for (final document in legalDocuments)
    if (!rows.any((row) => row['document'] == document && row['version'] == versions[document])) document,
];

class Consents {
  final SupabaseClient? client;

  Consents({this.client});

  SupabaseClient get _db => client ?? Supabase.instance.client;

  /// Keep the boxes ticked on the login screen, or forget them when one is unticked
  static Future<void> remember({required bool agreed, required String language}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!agreed) return prefs.remove(consentPendingSetting).then((_) {});
    await prefs.setString(
      consentPendingSetting,
      jsonEncode({
        'versions': await legalVersions(),
        'language': language,
        'at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  /// What the signed in user still has to agree to: nothing when this phone already knows, else what the server
  /// lacks after sending the boxes ticked before the login. A failed request lets the user in, asked again later.
  Future<({List<String> missing, bool before})> check() async {
    final user = _db.auth.currentUser!.id;
    final versions = await legalVersions();
    final prefs = await SharedPreferences.getInstance();
    final known = _doneKey(user, versions);
    if (prefs.getString(consentDoneSetting) == known) return (missing: const <String>[], before: false);
    try {
      final pending = prefs.getString(consentPendingSetting);
      if (pending != null) {
        final saved = jsonDecode(pending) as Map<String, dynamic>;
        if (_same(saved['versions'] as Map<String, dynamic>, versions)) {
          await send(language: saved['language'] as String, at: DateTime.parse(saved['at'] as String));
        }
        await prefs.remove(consentPendingSetting);
      }
      final rows = await _db.from('consents').select('document, version').eq('user_id', user);
      final missing = missingConsents(versions, rows);
      if (missing.isEmpty) await prefs.setString(consentDoneSetting, known);
      return (missing: missing, before: rows.isNotEmpty);
    } catch (_) {
      return (missing: const <String>[], before: false);
    }
  }

  /// Record that the user agreed to the current version of every text, now or at the time the boxes were ticked
  Future<void> send({required String language, DateTime? at}) async {
    final versions = await legalVersions();
    final user = _db.auth.currentUser!.id;
    await _db.from('consents').insert([
      for (final document in legalDocuments)
        {
          'user_id': user,
          'document': document,
          'version': versions[document],
          'language': language == 'tr' ? 'tr' : 'en',
          'platform': 'android',
          'agreed_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
        },
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(consentDoneSetting, _doneKey(user, versions));
  }

  static String _doneKey(String user, Map<String, String> versions) =>
      '$user ${[for (final document in legalDocuments) versions[document]].join(' ')}';

  static bool _same(Map<String, dynamic> saved, Map<String, String> versions) =>
      legalDocuments.every((document) => saved[document] == versions[document]);
}
