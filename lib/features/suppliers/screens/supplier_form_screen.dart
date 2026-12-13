import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/models/supplier_model.dart';
import '../../../data/repositories/providers.dart';
import '../controllers/supplier_controller.dart';

class SupplierFormScreen extends ConsumerStatefulWidget {
  const SupplierFormScreen({super.key, this.supplierId});
  final int? supplierId;

  @override
  ConsumerState<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends ConsumerState<SupplierFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  bool _active = true;
  final _usual = <String>{};
  bool _loaded = false;
  SupplierModel? _existing;

  static const _usualOptions = [
    'Kurma Libya',
    'Kurma Tunisia',
    'Kurma Mesir',
    'Coklat Kit-Kat',
    'Air Zam-zam',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.supplierId != null) {
      Future.microtask(() async {
        final all = await ref.read(supplierRepositoryProvider).getAll();
        final s = all.firstWhere((e) => e.id == widget.supplierId);
        if (mounted) {
          setState(() {
            _existing = s;
            _name.text = s.name;
            _phone.text = s.phone ?? '';
            _address.text = s.address ?? '';
            _active = s.isActive;
            _usual.addAll(s.usualItemCodes);
            _loaded = true;
          });
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final now = DateFormatter.iso(DateTime.now());
    final s =
        (_existing ?? SupplierModel(name: '', createdAt: '', updatedAt: ''))
            .copyWith(id: _existing?.id, isActive: _active);
    final model = SupplierModel(
      id: s.id,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      usualItemCodes: _usual.toList(),
      isActive: _active,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    final error = await ref
        .read(supplierFormProvider.notifier)
        .save(model, isNew: _existing == null);
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.supplierId != null && !_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'Tambah Pemasok' : 'Edit Pemasok'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppTextField(
              controller: _name,
              label: 'Nama Pemasok',
              prefixIcon: Icons.person_outline,
              validator: (v) => Validators.required(v, field: 'Nama pemasok'),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _phone,
              label: 'Kontak / Telepon',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            AppTextField(controller: _address, label: 'Alamat'),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              activeThumbColor: AppColors.emerald,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Status pemasok',
                style: TextStyle(fontSize: 14),
              ),
              subtitle: const Text(
                'Hanya pemasok aktif yang dipakai di nota pembelian',
                style: TextStyle(fontSize: 11),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'BARANG YANG BIASA DIPASOK',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: .8,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _usualOptions.map((o) {
                final selected = _usual.contains(o);
                return FilterChip(
                  label: Text(o, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  selectedColor: AppColors.emerald,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.tinta,
                  ),
                  checkmarkColor: Colors.white,
                  onSelected: (v) =>
                      setState(() => v ? _usual.add(o) : _usual.remove(o)),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            const Text(
              'Nama akan dipakai di daftar pemasok; pilihan chip hanya catatan.',
              style: TextStyle(fontSize: 10.5),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'BATAL',
                    type: AppButtonType.secondary,
                    onPressed: () => context.pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: 'SIMPAN',
                    icon: Icons.save,
                    onPressed: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
