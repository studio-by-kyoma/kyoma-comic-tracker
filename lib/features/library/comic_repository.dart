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

  Future<List<Comic>> getAll() async {
    final db = await _appDb.database;
    final rows = await db.query('comics',
        where: 'deleted = 0', orderBy: 'last_read_at DESC');
    return rows.map(Comic.fromMap).toList();
  }

  Future<List<Comic>> search(String query) async {
    final db = await _appDb.database;
    final rows = await db.query('comics',
        where: 'deleted = 0 AND title LIKE ?',
        whereArgs: ['%$query%'],
        orderBy: 'last_read_at DESC');
    return rows.map(Comic.fromMap).toList();
  }

  Future<List<Comic>> findByTitle(String title) async {
    final db = await _appDb.database;
    final rows = await db.query('comics',
        where: 'deleted = 0 AND LOWER(title) = LOWER(?)',
        whereArgs: [title.trim()],
        orderBy: 'last_read_at DESC');
    return rows.map(Comic.fromMap).toList();
  }

  /// Semua komik termasuk tombstone (deleted) — dipakai sync.
  Future<List<Comic>> allForSync() async {
    final db = await _appDb.database;
    final rows = await db.query('comics');
    return rows.map(Comic.fromMap).toList();
  }

  /// Ganti seluruh isi tabel dengan hasil merge (dipakai sync).
  Future<void> replaceAll(List<Comic> comics) async {
    final db = await _appDb.database;
    await db.transaction((txn) async {
      await txn.delete('comics');
      for (final c in comics) {
        await txn.insert('comics', c.toMap());
      }
    });
  }

  Future<void> recordChapter(ParsedChapter ch, {String? coverUrl}) async {
    final db = await _appDb.database;
    final domain = await _canonicalDomain(db, ch.siteDomain);
    final key = '$domain/${ch.comicSlug}';
    final now = _now();
    final cover = (coverUrl != null && coverUrl.trim().isNotEmpty)
        ? coverUrl.trim()
        : null;

    final existing = await db.query('comics',
        where: 'comic_key = ?', whereArgs: [key], limit: 1);

    if (existing.isEmpty) {
      final comic = Comic(
        id: _uuid.v4(),
        comicKey: key,
        title: ch.suggestedTitle,
        siteDomain: domain,
        lastChapterLabel: ch.chapterLabel,
        lastChapterUrl: ch.url,
        lastChapterNum: ch.chapterNumber,
        lastReadAt: now,
        coverUrl: cover,
        deleted: false,
        updatedAt: now,
      );
      await db.insert('comics', comic.toMap());
      return;
    }

    final current = Comic.fromMap(existing.first);
    final isHigher = (current.lastChapterNum ?? -1) < ch.chapterNumber;
    final needCover = cover != null &&
        (current.coverUrl == null || current.coverUrl!.isEmpty);

    final updated = current.copyWith(
      lastReadAt: now,
      updatedAt: now,
      deleted: false,
      lastChapterLabel: isHigher ? ch.chapterLabel : null,
      lastChapterUrl: isHigher ? ch.url : null,
      lastChapterNum: isHigher ? ch.chapterNumber : null,
      coverUrl: needCover ? cover : null,
    );
    await db.update('comics', updated.toMap(),
        where: 'id = ?', whereArgs: [current.id]);
  }

  Future<void> updateComic(Comic comic) async {
    final db = await _appDb.database;
    await db.update('comics', comic.copyWith(updatedAt: _now()).toMap(),
        where: 'id = ?', whereArgs: [comic.id]);
  }

  Future<void> softDelete(String id) async {
    final db = await _appDb.database;
    await db.update('comics', {'deleted': 1, 'updated_at': _now()},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addAlias(String alias, String canonical) async {
    final db = await _appDb.database;
    await db.insert('site_aliases',
        {'alias_domain': alias, 'canonical_domain': canonical},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getMeta(String key) async {
    final db = await _appDb.database;
    final rows = await db.query('sync_meta',
        columns: ['value'], where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    final db = await _appDb.database;
    await db.insert('sync_meta', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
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
}
