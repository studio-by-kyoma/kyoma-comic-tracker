import 'package:comic_tracker/features/library/comic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Comic sample() => Comic(
        id: 'uuid-1',
        comicKey: 'komiku.org/solo-leveling',
        title: 'Solo Leveling',
        siteDomain: 'komiku.org',
        lastChapterLabel: 'Chapter 158',
        lastChapterUrl: 'https://komiku.org/solo-leveling-chapter-158/',
        lastChapterNum: 158,
        lastReadAt: 1000,
        deleted: false,
        updatedAt: 1000,
      );

  test('toMap lalu fromMap menghasilkan data yang sama', () {
    final a = sample();
    final b = Comic.fromMap(a.toMap());
    expect(b.id, a.id);
    expect(b.comicKey, a.comicKey);
    expect(b.title, a.title);
    expect(b.lastChapterNum, a.lastChapterNum);
    expect(b.deleted, a.deleted);
    expect(b.updatedAt, a.updatedAt);
  });

  test('deleted disimpan sebagai 1/0 di map', () {
    expect(sample().toMap()['deleted'], 0);
    expect(sample().copyWith(deleted: true).toMap()['deleted'], 1);
  });

  test('copyWith mengganti sebagian field saja', () {
    final a = sample();
    final b = a.copyWith(title: 'Judul Baru', lastReadAt: 2000);
    expect(b.title, 'Judul Baru');
    expect(b.lastReadAt, 2000);
    expect(b.comicKey, a.comicKey); // tidak berubah
  });

  test('chapter desimal bertahan lewat map', () {
    final a = sample().copyWith(lastChapterNum: 10.5);
    final b = Comic.fromMap(a.toMap());
    expect(b.lastChapterNum, 10.5);
  });
}
