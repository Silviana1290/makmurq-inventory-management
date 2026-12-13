import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/providers.dart';
import '../controllers/user_controller.dart';

/// Use case "kelola akun pegawai" — khusus PEMILIK (Bab 3.9 laporan).
/// Pegawai dapat: tambah, ubah profil, setel ulang PIN, nonaktifkan /
/// aktifkan kembali. Akun pemilik tampil sebagai pembanding dan tidak
/// dapat dinonaktifkan dari sini.
class UserListScreen extends ConsumerWidget {
  const UserListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(userListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Akun Pegawai')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Tambah Pegawai'),
        onPressed: () => context.push('/users/form'),
      ),
      body: users.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text('Gagal memuat akun: $e')),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.group,
              title: 'Belum ada akun',
              subtitle: 'Tekan Tambah Pegawai untuk membuat akun pencatat.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Pemilik memiliki akses penuh. Pegawai dapat mencatat '
                  'pembelian, penjualan, dan mutasi stok, melihat posisi '
                  'stok, rekomendasi, serta laporan — tanpa hak mengubah '
                  'parameter EOQ.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 12),
              for (final user in list) _UserCard(user: user),
            ],
          );
        },
      ),
    );
  }
}

class _UserCard extends ConsumerWidget {
  const _UserCard({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = user.isOwner;
    final color = isOwner ? AppColors.emerald : AppColors.biruAir;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: .15),
              foregroundColor: color,
              child: Text(
                user.fullName.isEmpty
                    ? '?'
                    : user.fullName.substring(0, 1).toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '@${user.username}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isOwner ? 'PEMILIK' : 'PEGAWAI',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .6,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (user.isActive ? AppColors.hijauSegar : AppColors.terakota)
                              .withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          user.isActive ? 'AKTIF' : 'NONAKTIF',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .6,
                            color: user.isActive
                                ? AppColors.hijauSegar
                                : AppColors.terakota,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (value) => _onAction(context, ref, value),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Ubah profil'),
                ),
                const PopupMenuItem(
                  value: 'pin',
                  child: Text('Setel ulang PIN'),
                ),
                if (!isOwner)
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(user.isActive ? 'Nonaktifkan' : 'Aktifkan kembali'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final auth = ref.read(authServiceApiProvider);
    switch (action) {
      case 'edit':
        await context.push('/users/form?id=${user.id}');
        ref.invalidate(userListProvider);
        break;
      case 'pin':
        if (context.mounted) {
          await context.push('/users/form?id=${user.id}&resetPin=1');
          ref.invalidate(userListProvider);
        }
        break;
      case 'toggle':
        try {
          await auth.setUserActive(
            userId: user.id!,
            active: !user.isActive,
          );
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$e')),
            );
          }
        }
        ref.invalidate(userListProvider);
        break;
    }
  }
}
