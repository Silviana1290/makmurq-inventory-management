import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/user_model.dart';
import '../../../data/repositories/providers.dart';

/// Peran sesi yang sedang aktif: 'pemilik' | 'pegawai' | null (belum login).
///
/// Dipakai menu modul dan tombol aksi. AutoDispose agar nilainya selalu
/// dibaca ulang dari secure storage saat layar dibuka (mis. setelah ganti
/// login pemilik ↔ pegawai). Router membaca sesi secara langsung.
final sessionRoleProvider = FutureProvider.autoDispose<String?>((ref) async {
  final session = ref.watch(sessionProvider);
  if (await session.userId == null) return null;
  return await session.isOwner ? 'pemilik' : 'pegawai';
});

/// true bila pengguna aktif adalah pemilik. Sederhana untuk gating UI.
final isOwnerProvider = FutureProvider.autoDispose<bool>((ref) async {
  final role = await ref.watch(sessionRoleProvider.future);
  return role == 'pemilik';
});

/// Daftar seluruh akun untuk menu Kelola Akun Pegawai (khusus pemilik).
final userListProvider = FutureProvider.autoDispose<List<UserModel>>((
  ref,
) async {
  return ref.watch(authServiceApiProvider).listUsers();
});
