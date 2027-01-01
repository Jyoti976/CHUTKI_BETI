import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';

class Headers extends Fake implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  ContentType? contentType;
}

class Reply extends Stream<List<int>> implements HttpClientResponse {
  final String answer;
  Reply(this.answer);
  @override
  int get statusCode => 200;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(jsonEncode({'answer': answer}))).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError(i.memberName.toString());
}

class Request extends Fake implements HttpClientRequest {
  final String answer;
  Request(this.answer);
  @override
  final headers = Headers();
  @override
  bool followRedirects = true;
  final writes = <dynamic>[];
  @override
  void write(Object? obj) => writes.add(jsonDecode(obj as String));
  @override
  Future<HttpClientResponse> close() async => Reply(answer);
}

class Client extends Fake implements HttpClient {
  final Request request;
  Client(this.request);
  @override
  Duration? connectionTimeout;
  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    expectSync(url.scheme, 'https');
    expectSync(url.path, '/chat');
    return request;
  }

  @override
  void close({bool force = false}) {}
}

class Override extends HttpOverrides {
  final Request req;
  Override(this.req);
  @override
  HttpClient createHttpClient(SecurityContext? context) => Client(req);
}

void main() {
  const samples = {
    'fr-FR': ['Quelle couleur a le ciel', 'Le ciel est bleu'],
    'hi-IN': ['आकाश कैसा है', 'आकाश नीला है'],
    'or-IN': ['ଆକାଶ କେମିତି ଅଛି', 'ଆକାଶ ନୀଳ'],
    'en-IN': ['What color is the sky', 'The sky is blue'],
    'bn-IN': ['আকাশ কেমন', 'আকাশ নীল'],
    'te-IN': ['ఆకాశం ఎలా ఉంది', 'ఆకాశం నీలం'],
    'ta-IN': ['வானம் என்ன நிறம்', 'வானம் நீலம்'],
  };
  for (final e in samples.entries) {
    testWidgets('dictation to consent to speech ${e.key}', (t) async {
      final req = Request(e.value.last);
      final previous = HttpOverrides.current;
      HttpOverrides.global = Override(req);
      addTearDown(() {
        HttpOverrides.global = previous;
      });
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      FlutterSecureStorage.setMockInitialValues({
        'micSetup': 'done',
        'token': 'synthetic',
        'prefs': jsonEncode({'lang': e.key == 'fr-FR' ? 'hi-IN' : e.key}),
      });
      final m = t.binding.defaultBinaryMessenger;
      const stt = MethodChannel('plugin.csdcorp.com/speech_to_text');
      String? heard, lang;
      final spoken = <String>[];
      m.setMockMethodCallHandler(stt, (c) async {
        if (c.method == 'locales') return ['hi_IN:Hindi', 'fr_FR:Français'];
        if (c.method == 'listen') heard = c.arguments['localeId'];
        return true;
      });
      m.setMockMethodCallHandler(bridge, (c) async => c.method == 'audioIdle');
      m.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (c) async {
        if (c.method == 'speak') spoken.add(c.arguments);
        if (c.method == 'setLanguage') lang = c.arguments;
        return 1;
      });
      await t.pumpWidget(const Chutki());
      await t.pumpAndSettle();
      if (e.key == 'fr-FR') {
        await t.tap(find.byIcon(Icons.language));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.text('Français'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await t.tap(find.text('Français'));
      } else {
        await t.tap(find.text('साधारण माइक'));
      }
      await t.pumpAndSettle();
      expect(heard, e.key.replaceAll('-', '_'));
      final data = jsonEncode({
        'alternates': [
          {'recognizedWords': e.value.first, 'confidence': .94},
        ],
        'finalResult': true,
      });
      await m.handlePlatformMessage(
        stt.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('textRecognition', data),
        ),
        (_) {},
      );
      await t.pumpAndSettle();
      expect(req.writes, isEmpty);
      await t.tap(find.text('अनुमति दें'));
      await t.pumpAndSettle();
      expect(req.writes, [
        {'message': e.value.first},
      ]);
      expect(req.followRedirects, false);
      expect(spoken, [e.value.last]);
      expect(lang, e.key);
      await t.pumpWidget(const SizedBox());
    });
  }
}
