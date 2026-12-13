import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/models/item_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/movement_type.dart';
import '../../../shared/widgets/receipt_photo_area.dart';
import '../../../shared/widgets/receipt_review_dialog.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../purchases/services/receipt_apply_service.dart';
import '../../purchases/services/receipt_scan_service.dart';
import '../../suppliers/controllers/supplier_controller.dart';
import '../../stock/controllers/stock_controller.dart';
import '../controllers/item_controller.dart';

class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, this.itemId});

  final int? itemId;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _code = TextEditingController();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _salePrice = TextEditingController();
  final _minStock = TextEditingController(text: '2');
  final _initialStock = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _scanMode = false;

  String _category = 'kurma';
  String _unit = 'dus';
  bool _active = true;

  ItemModel? _existing;
  bool _loaded = false;
  bool _saving = false;
  bool _scanning = false;
  String? _loadError;

  List<ItemModel> _allItems = [];
  String? _suggestedCode; // saran kode baru untuk kategori aktif
  String? _codeNotice; // info saat kode lama dikenali

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final repo = ref.read(itemRepositoryProvider);
      final all = await repo.getAll();
      final suggestion = await repo.generateNextCode(_category);

      if (!mounted) return;

      ItemModel? editing;
      if (widget.itemId != null) {
        editing = await repo.getById(widget.itemId!);
        if (editing == null) {
          if (!mounted) return;
          setState(() {
            _loadError = 'Barang tidak ditemukan.';
            _loaded = true;
          });
          return;
        }
      }

      setState(() {
        _allItems = all;
        _suggestedCode = suggestion;
        if (editing != null) {
          _existing = editing;
          _code.text = editing.code;
          _name.text = editing.name;
          _price.text = '${editing.purchasePrice}';
          _salePrice.text =
              editing.salePrice > 0 ? '${editing.salePrice}' : '';
          _minStock.text = '${editing.minStock}';
          _noteCtrl.text = editing.note ?? '';
          _category = editing.category;
          _unit = editing.unit;
          _active = editing.isActive;
        }
        _loaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat barang: $e';
        _loaded = true;
      });
    }
  }

  Future<void> _refreshSuggestion() async {
    try {
      final suggestion = await ref
          .read(itemRepositoryProvider)
          .generateNextCode(_category);
      if (!mounted) return;
      setState(() => _suggestedCode = suggestion);
    } catch (_) {
      if (!mounted) return;
      setState(() => _suggestedCode = null);
    }
  }

  /// Data awal harga jual terisi otomatis (harga beli + margin 15%,
  /// dibulatkan ke Rp500) saat harga beli diisi — bisa disesuaikan
  /// bebas setelahnya. Hanya mengisi bila kolom masih kosong.
  void _onPurchasePriceChanged(String value) {
    final purchase = int.tryParse(
      value.trim().replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (purchase == null || purchase <= 0) return;
    if (_salePrice.text.trim().isNotEmpty) return;
    final suggestion = _defaultSalePrice(purchase);
    if (suggestion > 0) {
      setState(() => _salePrice.text = '$suggestion');
    }
  }

  static int _defaultSalePrice(int purchasePrice) =>
      ((purchasePrice * 1.15) / 500).round() * 500;

  /// Saat kode diketik:
  /// - kode sudah ada -> tampilkan/muat nama & data barang sesuai kode itu;
  /// - kode baru -> kembalikan ke mode barang baru dengan saran kode.
  void _onCodeChanged(String raw) {
    final code = raw.trim().toUpperCase();
    final match = _allItems
        .where((e) => e.code.toUpperCase() == code && code.isNotEmpty)
        .toList();

    if (match.isNotEmpty) {
      final item = match.first;
      final isNewMode = widget.itemId == null;
      if (isNewMode && _existing?.id != item.id) {
        setState(() {
          _existing = item;
          _category = item.category;
          _unit = item.unit;
          _name.text = item.name;
          _price.text = '${item.purchasePrice}';
          _salePrice.text = item.salePrice > 0 ? '${item.salePrice}' : '';
          _minStock.text = '${item.minStock}';
          _noteCtrl.text = item.note ?? '';
          _active = item.isActive;
          _codeNotice =
              'Kode ${item.code} sudah terdaftar — data "${item.name}" dimuat. '
              'Menyimpan akan memperbarui barang tersebut.';
        });
      } else if (_existing?.id != item.id) {
        setState(
          () => _codeNotice =
              'Kode ${item.code} sudah dipakai "${item.name}". '
              'Ganti kode lain agar tidak ditolak sistem.',
        );
      } else {
        setState(() => _codeNotice = null);
      }
      return;
    }

    if ((widget.itemId == null) && _existing != null) {
      // Kembali ke mode barang baru; kosongkan isian yang tadi dimuat.
      setState(() {
        _existing = null;
        _name.clear();
        _price.clear();
        _salePrice.clear();
        _noteCtrl.clear();
        _initialStock.text = '0';
        _codeNotice = null;
        _refreshSuggestion();
      });
    } else {
      setState(() => _codeNotice = null);
    }
  }

  /// Saran nama: cocokkan tiap kata yang sedang diketik dengan nama barang
  /// yang sudah ada (per huruf, melengkapi menjadi kalimat barang).
  List<ItemModel> get _nameSuggestions {
    final typed = _name.text.trim().toLowerCase();
    if (typed.length < 2) return const [];
    final words = typed.split(RegExp(r'\s+'));
    final lastWord = words.last;
    final result = _allItems.where((e) {
      final lowered = e.name.toLowerCase();
      if (lowered.contains(typed)) return true;
      return lowered
          .split(RegExp(r'\s+'))
          .any((w) => w.startsWith(lastWord) && lastWord.length >= 2);
    }).toList();
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result.take(6).toList();
  }

  void _applyNameSuggestion(ItemModel item) {
    setState(() {
      _name.text = item.name;
      _category = item.category;
      _unit = item.unit;
      _price.text = '${item.purchasePrice}';
      _salePrice.text = item.salePrice > 0 ? '${item.salePrice}' : '';
      _refreshSuggestion();
    });
  }

  Future<void> _scanReceipt(ImageSource source) async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final capture = await ReceiptScanService.captureAndOcr(source);
      if (!mounted) return;
      if (capture == null) return;

      if (!capture.hasText) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              capture.error ??
                  'Teks nota tidak terbaca. Isi nama/harga secara manual.',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
        return;
      }

      final suppliers = await ref.read(supplierRepositoryProvider).getActive();
      if (!mounted) return;
      final result = ReceiptScanService.parse(
        capture.text,
        items: _allItems.where((e) => e.isActive).toList(),
        suppliers: suppliers,
      );

      if (result.drafts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Belum ada baris barang yang dikenali. Tambahkan manual di '
              'dialog, atau isi form secara manual.',
            ),
          ),
        );
      }

      final matched = result.matchedSupplier;
      final confirmed = await showReceiptReviewDialog(
        context,
        drafts: result.drafts,
        rawText: capture.text,
        supplierName: result.suggestedSupplierName,
        supplierPhone: matched?.phone,
        supplierAddress: matched?.address,
        applyLabel: 'Simpan Barang',
        note:
            'Semua baris nota disimpan ke daftar barang. Barang baru dibuat '
            'dengan kode otomatis, barang lama dicocokkan, pemasok baru ikut '
            'disimpan, dan jumlah pada nota ditambahkan ke stok lewat '
            'mutasi MASUK.',
      );
      if (!mounted || confirmed == null) return;
      if (confirmed.lines.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada baris valid. Isi jumlah > 0.'),
          ),
        );
        return;
      }

      final applied = await ref
          .read(receiptApplyServiceProvider)
          .apply(
            confirmed.lines,
            supplierName: confirmed.supplierName,
            supplierPhone: confirmed.supplierPhone,
            supplierAddress: confirmed.supplierAddress,
          );
      if (!mounted) return;

      // Jumlah pada nota menambah stok lewat mutasi MASUK (tercatat di
      // riwayat). Tanpa ini barang baru tersimpan dengan stok 0.
      final stockRepo = ref.read(stockRepositoryProvider);
      final supplierLabel = confirmed.supplierName.trim();
      var stockUnits = 0;
      for (final line in applied.lines) {
        if (line.qty <= 0 || line.item.id == null) continue;
        await stockRepo.adjust(
          itemId: line.item.id!,
          type: MovementType.masuk,
          qty: line.qty,
          note:
              'Tambah stok dari scan nota (Tambah Barang)'
              '${supplierLabel.isEmpty ? '' : ' • $supplierLabel'}',
        );
        stockUnits += line.qty;
      }
      if (!mounted) return;

      ref.invalidate(itemListProvider);
      ref.invalidate(activeSuppliersProvider);
      ref.invalidate(dashboardProvider);
      final extras = <String>[
        if (applied.supplierCreated) 'pemasok baru disimpan',
        if (applied.createdItems > 0)
          '${applied.createdItems} barang baru (kode otomatis)',
        if (applied.updatedItems > 0)
          '${applied.updatedItems} barang diperbarui',
      ];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${applied.lines.length} baris nota diproses • stok bertambah '
            '$stockUnits'
            '${extras.isEmpty ? '' : ' • ${extras.join(' • ')}'}.',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membaca nota: $e')));
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      final now = DateFormatter.iso(DateTime.now());

      var code = _code.text.trim().toUpperCase();
      if (code.isEmpty) {
        code =
            _suggestedCode ??
            await ref.read(itemRepositoryProvider).generateNextCode(_category);
        if (!mounted) return;
        _code.text = code;
      }
      final name = _name.text.trim();
      final price = CurrencyFormatter.parse(_price.text);
      final salePrice = _salePrice.text.trim().isEmpty
          ? 0
          : CurrencyFormatter.parse(_salePrice.text);
      final minStock = CurrencyFormatter.parse(_minStock.text);
      final initialStock = CurrencyFormatter.parse(_initialStock.text);

      if (price == null || minStock == null || salePrice == null || initialStock == null || initialStock < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Harga beli, harga jual, dan stok minimum tidak valid.'),
          ),
        );
        return;
      }

      final ItemModel item;
      final isNew = _existing == null;

      if (isNew) {
        item = ItemModel(
          code: code,
          name: name,
          category: _category,
          unit: _unit,
          purchasePrice: price,
          salePrice: salePrice,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          stock: 0,
          minStock: minStock,
          isActive: _active,
          createdAt: now,
          updatedAt: now,
        );
      } else {
        item = _existing!.copyWith(
          code: code,
          name: name,
          category: _category,
          unit: _unit,
          purchasePrice: price,
          salePrice: salePrice,
          minStock: minStock,
          isActive: _active,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          clearNote: _noteCtrl.text.trim().isEmpty,
          updatedAt: now,
        );
      }

      final error = await ref
          .read(itemListProvider.notifier)
          .save(item, isNew: isNew);

      if (!mounted) return;

      if (error == null && isNew && initialStock > 0) {
        final savedItems = await ref.read(itemRepositoryProvider).getAll();
        ItemModel? saved;
        for (final candidate in savedItems) { if (candidate.code == code) { saved = candidate; break; } }
        if (saved?.id != null) {
          final stockResult = await ref.read(stockAdjustProvider.notifier).adjust(
            itemId: saved!.id!, type: MovementType.masuk, qty: initialStock,
            note: 'Stok awal saat barang dibuat',
          );
          if (stockResult is String) throw Exception(stockResult);
          ref.invalidate(itemByIdProvider(saved.id!));
          ref.invalidate(itemListProvider);
          ref.invalidate(activeStockSummaryProvider);
        }
      }
      if (!mounted) return;

      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.terakota),
        );
      } else {
        ref.invalidate(activeItemCountProvider);
        ref.invalidate(activeStockSummaryProvider);
        ref.invalidate(dashboardProvider);
        context.pop();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan barang: $e'),
          backgroundColor: AppColors.terakota,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _price.dispose();
    _salePrice.dispose();
    _minStock.dispose();
    _initialStock.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'Tambah Barang' : 'Edit Barang'),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_loadError!),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Manual'), icon: Icon(Icons.edit_outlined)),
                      ButtonSegment(value: true, label: Text('Scan Nota'), icon: Icon(Icons.document_scanner_outlined)),
                    ],
                    selected: {_scanMode},
                    onSelectionChanged: (v) => setState(() => _scanMode = v.first),
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  ),
                  const SizedBox(height: 14),
                  if (_scanMode) ...[
                    _scanSection(),
                    const SizedBox(height: 12),
                    const Text(
                      'Scan nota akan membaca daftar barang, mencocokkan atau membuat barang baru, lalu mencatat stok masuk. Periksa hasil scan sebelum diterapkan.',
                      style: TextStyle(fontSize: 11, color: AppColors.tinta),
                    ),
                  ] else ...[
                  _codeSection(),
                  if (_codeNotice != null)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.mint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.emerald.withValues(alpha: .3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: AppColors.emerald,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _codeNotice!,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _nameSection(),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'kurma',
                              child: Text('Kurma'),
                            ),
                            DropdownMenuItem(
                              value: 'coklat',
                              child: Text('Coklat'),
                            ),
                            DropdownMenuItem(
                              value: 'air',
                              child: Text('Air Zam-zam'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null && value != _category) {
                              setState(() => _category = value);
                              _refreshSuggestion();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Satuan',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'dus', child: Text('dus')),
                            DropdownMenuItem(value: 'kardus', child: Text('kardus')),
                            DropdownMenuItem(value: 'karton', child: Text('karton')),
                            DropdownMenuItem(value: 'box', child: Text('box')),
                            DropdownMenuItem(value: 'galon', child: Text('galon')),
                            DropdownMenuItem(value: 'botol', child: Text('botol')),
                            DropdownMenuItem(value: 'liter', child: Text('liter')),
                            DropdownMenuItem(value: 'kg', child: Text('kg')),
                            DropdownMenuItem(value: 'sak', child: Text('sak')),
                            DropdownMenuItem(value: 'pack', child: Text('pack')),
                            DropdownMenuItem(value: 'ikat', child: Text('ikat')),
                            DropdownMenuItem(value: 'pcs', child: Text('pcs')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _unit = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          controller: _price,
                          label: 'Harga Beli (Rp)',
                          keyboardType: TextInputType.number,
                          prefixIcon: Icons.payments_outlined,
                          onChanged: _onPurchasePriceChanged,
                          validator: (v) =>
                              Validators.positiveInt(v, field: 'Harga beli'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: AppTextField(
                          controller: _minStock,
                          label: 'Stok Minimum ($_unit)',
                          keyboardType: TextInputType.number,
                          validator: (v) => Validators.nonNegativeInt(
                            v,
                            field: 'Stok minimum',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _salePrice,
                    label: 'Harga Jual (Rp)',
                    hint:
                        'Terisi otomatis +15% dari harga beli; boleh diubah',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.sell_outlined,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? null
                        : Validators.nonNegativeInt(v, field: 'Harga jual'),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _noteCtrl,
                    label: 'Keterangan / Catatan (Opsional)',
                    hint: 'Contoh: jenis, ukuran, atau informasi barang',
                    prefixIcon: Icons.notes_outlined,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    value: _active,
                    onChanged: (value) {
                      setState(() => _active = value);
                    },
                    activeThumbColor: AppColors.emerald,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Status barang aktif',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: const Text(
                      'Barang nonaktif tidak muncul saat transaksi',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  if (_existing == null) ...[
                    const SizedBox(height: 12),
                    AppTextField(controller: _initialStock, label: 'Stok Awal ($_unit)', keyboardType: TextInputType.number, prefixIcon: Icons.inventory_2_outlined, validator: (v) => Validators.nonNegativeInt(v, field: 'Stok awal')),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.emasMuda.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Kode mengikuti pola master: K### kurma, C### coklat, '
                      'A### air. Saran kode berikutnya muncul otomatis, '
                      'tetapi kamu tetap bebas mengetik kode sendiri. '
                      'Stok awal dicatat sebagai mutasi masuk agar saldo dan riwayat stok tetap konsisten.',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'BATAL',
                          type: AppButtonType.secondary,
                          onPressed: _saving ? null : () => context.pop(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          label: _saving ? 'MENYIMPAN...' : 'SIMPAN',
                          icon: Icons.save,
                          onPressed: _saving ? null : _save,
                        ),
                      ),
                    ],
                  ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _codeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: _code,
          label: 'Kode Barang',
          hint: 'Ketik kode (mis. ${_suggestedCode ?? 'K001'})',
          prefixIcon: Icons.qr_code,
          onChanged: _onCodeChanged,
          inputFormatters: [UpperAndLimitFormatter()],
          validator: (v) => Validators.required(v, field: 'Kode barang'),
        ),
        if (_suggestedCode != null && _existing == null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Saran kode baru (${_categoryLabel(_category)}):',
                style: const TextStyle(fontSize: 11, color: AppColors.tinta),
              ),
              ActionChip(
                avatar: const Icon(
                  Icons.auto_awesome,
                  size: 14,
                  color: AppColors.emeraldTua,
                ),
                label: Text(
                  _suggestedCode!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: AppColors.mint,
                onPressed: () {
                  _code.text = _suggestedCode!;
                  _onCodeChanged(_suggestedCode!);
                },
              ),
            ],
          ),
        ],
        if (_allItems.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            'Kode yang sudah ada (ketuk untuk memakai data barang itu):',
            style: TextStyle(fontSize: 10.5, color: AppColors.tinta),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 34,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _allItems.length,
              itemBuilder: (_, i) {
                final it = _allItems[i];
                final selected =
                    it.code.toUpperCase() == _code.text.trim().toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    label: Text(
                      it.code,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: selected ? Colors.white : AppColors.tinta,
                      ),
                    ),
                    backgroundColor: selected
                        ? AppColors.emerald
                        : Colors.white,
                    side: BorderSide(
                      color: selected ? AppColors.emerald : AppColors.pasir,
                    ),
                    onPressed: () {
                      _code.text = it.code;
                      _onCodeChanged(it.code);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _nameSection() {
    final suggestions = _nameSuggestions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: _name,
          label: 'Nama Barang',
          hint: 'Mulai diketik — saran nama muncul otomatis',
          prefixIcon: Icons.label_outline,
          onChanged: (_) => setState(() {}),
          validator: (v) => Validators.required(v, field: 'Nama barang'),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            'Saran dari daftar barang:',
            style: TextStyle(fontSize: 10.5, color: AppColors.tinta),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in suggestions)
                ActionChip(
                  avatar: const Icon(
                    Icons.inventory_2_outlined,
                    size: 14,
                    color: AppColors.emerald,
                  ),
                  label: Text(
                    '${s.name} (${s.code})',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: () => _applyNameSuggestion(s),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _scanSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.document_scanner_outlined,
              size: 18,
              color: AppColors.emerald,
            ),
            const SizedBox(width: 6),
            const Text(
              'ISI OTOMATIS DARI NOTA',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
                color: AppColors.emeraldTua,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ReceiptPhotoArea(
          bytes: null,
          busy: _scanning,
          compact: true,
          hint: _existing == null
              ? 'Tekan + untuk scan nota: semua barang & pemasok baru ditambah otomatis'
              : 'Scan nota untuk melengkapi data barang ini',
          onPick: (source) => _scanReceipt(source),
        ),
      ],
    );
  }

  static String _categoryLabel(String category) => switch (category) {
    'coklat' => 'Coklat',
    'air' => 'Air Zam-zam',
    _ => 'Kurma',
  };
}

/// Menaikkan huruf jadi kapital dan membatasi panjang kode.
class UpperAndLimitFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.toUpperCase();
    if (text.length > 10) text = text.substring(0, 10);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
