import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:chutki_beti/login.dart';
import 'package:chutki_beti/vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const origin = 'https://test.invalid';
  const email = 'owner@example.org';
  final month = loginLifetime.inMilliseconds;
  final response = {
    'subject': 'owner',
    'access': 'access',
    'refresh': 'refresh',
    'ttl': 3600,
  };
  test('30 days is a hard deadline and a reversed clock is rejected', () {
    final data = {'verifiedAt': 100};
    expect(withinMonth(data, 99), false);
    expect(withinMonth(data, 100 + month - 1), true);
    expect(withinMonth(data, 100 + month), false);
    expect(withinMonth({}, 100), false);
  });
  test(
    'protocol one account extraction rejects wrong email and absent token',
    () {
      const user = '11111111-1111-1111-1111-111111111111';
      final claims = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'sub': user,
            'email': email,
            'role': 'authenticated',
            'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600,
          }),
        ),
      );
      final fixture = 'test.$claims.fixture';
      expect(legacyEmailSubject(fixture, email), user);
      expect(
        () => legacyEmailSubject(fixture, 'other@example.org'),
        throwsA(401),
      );
      expect(() => legacyEmailSubject(null, null), throwsA(401));
    },
  );
  test('silent renewal does not restart the month', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final stamp = DateTime.now().millisecondsSinceEpoch - month + 60000;
    final login = OnlineLogin(
      origin,
      mock: (op, _) async {
        expect(op, 'refresh');
        return response;
      },
    );
    await login.save({...response, 'ttl': 5}, email: email, verifiedAt: stamp);
    await login.token();
    final session = jsonDecode((await secure.read(key: sessionKey))!);
    expect(session['verifiedAt'], stamp);
    expect(session['email'], email);
  });
  for (final mode in ['first', 'fresh', 'expired', 'offline', 'revoked']) {
    testWidgets('startup $mode and repeated app launch', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('chutki/actions'),(call)async{expect(call.method,'wakeOff');return true;});
      FlutterSecureStorage.setMockInitialValues({});
      int sent = 0;
      final login = OnlineLogin(
        origin,
        mock: (op, data) async {
          if (op == 'send') {
            expect(data['contact'], email);
            sent++;
            return {};
          }
          if (op == 'refresh') throw mode == 'offline' ? 503 : 401;
          expect(op, 'verify');
          return response;
        },
      );
      if (mode != 'first') {
        await login.save(
          {...response, if (mode == 'offline' || mode == 'revoked') 'ttl': 5},
          email: email,
          verifiedAt:
              DateTime.now().millisecondsSinceEpoch -
              (mode == 'expired' ? month : 100),
        );
      }
      Future<void> open() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          MonthlyLogin(
            login: login,
            child: const MaterialApp(home: Text('home')),
          ),
        );
        await t.pumpAndSettle();
      }

      await open();
      if (mode == 'first') {
        expect(find.text('Existing trial access'), findsNothing);
        await t.enterText(find.byType(TextField), email);
        await t.tap(find.text('Send OTP'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '123456');
        await t.tap(find.text('Verify OTP'));
        await t.pumpAndSettle();
      }
      await open();
      expect(sent, mode == 'expired' || mode == 'first' ? 1 : 0);
      expect(
        find.text(
          mode == 'expired'
              ? 'Verify OTP'
              : mode == 'revoked'
              ? 'Send OTP'
              : 'home',
        ),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
    });
  }
}
