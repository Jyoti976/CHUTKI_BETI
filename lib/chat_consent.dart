import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'login.dart';
import 'vault.dart';

bool localOnlyText(String text) => RegExp(
  r'diary|remember|ledger|accounting|bookkeeping|invoice|expense|income|balance|supplier|customer|password|passcode|otp\b|voiceprint|hisaab|hisab|khata|udhar|kharch|yaad rakh|rupees?|₹|\b(?:rs|inr)\b|\d{9}|हिसाब|खाता|खर्च|उधार|रुप[एयेै]|डायरी|याद रख|बही|बिल बन|कमाई|आमदनी|पासवर्ड|ओटीपी|लेनदेन|ଦିନଲିପି|ହିସାବ|ଟଙ୍କା|ମନେ ରଖ|খরচ|হিসাব|টাকা|মনে রাখ|లెక్క|ఖర్చు|గుర్తుంచు|கணக்கு|செலவு|நினைவில்',
  caseSensitive: false,
).hasMatch(text.replaceAll(RegExp(r'[\u200B-\u200F\uFEFF]'), ''));

Future<String?> chatScope(String origin, String token) async {
  if (token.isEmpty) return null;
  final raw = await secure.read(key: sessionKey);
  final String identity;
  if (raw == null) {
    if (await secure.read(key: 'token') != token) return null;
    identity = 'trial:$token';
  } else {
    final session = jsonDecode(raw);
    final subject = session['subject'];
    if (session['origin'] != origin ||
        session['access'] != token ||
        subject is! String ||
        subject.isEmpty ||
        session['until'] <= DateTime.now().millisecondsSinceEpoch) {
      return null;
    }
    identity = 'user:$subject';
  }
  return base64UrlEncode(
    (await Sha256().hash(utf8.encode(jsonEncode([origin, identity])))).bytes,
  );
}

Future<bool> allowChat(
  String origin,
  String token,
  String text,
  bool Function() active,
  Future<bool> Function() ask, {
  bool spoken = false,
}) async {
  final consentKey = spoken ? speechConsentKey : chatConsentKey;
  if (!active() || localOnlyText(text)) return false;
  final scope = await chatScope(origin, token);
  if (scope == null || !active()) return false;
  if (await secure.read(key: consentKey) != scope) {
    if (!active() ||
        !await ask() ||
        !active() ||
        await chatScope(origin, token) != scope ||
        !active()) {
      return false;
    }
    await secure.write(key: consentKey, value: scope);
  }
  return await secure.read(key: consentKey) == scope &&
      await chatScope(origin, token) == scope &&
      active();
}
