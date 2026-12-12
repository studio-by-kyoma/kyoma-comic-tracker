import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../tracking/chapter_tracker.dart';

/// Layar baca: WebView + auto-track chapter + ambil cover (og:image).
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.initialUrl, this.title});

  final String initialUrl;
  final String? title;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  late final ChapterTracker _tracker;
  InAppWebViewController? _controller;
  String _lastSaved = '';

  // Ambil og:image & og:title dari halaman (satu arah: Dart baca dari halaman,
  // tidak pernah mengirim data user ke halaman).
  static const _metaJs = '''
(function(){
  function m(k){
    var e=document.querySelector('meta[property="'+k+'"]')
        ||document.querySelector('meta[name="'+k+'"]');
    return (e && e.content) ? e.content : '';
  }
  return m('og:image');
})();
''';

  @override
  void initState() {
    super.initState();
    _tracker = ChapterTracker(
      ref.read(comicRepositoryProvider),
      ref.read(parserProvider),
    )..onRecorded = (ch) {
        if (mounted) {
          setState(() => _lastSaved = '${ch.chapterLabel} tersimpan');
        }
      };
  }

  @override
  void dispose() {
    _tracker.dispose();
    super.dispose();
  }

  Future<void> _handle(String? url) async {
    if (url == null) return;
    String? cover;
    try {
      final r = await _controller?.evaluateJavascript(source: _metaJs);
      cover = r?.toString();
    } catch (_) {
      cover = null;
    }
    _tracker.onUrl(url, coverUrl: cover);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'Baca', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new),
            tooltip: 'Kembali di halaman',
            onPressed: () => _controller?.goBack(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _controller?.reload(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(widget.initialUrl)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                userAgent:
                    'Mozilla/5.0 (Linux; Android 16) AppleWebKit/537.36 '
                    '(KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36',
              ),
              onWebViewCreated: (c) => _controller = c,
              onUpdateVisitedHistory: (c, url, isReload) =>
                  _handle(url?.toString()),
              onLoadStop: (c, url) => _handle(url?.toString()),
              shouldOverrideUrlLoading: (c, action) async {
                final u = action.request.url?.toString() ?? '';
                if (u.isNotEmpty && !u.startsWith('http')) {
                  return NavigationActionPolicy.CANCEL;
                }
                return NavigationActionPolicy.ALLOW;
              },
            ),
          ),
          if (_lastSaved.isNotEmpty)
            Container(
              width: double.infinity,
              color: Colors.green.shade700,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
              child: Text(_lastSaved,
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
