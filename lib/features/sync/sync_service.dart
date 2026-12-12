import 'dart:convert';

import '../library/comic.dart';
import '../library/comic_repository.dart';
import 'drive_sync.dart';
import 'google_auth.dart';

/// Orkestrasi sync: pull snapshot dari Drive → merge (last-write-wins per
/// `comic_key`) → simpan lokal → push kembali.
class SyncService {
  SyncService(this._repo, this._auth);

  final ComicRepository _repo;
  final GoogleAuth _auth;

  static const _schema = 1;

  Future<String> sync() async {
    final headers = await _auth.headers();
    if (headers == null) {
      throw Exception('Belum login Google.');
    }
    final drive = DriveSync(headers);

    // 1. PULL
    final fileId = await drive.findFileId();
    List<Comic> remote = [];
    if (fileId != null) {
      final content = await drive.download(fileId);
      if (content != null && content.trim().isNotEmpty) {
        final data = jsonDecode(content) as Map<String, dynamic>;
        final list = (data['comics'] as List?) ?? [];
        remote = list
            .map((m) => Comic.fromMap(Map<String, Object?>.from(m as Map)))
            .toList();
      }
    }

    // 2. MERGE — kunci gabung = comic_key (identitas lintas device),
    //    menang yang updated_at paling baru.
    final local = await _repo.allForSync();
    final merged = <String, Comic>{};
    for (final c in local) {
      merged[c.comicKey] = c;
    }
    for (final r in remote) {
      final e = merged[r.comicKey];
      if (e == null || r.updatedAt > e.updatedAt) {
        merged[r.comicKey] = r;
      }
    }
    final mergedList = merged.values.toList();

    // 3. SIMPAN LOKAL
    await _repo.replaceAll(mergedList);

    // 4. PUSH
    final payload = jsonEncode({
      'schema': _schema,
      'comics': mergedList.map((c) => c.toMap()).toList(),
    });
    await drive.upload(payload, fileId: fileId);

    await _repo.setMeta(
        'last_sync_at', DateTime.now().millisecondsSinceEpoch.toString());

    final active = mergedList.where((c) => !c.deleted).length;
    return '$active komik tersinkron';
  }
}
