import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _agreeBackup = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  double get _pinStrength => (_pin.text.length / 6).clamp(0, 1).toDouble();

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pin.text != _pin2.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ulangi PIN tidak sama dengan PIN pertama.'),
        ),
      );
      return;
    }
    if (!_agreeBackup) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Centang persetujuan backup terenkripsi dahulu.'),
        ),
      );
      return;
    }
    final user = await ref
        .read(authControllerProvider.notifier)
        .register(
          fullName: _name.text.trim(),
          username: _username.text.trim(),
          pin: _pin.text.trim(),
        );
    if (!mounted) return;

    if (user != null) {
      context.go('/register/success', extra: user);
    } else {
      final message = ref.read(authControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message ?? 'Registrasi gagal. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.krem,
      appBar: AppBar(title: const Text('Buat Akun Pemilik')),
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
                  'Belum ada akun di perangkat ini. Buat akun PEMILIK '
                  '(administrator) untuk mengelola data toko. Akun pegawai '
                  'pencatat transaksi dapat ditambahkan nanti lewat menu '
                  'Kelola Akun Pegawai.',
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
                label: 'Username',
                hint: 'Tanpa spasi, min. 5 karakter',
                validator: Validators.username,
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
              LinearProgressIndicator(
                value: _pinStrength,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: AppColors.pasir,
                color: _pinStrength == 1 ? AppColors.emerald : AppColors.emas,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _pin2,
                label: 'Ulangi PIN',
                obscure: true,
                keyboardType: TextInputType.number,
                validator: Validators.pin,
              ),
              if (_pin2.text.isNotEmpty && _pin2.text != _pin.text)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'PIN belum sama.',
                    style: TextStyle(color: AppColors.terakota, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: _agreeBackup,
                onChanged: (v) => setState(() => _agreeBackup = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.emerald,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Aku setuju membuat backup terenkripsi secara berkala',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
              const SizedBox(height: 8),
              AppButton(
                label: 'BUAT AKUN',
                icon: Icons.person_add_alt,
                onPressed: auth.busy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
