import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/providers.dart';
import 'features/library/library_screen.dart';

void main() => runApp(const ProviderScope(child: ComicTrackerApp()));

class ComicTrackerApp extends ConsumerStatefulWidget {
  const ComicTrackerApp({super.key});

  @override
  ConsumerState<ComicTrackerApp> createState() => _ComicTrackerAppState();
}

class _ComicTrackerAppState extends ConsumerState<ComicTrackerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Auto-sync saat app pertama dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Auto-sync tiap app kembali ke depan.
    if (state == AppLifecycleState.resumed) _autoSync();
  }

  Future<void> _autoSync() async {
    final ok = await ref.read(syncServiceProvider).syncIfSignedIn();
    if (ok) ref.invalidate(comicsProvider);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Comic Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const LibraryScreen(),
    );
  }
}
