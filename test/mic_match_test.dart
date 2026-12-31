import 'dart:convert';
import 'package:chutki_beti/voice.dart';
import 'package:chutki_beti/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final mode in [0, 1, 2]) {
    final match = mode == 0;
    testWidgets('main mic compares fresh sample, draft allowed mode $mode', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      Map<String, dynamic> sample(int i) => {
        'model': speakerVersion,
        'digest': 'd$i',
        'vector': List.filled(256, i < 0 ? -1.0 : 1.0),
      };
      FlutterSecureStorage.setMockInitialValues({
        'micSetup': 'done',
        'prefs': jsonEncode({'voice': mode == 2}),
        profileKey: jsonEncode(List.generate(3, sample)),
      });
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_tts'),
        (call) async => 1,
      );
      int count = 0;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'commandVoice') {
          count++;
          return {
            ...sample(match ? 4 : -1),
            'transcript': 'tell me a short story',
          };
        }
        return true;
      });
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      await t.tap(
        mode == 2 ? find.text('Wake word') : find.byTooltip('Microphone'),
      );
      await t.pumpAndSettle();
      expect(count, mode == 2 ? 2 : 1);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        match ? 'tell me a short story' : '',
      );
      expect(
        find.textContaining(match ? 'तीर दबाएँ' : 'पहचान नहीं पाई'),
        mode == 2 ? findsWidgets : findsOneWidget,
      );
    });
  }
}
