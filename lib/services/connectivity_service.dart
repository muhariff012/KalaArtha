import 'dart:io';

/// Pemeriksa konektivitas: mengembalikan true bila perangkat online.
///
/// Diinjeksi ke [AppStore] agar unit test dapat memakai pemeriksa
/// palsu tanpa bergantung jaringan nyata.
typedef ConnectivityChecker = Future<bool> Function();

/// Pemeriksaan bawaan yang ringan: lookup DNS dengan timeout singkat.
/// Tidak mengirim data pengguna apa pun; hanya menanyakan alamat host
/// publik. Kegagalan/timeout dianggap offline.
Future<bool> defaultConnectivityChecker() async {
  try {
    final List<InternetAddress> result = await InternetAddress.lookup(
      'one.one.one.one',
    ).timeout(const Duration(seconds: 3));
    return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
  } on Object {
    return false;
  }
}
