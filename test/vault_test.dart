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
