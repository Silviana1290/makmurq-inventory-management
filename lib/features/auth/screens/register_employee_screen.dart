import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

/// Pendaftaran akun PEGAWAI dari halaman Login. Pemilik toko harus
/// mengotorisasi dengan username + PIN-nya, sehingga akun pegawai tidak
/// bisa dibuat sembarang orang.
class RegisterEmployeeScreen extends ConsumerStatefulWidget {
  const RegisterEmployeeScreen({super.key});

  @override
  ConsumerState<RegisterEmployeeScreen> createState() =>
      _RegisterEmployeeScreenState();
}

class _RegisterEmployeeScreenState
    extends ConsumerState<RegisterEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  final _ownerUsername = TextEditingController();
  final _ownerPin = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _pin.dispose();
    _pin2.dispose();
    _ownerUsername.dispose();
    _ownerPin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    if (_pin.text != _pin2.text) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Ulangi PIN tidak sama dengan PIN pertama.'),
        ),
      );
      return;
    }
    final user = await ref
        .read(authControllerProvider.notifier)
        .registerEmployee(
          fullName: _name.text.trim(),
          username: _username.text.trim(),
          pin: _pin.text.trim(),
          ownerUsername: _ownerUsername.text.trim(),
          ownerPin: _ownerPin.text.trim(),
        );
    if (!mounted) return;
    if (user != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Akun pegawai @${user.username} berhasil dibuat. '
            'Silakan masuk dengan username dan PIN tersebut.',
          ),
        ),
      );
      context.go('/login');
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ref.read(authControllerProvider).error ??
                'Pendaftaran gagal. Silakan coba lagi.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.krem,
      appBar: AppBar(
        title: const Text('Daftar Akun Pegawai'),
        leading: BackButton(onPressed: () => context.go('/login')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Isi data pegawai, lalu minta pemilik toko memasukkan '
                  'username dan PIN-nya di bagian Otorisasi Pemilik untuk '
                  'menyetujui akun ini.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _name,
                label: 'Nama Lengkap',
                validator: (v) => Validators.required(v, field: 'Nama lengkap'),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _username,
                label: 'Username Pegawai',
                hint: 'Tanpa spasi, min. 5 karakter',
                validator: (v) {
                  final e = Validators.username(v);
                  if (e != null) return e;
                  return v!.trim().length < 5 ? 'Username minimal 5 karakter' : null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _pin,
                label: 'Buat PIN (6 angka)',
                obscure: true,
                keyboardType: TextInputType.number,
                validator: Validators.pin,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _pin2,
                label: 'Ulangi PIN',
                obscure: true,
                keyboardType: TextInputType.number,
                validator: Validators.pin,
                onChanged: (_) => setState(() {}),
              ),
              if (_pin2.text.isNotEmpty && _pin2.text != _pin.text)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'PIN belum sama.',
                    style: TextStyle(color: AppColors.terakota, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 24),
              const Text(
                'Otorisasi Pemilik',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.emeraldTua,
                ),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _ownerUsername,
                label: 'Username Pemilik',
                prefixIcon: Icons.verified_user_outlined,
                validator: (v) =>
                    Validators.required(v, field: 'Username pemilik'),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _ownerPin,
                label: 'PIN Pemilik',
                obscure: true,
                keyboardType: TextInputType.number,
                prefixIcon: Icons.lock_outline,
                validator: Validators.pin,
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'DAFTARKAN PEGAWAI',
                icon: Icons.person_add_alt,
                onPressed: auth.busy ? null : _submit,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Sudah punya akun? Kembali ke Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
