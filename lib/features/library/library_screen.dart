import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../reader/reader_screen.dart';
import 'comic.dart';

/// Layar utama: daftar komik (dengan cover) + search + tambah/edit manual.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';

  Future<void> _openReader(String url, {String? title}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(initialUrl: url, title: title),
      ),
    );
    ref.invalidate(comicsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final comics = ref.watch(comicsProvider(_query));

    return Scaffold(
      appBar: AppBar(title: const Text('Comic Tracker')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Buka URL'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari di koleksi',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: comics.when(
              data: (list) => list.isEmpty
                  ? const _EmptyState()
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => _tile(list[i]),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Comic c) {
    return ListTile(
      leading: _Cover(url: c.coverUrl),
      title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${c.lastChapterLabel ?? 'Belum ada chapter'} · ${c.siteDomain}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () {
        final url = c.lastChapterUrl ?? c.landingUrl;
        if (url != null) {
          _openReader(url, title: c.title);
        } else {
          _snack('Komik ini belum punya URL. Edit dulu.');
        }
      },
      trailing: PopupMenuButton<String>(
        onSelected: (v) async {
          if (v == 'edit') _showEditDialog(c);
          if (v == 'delete') {
            await ref.read(comicRepositoryProvider).softDelete(c.id);
            ref.invalidate(comicsProvider);
            _snack('"${c.title}" dihapus');
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'delete', child: Text('Hapus')),
        ],
      ),
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // --- Buka URL baru, dengan warning kalau judulnya sudah ada ---
  Future<void> _showAddDialog() async {
    final ctrl = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Buka URL komik'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://komiku.org/...-chapter-1/',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    if (url == null || !url.startsWith('http')) return;

    // Cek judul kembar sebelum buka.
    final parsed = ref.read(parserProvider).parse(url);
    if (parsed != null) {
      final existing =
          await ref.read(comicRepositoryProvider).findByTitle(parsed.suggestedTitle);
      if (existing.isNotEmpty && mounted) {
        final choice = await _showDuplicateDialog(existing.first);
        if (choice == 'old') {
          final old = existing.first;
          final openUrl = old.lastChapterUrl ?? old.landingUrl;
          if (openUrl != null) await _openReader(openUrl, title: old.title);
          return;
        }
        if (choice != 'new') return; // batal
        // 'new' -> lanjut buka URL baru
      }
    }

    await _openReader(url);
  }

  Future<String?> _showDuplicateDialog(Comic existing) {
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Judul sudah ada'),
        content: Text(
          'Sudah ada komik berjudul "${existing.title}" '
          '(${existing.lastChapterLabel ?? '-'} · ${existing.siteDomain}).\n\n'
          'Buka yang lama, atau tetap tambah yang baru?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('Tambah baru'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'old'),
            child: const Text('Buka yang lama'),
          ),
        ],
      ),
    );
  }

  // --- Edit manual judul & chapter ---
  Future<void> _showEditDialog(Comic c) async {
    final titleCtrl = TextEditingController(text: c.title);
    final chapterCtrl = TextEditingController(text: c.lastChapterLabel ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit komik'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Judul'),
            ),
            TextField(
              controller: chapterCtrl,
              decoration:
                  const InputDecoration(labelText: 'Label chapter terakhir'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await ref.read(comicRepositoryProvider).updateComic(
            c.copyWith(
              title: titleCtrl.text.trim(),
              lastChapterLabel: chapterCtrl.text.trim(),
            ),
          );
      ref.invalidate(comicsProvider);
    }
  }
}

/// Thumbnail cover dengan fallback ikon kalau kosong / gagal dimuat.
class _Cover extends StatelessWidget {
  const _Cover({this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 40,
      height: 56,
      color: Colors.grey.shade300,
      child: const Icon(Icons.menu_book, size: 20, color: Colors.grey),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        url!,
        width: 40,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Belum ada komik.\n\nTekan "Buka URL" dan tempel link chapter.\n'
          'Chapter yang kamu baca otomatis tersimpan.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
