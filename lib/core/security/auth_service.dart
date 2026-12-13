import '../constants/app_constants.dart';
import 'audit_service.dart';
import '../errors/app_exception.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import 'pin_hasher.dart';
import 'session_manager.dart';

class AuthService {
  AuthService(this._repo, this._session, {this.audit});

  final AuthRepository _repo;
  final SessionManager _session;

  /// Jejak keterlacakan subbab 3.10 — TANPA PIN/kata sandi/kunci;
  /// hanya waktu, identitas, objek, hasil.
  final AuditService? audit;

  static final _pinPattern = RegExp(r'^\d{6}$');

  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  Future<bool> hasAccount() async {
    return await _repo.countUsers() > 0;
  }

  /// Registrasi hanya boleh saat tabel users masih kosong (Halaman 1A).
  Future<UserModel> registerFirstAccount({
    required String fullName,
    required String username,
    required String pin,
  }) async {
    if (await hasAccount()) {
      throw const AuthException(
        'Akun sudah ada. Silakan masuk lewat halaman Login.',
      );
    }
    final salt = await PinHasher.randomSalt();
    final hash = await PinHasher.hash(pin, salt);
    final now = DateTime.now().toIso8601String();
    // Akun pertama di perangkat ini adalah PEMILIK (administrator),
    // sesuai use case diagram laporan Bab 3.9.
    final user = UserModel(
      fullName: fullName,
      username: username,
      pinHash: hash,
      pinSalt: salt,
      role: 'pemilik',
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    final id = await _repo.insertUser(user);

    // Registrasi hanya menyimpan akun. Sesi login baru dibuat setelah
    // pengguna memasukkan username dan PIN pada halaman Login.
    await audit?.record(
      userId: id,
      username: username,
      action: AuditService.register,
      objectRef: 'users:$id',
    );
    return user.copyWith(id: id);
  }

  Future<UserModel> login({
    required String username,
    required String pin,
  }) async {
    final attempted = username.trim();
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      final sisa = _lockedUntil!.difference(DateTime.now()).inMinutes + 1;
      await audit?.record(
        username: attempted,
        action: AuditService.akunTerkunci,
        ok: false,
        objectRef: 'users:$attempted',
        detail: 'percobaan saat terkunci; sisa $sisa menit',
      );
      throw AuthException('Akun terkunci. Coba lagi dalam $sisa menit.');
    }
    final user = await _repo.getByUsername(attempted);
    if (user == null) {
      await audit?.record(
        username: attempted,
        action: AuditService.loginGagal,
        ok: false,
        objectRef: 'users:$attempted',
        detail: 'username tidak ditemukan',
      );
      throw const AuthException('Username tidak ditemukan.');
    }
    if (!user.isActive) {
      await audit?.record(
        username: attempted,
        action: AuditService.loginGagal,
        ok: false,
        objectRef: 'users:${user.id}',
        detail: 'akun pegawai nonaktif',
      );
      throw const AuthException(
        'Akun ini sedang nonaktif. Hubungi pemilik toko.',
      );
    }

    final ok = await PinHasher.verify(pin, user.pinSalt, user.pinHash);
    if (!ok) {
      _failedAttempts++;
      if (_failedAttempts >= AppConstants.maxLoginAttempts) {
        _lockedUntil = DateTime.now().add(
          const Duration(minutes: AppConstants.lockoutMinutes),
        );
        _failedAttempts = 0;
        await audit?.record(
          userId: user.id,
          username: attempted,
          action: AuditService.akunTerkunci,
          ok: false,
          objectRef: 'users:${user.id}',
          detail:
              '${AppConstants.maxLoginAttempts} PIN salah — terkunci ${AppConstants.lockoutMinutes} menit',
        );
        throw AuthException(
          'PIN salah ${AppConstants.maxLoginAttempts} kali. Akun terkunci ${AppConstants.lockoutMinutes} menit.',
        );
      }
      final sisa = AppConstants.maxLoginAttempts - _failedAttempts;
      await audit?.record(
        userId: user.id,
        username: attempted,
        action: AuditService.loginGagal,
        ok: false,
        objectRef: 'users:${user.id}',
        detail: 'PIN salah — sisa percobaan $sisa',
      );
      throw AuthException('PIN salah. Sisa percobaan $sisa kali.');
    }
    _failedAttempts = 0;
    _lockedUntil = null;
    await _session.start(
      userId: user.id!,
      username: user.username,
      role: user.role,
    );
    await audit?.record(
      userId: user.id,
      username: attempted,
      action: AuditService.login,
      objectRef: 'users:${user.id}',
    );
    return user;
  }

