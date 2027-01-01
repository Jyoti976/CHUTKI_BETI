import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/domain.dart';
import 'package:chutki_beti/vault.dart';
import 'package:chutki_beti/voice_style.dart';

void main() {
  test('six samples and bounded old preferences', () {
    expect(voiceSamples.keys, unorderedEquals(languages.values));
    expect(voiceNumber(null, 1, .75, 1.5), 1);
    expect(voiceNumber(2, 1, .75, 1.5), 1.5);
    expect(voiceNumber(-1, .48, .3, .7), .3);
  });
  testWidgets('sweet preview uses favorite and survives restart without chat', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(600, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues({
      'micSetup': 'done',
      'prefs': jsonEncode({'ttsVoice': 'old', 'lang': 'hi-IN'}),
    });
    final calls = <String, dynamic>{};
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (c) async => true,
    );
    messenger.setMockMethodCallHandler(
      bridge,
      (c) async => c.method == 'audioIdle',
    );
    messenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
      c,
    ) async {
      calls[c.method] = c.arguments;
      if (c.method == 'getVoices') {
        return [
          {'name': 'favorite', 'locale': 'hi-IN', 'network_required': '0'},
        ];
      }
      return 1;
    });
    Future<void> open() async {
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text('old'), findsOneWidget);
    await t.tap(find.text('Android voice'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('favorite •'));
    await t.pumpAndSettle();
    await t.tap(find.text('मीठी आवाज़'));
    await t.pumpAndSettle();
    await t.tap(find.text('आवाज़ सुनें'));
    await t.pumpAndSettle();
    expect(calls['setPitch'], 1.15);
    expect(calls['setSpeechRate'], .44);
    expect(calls['setVoice']['name'], 'favorite');
    expect(calls['speak'], voiceSamples['hi-IN']);
    expect(
      jsonDecode((await secure.read(key: 'prefs'))!)['voiceFavorites']['hi-IN'],
      'favorite',
    );
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    await open();
    expect(find.text('favorite'), findsOneWidget);
    expect(find.textContaining('1.15'), findsOneWidget);
    await t.tap(find.text('सामान्य'));
    await t.pumpAndSettle();
    expect(jsonDecode((await secure.read(key: 'prefs'))!)['pitch'], 1);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });
}
