import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/database_constants.dart';

/// Audit log sesuai janji rancangan Bab III subbab 3.10:
/// mencatat waktu, jenis operasi, identitas pengguna lokal, objek data,
/// dan hasil proses. TIDAK pernah menyimpan PIN, kata sandi, atau kunci.
///
/// Penulisan audit bersifat best-effort: kegagalan tulis dicatat ke
/// konsol tetapi tidak boleh membatalkan transaksi utama pengguna,
/// kecuali saat sengaja dipakai di dalam transaksi (lihat repository).
class AuditService {
  AuditService(this._db);

  final Future<Database> _db;

  /// Petakan aksi → label operasi standar yang tampil di Riwayat Aktivitas.
  static const login = 'login';
  static const loginGagal = 'login_gagal';
  static const akunTerkunci = 'akun_terkunci';
  static const register = 'register';
  static const ubahPin = 'ubah_pin';
  static const keluar = 'keluar';
  static const simpanNota = 'simpan_pembelian';
  static const hapusNota = 'hapus_pembelian';
  static const simpanPenjualan = 'simpan_penjualan';
  static const batalPenjualan = 'batal_penjualan';
  static const catatMutasi = 'catat_mutasi';
  static const tolakSaldoNegatif = 'tolak_saldo_negatif';
  static const hitungEoq = 'hitung_eoq';
  static const ubahParameterEoq = 'ubah_parameter_eoq';
  static const backup = 'backup';
  static const restore = 'restore';
  static const ubahPengaturan = 'ubah_pengaturan';
  static const tambahPegawai = 'tambah_pegawai';
  static const ubahProfilPegawai = 'ubah_profil_pegawai';
  static const resetPinPegawai = 'reset_pin_pegawai';
  static const statusPegawai = 'status_pegawai';

  static Map<String, Object?> row({
    DateTime? at,
    int? userId,
    String? username,
    required String action,
    String? objectRef,
    bool ok = true,
    String? detail,
  }) => {
    'acted_at': (at ?? DateTime.now()).toIso8601String(),
    'user_id': userId,
    'username': username,
    'action': action,
    'object_ref': objectRef,
    'result': ok ? 'sukses' : 'gagal',
    'detail': detail,
  };

  Future<void> record({
    int? userId,
    String? username,
    required String action,
    String? objectRef,
    bool ok = true,
    String? detail,
    DateTime? at,
  }) async {
    try {
      final db = await _db;
      await db.insert(
        Tables.auditLogs,
        row(
          at: at,
          userId: userId,
          username: username,
          action: action,
          objectRef: objectRef,
          ok: ok,
          detail: detail,
        ),
      );
    } catch (e) {
      // Audit tidak boleh menggagalkan operasi utama.
      debugPrint('[audit] gagal mencatat $action: $e');
    }
  }

  Future<List<Map<String, Object?>>> recent({int limit = 15}) async {
    try {
      final db = await _db;
      return await db.query(
        Tables.auditLogs,
        columns: [
          'acted_at',
          'username',
          'action',
          'object_ref',
          'result',
          'detail',
        ],
        orderBy: 'id DESC',
        limit: limit,
      );
    } catch (_) {
      return const [];
    }
  }
}