  /// Pendaftaran akun PEGAWAI dari halaman Login (tanpa sesi). Agar tidak
  /// sembarang orang bisa membuat akun, pemilik toko harus mengotorisasi
  /// dengan username + PIN-nya. Percobaan PIN pemilik yang salah memakai
  /// pembatas percobaan yang sama dengan login.
  Future<UserModel> registerEmployeeWithOwnerApproval({
    required String fullName,
    required String username,
    required String pin,
    required String ownerUsername,
    required String ownerPin,
  }) async {
    final ownerName = ownerUsername.trim();
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      final sisa = _lockedUntil!.difference(DateTime.now()).inMinutes + 1;
      throw AuthException('Terlalu banyak percobaan. Coba lagi dalam $sisa menit.');
    }
    final owner = await _repo.getByUsername(ownerName);
    if (owner == null || !owner.isOwner || !owner.isActive) {
      await audit?.record(
        username: ownerName,
        action: AuditService.loginGagal,
        ok: false,
        objectRef: 'users:$ownerName',
        detail: 'otorisasi pendaftaran pegawai ditolak (bukan pemilik)',
      );
      throw const AuthException(
        'Username pemilik tidak ditemukan atau bukan akun pemilik.',
      );
    }
    final ok = await PinHasher.verify(ownerPin, owner.pinSalt, owner.pinHash);
    if (!ok) {
      _failedAttempts++;
      if (_failedAttempts >= AppConstants.maxLoginAttempts) {
        _lockedUntil = DateTime.now().add(
          const Duration(minutes: AppConstants.lockoutMinutes),
        );
        _failedAttempts = 0;
        throw AuthException(
          'PIN pemilik salah ${AppConstants.maxLoginAttempts} kali. '
          'Dikunci ${AppConstants.lockoutMinutes} menit.',
        );
      }
      throw AuthException(
        'PIN pemilik salah. Sisa percobaan '
        '${AppConstants.maxLoginAttempts - _failedAttempts} kali.',
      );
    }
    _failedAttempts = 0;
    _lockedUntil = null;

