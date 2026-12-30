import 'package:chutki_beti/chat_consent.dart';
import 'package:chutki_beti/login.dart';
import 'package:chutki_beti/vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const origin = 'https://test.invalid';
  const login = OnlineLogin(origin);
  Future<String> sign(String id, String token) => login.save({
    'subject': id,
    'access': token,
    'refresh': 'example',
    'ttl': 900,
  });
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'first grant persists through token renewal, revocation prompts again',
    () async {
      var prompts = 0;
      Future<bool> send(String token) =>
          allowChat(origin, token, 'Hi', () => true, () async {
            prompts++;
            return true;
          });
      expect(await send(await sign('a', 'first')), isTrue);
      expect(await send(await sign('a', 'second')), isTrue);
      expect(prompts, 1);
      await secure.delete(key: chatConsentKey);
      expect(await send('second'), isTrue);
      expect(prompts, 2);
      expect(await send(await sign('b', 'third')), isTrue);
      expect(prompts, 3);
      expect(await send('first'), isFalse);
      expect(
        await allowChat(
          'https://other.invalid',
          'third',
          'Hi',
          () => true,
          () async => true,
        ),
        isFalse,
      );
    },
  );
  test('deny, cancellation and switch during prompt fail closed', () async {
    await sign('a', 'first');
    Future<bool> send(Future<bool> Function() ask) =>
        allowChat(origin, 'first', 'Hi', () => true, ask);
    expect(await send(() async => false), isFalse);
    expect(
      await allowChat(origin, 'first', 'Hi', () => false, () async => true),
      isFalse,
    );
    expect(
      await send(() async {
        await sign('b', 'second');
        return true;
      }),
      isFalse,
    );
    expect(await secure.read(key: chatConsentKey), isNull);
  });
  test('legacy logout removes grant, local records never ask', () async {
    await secure.write(key: 'token', value: 'trial');
    for (final text in [
      'मेरा हिसाब',
      'मेरी डायरी',
      'invoice 23',
      'ମୋ ହିସାବ',
      'salary ₹500',
      'my password',
    ]) {
      expect(
        await allowChat(
          origin,
          'trial',
          text,
          () => true,
          () async => fail('unexpected'),
        ),
        isFalse,
      );
    }
    expect(
      await allowChat(origin, 'trial', 'Hi', () => true, () async => true),
      isTrue,
    );
    await login.disconnect();
    expect(await secure.read(key: chatConsentKey), isNull);
  });
}
