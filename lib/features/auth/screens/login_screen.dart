import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../../shared/enums/data_status.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../controllers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _username.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .login(_username.text.trim(), _pin.text.trim());
    if (ok && mounted) context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.emeraldTua,
      body: Stack(
        children: [
          // Hero emerald bertekstur bintang khatam sesuai gambar 3.9.
          Positioned.fill(
            child: CustomPaint(
              painter: MotifKhatamPainter(
                color: AppColors.emas.withValues(alpha: .10),
                step: 42,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [AppColors.emerald, AppColors.emeraldTua],
                        ),
                        border: Border.all(color: AppColors.emas, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.emas.withValues(alpha: .25),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'M',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emasMuda,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'TOKO MAKMUR',
                      style: TextStyle(
                        letterSpacing: 4,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    Text(
                      AppConstants.appTagline,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Transisi sisik lengkung (mihrab) hero -> formulir.
                    const SizedBox(
                      width: 220,
                      height: 12,
                      child: CustomPaint(
                        painter: MotifSisikPainter(filled: false),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.krem,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.emas.withValues(alpha: .35),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .18),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Form Akses Pengguna',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.emeraldTua,
                              ),
                            ),
                            const SizedBox(height: 16),
                            AppTextField(
                              controller: _username,
                              label: 'Username',
                              hint: 'pemilik atau pegawai',
                              prefixIcon: Icons.person_outline,
                              validator: (v) =>
                                  Validators.required(v, field: 'Username'),
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _pin,
                              label: 'PIN (6 angka)',
                              hint: '••••••',
                              obscure: true,
                              keyboardType: TextInputType.number,
                              prefixIcon: Icons.lock_outline,
                              validator: Validators.pin,
                            ),
                            if (auth.error != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.terakota.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      color: AppColors.terakota,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        auth.error!,
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: AppColors.terakota,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            AppButton(
                              label: 'MASUK',
                              icon: Icons.login,
                              onPressed: auth.busy ? null : _submit,
                            ),
                            const SizedBox(height: 8),
                            // Pegawai baru mendaftar di sini; pemilik
                            // mengotorisasi dengan PIN-nya di form berikutnya.
                            TextButton.icon(
                              onPressed: auth.busy
                                  ? null
                                  : () => context.push('/register/pegawai'),
                              icon: const Icon(Icons.person_add_alt, size: 18),
                              label: const Text('Pegawai baru? Daftar akun pegawai'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.emerald,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.wifi_off,
                                  size: 14,
                                  color: AppColors.emerald,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Mode offline • data di perangkat',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.tinta,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Center(
                              child: DataStatusChip(
                                status: DataStatus.faktual,
                                small: true,
                              ),
                            ),
                            const OrnamentRibbon(
                              height: 18,
                              margin: EdgeInsets.only(top: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
