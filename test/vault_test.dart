import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:chutki_beti/vault.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late Vault vault;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(Vault.schema);
    await Vault.indexBooks(db);
    vault = Vault(db, await AesGcm.with256bits().newSecretKey());
  });
  test('learning reset preserves diary and accounts', () async {
    await vault.save('Diary', {'text': 'private fixture'});
    await vault.save('Personal', {'Amount': '2'});
    await vault.prefer(shortcuts.first);
    await vault.prefer(shortcuts.last);
    expect((await vault.read('Learning')).single['shortcut'], shortcuts.last);
    await expectLater(
      vault.prefer('send without confirmation'),
      throwsArgumentError,
    );
    await vault.prefer(null);
    expect(await vault.read('Learning'), isEmpty);
    expect((await vault.read('Diary')).single['text'], 'private fixture');
    expect((await vault.read('Personal')).single['Amount'], '2');
  });
  test(
    'diary backup authenticates, preserves Unicode and refuses overwrite',
    () async {
      await vault.save('Diary', {'text': 'पहला'});
      await vault.save('Diary', {'text': 'ଦ୍ୱିତୀୟ'});
      final data = await vault.exportDiary();
      expect(await vault.reviewDiary(data), ['ଦ୍ୱିତୀୟ', 'पहला']);
      await expectLater(vault.restoreDiary(data), throwsStateError);
      final wrong = Vault(db, await AesGcm.with256bits().newSecretKey());
      await expectLater(
        wrong.reviewDiary(data),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
      await db.delete('entries');
      data.last ^= 1;
      await expectLater(
        vault.restoreDiary(data),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
      expect(await vault.read('Diary'), isEmpty);
      data.last ^= 1;
      await vault.restoreDiary(data);
      expect((await vault.read('Diary')).map((r) => r['text']), [
        'ଦ୍ୱିତୀୟ',
        'पहला',
      ]);
      expect(await vault.read('Learning'), isEmpty);
    },
  );
  tearDown(() async => db.close());
  test('separate encrypted rows, correction and deletion', () async {
    for (final b in ['Personal', 'Business']) {
      await vault.save(b, {
        'Name': 'Ramesh',
        'Amount': b == 'Personal' ? '500' : '900',
      });
    }
    final p = (await vault.read('Personal')).single;
    expect(p['Amount'], '500');
    final bytes = (await db.query('entries')).first['payload'] as List<int>;
    expect(latin1.decode(bytes), isNot(contains('Ramesh')));
    await vault.save('Personal', {...p, 'Amount': '20.01'});
    expect((await vault.read('Personal')).single['Amount'], '20.01');
    await vault.remove('Personal', p['id']);
    expect(await vault.read('Personal'), isEmpty);
    expect((await vault.read('Business')).single['Amount'], '900');
  });
  test('wrong key or moved payload fails closed', () async {
    await vault.save('Personal', {'Name': 'demo'});
    final other = Vault(db, await AesGcm.with256bits().newSecretKey());
    await expectLater(
      other.read('Personal'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    await db.update('entries', {'book': 'Business'});
    await expectLater(
      vault.read('Business'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });
}
