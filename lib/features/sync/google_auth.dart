import 'package:google_sign_in/google_sign_in.dart';

/// Login Google + otorisasi scope Drive appData.
///
/// Scope minimal: hanya `drive.appdata` (folder tersembunyi khusus app).
/// google_sign_in 7.x di Android butuh `serverClientId` = Client ID OAuth
/// tipe **Web application** dari Google Cloud Console (OAuth client Android
/// tetap harus ada juga, pakai package name + SHA-1).
class GoogleAuth {
  // ====== GANTI dengan Web client ID punyamu ======
  // Google Cloud Console → Credentials → OAuth client ID (type: Web application)
  // → salin "Client ID"-nya (diakhiri .apps.googleusercontent.com).
  static const _serverClientId =
      '243728271654-vgb2hrutsmqcn2pnnghb3j2lapd6fgp9.apps.googleusercontent.com';
  // =================================================

  static const scopes = ['https://www.googleapis.com/auth/drive.appdata'];

  bool _inited = false;
  GoogleSignInAccount? _user;

  GoogleSignInAccount? get user => _user;
  bool get isSignedIn => _user != null;
  String? get email => _user?.email;

  Future<void> _ensureInit() async {
    if (_inited) return;
    await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
    _inited = true;
  }

  /// Login eksplisit (dipicu tombol). Melempar exception kalau gagal/dibatalkan.
  Future<void> signIn() async {
    await _ensureInit();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw Exception('Platform ini tidak mendukung login Google.');
    }
    _user = await GoogleSignIn.instance.authenticate();
    await _user!.authorizationClient.authorizeScopes(scopes);
  }

  /// Pulihkan sesi login lama tanpa prompt (buat auto-sync saat app dibuka).
  Future<void> tryRestore() async {
    await _ensureInit();
    final result = GoogleSignIn.instance.attemptLightweightAuthentication();
    if (result != null) {
      _user = await result;
    }
  }

  /// Header Authorization untuk panggilan Drive REST, atau null kalau belum siap.
  Future<Map<String, String>?> headers() async {
    await _ensureInit();
    final u = _user;
    if (u == null) return null;
    final client = u.authorizationClient;
    var h = await client.authorizationHeaders(scopes);
    if (h == null) {
      await client.authorizeScopes(scopes);
      h = await client.authorizationHeaders(scopes);
    }
    return h;
  }

  Future<void> signOut() async {
    await _ensureInit();
    await GoogleSignIn.instance.disconnect();
    _user = null;
  }
}
