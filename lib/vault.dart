import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

const secure = FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
);

const shortcuts = ['हिसाब • Accounts', 'याद रखना • Diary', 'Invoices'];

class Vault {
  Future<void> prefer(String? value) async {
    if (value != null && !shortcuts.contains(value)) throw ArgumentError();
    final previous = await read('Learning');
    if (value == null) {
      if (previous.isNotEmpty) await remove('Learning', previous.single['id']);
    } else {
      await save('Learning', {
        if (previous.isNotEmpty) 'id': previous.single['id'],
        'shortcut': value,
      });
    }
  }

  final cipher = AesGcm.with256bits();
  final Database db;
  final SecretKey key;
  Vault(this.db, this.key);
  static Future<void> indexBooks(Database db) =>
      db.execute('CREATE INDEX entries_book ON entries(book, id)');
  static const schema =
      'CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT, book TEXT NOT NULL, payload BLOB NOT NULL)';
  static Future<Vault> open({String? account}) async {
    final suffix = account == null
        ? ''
        : '-${base64UrlEncode((await Sha256().hash(utf8.encode(account))).bytes)}';
    final keyName = 'ledger-key$suffix';
    final db = await openDatabase(
      'chutki$suffix.db',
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
    var value = await secure.read(key: keyName);
    if (value == null) {
      if ((await db.query('entries', limit: 1)).isNotEmpty) {
        throw StateError('Key unavailable');
      }
      value = base64Encode(
        await (await AesGcm.with256bits().newSecretKey()).extractBytes(),
      );
      await secure.write(key: keyName, value: value);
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
    await db.transaction((tx) => _write(tx, book, data));
  }

  Future<void> _write(
    Transaction tx,
    String book,
    Map<String, dynamic> data,
  ) async {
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
  }

  static const backupLimit = 4194304;
  static final _diaryDomain = utf8.encode('ai.chutki.diary.v1');
  Future<Uint8List> exportDiary() async {
    final notes = await read('Diary');
    if (notes.isEmpty) throw StateError('Empty diary');
    final bytes = utf8.encode(jsonEncode(notes.map((e) => e['text']).toList()));
    if (bytes.length + 28 > backupLimit) throw StateError('Diary too large');
    final box = await cipher.encrypt(bytes, secretKey: key, aad: _diaryDomain);
    return Uint8List.fromList(box.concatenation());
  }

  Future<List<String>> reviewDiary(Uint8List data) async {
    if (data.length < 29 || data.length > backupLimit) {
      throw const FormatException();
    }
    final box = SecretBox.fromConcatenation(
      data,
      nonceLength: 12,
      macLength: 16,
    );
    final bytes = await cipher.decrypt(box, secretKey: key, aad: _diaryDomain);
    final values = jsonDecode(utf8.decode(bytes)) as List;
    if (values.isEmpty ||
        values.any(
          (v) => v is! String || v.trim().isEmpty || v.length > 32000,
        )) {
      throw const FormatException();
    }
    return List<String>.unmodifiable(values.cast<String>());
  }

  // Refuse to overwrite or merge existing private entries.
  Future<void> restoreDiary(Uint8List data) async {
    final notes = await reviewDiary(data);
    await db.transaction((tx) async {
      if ((await tx.query(
        'entries',
        columns: ['id'],
        where: 'book=?',
        whereArgs: ['Diary'],
        limit: 1,
      )).isNotEmpty) {
        throw StateError('Diary already has entries');
      }
      for (final text in notes.reversed) {
        await _write(tx, 'Diary', {'text': text});
      }
    });
  }

  Future<void> remove(String book, int id) async {
    await db.delete('entries', where: 'id=? AND book=?', whereArgs: [id, book]);
  }
}
