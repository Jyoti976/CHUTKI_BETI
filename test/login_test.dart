import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:chutki_beti/login.dart';
import 'package:chutki_beti/vault.dart';

void main() {
  test(
    'invalid identity and changed refresh subject cannot replace account',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final original = {
        'subject': 'one',
        'access': 'test',
        'refresh': 'fake',
        'ttl': 5,
      };
      final login = OnlineLogin(
        'https://test.invalid',
        mock: (_, __) async => {...original, 'subject': 'two'},
      );
      for (final bad in [
        {'subject': ''},
        {'subject': '../two'},
        {'ttl': 86401},
      ]) {
        await expectLater(login.save({...original, ...bad}), throwsA(401));
        expect(await secure.read(key: sessionKey), isNull);
      }
      await login.save(original);
      final before = await secure.read(key: sessionKey);
      await expectLater(login.token(), throwsA(401));
      expect(await secure.read(key: sessionKey), before);
    },
  );
  for (final id in ['owner@example.org']) {
    testWidgets('Only verified $id gets a persistent session', (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final login = OnlineLogin(
        'https://test.invalid',
        mock: (op, data) async {
          expect(data['contact'], id);
          if (op == 'send') return {};
          expect(op, 'verify');
          if (data['code'] != '123456') throw 401;
          return {
            'access': 'test-access',
            'refresh': 'test-refresh',
            'subject': 'fixture',
            'ttl': 3600,
          };
        },
      );
      await t.pumpWidget(MaterialApp(home: Scaffold(body: LoginPanel(login))));
      await t.pumpAndSettle();
      Future<void> enter(String value, String button) async {
        await t.enterText(find.byType(TextField), value);
        await t.tap(find.text(button));
        await t.pumpAndSettle();
      }

      await enter(id, 'Send OTP');
      expect(await login.token(), isNull);
      await enter('000000', 'Verify OTP');
      expect(await login.token(), isNull);
      await enter('123456', 'Verify OTP');
      expect(await secure.read(key: sessionKey), isNot(contains('123456')));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: Scaffold(body: LoginPanel(login))));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(await login.token(), 'test-access');
    });
  }
  testWidgets('phone input never reaches provider', (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    var calls = 0;
    final login = OnlineLogin(
      'https://test.invalid',
      mock: (op, data) async {
        calls++;
        return {};
      },
    );
    await t.pumpWidget(MaterialApp(home: Scaffold(body: LoginPanel(login))));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '+919876543210');
    await t.tap(find.text('Send OTP'));
    await t.pumpAndSettle();
    expect(calls, 0);
  });
  test('session can refresh without another OTP', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final login = OnlineLogin(
      'https://test.invalid',
      mock: (op, data) async {
        expect(op, 'refresh');
        expect(data['refresh'], 'refresh1');
        return {
          'access': 'new',
          'refresh': 'refresh2',
          'subject': 'fixture',
          'ttl': 3600,
        };
      },
    );
    await login.save({
      'access': 'old',
      'refresh': 'refresh1',
      'subject': 'fixture',
      'ttl': 5,
    });
    expect(await login.token(), 'new');
    expect(await login.token(), 'new');
  });
}
