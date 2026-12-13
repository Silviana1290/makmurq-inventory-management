import 'package:sqflite/sqflite.dart';

import '../models/user_model.dart';
import '../../core/constants/database_constants.dart';

class AuthRepository {
  AuthRepository(this._db);
  final Future<Database> _db;

  Future<int> countUsers() async {
    final db = await _db;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM ${Tables.users}'),
        ) ??
        0;
  }

  Future<UserModel?> getByUsername(String username) async {
    final db = await _db;
    final rows = await db.query(
      Tables.users,
      where: 'username = ?',
      whereArgs: [username],
      limit: 1,
    );
    return rows.isEmpty ? null : UserModel.fromMap(rows.first);
  }

  Future<UserModel?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      Tables.users,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : UserModel.fromMap(rows.first);
  }

  Future<int> insertUser(UserModel user) async {
    final db = await _db;
    return db.insert(Tables.users, user.toMap());
  }

  /// Seluruh akun (pemilik + pegawai) untuk menu Kelola Akun Pegawai.
  Future<List<UserModel>> listUsers() async {
    final db = await _db;
    final rows = await db.query(
      Tables.users,
      orderBy: "CASE role WHEN 'pemilik' THEN 0 ELSE 1 END, username",
    );
    return rows.map(UserModel.fromMap).toList();
  }

  /// Nonaktifkan / aktifkan kembali akun (pegawai).
  /// Riwayat transaksi (created_by) dan audit log tetap tersimpan.
  Future<void> setActive(int userId, bool active) async {
    final db = await _db;
    await db.update(
      Tables.users,
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  /// Ubah profil akun TANPA menyentuh sesi login pemilik yang sedang aktif.
  /// (updateProfile dipakai untuk akun sendiri; ini untuk akun pegawai.)
  Future<void> updateAccount({
    required int userId,
    required String fullName,
    required String username,
  }) async {
    final db = await _db;
    await db.update(
      Tables.users,
      {
        'full_name': fullName,
        'username': username,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  /// Setel ulang PIN milik akun lain (pegawai) oleh pemilik.
  Future<void> setPin({
    required int userId,
    required String pinHash,
    required String pinSalt,
  }) async {
    final db = await _db;
    await db.update(
      Tables.users,
      {
        'pin_hash': pinHash,
        'pin_salt': pinSalt,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> updateProfile({
    required int userId,
    required String fullName,
    required String username,
  }) async {
    final db = await _db;
    await db.update(
      Tables.users,
      {
        'full_name': fullName,
        'username': username,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> updatePin({
    required int userId,
    required String pinHash,
    required String pinSalt,
  }) async {
    final db = await _db;
    await db.update(
      Tables.users,
      {
        'pin_hash': pinHash,
        'pin_salt': pinSalt,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }
}
