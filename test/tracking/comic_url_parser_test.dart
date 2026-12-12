import 'package:comic_tracker/features/tracking/comic_url_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = ComicUrlParser();

  group('halaman chapter (harus terdeteksi)', () {
    test('komiku.org — chapter biasa', () {
      final r = parser.parse('https://komiku.org/solo-leveling-chapter-158/');
      expect(r, isNotNull);
      expect(r!.siteDomain, 'komiku.org');
      expect(r.comicSlug, 'solo-leveling');
      expect(r.comicKey, 'komiku.org/solo-leveling');
      expect(r.chapterNumber, 158);
      expect(r.chapterLabel, 'Chapter 158');
    });

    test('komikindo.ch — chapter biasa', () {
      final r = parser.parse('https://komikindo.ch/solo-leveling-chapter-132/');
      expect(r, isNotNull);
      expect(r!.siteDomain, 'komikindo.ch');
      expect(r.comicSlug, 'solo-leveling');
      expect(r.chapterNumber, 132);
    });

    test('judul dengan banyak tanda hubung', () {
      final r =
          parser.parse('https://komiku.org/winning-with-drawings-chapter-1/');
      expect(r!.comicSlug, 'winning-with-drawings');
      expect(r.chapterNumber, 1);
    });

    test('chapter desimal dengan titik', () {
      final r = parser.parse('https://komiku.org/one-piece-chapter-10.5/');
      expect(r!.chapterNumber, 10.5);
      expect(r.chapterLabel, 'Chapter 10.5');
    });

    test('chapter desimal bentuk dash', () {
      final r = parser.parse('https://komikindo.ch/naruto-chapter-700-5/');
      expect(r!.chapterNumber, 700.5);
    });

    test('abaikan www dan huruf besar di host', () {
      final r = parser.parse('https://WWW.Komiku.org/bleach-chapter-5/');
      expect(r!.siteDomain, 'komiku.org');
      expect(r.comicSlug, 'bleach');
    });

    test('abaikan query string', () {
      final r =
          parser.parse('https://komiku.org/bleach-chapter-5/?utm_source=x');
      expect(r!.chapterNumber, 5);
      expect(r.url.contains('utm_source'), isFalse);
    });
  });

  group('bukan halaman chapter (harus null)', () {
    test('halaman utama komik', () {
      expect(parser.parse('https://komiku.org/manga/solo-leveling/'), isNull);
    });

    test('beranda situs', () {
      expect(parser.parse('https://komiku.org/'), isNull);
    });

    test('URL iklan/eksternal', () {
      expect(parser.parse('https://pentaslot.example/promo'), isNull);
    });

    test('string kosong / sampah', () {
      expect(parser.parse(''), isNull);
      expect(parser.parse('bukan url'), isNull);
    });

    test('kata chapter tanpa nomor', () {
      expect(parser.parse('https://komiku.org/daftar-chapter/'), isNull);
    });
  });
}
