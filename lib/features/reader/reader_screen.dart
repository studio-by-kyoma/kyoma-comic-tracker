import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../adblock/ad_block.dart';
import '../tracking/chapter_tracker.dart';

/// Layar baca: WebView + auto-track + cover (og:image) + ad-block.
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

  bool _adBlock = true;
  bool _ready = false;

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
    _init();
  }

  Future<void> _init() async {
    final v = await ref.read(comicRepositoryProvider).getMeta('adblock');
    if (mounted) {
      setState(() {
        _adBlock = v == null ? true : v == 'on';
        _ready = true;
      });
    }
  }

  @override
  void dispose() {
    _tracker.dispose();
    super.dispose();
  }

  Future<void> _toggleAdBlock() async {
    setState(() => _adBlock = !_adBlock);
    await ref
        .read(comicRepositoryProvider)
        .setMeta('adblock', _adBlock ? 'on' : 'off');
    await _controller?.setSettings(settings: _settings());
    await _controller?.reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_adBlock ? 'Ad-block nyala' : 'Ad-block mati'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  InAppWebViewSettings _settings() => InAppWebViewSettings(
        javaScriptEnabled: true,
        userAgent: 'Mozilla/5.0 (Linux; Android 16) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36',
        contentBlockers: _adBlock ? AdBlock.contentBlockers : [],
      );

  Future<void> _applyAdBlock(InAppWebViewController c) async {
    if (!_adBlock) return;
    try {
      await c.injectCSSCode(source: AdBlock.hideCss);
      await c.evaluateJavascript(source: AdBlock.cleanupJs);
    } catch (_) {}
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

  Future<void> _onBack() async {
    if (await (_controller?.canGoBack() ?? Future.value(false))) {
      _controller?.goBack();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title ?? 'Baca', overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: _adBlock ? 'Ad-block: ON' : 'Ad-block: OFF',
              icon: Icon(_adBlock ? Icons.shield : Icons.shield_outlined),
              onPressed: _toggleAdBlock,
            ),
            IconButton(
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
              onPressed: () => _controller?.reload(),
            ),
          ],
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: InAppWebView(
                      initialUrlRequest:
                          URLRequest(url: WebUri(widget.initialUrl)),
                      initialSettings: _settings(),
                      onWebViewCreated: (c) => _controller = c,
                      onUpdateVisitedHistory: (c, url, isReload) async {
                        await _applyAdBlock(c);
                        await _handle(url?.toString());
                      },
                      onLoadStop: (c, url) async {
                        await _applyAdBlock(c);
                        await _handle(url?.toString());
                      },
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
                      padding: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 12),
                      child: Text(_lastSaved,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12)),
                    ),
                ],
              ),
      ),
    );
  }
}
