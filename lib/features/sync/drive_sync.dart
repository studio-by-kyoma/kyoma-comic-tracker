import 'dart:convert';

import 'package:http/http.dart' as http;

/// Operasi file di folder `appDataFolder` Google Drive via REST.
/// Satu file snapshot (`comic_tracker.json`) menyimpan seluruh koleksi.
class DriveSync {
  DriveSync(this.headers);

  final Map<String, String> headers;

  static const _fileName = 'comic_tracker.json';
  static const _base = 'https://www.googleapis.com/drive/v3';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3';

  /// Cari id file snapshot, atau null kalau belum ada.
  Future<String?> findFileId() async {
    final q = Uri.encodeQueryComponent("name='$_fileName'");
    final uri = Uri.parse(
        '$_base/files?spaces=appDataFolder&fields=files(id,name)&q=$q');
    final r = await http.get(uri, headers: headers);
    if (r.statusCode != 200) {
      throw Exception('Drive list gagal (${r.statusCode}): ${r.body}');
    }
    final files = (jsonDecode(r.body)['files'] as List?) ?? [];
    return files.isEmpty ? null : files.first['id'] as String;
  }

  Future<String?> download(String fileId) async {
    final r = await http.get(
        Uri.parse('$_base/files/$fileId?alt=media'),
        headers: headers);
    if (r.statusCode != 200) {
      throw Exception('Drive download gagal (${r.statusCode}): ${r.body}');
    }
    return r.body;
  }

  /// Buat file baru (kalau [fileId] null) atau timpa yang ada.
  Future<void> upload(String content, {String? fileId}) async {
    if (fileId == null) {
      final boundary = 'ct_${DateTime.now().millisecondsSinceEpoch}';
      const metaType = 'Content-Type: application/json; charset=UTF-8';
      final meta = '{"name":"$_fileName","parents":["appDataFolder"]}';
      final body = '--$boundary\r\n'
          '$metaType\r\n\r\n'
          '$meta\r\n'
          '--$boundary\r\n'
          '$metaType\r\n\r\n'
          '$content\r\n'
          '--$boundary--';
      final r = await http.post(
        Uri.parse('$_upload/files?uploadType=multipart'),
        headers: {
          ...headers,
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        body: body,
      );
      if (r.statusCode != 200 && r.statusCode != 201) {
        throw Exception('Drive create gagal (${r.statusCode}): ${r.body}');
      }
    } else {
      final r = await http.patch(
        Uri.parse('$_upload/files/$fileId?uploadType=media'),
        headers: {...headers, 'Content-Type': 'application/json; charset=UTF-8'},
        body: content,
      );
      if (r.statusCode != 200) {
        throw Exception('Drive update gagal (${r.statusCode}): ${r.body}');
      }
    }
  }
}
