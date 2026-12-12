import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/library/comic.dart';
import '../features/library/comic_repository.dart';
import '../features/sync/google_auth.dart';
import '../features/sync/sync_service.dart';
import '../features/tracking/comic_url_parser.dart';

/// Repository tunggal untuk seluruh app.
final comicRepositoryProvider =
    Provider<ComicRepository>((ref) => ComicRepository());

/// Parser URL (stateless).
final parserProvider =
    Provider<ComicUrlParser>((ref) => const ComicUrlParser());

/// Login Google (stateful, satu instance).
final googleAuthProvider = Provider<GoogleAuth>((ref) => GoogleAuth());

/// Layanan sync Google Drive.
final syncServiceProvider = Provider<SyncService>((ref) => SyncService(
      ref.watch(comicRepositoryProvider),
      ref.watch(googleAuthProvider),
    ));

/// Daftar komik, difilter oleh [query]. Query kosong = seluruh koleksi.
final comicsProvider =
    FutureProvider.autoDispose.family<List<Comic>, String>((ref, query) async {
  final repo = ref.watch(comicRepositoryProvider);
  final q = query.trim();
  return q.isEmpty ? repo.getAll() : repo.search(q);
});
