import 'package:flutter_tts/flutter_tts.dart';

const voiceSamples = {
  'hi-IN': 'नमस्ते! मैं आपकी चुटकी बेटी हूँ। आज आप कैसे हैं?',
  'en-IN': 'Hello! I am Chutki Beti. How are you today?',
  'or-IN': 'ନମସ୍କାର! ମୁଁ ଚୁଟକି ବେଟି। ଆପଣ କେମିତି ଅଛନ୍ତି?',
  'bn-IN': 'নমস্কার! আমি চুটকি বেটি। আপনি কেমন আছেন?',
  'te-IN': 'నమస్కారం! నేను చుట్కీ బేటీ. మీరు ఎలా ఉన్నారు?',
  'ta-IN': 'வணக்கம்! நான் சுட்கி பேட்டி. நீங்கள் எப்படி இருக்கிறீர்கள்?',
};

double voiceNumber(dynamic value, double fallback, double min, double max) =>
    value is num && value.isFinite
    ? value.clamp(min, max).toDouble()
    : fallback;

Future<void> prepareVoice(
  FlutterTts engine,
  String locale,
  String? selected,
  double rate,
  double pitch,
) async {
  if (selected == null) await engine.clearVoice();
  if (await engine.setLanguage(locale) != 1) throw StateError('language');
  if (selected != null &&
      await engine.setVoice({'name': selected, 'locale': locale}) != 1) {
    throw StateError('voice');
  }
  if (await engine.setSpeechRate(rate) != 1 ||
      await engine.setPitch(pitch) != 1) {
    throw StateError('voice controls');
  }
}

// Prefer the actual script of the reply, never change the user's STT setting.
String replyLocale(String text, String fallback) {
  final counts = <String, int>{};
  for (final c in text.runes) {
    final locale = switch (c) {
      >= 0x0900 && <= 0x097f => 'hi-IN',
      >= 0x0980 && <= 0x09ff => 'bn-IN',
      >= 0x0b00 && <= 0x0b7f => 'or-IN',
      >= 0x0b80 && <= 0x0bff => 'ta-IN',
      >= 0x0c00 && <= 0x0c7f => 'te-IN',
      _ => '',
    };
    if (locale.isNotEmpty) counts[locale] = (counts[locale] ?? 0) + 1;
  }
  if (counts.isEmpty) return fallback;
  return counts.keys.reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
}

String recognitionLocale(String desired, Iterable<String> available) {
  String tag(String s) => s.toLowerCase().replaceAll('_', '-');
  final wanted = tag(desired);
  for (final locale in available) {
    if (tag(locale) == wanted) return locale;
  }
  for (final locale in available) {
    if (tag(locale) == wanted.split('-').first) return locale;
  }
  // Android engines sometimes omit installed languages from their list.
  return desired.replaceAll('-', '_');
}

Iterable<String> speechChunks(String text) sync* {
  var rest = text.trim();
  while (rest.length > 700) {
    var end = rest.lastIndexOf(RegExp(r'[।.!?\s]'), 699) + 1;
    if (end < 300) end = 700;
    if (rest.codeUnitAt(end - 1) >= 0xd800 &&
        rest.codeUnitAt(end - 1) <= 0xdbff) {
      end--;
    }
    yield rest.substring(0, end).trim();
    rest = rest.substring(end).trimLeft();
  }
  if (rest.isNotEmpty) yield rest;
}
