import 'dart:convert';
import 'package:chutki_beti/login.dart';
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:chutki_beti/voice.dart";
import "package:flutter/services.dart";
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/vault.dart';

void main() {
  test(
    'speaker scopes isolate accounts and never fall back after expiry',
    () async {
      const origin = 'https://example.invalid';
      FlutterSecureStorage.setMockInitialValues({});
      expect((await speakerScope(origin)).key, profileKey);
      Future<void> login(String sub, int until) => secure.write(
        key: sessionKey,
        value: jsonEncode({'origin': origin, 'subject': sub, 'until': until}),
      );
      final expiry = DateTime.now().millisecondsSinceEpoch + 60000;
      await login('first', expiry);
      final first = await speakerScope(origin);
      expect(first.key, isNot(profileKey));
      await login('second', expiry);
      expect((await speakerScope(origin)).key, isNot(first.key));
      await expectLater(speakerScope('https://else.invalid'), throwsStateError);
      await login('second', 0);
      await expectLater(speakerScope(origin), throwsStateError);
    },
  );
  testWidgets('trial token survives settings reopen and can be removed', (
    t,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    Future<void> open() async {
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LoginPanel(OnlineLogin(server))),
        ),
      );
      await t.pumpAndSettle();
    }

    await open();
    await t.tap(find.text('Existing trial access'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'bad');
    await t.tap(find.text('Save token'));
    await t.pumpAndSettle();
    expect(await secure.read(key: 'token'), isNull);
    final token = 'a' * 64;
    await t.enterText(find.byType(TextField), ' $token ');
    await t.tap(find.text('Save token'));
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.byType(TextField), findsNothing);
    expect(await secure.read(key: 'token'), token);
    expect(find.textContaining('token'), findsNothing);
    await t.tap(find.text('Disconnect online AI'));
    await t.pumpAndSettle();
    expect(await secure.read(key: 'token'), token);
    await t.tap(find.text('Disconnect'));
    await t.pumpAndSettle();
    expect(await secure.read(key: 'token'), isNull);
  });
  testWidgets(
    'first run can skip microphone without listening or repeated prompts',
    (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugin.csdcorp.com/speech_to_text'),
        (call) async {
          calls.add(call.method);
          return false;
        },
      );
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      await t.tap(find.text('बाद में'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      expect(find.text('बाद में'), findsNothing);
      expect(calls, ['has_permission']);
    },
  );
  testWidgets('background loads independently and removal preserves token', (
    t,
  ) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel("flutter_tts"),
      (call) async => 1,
    );
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      bridge,
      (call) async => false,
    );
    await t.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues({
      'micSetup': 'done',
      'token': 'a' * 64,
      'wallpaper':
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    });
    await t.pumpWidget(const Chutki());
    await t.pumpAndSettle();
    final background = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).image != null,
    );
    expect(background, findsOneWidget);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (call) async => true,
    );
    await t.tap(find.byTooltip('Settings'));
    await t.pump();
    await t.pumpAndSettle();
    expect(find.text('Assistant name'), findsOneWidget);
    final remove = find.text('Remove background photo');
    await t.pumpAndSettle();
    await t.tap(remove);
    await t.pumpAndSettle();
    expect(background, findsNothing);
    expect(await secure.read(key: 'wallpaper'), isNull);
    expect(await secure.read(key: 'token'), 'a' * 64);
  });
  testWidgets('saved voice shows Check and delete can be cancelled', (t) async {
    final old = jsonEncode(
      List.generate(
        3,
        (i) => {'digest': 'd$i', 'vector': List.filled(256, 1.0)},
      ),
    );
    FlutterSecureStorage.setMockInitialValues({profileKey: old});
    await t.pumpWidget(const MaterialApp(home: VoiceScreen()));
    await t.pumpAndSettle();
    expect(find.text('Registered • 3/3'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.text('Check'), findsOneWidget);
    await t.tap(find.text('Delete'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(await secure.read(key: profileKey), old);
  });
  testWidgets('record, review, play and delete only one protected sample', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(600, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues({profileKey: '[]'});
    final messenger = t.binding.defaultBinaryMessenger;
    var authorized = true;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (call) async => authorized,
    );
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    int n = 0, plays = 0;
    messenger.setMockMethodCallHandler(voiceChannel, (call) async {
      if (call.method == 'sampleVoice') {
        return {
          'audio': base64Encode(Uint8List(128000)),
          'model': speakerVersion,
          'digest': 's${++n}',
          'vector': List.filled(256, 1.0),
          'levels': List.filled(32, 50),
        };
      }
      if (call.method == 'playVoice') {
        plays++;
        expect(call.arguments['text'], isNotEmpty);
      }
      return true;
    });
    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
    }

    await t.pumpWidget(const MaterialApp(home: VoiceScreen()));
    await t.pumpAndSettle();
    expect(find.text('नमूने 0/3'), findsOneWidget);
    for (int i = 1; i <= 2; i++) {
      await tap('Register');
      await tap('Start microphone');
      await tap('Check');
      expect(find.text('नमूने $i/3'), findsOneWidget);
      expect(find.byTooltip('सुनें $i'), findsOneWidget);
    }
    await t.tap(find.byTooltip('सुनें 1'));
    await t.pump();
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(plays, 1);
    await tap('नई आवाज़ मिलाएँ');
    await tap('Start microphone');
    expect(find.textContaining('2/2'), findsOneWidget);
    for (final ok in [false, true]) {
      authorized = ok;
      await t.tap(find.byTooltip('हटाएँ 1'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await tap('Delete');
      expect(
        decodeProfile(await secure.read(key: profileKey)).length,
        ok ? 1 : 2,
      );
    }
    expect(
      decodeProfile(await secure.read(key: profileKey)).single['digest'],
      's2',
    );
    await tap('Delete');
    await tap('Delete');
    expect(await secure.read(key: profileKey), isNull);
  });
}
