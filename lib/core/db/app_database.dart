import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

/// Membuka & mengelola database SQLite.
///
/// Catatan enkripsi: paket `sqflite_sqlcipher` sudah dipakai, TAPI kita belum
/// kasih password (DB masih polos selama development). Enkripsi SQLCipher
/// dinyalakan di akhir Fase 1 dengan mengisi `password:` dari key manager —
/// semua akses DB lewat kelas ini, jadi perubahannya terpusat di satu tempat.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'comic_tracker.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    return _db ??= await _open();
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      // password: null  ->  belum terenkripsi (diisi di akhir Fase 1).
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

    // Pemetaan domain yang berubah: alias -> kanonik.
    await db.execute('''
      CREATE TABLE site_aliases (
        alias_domain     TEXT PRIMARY KEY,
        canonical_domain TEXT NOT NULL
      )
    ''');

    // Metadata sync (last_sync_at, drive_file_id, dll).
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

  /// Hanya untuk test/dev: tutup koneksi.
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
