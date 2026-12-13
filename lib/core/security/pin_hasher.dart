import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// PIN di-hash menggunakan PBKDF2-HMAC-SHA256
/// dengan 100.000 iterasi dan salt acak 16 byte.
class PinHasher {
  PinHasher._();

  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 100000,
    bits: 256,
  );

  /// Membuat salt acak sepanjang 16 byte.
  static Future<String> randomSalt() async {
    final random = Random.secure();

    final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));

    return base64Encode(saltBytes);
  }

  /// Menghasilkan hash PIN menggunakan PBKDF2.
  static Future<String> hash(String pin, String saltB64) async {
    final salt = base64Decode(saltB64);

    final key = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: salt,
    );

    return base64Encode(await key.extractBytes());
  }

  /// Memverifikasi PIN dengan membandingkan hash.
  static Future<bool> verify(
    String pin,
    String saltB64,
    String expected,
  ) async {
    final actual = await hash(pin, saltB64);

    if (actual.length != expected.length) {
      return false;
    }

    // Perbandingan karakter tanpa berhenti pada karakter berbeda pertama.
    var diff = 0;

    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }

    return diff == 0;
  }
}
