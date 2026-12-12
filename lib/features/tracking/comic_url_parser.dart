/// Parser URL komik: ekstrak identitas komik + nomor chapter dari sebuah URL.
///
/// Strategi dua lapis:
/// 1. Aturan per situs (jika ada di [_siteRules]) — paling akurat.
/// 2. Heuristik generik (`-chapter-<nomor>`) — cadangan, sudah terbukti
///    jalan di komiku.org & komikindo.ch saat spike.
///
/// File ini Dart murni (tanpa Flutter) supaya mudah di-unit-test.
library;

/// Hasil parse ketika sebuah URL dikenali sebagai halaman chapter.
class ParsedChapter {
  /// Domain situs, mis. `komiku.org`.
  final String siteDomain;

  /// Slug komik dari URL, mis. `solo-leveling`.
  final String comicSlug;

  /// Kunci kanonik untuk upsert & sync, mis. `komiku.org/solo-leveling`.
  final String comicKey;

  /// Judul usulan dari slug, mis. `Solo Leveling` (bisa diedit manual user).
  final String suggestedTitle;

  /// Nomor chapter sebagai angka (mendukung desimal, mis. 10.5).
  final double chapterNumber;

  /// Label chapter yang enak dibaca, mis. `Chapter 10.5`.
  final String chapterLabel;

  /// URL asli (sudah dinormalisasi tanpa query & fragment).
  final String url;

  const ParsedChapter({
    required this.siteDomain,
    required this.comicSlug,
    required this.comicKey,
    required this.suggestedTitle,
    required this.chapterNumber,
    required this.chapterLabel,
    required this.url,
  });

  @override
  String toString() => 'ParsedChapter($comicKey, ch=$chapterNumber, $url)';

  @override
  bool operator ==(Object other) =>
      other is ParsedChapter &&
      other.siteDomain == siteDomain &&
      other.comicSlug == comicSlug &&
      other.comicKey == comicKey &&
      other.suggestedTitle == suggestedTitle &&
      other.chapterNumber == chapterNumber &&
      other.chapterLabel == chapterLabel &&
      other.url == url;

  @override
  int get hashCode => Object.hash(siteDomain, comicSlug, comicKey,
      suggestedTitle, chapterNumber, chapterLabel, url);
}

/// Aturan khusus per situs. Kosong dulu — heuristik generik sudah cukup
/// untuk komiku.org & komikindo.ch. Tambahkan di sini kalau ada situs
/// yang polanya beda.
typedef SiteRule = ParsedChapter? Function(Uri uri);
const Map<String, SiteRule> _siteRules = {};

class ComicUrlParser {
  const ComicUrlParser();

  /// Kembalikan [ParsedChapter] kalau [rawUrl] adalah halaman chapter,
  /// atau `null` kalau bukan (mis. halaman utama komik / beranda).
  ParsedChapter? parse(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.host.isEmpty) return null;

    final domain = _normalizeHost(uri.host);

    final rule = _siteRules[domain];
    if (rule != null) {
      final r = rule(uri);
      if (r != null) return r;
    }

    return _genericParse(uri, domain);
  }

  ParsedChapter? _genericParse(Uri uri, String domain) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final last = segments.last;

    final match = RegExp(
      r'^(.*?)-chapter-(\d+(?:[.-]\d+)?)$',
      caseSensitive: false,
    ).firstMatch(last);
    if (match == null) return null;

    final slug = match.group(1)!;
    final rawNum = match.group(2)!.replaceAll('-', '.');
    final number = double.tryParse(rawNum);
    if (slug.isEmpty || number == null) return null;

    final normalizedUrl =
        uri.replace(query: '', fragment: '').toString().replaceAll('?', '');

    return ParsedChapter(
      siteDomain: domain,
      comicSlug: slug,
      comicKey: '$domain/$slug',
      suggestedTitle: _titleFromSlug(slug),
      chapterNumber: number,
      chapterLabel: _label(number),
      url: normalizedUrl,
    );
  }

  String _label(double n) {
    final s = n % 1 == 0 ? n.toInt().toString() : n.toString();
    return 'Chapter $s';
  }

  String _titleFromSlug(String slug) => slug
      .split('-')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');

  String _normalizeHost(String host) {
    var h = host.toLowerCase();
    if (h.startsWith('www.')) h = h.substring(4);
    return h;
  }
}
