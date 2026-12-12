/// Model satu komik dalam koleksi. Immutable + copyWith supaya aman dipakai
/// di state management. Dart murni (toMap/fromMap diuji tanpa DB).
library;

class Comic {
  /// UUID, kunci utama & kunci sync antar device.
  final String id;

  /// Kunci kanonik `domain/slug`, UNIQUE. Dipakai saat upsert dari parser.
  final String comicKey;

  /// Nama komik untuk tampil & search.
  final String title;

  final String siteDomain;

  /// URL halaman utama komik (opsional).
  final String? landingUrl;

  final String? lastChapterLabel;
  final String? lastChapterUrl;

  /// Nomor chapter terakhir sebagai angka (buat urutan & aturan "jangan mundur").
  final double? lastChapterNum;

  /// Timestamp (epoch ms) terakhir baca — untuk urut "lanjut baca".
  final int lastReadAt;

  final String? coverUrl;

  /// Soft delete (tombstone) supaya sync konsisten.
  final bool deleted;

  /// Timestamp (epoch ms) update terakhir — untuk resolusi konflik sync.
  final int updatedAt;

  const Comic({
    required this.id,
    required this.comicKey,
    required this.title,
    required this.siteDomain,
    this.landingUrl,
    this.lastChapterLabel,
    this.lastChapterUrl,
    this.lastChapterNum,
    required this.lastReadAt,
    this.coverUrl,
    this.deleted = false,
    required this.updatedAt,
  });

  Comic copyWith({
    String? comicKey,
    String? title,
    String? siteDomain,
    String? landingUrl,
    String? lastChapterLabel,
    String? lastChapterUrl,
    double? lastChapterNum,
    int? lastReadAt,
    String? coverUrl,
    bool? deleted,
    int? updatedAt,
  }) {
    return Comic(
      id: id,
      comicKey: comicKey ?? this.comicKey,
      title: title ?? this.title,
      siteDomain: siteDomain ?? this.siteDomain,
      landingUrl: landingUrl ?? this.landingUrl,
      lastChapterLabel: lastChapterLabel ?? this.lastChapterLabel,
      lastChapterUrl: lastChapterUrl ?? this.lastChapterUrl,
      lastChapterNum: lastChapterNum ?? this.lastChapterNum,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      coverUrl: coverUrl ?? this.coverUrl,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'comic_key': comicKey,
        'title': title,
        'site_domain': siteDomain,
        'landing_url': landingUrl,
        'last_chapter_label': lastChapterLabel,
        'last_chapter_url': lastChapterUrl,
        'last_chapter_num': lastChapterNum,
        'last_read_at': lastReadAt,
        'cover_url': coverUrl,
        'deleted': deleted ? 1 : 0,
        'updated_at': updatedAt,
      };

  factory Comic.fromMap(Map<String, Object?> m) => Comic(
        id: m['id'] as String,
        comicKey: m['comic_key'] as String,
        title: m['title'] as String,
        siteDomain: m['site_domain'] as String,
        landingUrl: m['landing_url'] as String?,
        lastChapterLabel: m['last_chapter_label'] as String?,
        lastChapterUrl: m['last_chapter_url'] as String?,
        lastChapterNum: (m['last_chapter_num'] as num?)?.toDouble(),
        lastReadAt: (m['last_read_at'] as num).toInt(),
        coverUrl: m['cover_url'] as String?,
        deleted: (m['deleted'] as num).toInt() == 1,
        updatedAt: (m['updated_at'] as num).toInt(),
      );
}
