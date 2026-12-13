import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionManager {
  SessionManager(this._storage);
  final FlutterSecureStorage _storage;

  static const _kUserId = 'session_user_id';
  static const _kUsername = 'session_username';
  static const _kRole = 'session_role';
  static const _kLastActive = 'session_last_active';
  static const _kLockMinutes = 'session_lock_minutes';

  Future<void> start({
    required int userId,
    required String username,
    required String role,
  }) async {
    await _storage.write(key: _kUserId, value: '$userId');
    await _storage.write(key: _kUsername, value: username);
    await _storage.write(key: _kRole, value: role);
    await touch();
  }

  Future<void> touch() async => _storage.write(
    key: _kLastActive,
    value: DateTime.now().toIso8601String(),
  );

  Future<int?> get userId async {
    final v = await _storage.read(key: _kUserId);
    return v == null ? null : int.tryParse(v);
  }

  Future<String?> get username => _storage.read(key: _kUsername);

  /// Peran sesi aktif: 'pemilik' atau 'pegawai' (null = belum login).
  Future<String?> get role => _storage.read(key: _kRole);

  /// true bila sesi berjalan sebagai pemilik. Sesi lama tanpa kunci role
  /// (instalasi sebelum v5) dianggap pemilik.
  Future<bool> get isOwner async {
    final value = await _storage.read(key: _kRole);
    return value == null || value == 'pemilik' || value == 'pengelola';
  }

  Future<void> updateUsername(String username) =>
      _storage.write(key: _kUsername, value: username);

  Future<int> lockMinutes() async {
    final v = await _storage.read(key: _kLockMinutes);
    return int.tryParse(v ?? '') ?? 5;
  }

  Future<void> setLockMinutes(int minutes) =>
      _storage.write(key: _kLockMinutes, value: '$minutes');

  Future<bool> hasActiveSession() async {
    final id = await userId;
    if (id == null) return false;
    final last = await _storage.read(key: _kLastActive);
    if (last == null) return false;
    final elapsed = DateTime.now().difference(DateTime.parse(last));
    return elapsed.inMinutes < await lockMinutes();
  }

  Future<void> end() async {
    await _storage.delete(key: _kUserId);
    await _storage.delete(key: _kUsername);
    await _storage.delete(key: _kRole);
    await _storage.delete(key: _kLastActive);
  }
}
