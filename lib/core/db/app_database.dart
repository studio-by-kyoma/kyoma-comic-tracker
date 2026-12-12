import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'db_key_manager.dart';

/// Membuka & mengelola database SQLite terenkripsi (SQLCipher).
///
/// Kunci diambil dari [DbKeyManager] (secure storage). Kalau file DB lama
/// tidak bisa dibuka dengan kunci (mis. sisa DB dev yang belum terenkripsi,
/// atau kunci berubah), DB di-reset — aman karena koleksi bisa ditarik ulang
/// dari Google Drive (Fase 3).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'comic_tracker.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    final key = await DbKeyManager.rawKey();

    try {
      return await _openWith(path, key);
    } catch (_) {
      // Tidak bisa dibuka dengan kunci → reset file lalu buat ulang.
      await deleteDatabase(path);
      return await _openWith(path, key);
    }
  }

  Future<Database> _openWith(String path, String key) {
    return openDatabase(
      path,
      password: key,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE comics (
        id                 TEXT PRIMARY KEY,
        comic_key          TEXT NOT NULL UNIQUE,
        title              TEXT NOT NULL,
        site_domain        TEXT NOT NULL,
        landing_url        TEXT,
        last_chapter_label TEXT,
        last_chapter_url   TEXT,
        last_chapter_num   REAL,
        last_read_at       INTEGER NOT NULL,
        cover_url          TEXT,
        deleted            INTEGER NOT NULL DEFAULT 0,
        updated_at         INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_comics_last_read ON comics(last_read_at DESC)');

    await db.execute('''
      CREATE TABLE site_aliases (
        alias_domain     TEXT PRIMARY KEY,
        canonical_domain TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_meta (
        key   TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    // Migrasi antar versi skema ditambahkan di sini seiring waktu.
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
