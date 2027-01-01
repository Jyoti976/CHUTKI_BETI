import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/chat_consent.dart';
import 'package:chutki_beti/voice_style.dart';

void main() {
  test('recognizer attempts missing language without silently switching', () {
    expect(recognitionLocale('or-IN', ['hi_IN', 'en_IN']), 'or_IN');
    expect(recognitionLocale('hi-IN', ['hi', 'hi_IN']), 'hi_IN');
    expect(recognitionLocale('hi-IN', ['hi']), 'hi');
  });
  test(
    'TTS chooses script, preserves numbers and keeps Unicode chunks intact',
    () {
      for (final entry in voiceSamples.entries) {
        expect(replyLocale(entry.value, 'en-IN'), entry.key);
      }
      expect(replyLocale('12:30', 'or-IN'), 'or-IN');
      final line = '${'a' * 699}🙂${'ब' * 900}';
      expect(speechChunks(line).join(), line);
      expect(speechChunks(line).every((s) => s.length <= 700), true);
    },
  );
  test(
    'spoken questions need separate consent, sensitive text never prompts',
    () async {
      FlutterSecureStorage.setMockInitialValues({'token': 'test'});
      var prompts = 0;
      Future<bool> ask(String message, bool spoken) => allowChat(
        'https://test.invalid',
        'test',
        message,
        () => true,
        () async {
          prompts++;
          return true;
        },
        spoken: spoken,
      );
      expect(await ask('hello', false), true);
      expect(await ask('मेरा हिसाब', true), false);
      expect(prompts, 1);
      expect(await ask('एक कहानी सुनाओ', true), true);
      expect(await ask('hello', true), true);
      expect(prompts, 2);
    },
  );
  testWidgets(
    'dictation shows partial words, then speaks only one final greeting',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      FlutterSecureStorage.setMockInitialValues({'micSetup': 'done'});
      final m = t.binding.defaultBinaryMessenger;
      const stt = MethodChannel('plugin.csdcorp.com/speech_to_text');
      final spoken = <String>[];
      String? language;
      m.setMockMethodCallHandler(stt, (c) async {
        if (c.method == 'locales') return ['en_IN:English'];
        if (c.method == 'listen') language = c.arguments['localeId'];
        return true;
      });
      m.setMockMethodCallHandler(bridge, (c) async => c.method == 'audioIdle');
      m.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (c) async {
        if (c.method == 'speak') spoken.add(c.arguments);
        return 1;
      });
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      await t.tap(find.text('साधारण माइक'));
      await t.pumpAndSettle();
      expect(language, 'hi_IN');
      Future<void> words(String value, bool done) async {
        final data = jsonEncode({
          'alternates': [
            {'recognizedWords': value, 'confidence': .9},
          ],
          'finalResult': done,
        });
        await m.handlePlatformMessage(
          stt.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('textRecognition', data),
          ),
          (_) {},
        );
        await t.pumpAndSettle();
      }

      await words('हेल', false);
      expect(find.text('हेल'), findsOneWidget);
      expect(spoken, isEmpty);
      await words('हेलो', true);
      await words('हेलो', true);
      expect(spoken, ['नमस्ते! बताइए, मैं क्या मदद करूँ?']);
      await t.tap(find.text('साधारण माइक'));
      await t.pumpAndSettle();
      await words('मेरा सवाल', false);
      await words('', true);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'मेरा सवाल',
      );
      expect(spoken, hasLength(1));
      await t.pumpWidget(const SizedBox());
    },
  );
}
