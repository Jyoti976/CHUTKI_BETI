import 'dart:io';
import 'package:chutki_beti/vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'original records survive sign-in, switch, reopen and disconnect',
    () async {
      sqfliteFfiInit();
      FlutterSecureStorage.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp('chutki-profile-');
      databaseFactory = databaseFactoryFfi;
      await databaseFactory.setDatabasesPath(dir.path);
      addTearDown(() async {
        await dir.delete(recursive: true);
      });
      for (final id in [null, 'one', 'two']) {
        final vault = await Vault.open(account: id);
        expect(await vault.read('Diary'), isEmpty);
        expect(await vault.read('Business'), isEmpty);
        await vault.save('Diary', {'text': id ?? 'legacy'});
        await vault.save('Business', {'Name': id ?? 'legacy'});
        await vault.db.close();
      }
      for (final id in ['two', 'one', null]) {
        final vault = await Vault.open(account: id);
        expect((await vault.read('Diary')).single['text'], id ?? 'legacy');
        expect((await vault.read('Business')).single['Name'], id ?? 'legacy');
        await vault.db.close();
      }
    },
  );
}
