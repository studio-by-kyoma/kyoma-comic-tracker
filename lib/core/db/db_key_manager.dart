import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Mengelola kunci enkripsi SQLCipher.
///
/// Kunci dibuat sekali di device (32 byte acak kuat), disimpan di secure
/// storage OS (Android Keystore). Dipakai sebagai RAW KEY SQLCipher
/// (format `x'<64 hex>'`) supaya buka DB cepat (tanpa PBKDF2).
class DbKeyManager {
  DbKeyManager._();

  static const _storage = FlutterSecureStorage();
  static const _keyName = 'db_key_hex';

  /// Kembalikan kunci siap pakai untuk `openDatabase(password: ...)`.
  static Future<String> rawKey() async {
    var hex = await _storage.read(key: _keyName);
    if (hex == null || hex.length != 64) {
      hex = _generateHex();
      await _storage.write(key: _keyName, value: hex);
    }
    return "x'$hex'";
  }

  static String _generateHex() {
    final r = Random.secure();
    final bytes = List<int>.generate(32, (_) => r.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
