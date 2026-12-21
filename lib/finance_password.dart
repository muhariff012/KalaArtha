import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Hash password keuangan lokal.
///
/// Password tidak pernah disimpan sebagai teks asli. Flutter lokal
/// memakai PBKDF2-HMAC-SHA256 dengan salt acak 16 byte dan 60.000
/// iterasi. Ini layak untuk penyimpanan lokal, tetapi Argon2id di
/// server MCP Rust memakai Argon2id.
class FinancePasswordHash {
  const FinancePasswordHash({
    required this.saltBase64,
    required this.hashBase64,
    required this.iterations,
  });

  final String saltBase64;
  final String hashBase64;
  final int iterations;
}

const int financePasswordIterations = 60000;

String? validateFinancePasswordStrength(String password) {
  if (password.length < 8) {
    return 'Password keuangan minimal 8 karakter.';
  }
  if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
      !RegExp(r'[0-9]').hasMatch(password)) {
    return 'Password keuangan harus memuat huruf dan angka.';
  }
  return null;
}

FinancePasswordHash hashFinancePassword(String password, [Random? random]) {
  final Random rng = random ?? Random.secure();
  final Uint8List salt = Uint8List.fromList(
    List<int>.generate(16, (_) => rng.nextInt(256)),
  );
  final Uint8List hash = _pbkdf2(
    utf8.encode(password),
    salt,
    financePasswordIterations,
    32,
  );
  return FinancePasswordHash(
    saltBase64: base64Encode(salt),
    hashBase64: base64Encode(hash),
    iterations: financePasswordIterations,
  );
}

bool verifyFinancePassword(
  String password, {
  required String? saltBase64,
  required String? hashBase64,
  required int iterations,
}) {
  if (saltBase64 == null || hashBase64 == null || iterations <= 0) {
    return false;
  }
  try {
    final Uint8List expected = base64Decode(hashBase64);
    final Uint8List actual = _pbkdf2(
      utf8.encode(password),
      base64Decode(saltBase64),
      iterations,
      expected.length,
    );
    int difference = actual.length ^ expected.length;
    for (int i = 0; i < actual.length && i < expected.length; i++) {
      difference |= actual[i] ^ expected[i];
    }
    return difference == 0;
  } on FormatException {
    return false;
  }
}

Uint8List _pbkdf2(
  List<int> password,
  List<int> salt,
  int iterations,
  int keyLength,
) {
  final Hmac hmac = Hmac(sha256, password);
  final int hashLength = sha256.convert(<int>[]).bytes.length;
  final int blockCount = (keyLength / hashLength).ceil();
  final BytesBuilder result = BytesBuilder();

  for (int block = 1; block <= blockCount; block++) {
    final List<int> blockSalt = <int>[
      ...salt,
      (block >> 24) & 0xff,
      (block >> 16) & 0xff,
      (block >> 8) & 0xff,
      block & 0xff,
    ];
    List<int> u = hmac.convert(blockSalt).bytes;
    final Uint8List t = Uint8List.fromList(u);
    for (int i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (int j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    result.add(t);
  }
  return Uint8List.fromList(result.toBytes().sublist(0, keyLength));
}
