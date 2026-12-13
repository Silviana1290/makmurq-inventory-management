import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/user_model.dart';

class RegisterSuccessScreen extends StatelessWidget {
  const RegisterSuccessScreen({super.key, required this.user});
  final UserModel user;

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            k,
            style: const TextStyle(fontSize: 12, color: AppColors.tinta),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.end,
            softWrap: true,
            overflow: TextOverflow.visible,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.emeraldTua,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: AppColors.emas,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                'Akun Berhasil Dibuat',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const Center(
              child: Text(
                'Selamat datang di Toko Makmur',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.krem,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text(
                        'Ringkasan Akun',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Chip(
                        label: Text('FAKTUAL', style: TextStyle(fontSize: 10)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  _row('Nama', user.fullName),
                  _row('Username', user.username),
                  _row('Peran', user.role),
                  _row('Keamanan PIN', 'Disimpan sebagai hash + salt'),
                  const Divider(height: 24),
                  const Text(
                    'Langkah berikutnya',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const ListTile(
                    dense: true,
                    leading: Icon(Icons.inventory_2, color: AppColors.emerald),
                    title: Text(
                      'Tambah barang',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'Awali dengan 5 barang utama',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  const ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.local_shipping,
                      color: AppColors.emerald,
                    ),
                    title: Text(
                      'Tambah pemasok',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'Isi kontak untuk nota pembelian',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'LANJUT KE LOGIN',
              icon: Icons.login,
              onPressed: () => context.go('/login'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Akun sudah tersimpan. Silakan login menggunakan username dan PIN yang telah dibuat.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
