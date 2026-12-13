import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kunci AES-256 acak disimpan di secure storage.
/// Digunakan untuk backup terenkripsi.
class EncryptionService {
  EncryptionService(this._storage);

  final FlutterSecureStorage _storage;

  static const String _kMasterKey = 'backup_master_key';
  static final AesGcm _aes = AesGcm.with256bits();

  /// Mengambil kunci yang tersimpan atau membuat kunci baru.
  Future<SecretKey> _key() async {
    final stored = await _storage.read(key: _kMasterKey);

    if (stored != null) {
      return SecretKey(base64Decode(stored));
    }

    // Kunci AES-256 membutuhkan 32 byte.
    final random = Random.secure();
    final keyBytes = List<int>.generate(32, (_) => random.nextInt(256));

    await _storage.write(key: _kMasterKey, value: base64Encode(keyBytes));

    return SecretKey(keyBytes);
  }

  /// Mengenkripsi Map menjadi string Base64.
  Future<String> encryptJson(Map<String, Object?> data) async {
    final secretKey = await _key();

    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(data)),
      secretKey: secretKey,
    );

    final envelope = <String, String>{
      'n': base64Encode(box.nonce),
      'c': base64Encode(box.cipherText),
      'm': base64Encode(box.mac.bytes),
    };

    return base64Encode(utf8.encode(jsonEncode(envelope)));
  }

  /// Mendekripsi string Base64 menjadi Map.
  Future<Map<String, Object?>> decryptJson(String encoded) async {
    final envelope =
        jsonDecode(utf8.decode(base64Decode(encoded))) as Map<String, dynamic>;

    final box = SecretBox(
      base64Decode(envelope['c'] as String),
      nonce: base64Decode(envelope['n'] as String),
      mac: Mac(base64Decode(envelope['m'] as String)),
    );

    final clear = await _aes.decrypt(box, secretKey: await _key());

    return jsonDecode(utf8.decode(clear)) as Map<String, Object?>;
  }
}
