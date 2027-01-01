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
