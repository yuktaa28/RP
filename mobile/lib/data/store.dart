import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'models.dart';

abstract interface class RecordStore {
  Future<void> save(Patient patient, Screening screening, Uint8List image);
  Future<List<PatientRecord>> list();
  Future<Uint8List> image(String imagePath);
  Future<void> close();
}

class SqlCipherStore implements RecordStore {
  SqlCipherStore._(this._db);

  final Database _db;

  static Future<SqlCipherStore> open() async {
    const storage = FlutterSecureStorage();
    const key = 'retinapulse.db.key';
    final file = path.join(await getDatabasesPath(), 'retinapulse.db');
    var password = await storage.read(key: key);
    if (password == null || password.isEmpty) {
      // Never replace the key of an existing database or fall back to plaintext.
      if (await databaseExists(file)) {
        throw StateError('Missing database key');
      }
      final random = Random.secure();
      password = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
      await storage.write(key: key, value: password);
    }

    final db = await openDatabase(
      file,
      password: password,
      version: 1,
      onConfigure: (db) async {
        if ((await db.rawQuery('PRAGMA cipher_version')).isEmpty) {
          throw StateError('SQLCipher unavailable');
        }
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('PRAGMA temp_store = MEMORY');
      },
      onCreate: _createSchema,
    );
    return SqlCipherStore._(db);
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE patients (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        age INTEGER NOT NULL,
        sex TEXT NOT NULL CHECK (sex IN ('male', 'female', 'other')),
        phone TEXT,
        diabetes_duration REAL NOT NULL,
        hba1c REAL,
        camp_name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE screenings (
        id TEXT PRIMARY KEY NOT NULL,
        patient_id TEXT NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
        image_path TEXT NOT NULL UNIQUE,
        grade INTEGER NOT NULL CHECK (grade BETWEEN 0 AND 4),
        confidence REAL NOT NULL CHECK (confidence BETWEEN 0 AND 1),
        quality_score REAL NOT NULL CHECK (quality_score BETWEEN 0 AND 1),
        created_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0 CHECK (synced IN (0, 1))
      )
    ''');
    await db.execute('''
      CREATE TABLE image_chunks (
        image_path TEXT NOT NULL REFERENCES screenings(image_path) ON DELETE CASCADE,
        part INTEGER NOT NULL,
        bytes BLOB NOT NULL,
        PRIMARY KEY (image_path, part)
      )
    ''');
  }

  @override
  Future<void> save(Patient patient, Screening screening, Uint8List image) {
    if (screening.patientId != patient.id || image.isEmpty) {
      throw ArgumentError('Invalid screening data');
    }
    return _db.transaction((txn) async {
      // A patient may already have another screening.
      await txn.insert(
        'patients',
        patient.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await txn.insert('screenings', screening.toMap());

      // Keep each BLOB small enough for an Android SQLite CursorWindow.
      const size = 512 * 1024;
      for (var start = 0; start < image.length; start += size) {
        final end = min(start + size, image.length);
        await txn.insert('image_chunks', {
          'image_path': screening.imagePath,
          'part': start ~/ size,
          'bytes': Uint8List.sublistView(image, start, end),
        });
      }
    });
  }

  @override
  Future<List<PatientRecord>> list() async {
    final rows = await _db.rawQuery('''
      SELECT s.*, p.name, p.age, p.sex, p.phone, p.diabetes_duration,
             p.hba1c, p.camp_name, p.created_at AS registered_at
      FROM screenings s JOIN patients p ON s.patient_id = p.id
      ORDER BY s.created_at DESC
    ''');
    return [
      for (final row in rows)
        PatientRecord(
          patient: Patient.fromMap({
            ...row,
            'id': row['patient_id'],
            'created_at': row['registered_at'],
          }),
          screening: Screening.fromMap(row),
        ),
    ];
  }

  @override
  Future<Uint8List> image(String imagePath) async {
    final chunks = await _db.query(
      'image_chunks',
      columns: ['bytes'],
      where: 'image_path = ?',
      whereArgs: [imagePath],
      orderBy: 'part',
    );
    if (chunks.isEmpty) throw StateError('Missing screening image');
    final bytes = BytesBuilder(copy: false);
    for (final chunk in chunks) {
      bytes.add(chunk['bytes'] as Uint8List);
    }
    return bytes.takeBytes();
  }

  @override
  Future<void> close() => _db.close();
}
