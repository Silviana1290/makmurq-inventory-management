class UserModel {
  const UserModel({
    this.id,
    required this.fullName,
    required this.username,
    this.pinHash = '',
    this.pinSalt = '',
    this.role = 'pemilik',
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String fullName, username, pinHash, pinSalt, role;
  final bool isActive;
  final String createdAt, updatedAt;

  /// Peran sesuai use case laporan Bab 3.9:
  /// - 'pemilik'  : akses penuh (parameter EOQ, kalender musim, akun
  ///                pegawai, log audit penuh, dan seluruh use case pegawai).
  /// - 'pegawai'  : kelola barang/pemasok, catat pembelian, penjualan,
  ///                mutasi stok, lihat posisi stok & rekomendasi, laporan.
  /// - 'pengelola': nilai lama database sebelum v5 — dinormalkan ke
  ///                'pemilik' saat dibaca.
  bool get isOwner => role == 'pemilik' || role == 'pengelola';

  factory UserModel.fromMap(Map<String, Object?> m) => UserModel(
    id: m['id'] as int?,
    fullName: m['full_name'] as String,
    username: m['username'] as String,
    pinHash: (m['pin_hash'] ?? '') as String,
    pinSalt: (m['pin_salt'] ?? '') as String,
    role: _normalizeRole((m['role'] ?? 'pemilik') as String),
    isActive: (m['is_active'] ?? 1) == 1,
    createdAt: m['created_at'] as String,
    updatedAt: m['updated_at'] as String,
  );

  static String _normalizeRole(String raw) {
    final value = raw.trim().toLowerCase();
    if (value == 'pegawai') return 'pegawai';
    return 'pemilik'; // termasuk 'pengelola' versi lama
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'full_name': fullName,
    'username': username,
    'pin_hash': pinHash,
    'pin_salt': pinSalt,
    'role': role,
    'is_active': isActive ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  UserModel copyWith({
    int? id,
    String? fullName,
    String? username,
    String? role,
    bool? isActive,
  }) => UserModel(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    username: username ?? this.username,
    pinHash: pinHash,
    pinSalt: pinSalt,
    role: role ?? this.role,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
