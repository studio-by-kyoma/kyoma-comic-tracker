import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/db/app_database.dart';
import '../tracking/comic_url_parser.dart';
import 'comic.dart';

/// Semua akses data komik lewat sini. Aturan bisnis (mis. "chapter terakhir =
/// tertinggi") juga di sini, bukan tersebar di UI.
class ComicRepository {
  ComicRepository({AppDatabase? db, Uuid? uuid})
      : _appDb = db ?? AppDatabase.instance,
        _uuid = uuid ?? const Uuid();

  final AppDatabase _appDb;
  final Uuid _uuid;

  int _now() => DateTime.now().millisecondsSinceEpoch;

  /// Daftar komik aktif, urut dari paling baru dibaca.
  Future<List<Comic>> getAll() async {
    final db = await _appDb.database;
    final rows = await db.query(
      'comics',
      where: 'deleted = 0',
      orderBy: 'last_read_at DESC',
    );
    return rows.map(Comic.fromMap).toList();
  }

  /// Cari di koleksi sendiri (bukan mesin pencari lintas situs).
  Future<List<Comic>> search(String query) async {
    final db = await _appDb.database;
    final rows = await db.query(
      'comics',
      where: 'deleted = 0 AND title LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'last_read_at DESC',
    );
    return rows.map(Comic.fromMap).toList();
  }

  /// Dipakai tracker: catat chapter dari hasil parser.
  ///
  /// Aturan: kalau komik sudah ada, chapter terakhir hanya naik kalau nomornya
  /// lebih tinggi (tidak mundur saat baca ulang chapter lama). `last_read_at`
  /// selalu diperbarui supaya komik naik ke atas daftar.
  Future<void> recordChapter(ParsedChapter ch) async {
    final db = await _appDb.database;
    final domain = await _canonicalDomain(db, ch.siteDomain);
    final key = '$domain/${ch.comicSlug}';
    final now = _now();

    final existing = await db.query('comics',
        where: 'comic_key = ?', whereArgs: [key], limit: 1);

    if (existing.isEmpty) {
      final comic = Comic(
        id: _uuid.v4(),
        comicKey: key,
        title: _titleFromSlug(ch.comicSlug),
        siteDomain: domain,
        lastChapterLabel: ch.chapterLabel,
        lastChapterUrl: ch.url,
        lastChapterNum: ch.chapterNumber,
        lastReadAt: now,
        deleted: false,
        updatedAt: now,
      );
      await db.insert('comics', comic.toMap());
      return;
    }

    final current = Comic.fromMap(existing.first);
    final isHigher =
        (current.lastChapterNum ?? -1) < ch.chapterNumber;
    final updated = current.copyWith(
      lastReadAt: now,
      updatedAt: now,
      deleted: false,
      lastChapterLabel: isHigher ? ch.chapterLabel : null,
      lastChapterUrl: isHigher ? ch.url : null,
      lastChapterNum: isHigher ? ch.chapterNumber : null,
    );
    await db.update('comics', updated.toMap(),
        where: 'id = ?', whereArgs: [current.id]);
  }

  /// Edit manual (judul / chapter) — fallback kalau parser salah.
  Future<void> updateComic(Comic comic) async {
    final db = await _appDb.database;
    await db.update(
      'comics',
      comic.copyWith(updatedAt: _now()).toMap(),
      where: 'id = ?',
      whereArgs: [comic.id],
    );
  }

  /// Soft delete (tombstone) supaya sync konsisten.
  Future<void> softDelete(String id) async {
    final db = await _appDb.database;
    await db.update(
      'comics',
      {'deleted': 1, 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Tambah pemetaan domain lama -> domain baru.
  Future<void> addAlias(String alias, String canonical) async {
    final db = await _appDb.database;
    await db.insert(
      'site_aliases',
      {'alias_domain': alias, 'canonical_domain': canonical},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String> _canonicalDomain(Database db, String domain) async {
    final rows = await db.query('site_aliases',
        columns: ['canonical_domain'],
        where: 'alias_domain = ?',
        whereArgs: [domain],
        limit: 1);
    if (rows.isEmpty) return domain;
    return rows.first['canonical_domain'] as String;
  }

  String _titleFromSlug(String slug) {
    // winning-with-drawings -> "Winning With Drawings"
    return slug
        .split('-')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
