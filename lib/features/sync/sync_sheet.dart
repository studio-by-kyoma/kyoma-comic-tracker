import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// Bottom sheet akun & sync Google Drive.
class SyncSheet extends ConsumerStatefulWidget {
  const SyncSheet({super.key});

  /// Panggil ini untuk menampilkan sheet. Mengembalikan true kalau ada sync
  /// berhasil (supaya daftar bisa di-refresh).
  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      builder: (_) => const SyncSheet(),
    );
  }

  @override
  ConsumerState<SyncSheet> createState() => _SyncSheetState();
}

class _SyncSheetState extends ConsumerState<SyncSheet> {
  bool _busy = false;
  String? _status;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await ref.read(googleAuthProvider).signIn();
      setState(() => _status = 'Masuk sebagai ${ref.read(googleAuthProvider).email}');
    } catch (e) {
      setState(() => _status = 'Gagal login: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await ref.read(googleAuthProvider).signOut();
      setState(() => _status = 'Sudah logout');
    } catch (e) {
      setState(() => _status = 'Gagal logout: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sync() async {
    setState(() {
      _busy = true;
      _status = 'Menyinkronkan...';
    });
    try {
      final msg = await ref.read(syncServiceProvider).sync();
      ref.invalidate(comicsProvider);
      setState(() => _status = msg);
    } catch (e) {
      setState(() => _status = 'Sync gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.read(googleAuthProvider);
    final signedIn = auth.isSignedIn;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.cloud_sync),
                const SizedBox(width: 8),
                Text('Sync Google Drive',
                    style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              signedIn
                  ? 'Masuk sebagai ${auth.email}'
                  : 'Login opsional. Koleksi disimpan di Drive akunmu (folder tersembunyi).',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            if (_status != null) ...[
              const SizedBox(height: 8),
              Text(_status!, style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 16),
            if (!signedIn)
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.login),
                label: const Text('Login Google'),
              )
            else ...[
              FilledButton.icon(
                onPressed: _busy ? null : _sync,
                icon: const Icon(Icons.sync),
                label: const Text('Sync sekarang'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _busy ? null : _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
