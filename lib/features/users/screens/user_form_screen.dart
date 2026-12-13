import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/repositories/providers.dart';
import '../../../core/errors/app_exception.dart';

class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key, this.userId, this.focusResetPin = false});

  final int? userId;
  final bool focusResetPin;

  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();

  bool _loading = true;
  bool _saving = false;

  bool get _isEdit => widget.userId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.userId == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final users = await ref.read(authServiceApiProvider).listUsers();
      final user = users.where((e) => e.id == widget.userId).firstOrNull;
      if (!mounted) return;
      setState(() {
        if (user != null) {
          _name.text = user.fullName;
          _username.text = user.username;
        }

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pin.text != _pin2.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ulangi PIN tidak sama dengan PIN pertama.'),
        ),
      );
      return;
    }
    final auth = ref.read(authServiceApiProvider);
    setState(() => _saving = true);
    try {
      if (!_isEdit) {
        await auth.createEmployee(
          fullName: _name.text,
          username: _username.text,
          pin: _pin.text,
        );
      } else {
        await auth.updateAccount(
          userId: widget.userId!,
          fullName: _name.text,
          username: _username.text,
        );
        if (_pin.text.isNotEmpty) {
          await auth.resetEmployeePin(
            userId: widget.userId!,
            newPin: _pin.text,
          );
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'Profil pegawai diperbarui${_pin.text.isNotEmpty ? ' beserta PIN baru' : ''}.'
                : 'Akun pegawai dibuat. Pegawai dapat login dengan username dan PIN tersebut.',
          ),
        ),
      );
      context.pop();
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingView());
    }
    final resetOnly = widget.focusResetPin && _isEdit;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          !_isEdit
              ? 'Tambah Akun Pegawai'
              : resetOnly
              ? 'Setel Ulang PIN'
              : 'Ubah Akun Pegawai',
        ),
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
                child: Text(
                  !_isEdit
                      ? 'Pegawai adalah pencatat transaksi: catat pembelian, '
                            'penjualan, mutasi stok, dan lihat posisi stok serta '
                            'laporan. Parameter EOQ tetap dikelola pemilik.'
                      : resetOnly
                      ? 'PIN baru langsung aktif setelah disimpan. Sampaikan '
                            'kepada pegawai secara langsung.'
                      : 'Perubahan username berlaku saat pegawai login '
                            'berikutnya.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 20),
              if (!resetOnly) ...[
                AppTextField(
                  controller: _name,
                  label: 'Nama Lengkap',
                  validator: (v) =>
                      Validators.required(v, field: 'Nama lengkap'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _username,
                  label: 'Username',
                  hint: 'Tanpa spasi, min. 5 karakter',
                  validator: Validators.username,
                ),
                const SizedBox(height: 12),
              ],
              AppTextField(
                controller: _pin,
                label: _isEdit ? 'PIN Baru (opsional)' : 'Buat PIN (6 angka)',
                hint: _isEdit ? 'Kosongkan bila tidak diganti' : null,
                obscure: true,
                keyboardType: TextInputType.number,
                validator: (v) {
                  final value = (v ?? '').trim();
                  if (_isEdit && value.isEmpty) return null;
                  return Validators.pin(value);
                },
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _pin2,
                label: 'Ulangi PIN',
                obscure: true,
                keyboardType: TextInputType.number,
                validator: (v) {
                  final value = (v ?? '').trim();
                  if (_isEdit && _pin.text.trim().isEmpty) return null;
                  return Validators.pin(value);
                },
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
              const SizedBox(height: 16),
              AppButton(
                label: _isEdit ? 'SIMPAN PERUBAHAN' : 'BUAT AKUN PEGAWAI',
                icon: _isEdit ? Icons.save : Icons.person_add_alt,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
