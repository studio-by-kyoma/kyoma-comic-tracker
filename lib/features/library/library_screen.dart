import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../sync/sync_sheet.dart';
import '../../app/providers.dart';
import '../reader/reader_screen.dart';
import 'comic.dart';

/// Layar utama: daftar komik + search + tambah/edit + toggle list/grid.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';
  bool _grid = false; // false = list ke bawah, true = grid tiles

  @override
  void initState() {
    super.initState();
    _loadViewMode();
  }

  Future<void> _loadViewMode() async {
    final v = await ref.read(comicRepositoryProvider).getMeta('view_mode');
    if (mounted && v != null) setState(() => _grid = v == 'grid');
  }

  Future<void> _toggleView() async {
    setState(() => _grid = !_grid);
    await ref
        .read(comicRepositoryProvider)
        .setMeta('view_mode', _grid ? 'grid' : 'list');
  }

  Future<void> _openReader(String url, {String? title}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(initialUrl: url, title: title),
      ),
    );
    ref.invalidate(comicsProvider);
    ref.read(syncServiceProvider).syncIfSignedIn().then((ok) {
      if (ok) ref.invalidate(comicsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final comics = ref.watch(comicsProvider(_query));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Comic Tracker'),
        actions: [
          IconButton(
            tooltip: 'Sync Google Drive',
            icon: const Icon(Icons.cloud_sync),
            onPressed: () async {
              await SyncSheet.show(context);
              ref.invalidate(comicsProvider);
            },
          ),
          IconButton(
            tooltip: _grid ? 'Tampilan list' : 'Tampilan grid',
            icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
            onPressed: _toggleView,
          ),
        ],
      ),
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
                  : (_grid ? _gridView(list) : _listView(list)),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  // --- List ke bawah ---
  Widget _listView(List<Comic> list) {
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final c = list[i];
        return ListTile(
          leading: _Cover(url: c.coverUrl, width: 40, height: 56),
          title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${c.lastChapterLabel ?? 'Belum ada chapter'} · ${c.siteDomain}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _open(c),
          trailing: PopupMenuButton<String>(
            onSelected: (v) => _onAction(v, c),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Hapus')),
            ],
          ),
        );
      },
    );
  }

  // --- Grid tiles ---
  Widget _gridView(List<Comic> list) {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.55,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final c = list[i];
        return GestureDetector(
          onTap: () => _open(c),
          onLongPress: () => _showActions(c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Cover(url: c.coverUrl, width: double.infinity),
              ),
              const SizedBox(height: 4),
              Text(c.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600)),
              Text(c.lastChapterLabel ?? '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        );
      },
    );
  }

  void _open(Comic c) {
    final url = c.lastChapterUrl ?? c.landingUrl;
    if (url != null) {
      _openReader(url, title: c.title);
    } else {
      _snack('Komik ini belum punya URL. Edit dulu.');
    }
  }

  Future<void> _onAction(String v, Comic c) async {
    if (v == 'edit') {
      _showEditDialog(c);
    } else if (v == 'delete') {
      await ref.read(comicRepositoryProvider).softDelete(c.id);
      ref.invalidate(comicsProvider);
      _snack('"${c.title}" dihapus');
    }
  }

  // Bottom sheet aksi (dipakai long-press di grid).
  void _showActions(Comic c) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book),
              title: const Text('Buka'),
              onTap: () {
                Navigator.pop(context);
                _open(c);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(context);
                _showEditDialog(c);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Hapus'),
              onTap: () async {
                Navigator.pop(context);
                await ref.read(comicRepositoryProvider).softDelete(c.id);
                ref.invalidate(comicsProvider);
                _snack('"${c.title}" dihapus');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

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

    final parsed = ref.read(parserProvider).parse(url);
    if (parsed != null) {
      final existing = await ref
          .read(comicRepositoryProvider)
          .findByTitle(parsed.suggestedTitle);
      if (existing.isNotEmpty && mounted) {
        final choice = await _showDuplicateDialog(existing.first);
        if (choice == 'old') {
          final old = existing.first;
          final openUrl = old.lastChapterUrl ?? old.landingUrl;
          if (openUrl != null) await _openReader(openUrl, title: old.title);
          return;
        }
        if (choice != 'new') return;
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
  const _Cover({this.url, this.width = 40, this.height});
  final String? url;
  final double width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Colors.grey.shade300,
      child: const Center(
          child: Icon(Icons.menu_book, size: 24, color: Colors.grey)),
    );
    final child = (url == null || url!.isEmpty)
        ? placeholder
        : Image.network(
            url!,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => placeholder,
          );
    return ClipRRect(borderRadius: BorderRadius.circular(6), child: child);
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