    final user = await createEmployee(
      fullName: fullName,
      username: username,
      pin: pin,
    );
    await audit?.record(
      userId: owner.id,
      username: owner.username,
      action: AuditService.tambahPegawai,
      objectRef: 'users:${user.id}',
      detail: 'pegawai @${user.username} didaftarkan dari halaman Login '
          'dengan otorisasi pemilik',
    );
    return user;
  }

  Future<UserModel> updateProfile({
    required int userId,
    required String fullName,
    required String username,
  }) async {
    final name = fullName.trim();
    final newUsername = username.trim();
    if (name.isEmpty) throw const AuthException('Nama admin wajib diisi.');
    if (newUsername.length < 5 || newUsername.contains(RegExp(r'\s'))) {
      throw const AuthException('Username minimal 5 karakter dan tanpa spasi.');
    }

    final current = await _repo.getById(userId);
    if (current == null) throw const NotFoundException('Akun tidak ditemukan.');
    final existing = await _repo.getByUsername(newUsername);
    if (existing != null && existing.id != userId) {
      throw const AuthException('Username sudah digunakan akun lain.');
    }

    await _repo.updateProfile(
      userId: userId,
      fullName: name,
      username: newUsername,
    );
    await _session.updateUsername(newUsername);
    await audit?.record(
      userId: userId,
      username: newUsername,
      action: AuditService.ubahPengaturan,
      objectRef: 'users:$userId',
      detail: 'profil admin diperbarui',
    );
    return (await _repo.getById(userId))!;
  }

  Future<void> changePin({
    required int userId,
    required String oldPin,
    required String newPin,
  }) async {
    final user = await _repo.getById(userId);
    if (user == null) throw const NotFoundException('Akun tidak ditemukan.');
    final ok = await PinHasher.verify(oldPin, user.pinSalt, user.pinHash);
    if (!ok) {
      await audit?.record(
        userId: userId,
        username: user.username,
        action: AuditService.ubahPin,
        ok: false,
        objectRef: 'users:$userId',
        detail: 'PIN lama salah',
      );
      throw const AuthException('PIN lama salah.');
    }
    final salt = await PinHasher.randomSalt();
    final hash = await PinHasher.hash(newPin, salt);
    await _repo.updatePin(userId: userId, pinHash: hash, pinSalt: salt);
    await audit?.record(
      userId: userId,
      username: user.username,
      action: AuditService.ubahPin,
      objectRef: 'users:$userId',
      detail: 'PIN diganti',
    );
  }

  Future<void> logout() async {
    await audit?.record(
      userId: await _session.userId,
      username: await _session.username,
      action: AuditService.keluar,
    );
    await _session.end();
  }

  // ── Use case "kelola akun pegawai" (khusus pemilik) ──────────────────

  Future<List<UserModel>> listUsers() => _repo.listUsers();

  /// Pemilik menambah akun PEGAWAI (pencatat transaksi).
  Future<UserModel> createEmployee({
    required String fullName,
    required String username,
    required String pin,
  }) async {
    final name = fullName.trim();
    final uname = username.trim();
    if (name.isEmpty) throw const AuthException('Nama pegawai wajib diisi.');
    if (uname.length < 5 || uname.contains(RegExp(r'\s'))) {
      throw const AuthException(
        'Username minimal 5 karakter dan tanpa spasi.',
      );
    }
    if (!_pinPattern.hasMatch(pin)) {
      throw const AuthException('PIN harus 6 angka.');
    }
    if (await _repo.getByUsername(uname) != null) {
      throw const AuthException('Username sudah digunakan.');
    }
    final salt = await PinHasher.randomSalt();
    final hash = await PinHasher.hash(pin, salt);
    final now = DateTime.now().toIso8601String();
    final user = UserModel(
      fullName: name,
      username: uname,
      pinHash: hash,
      pinSalt: salt,
      role: 'pegawai',
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    final id = await _repo.insertUser(user);
    await audit?.record(
      action: AuditService.tambahPegawai,
      objectRef: 'users:$id',
      detail: 'pegawai baru @$uname',
    );
    return user.copyWith(id: id);
  }

  /// Pemilik mengubah nama/username akun pegawai (atau profilnya sendiri
  /// tanpa menyentuh sesi — untuk profil sendiri gunakan updateProfile).
  Future<void> updateAccount({
    required int userId,
    required String fullName,
    required String username,
  }) async {
    final name = fullName.trim();
    final uname = username.trim();
    if (name.isEmpty) throw const AuthException('Nama wajib diisi.');
    if (uname.length < 5 || uname.contains(RegExp(r'\s'))) {
      throw const AuthException(
        'Username minimal 5 karakter dan tanpa spasi.',
      );
    }
    final existing = await _repo.getByUsername(uname);
    if (existing != null && existing.id != userId) {
      throw const AuthException('Username sudah digunakan akun lain.');
    }
    final target = await _repo.getById(userId);
    if (target == null) throw const NotFoundException('Akun tidak ditemukan.');
    await _repo.updateAccount(
      userId: userId,
      fullName: name,
      username: uname,
    );
    await audit?.record(
      userId: userId,
      action: AuditService.ubahProfilPegawai,
      objectRef: 'users:$userId',
      detail: 'profil @$uname diperbarui',
    );
  }

  /// Pemilik menyetel ulang PIN pegawai (PIN baru langsung aktif).
  Future<void> resetEmployeePin({
    required int userId,
    required String newPin,
  }) async {
    if (!_pinPattern.hasMatch(newPin)) {
      throw const AuthException('PIN baru harus 6 angka.');
    }
    final salt = await PinHasher.randomSalt();
    final hash = await PinHasher.hash(newPin, salt);
    await _repo.setPin(userId: userId, pinHash: hash, pinSalt: salt);
    await audit?.record(
      userId: userId,
      action: AuditService.resetPinPegawai,
      objectRef: 'users:$userId',
      detail: 'PIN pegawai disetel ulang oleh pemilik',
    );
  }

  /// Nonaktifkan/aktifkan kembali akun pegawai. Riwayat transaksi dan
  /// audit log tidak berubah; akun nonaktif tidak bisa login.
  Future<void> setUserActive({required int userId, required bool active}) async {
    final target = await _repo.getById(userId);
    if (target == null) throw const NotFoundException('Akun tidak ditemukan.');
    if (target.isOwner) {
      throw const AuthException(
        'Akun pemilik tidak boleh dinonaktifkan dari sini.',
      );
    }
    await _repo.setActive(userId, active);
    await audit?.record(
      userId: userId,
      action: AuditService.statusPegawai,
      objectRef: 'users:$userId',
      detail: active
          ? 'pegawai diaktifkan kembali'
          : 'pegawai dinonaktifkan (riwayat tetap tersimpan)',
    );
  }
}
