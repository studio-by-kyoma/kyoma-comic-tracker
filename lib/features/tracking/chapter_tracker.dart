import 'dart:async';

import '../library/comic_repository.dart';
import 'comic_url_parser.dart';

/// Menerima event URL dari WebView, mem-parse, lalu menyimpan chapter ke DB.
///
/// - Debounce 600ms: satu halaman bisa memicu banyak event (SPA/redirect).
/// - Dedup: URL yang sama berturut-turut diabaikan.
class ChapterTracker {
  ChapterTracker(this._repo, this._parser);

  final ComicRepository _repo;
  final ComicUrlParser _parser;

  String? _lastHandled;
  Timer? _debounce;

  void Function(ParsedChapter)? onRecorded;

  void onUrl(String? url, {String? coverUrl}) {
    if (url == null) return;
    final parsed = _parser.parse(url);
    if (parsed == null) return;

    final key = parsed.url;
    if (key == _lastHandled) return;
    _lastHandled = key;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      await _repo.recordChapter(parsed, coverUrl: coverUrl);
      onRecorded?.call(parsed);
    });
  }

  void dispose() => _debounce?.cancel();
}
