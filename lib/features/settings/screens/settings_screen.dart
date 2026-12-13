import 'dart:io'
    if (dart.library.js_interop) '../../../core/security/backup_io_stub.dart'
    as io;

import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/security/audit_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/repositories/providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _lockMinutes = AppConstants.defaultLockMinutes;
  String? _username;
  String? _fullName;
  String? _role;
  String? _lastBackupPath;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final session = ref.read(sessionProvider);

      final username = await session.username;
      final userId = await session.userId;
      final user = userId == null
          ? null
          : await ref.read(authRepositoryProvider).getById(userId);
      final lockMinutes = await session.lockMinutes();
      final role = await session.role ?? user?.role;

      if (kIsWeb) {
        if (!mounted) return;
        setState(() {
          _username = username;
          _fullName = user?.fullName;
          _role = role;
          _lockMinutes = lockMinutes;
          _lastBackupPath = null;
        });
        return;
      }

      final directory = await _backupDir();
      final latest = await ref
          .read(backupServiceProvider)
          .latestBackup(directory.path);

      if (!mounted) return;

      setState(() {
        _username = username;
        _fullName = user?.fullName;
        _role = role;
        _lockMinutes = lockMinutes;
        _lastBackupPath = latest?.path;
      });
    } catch (e) {
      debugPrint('Gagal memuat pengaturan: $e');
    }
  }

  Future<io.Directory> _backupDir() async {
    final docs = await getApplicationDocumentsDirectory();

    final directory = io.Directory('${docs.path}/${AppConstants.backupFolder}');

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    return directory;
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.terakota : null,
      ),
    );
  }

  Future<void> _editProfile() async {
    final session = ref.read(sessionProvider);
    final userId = await session.userId;
    if (!mounted) return;
    if (userId == null) {
      _showMessage('Sesi pengguna tidak ditemukan.', isError: true);
      return;
    }

    final user = await ref.read(authRepositoryProvider).getById(userId);
    if (!mounted || user == null) {
      _showMessage('Data akun tidak ditemukan.', isError: true);
      return;
    }

    final nameCtrl = TextEditingController(text: user.fullName);
    final usernameCtrl = TextEditingController(text: user.username);
    try {
      final save = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit Profil Admin'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nama admin'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: usernameCtrl,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('BATAL'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SIMPAN'),
            ),
          ],
        ),
      );
      if (!mounted || save != true) return;

      final updated = await ref
          .read(authServiceApiProvider)
          .updateProfile(
            userId: userId,
            fullName: nameCtrl.text,
            username: usernameCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _fullName = updated.fullName;
        _username = updated.username;
      });
      _showMessage(
        'Profil berhasil disimpan. Gunakan username baru saat login.',
      );
    } catch (e) {
      _showMessage('Gagal memperbarui profil: $e', isError: true);
    } finally {
      nameCtrl.dispose();
      usernameCtrl.dispose();
    }
  }

  Future<void> _changePin() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ubah PIN', style: TextStyle(fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'PIN lama'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'PIN baru (6 angka)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('BATAL'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SIMPAN'),
            ),
          ],
        ),
      );

      if (!mounted || ok != true) return;

      final newPin = newCtrl.text.trim();

      if (newPin.length != 6 || !RegExp(r'^\d{6}$').hasMatch(newPin)) {
        _showMessage('PIN baru harus terdiri dari 6 angka.', isError: true);
        return;
      }

      final session = ref.read(sessionProvider);
      final userId = await session.userId;

      if (!mounted) return;

      if (userId == null) {
        _showMessage('Sesi pengguna tidak ditemukan.', isError: true);
        return;
      }

      await ref
          .read(authServiceApiProvider)
          .changePin(
            userId: userId,
            oldPin: oldCtrl.text.trim(),
            newPin: newPin,
          );

      if (!mounted) return;

      _showMessage('PIN berhasil diubah.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Gagal mengubah PIN: $e', isError: true);
    } finally {
      oldCtrl.dispose();
      newCtrl.dispose();
    }
  }

  Future<void> _backup() async {
    final session = ref.read(sessionProvider);
    final audit = ref.read(auditServiceProvider);

    try {
      if (kIsWeb) {
        final encrypted = await ref
            .read(backupServiceProvider)
            .exportEncrypted();
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final name = '${AppConstants.backupPrefix}_$stamp.bak';
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                Uint8List.fromList(utf8.encode(encrypted)),
                mimeType: 'application/octet-stream',
              ),
            ],
            fileNameOverrides: [name],
            subject: 'Backup data MakmurQ',
            text: 'Backup terenkripsi MakmurQ',
          ),
        );
        await audit.record(
          userId: await session.userId,
          username: await session.username,
          action: AuditService.backup,
          objectRef: name,
        );
        if (!mounted) return;
        _showMessage('Backup terenkripsi berhasil disiapkan untuk diunduh.');
        return;
      }

      final directory = await _backupDir();
      final file = await ref
          .read(backupServiceProvider)
          .exportTo(directory.path);

      await audit.record(
        userId: await session.userId,
        username: await session.username,
        action: AuditService.backup,
        objectRef: file.path.split('/').last,
      );

      if (!mounted) return;

      setState(() {
        _lastBackupPath = file.path;
      });

      _showMessage('Backup terenkripsi berhasil disimpan:\n${file.path}');
    } catch (e) {
      await audit.record(
        userId: await session.userId,
        username: await session.username,
        action: AuditService.backup,
        ok: false,
        detail: '$e',
      );

      if (!mounted) return;

      _showMessage('Backup gagal: $e', isError: true);
    }
  }

  Future<void> _restore() async {
    try {
      if (kIsWeb) {
        final pickedFiles = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['bak'],
        );
        if (pickedFiles.isEmpty) return;
        final picked = pickedFiles.single;
        // file_picker v13 menyediakan readAsBytes(), bukan getter bytes.
        final bytes = await picked.readAsBytes();
        // Pemilihan file adalah operasi asynchronous; pastikan widget masih aktif
        // sebelum menggunakan BuildContext untuk menampilkan dialog.
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Pulihkan data?'),
            content: Text(
              'Semua data sekarang akan DIGANTI dengan isi backup: ${picked.name}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('BATAL'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('PULIHKAN'),
              ),
            ],
          ),
        );
        if (!mounted || ok != true) return;
        final session = ref.read(sessionProvider);
        final audit = ref.read(auditServiceProvider);
        await ref
            .read(backupServiceProvider)
            .restoreFromText(utf8.decode(bytes));
        await audit.record(
          userId: await session.userId,
          username: await session.username,
          action: AuditService.restore,
          objectRef: picked.name,
        );
        if (!mounted) return;
        _showMessage(
          'Data berhasil dipulihkan. Aplikasi akan kembali ke halaman masuk.',
        );
        await session.end();
        if (!mounted) return;
        context.go('/login');
        return;
      }

      final directory = await _backupDir();

      final latest = await ref
          .read(backupServiceProvider)
          .latestBackup(directory.path);

      if (!mounted) return;

      if (latest == null) {
        _showMessage('Belum ada berkas backup di perangkat.', isError: true);
        return;
      }

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pulihkan data?'),
          content: Text(
            'Semua data sekarang akan DIGANTI '
            'dengan isi backup:\n${latest.path}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('BATAL'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('PULIHKAN'),
            ),
          ],
        ),
      );

      if (!mounted || ok != true) return;

      final session = ref.read(sessionProvider);
      final audit = ref.read(auditServiceProvider);

      try {
        await ref.read(backupServiceProvider).restoreFrom(latest.path);

        await audit.record(
          userId: await session.userId,
          username: await session.username,
          action: AuditService.restore,
          objectRef: latest.path.split('/').last,
        );

        if (!mounted) return;

        _showMessage(
          'Data berhasil dipulihkan. '
          'Aplikasi akan kembali ke halaman masuk.',
        );

        await session.end();

        if (!mounted) return;

        context.go('/login');
      } catch (e) {
        await audit.record(
          userId: await session.userId,
          username: await session.username,
          action: AuditService.restore,
          ok: false,
          objectRef: latest.path.split('/').last,
          detail: '$e',
        );

        if (!mounted) return;

        _showMessage('Gagal memulihkan data: $e', isError: true);
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Terjadi kesalahan saat memproses backup: $e',
        isError: true,
      );
    }
  }

  Future<void> _logout(BuildContext pageContext) async {
    try {
      await ref.read(authServiceApiProvider).logout();

      if (!pageContext.mounted) return;

      pageContext.go('/login');
    } catch (e) {
      if (!pageContext.mounted) return;

      ScaffoldMessenger.of(pageContext).showSnackBar(
        SnackBar(
          content: Text('Gagal keluar: $e'),
          backgroundColor: AppColors.terakota,
        ),
      );
    }
  }

  Future<void> _saveSettings(BuildContext pageContext) async {
    try {
      final session = ref.read(sessionProvider);
      final audit = ref.read(auditServiceProvider);

      await session.setLockMinutes(_lockMinutes);

      await audit.record(
        userId: await session.userId,
        username: await session.username,
        action: AuditService.ubahPengaturan,
        objectRef: 'session_lock',
        detail: 'kunci otomatis $_lockMinutes menit',
      );

      if (!pageContext.mounted) return;

      ScaffoldMessenger.of(pageContext).showSnackBar(
        const SnackBar(content: Text('Pengaturan berhasil disimpan.')),
      );
    } catch (e) {
      if (!pageContext.mounted) return;

      ScaffoldMessenger.of(pageContext).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengaturan: $e'),
          backgroundColor: AppColors.terakota,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan & Keamanan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // INFORMASI AKUN
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: AppColors.emerald,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fullName ?? 'Memuat profil…',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '@${_username ?? '…'} • '
                            '${_role == 'pegawai' ? 'Pegawai' : 'Pemilik'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _editProfile,
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit Profil'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _changePin,
                      icon: const Icon(Icons.lock_reset, size: 16),
                      label: const Text('Ganti PIN'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // KELOLA AKUN PEGAWAI (khusus pemilik — use case Bab 3.9)
          if (_role != 'pegawai')
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.biruAir,
                        child: Icon(Icons.group, color: Colors.white),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Kelola Akun Pegawai',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tambah akun pegawai pencatat transaksi, ubah profil, '
                    'setel ulang PIN, atau nonaktifkan akun.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/users'),
                    icon: const Icon(Icons.manage_accounts, size: 16),
                    label: const Text('Buka Daftar Akun'),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 14),

          // KUNCI SESI OTOMATIS
          const Text(
            'KUNCI SESI OTOMATIS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: .8,
            ),
          ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            children: AppConstants.sessionLockOptions.map((minutes) {
              return ChoiceChip(
                label: Text(
                  '$minutes menit',
                  style: const TextStyle(fontSize: 11),
                ),
                selected: _lockMinutes == minutes,
                selectedColor: AppColors.emerald,
                labelStyle: TextStyle(
                  color: _lockMinutes == minutes
                      ? Colors.white
                      : AppColors.tinta,
                ),
                onSelected: (_) {
                  setState(() {
                    _lockMinutes = minutes;
                  });
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 14),

          // BACKUP DAN RESTORE
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.backup_outlined,
                      size: 18,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Backup terenkripsi',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                Text(
                  _lastBackupPath == null
                      ? (kIsWeb
                            ? 'Backup tersimpan melalui unduhan browser.'
                            : 'Belum ada backup pada periode ini.')
                      : 'Terakhir: ${_lastBackupPath!.split('/').last}',
                  style: const TextStyle(fontSize: 11),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'BACKUP',
                        icon: Icons.save_alt,
                        expanded: false,
                        onPressed: _backup,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: 'PULIHKAN',
                        icon: Icons.restore,
                        type: AppButtonType.secondary,
                        expanded: false,
                        onPressed: _restore,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // INFORMASI KEAMANAN
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Penyimpanan: basis data memakai SQLite standar '
              'di ruang privat aplikasi (TIDAK ada enkripsi '
              'bawaan pada file database). Enkripsi AES-GCM '
              'berlaku pada LAPISAN BERKAS CADANGAN (backup), '
              'dan kunci dikelola lewat secure storage / '
              'penyimpanan aman platform. PIN disimpan sebagai hash + salt, '
              'bukan sebagai teks. Jangan bagikan berkas backup '
              'tanpa izin.',
              style: TextStyle(fontSize: 11),
            ),
          ),

          const SizedBox(height: 14),

          // AUDIT LOG — penuh hanya untuk pemilik (use case Bab 3.9).
          const Text(
            'RIWAYAT AKTIVITAS (AUDIT LOG)',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: .8,
            ),
          ),

          const SizedBox(height: 6),

          if (_role == 'pegawai')
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.pasir,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Log audit penuh hanya dapat dilihat oleh pemilik toko.',
                style: TextStyle(fontSize: 12),
              ),
            )
          else
            SizedBox(
            height: 220,
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: ref.read(auditServiceProvider).recent(limit: 15),
              builder: (context, snapshot) {
                final rows = snapshot.data ?? const <Map<String, Object?>>[];

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Gagal memuat riwayat aktivitas.',
                      style: TextStyle(fontSize: 12),
                    ),
                  );
                }

                if (rows.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.pasir,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Belum ada aktivitas tercatat.',
                      style: TextStyle(fontSize: 12),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, index) {
                    final row = rows[index];

                    final waktu =
                        (row['acted_at'] as String?)
                            ?.substring(0, 16)
                            .replaceAll('T', ' ') ??
                        '';

                    final berhasil = row['result'] == 'sukses';

                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        berhasil
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                        color: berhasil
                            ? AppColors.emerald
                            : AppColors.terakota,
                        size: 18,
                      ),
                      title: Text(
                        '${row['action']} • ${row['object_ref'] ?? '-'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(
                        '$waktu • ${row['username'] ?? 'sistem'}'
                        '${row['detail'] != null ? ' • ${row['detail']}' : ''}',
                        style: const TextStyle(fontSize: 10.5),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          const Text(
            'Audit mencatat waktu, pelaku, operasi, objek, dan hasil '
            '— tanpa PIN, kata sandi, atau kunci.',
            style: TextStyle(fontSize: 10, color: AppColors.tinta),
          ),

          const SizedBox(height: 24),

          // TOMBOL KELUAR DAN SIMPAN
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'KELUAR',
                  type: AppButtonType.danger,
                  icon: Icons.logout,
                  onPressed: () => _logout(context),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: AppButton(
                  label: 'SIMPAN PENGATURAN',
                  icon: Icons.check,
                  onPressed: () => _saveSettings(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
