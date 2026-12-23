import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

const secure = FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
);

class Vault {
  final cipher = AesGcm.with256bits();
  final Database db;
  final SecretKey key;
  Vault(this.db, this.key);
  static Future<void> indexBooks(Database db) =>
      db.execute('CREATE INDEX entries_book ON entries(book, id)');
  static const schema =
      'CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT, book TEXT NOT NULL, payload BLOB NOT NULL)';
  static Future<Vault> open() async {
    final db = await openDatabase(
      'chutki.db',
      version: 2,
      onCreate: (db, v) async {
        await db.execute(schema);
        await indexBooks(db);
      },
      onUpgrade: (db, from, to) async {
        if (from != 1 || to != 2) {
          throw StateError('Missing migration');
        }
        await indexBooks(db);
      },
    );
    var value = await secure.read(key: 'ledger-key');
    if (value == null) {
      if ((await db.query('entries', limit: 1)).isNotEmpty) {
        throw StateError('Key unavailable');
      }
      value = base64Encode(
        await (await AesGcm.with256bits().newSecretKey()).extractBytes(),
      );
      await secure.write(key: 'ledger-key', value: value);
    }
    return Vault(db, SecretKey(base64Decode(value)));
  }

  Future<List<Map<String, dynamic>>> read(String book) async {
    final rows = await db.query(
      'entries',
      where: 'book=?',
      whereArgs: [book],
      orderBy: 'id DESC',
    );
    return Future.wait(
      rows.map((row) async {
        final bytes = await cipher.decrypt(
          SecretBox.fromConcatenation(
            row['payload'] as List<int>,
            nonceLength: 12,
            macLength: 16,
          ),
          secretKey: key,
          aad: utf8.encode('$book/${row["id"]}'),
        );
        return {
          ...jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
          'id': row['id'],
        };
      }),
    );
  }

  Future<void> save(String book, Map<String, dynamic> data) async {
    await db.transaction((tx) async {
      final id =
          data['id'] ??
          await tx.insert('entries', {'book': book, 'payload': Uint8List(1)});
      final box = await cipher.encrypt(
        utf8.encode(jsonEncode(data)),
        secretKey: key,
        aad: utf8.encode('$book/$id'),
      );
      if (await tx.update(
            'entries',
            {'payload': Uint8List.fromList(box.concatenation())},
            where: 'id=? AND book=?',
            whereArgs: [id, book],
          ) !=
          1) {
        throw StateError('Record changed');
      }
    });
  }

  Future<void> remove(String book, int id) async {
    await db.delete('entries', where: 'id=? AND book=?', whereArgs: [id, book]);
  }
}
