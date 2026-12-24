import 'package:chutki_beti/login.dart';
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:chutki_beti/voice.dart";
import "package:flutter/services.dart";
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/vault.dart';

void main() {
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
    await t.tap(find.byTooltip('Settings'));
    await t.pump();
    await t.pumpAndSettle();
    final remove = find.text('Remove background photo');
    await t.pumpAndSettle();
    await t.tap(remove);
    await t.pumpAndSettle();
    expect(background, findsNothing);
    expect(await secure.read(key: 'wallpaper'), isNull);
    expect(await secure.read(key: 'token'), 'a' * 64);
  });
  testWidgets('saved voice shows Check and delete can be cancelled', (t) async {
    FlutterSecureStorage.setMockInitialValues({'owner.speaker.v1': '[]'});
    await t.pumpWidget(const MaterialApp(home: VoiceScreen()));
    await t.pumpAndSettle();
    expect(find.text('Registered • 3/3'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.text('Check'), findsOneWidget);
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(await secure.read(key: 'owner.speaker.v1'), '[]');
  });
}
