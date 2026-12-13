import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../dashboard/controllers/dashboard_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/item_model.dart';
import '../../../data/models/purchase_detail_model.dart';
import '../../../data/models/purchase_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/payment_method.dart';
import '../../../shared/widgets/receipt_photo_area.dart';
import '../../../shared/widgets/receipt_review_dialog.dart';
import '../../items/controllers/item_controller.dart';
import '../../purchases/services/receipt_apply_service.dart';
import '../../purchases/services/receipt_scan_service.dart';
import '../../suppliers/controllers/supplier_controller.dart';
import '../controllers/purchase_controller.dart';

part 'purchase_form_screen_decor.dart';

class PurchaseFormScreen extends ConsumerStatefulWidget {
  const PurchaseFormScreen({super.key});

  @override
  ConsumerState<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends ConsumerState<PurchaseFormScreen> {
  DateTime _date = DateTime.now();
  int? _supplierId;
  String _payment = PaymentMethod.tunai.db;
  final _shipping = TextEditingController(text: '0');
  final Map<ItemModel, int> _lines = {};
  bool _scanningReceipt = false;
  bool _scanMode = false;
  String? _receiptText;
  Uint8List? _receiptImageBytes;

  /// Ambil / unggah foto lalu OCR (ML Kit di Android, Tesseract.js di Web).
  Future<void> _scanReceipt(ImageSource source) async {
    setState(() => _scanningReceipt = true);
    try {
      final capture = await ReceiptScanService.captureAndOcr(source);
      if (!mounted) return;
      if (capture == null) return;

      setState(() {
        _receiptImageBytes = capture.bytes;
        _receiptText = capture.hasText ? capture.text : null;
      });

      if (!capture.hasText) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              capture.error ??
                  'Foto dipilih, tetapi teks nota tidak terbaca. '
                      'Isi/koreksi formulir secara manual.',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
        return;
      }
      await _reviewReceiptText(capture.text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membaca nota: $e')));
      }
    } finally {
      if (mounted) setState(() => _scanningReceipt = false);
    }
  }

  /// Dialog pemeriksaan lalu terapkan ke master + form.
  Future<void> _reviewReceiptText(String text) async {
    final itemRepo = ref.read(itemRepositoryProvider);
    final supplierRepo = ref.read(supplierRepositoryProvider);
    final items = (await itemRepo.getAll()).where((e) => e.isActive).toList();
    final suppliers = await supplierRepo.getActive();
    if (!mounted) return;

    final parsed = ReceiptScanService.parse(
      text,
      items: items,
      suppliers: suppliers,
    );

    if (parsed.drafts.isEmpty && parsed.suggestedSupplierName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada baris yang dikenali. Tambahkan manual di dialog.',
          ),
        ),
      );
    }

    final matched = parsed.matchedSupplier;
    final confirmed = await showReceiptReviewDialog(
      context,
      drafts: parsed.drafts,
      rawText: text,
      supplierName: parsed.suggestedSupplierName,
      supplierPhone: matched?.phone,
      supplierAddress: matched?.address,
      applyLabel: 'Terapkan',
      note:
          'Periksa nama, jumlah, satuan, dan harga. Pemasok/barang baru '
          'disimpan setelah menekan Terapkan; stok bertambah setelah nota '
          'disimpan.',
    );
    if (!mounted || confirmed == null) return;

    try {
      final applied = await ref
          .read(receiptApplyServiceProvider)
          .apply(
            confirmed.lines,
            supplierName: confirmed.supplierName,
            supplierPhone: confirmed.supplierPhone,
            supplierAddress: confirmed.supplierAddress,
          );

      if (mounted) {
        setState(() {
          for (final line in applied.lines) {
            _addLine(line.item, line.qty);
          }
          if (applied.supplierId != null) _supplierId = applied.supplierId;
          if (parsed.documentDate != null) _date = parsed.documentDate!;
          _scanMode = false;
        });
        ref.invalidate(activeSuppliersProvider);
        ref.invalidate(itemListProvider);
        final extras = <String>[
          if (applied.supplierCreated) 'pemasok baru disimpan',
          if (applied.createdItems > 0)
            '${applied.createdItems} barang baru (stok awal 0)',
          if (applied.updatedItems > 0)
            '${applied.updatedItems} barang diperbarui',
        ];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${applied.lines.length} baris barang dimasukkan'
              '${extras.isEmpty ? '' : ' • ${extras.join(' • ')}'}. '
              'Periksa lagi sebelum menyimpan nota.',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menerapkan hasil scan: $e')),
        );
      }
    }
  }

  int get _subtotal =>
      _lines.entries.fold(0, (s, e) => s + e.key.purchasePrice * e.value);
  int get _total => _subtotal + (CurrencyFormatter.parse(_shipping.text) ?? 0);

  void _addLine(ItemModel item, int qty) {
    ItemModel? existing;
    for (final key in _lines.keys) {
      if (key.id == item.id) {
        existing = key;
        break;
      }
    }
    if (existing != null) {
      _lines[existing] = (_lines[existing] ?? 0) + qty;
    } else {
      _lines[item] = qty;
    }
  }

  Future<void> _pickItem() async {
    final items = await ref.read(itemRepositoryProvider).getAll();
    final active = items.where((e) => e.isActive).toList();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.krem,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Pilih barang',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            ...active.map(
              (it) => ListTile(
                title: Text(it.name, style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  '${it.code} • ${CurrencyFormatter.rp(it.purchasePrice)}/${it.unit}',
                  style: const TextStyle(fontSize: 11),
                ),
                onTap: () {
                  setState(() => _addLine(it, 1));
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _replaceItem(ItemModel current) async {
    final all = await ref.read(itemRepositoryProvider).getAll();
    final active = all.where((item) => item.isActive).toList();
    if (!mounted) return;
    final replacement = await showModalBottomSheet<ItemModel>(
      context: context,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Ganti barang pada rincian',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ...active.map(
              (item) => ListTile(
                title: Text(item.name),
                subtitle: Text(
                  '${item.code} • ${CurrencyFormatter.rp(item.purchasePrice)}/${item.unit}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: item.id == current.id
                    ? const Icon(Icons.check_circle, color: AppColors.emerald)
                    : null,
                onTap: () => Navigator.pop(sheetContext, item),
              ),
            ),
          ],
        ),
      ),
    );
    if (replacement == null || replacement.id == current.id || !mounted) {
      return;
    }
    setState(() {
      final qty = _lines.remove(current) ?? 0;
      _addLine(replacement, qty);
    });
  }

  Future<void> _save() async {
    if (_supplierId == null || _lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih pemasok dan minimal satu barang.')),
      );
      return;
    }
    final session = ref.read(sessionProvider);
    final now = DateFormatter.iso(DateTime.now());
    final purchase = PurchaseModel(
      invoiceNo: '',
      supplierId: _supplierId!,
      purchaseDate: DateFormatter.iso(
        DateTime(_date.year, _date.month, _date.day),
      ),
      subtotal: _subtotal,
      shippingCost: CurrencyFormatter.parse(_shipping.text) ?? 0,
      total: _total,
      paymentMethod: PaymentMethodX.fromDb(_payment),
      createdAt: now,
    );
    final details = _lines.entries
        .map(
          (e) => PurchaseDetailModel(
            purchaseId: 0,
            itemId: e.key.id!,
            itemName: e.key.name,
            unit: e.key.unit,
            qty: e.value,
            unitPrice: e.key.purchasePrice,
            lineTotal: e.key.purchasePrice * e.value,
          ),
        )
        .toList();

    final id = await ref
        .read(purchaseFormProvider.notifier)
        .save(
          purchase: purchase,
          details: details,
          userId: await session.userId,
        );
    if (!mounted) return;
    ref.invalidate(purchaseListProvider);
    ref.invalidate(itemListProvider);
    ref.invalidate(dashboardProvider);
    context.pushReplacement('/purchases/detail/$id');
  }

  @override
  void dispose() {
    _shipping.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = ref.watch(activeSuppliersProvider);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.emeraldTua,
        foregroundColor: AppColors.krem,
        title: const Text('Tambah Pembelian'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Manual'),
                icon: Icon(Icons.edit_outlined),
              ),
              ButtonSegment(
                value: true,
                label: Text('Scan Nota'),
                icon: Icon(Icons.document_scanner_outlined),
              ),
            ],
            selected: {_scanMode},
            onSelectionChanged: (v) => setState(() => _scanMode = v.first),
          ),
          const SizedBox(height: 10),
          if (_scanMode)
            CustomPaint(
              painter: _BintangKhatamPainter(),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.emerald.withValues(alpha: .12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.emas,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'SCAN NOTA OTOMATIS',
                          style: TextStyle(
                            color: AppColors.emeraldTua,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: .8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ReceiptPhotoArea(
                      bytes: _receiptImageBytes,
                      busy: _scanningReceipt,
                      onPick: (source) => _scanReceipt(source),
                      onClear: _receiptImageBytes == null
                          ? null
                          : () => setState(() {
                              _receiptImageBytes = null;
                              _receiptText = null;
                            }),
                      onRescan: _receiptImageBytes != null && !_scanningReceipt
                          ? () => _scanReceipt(ImageSource.gallery)
                          : null,
                    ),
                    if (_scanningReceipt)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(
                          color: AppColors.emerald,
                          backgroundColor: AppColors.krem,
                        ),
                      ),
                    if (_receiptText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text(
                            'Lihat teks hasil scan',
                            style: TextStyle(fontSize: 12),
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: SelectableText(
                                _receiptText!,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Foto dari kamera/galeri dibaca otomatis. Setelah hasil diterapkan, '
                      'periksa dan koreksi rincian pada mode Manual.',
                      style: TextStyle(fontSize: 11, color: AppColors.tinta),
                    ),
                  ],
                ),
              ),
            ),
          if (!_scanMode) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final dateField = InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'TANGGAL',
                      prefixIcon: Icon(Icons.calendar_month, size: 18),
                    ),
                    child: Text(
                      DateFormatter.ddMMyyyy(_date),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                );
                final supplierField = suppliers.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('$e'),
                  data: (list) => DropdownButtonFormField<int>(
                    isExpanded: true,
                    menuMaxHeight: 320,
                    initialValue: _supplierId,
                    decoration: const InputDecoration(labelText: 'PEMASOK'),
                    items: list
                        .map(
                          (supplier) => DropdownMenuItem(
                            value: supplier.id,
                            child: Text(
                              supplier.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _supplierId = value),
                  ),
                );
                if (constraints.maxWidth < 390) {
                  return Column(
                    children: [
                      dateField,
                      const SizedBox(height: 12),
                      supplierField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: dateField),
                    const SizedBox(width: 12),
                    Expanded(child: supplierField),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            CustomPaint(
              size: const Size(double.infinity, 12),
              painter: _SisikLengkungPainter(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                CustomPaint(
                  size: const Size(24, 24),
                  painter: _DaunKurmaPainter(),
                ),
                const SizedBox(width: 6),
                const Text(
                  'RINCIAN BARANG',
                  style: TextStyle(
                    color: AppColors.emeraldTua,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_lines.isEmpty)
              const Text(
                'Belum ada barang — tekan "TAMBAH BARANG" atau scan nota.',
                style: TextStyle(fontSize: 12),
              ),
            ..._lines.entries.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${e.key.name} • ${e.key.code}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ganti barang',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.swap_horiz, size: 19),
                            onPressed: () => _replaceItem(e.key),
                          ),
                          IconButton(
                            tooltip: 'Hapus rincian',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () =>
                                setState(() => _lines.remove(e.key)),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _stepBtn(Icons.remove, () {
                            if (e.value > 1) {
                              setState(() {
                                _lines[e.key] = e.value - 1;
                              });
                            }
                          }),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              '${e.value} ${e.key.unit}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _stepBtn(
                            Icons.add,
                            () => setState(() => _lines[e.key] = e.value + 1),
                          ),
                          const Spacer(),
                          Text(
                            '${CurrencyFormatter.rp(e.key.purchasePrice)} × ${e.value} = ${CurrencyFormatter.rp(e.key.purchasePrice * e.value)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: TextButton.icon(
                onPressed: _pickItem,
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'TAMBAH BARANG',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(child: Text('ONGKOS KIRIM (Rp)')),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _shipping,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.right,
                    decoration: const InputDecoration(
                      prefixText: 'Rp ',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'tunai', label: Text('Tunai')),
                ButtonSegment(value: 'kredit', label: Text('Kredit')),
              ],
              selected: {_payment},
              onSelectionChanged: (s) => setState(() => _payment = s.first),
              selectedIcon: const Icon(Icons.check),
            ),
            const SizedBox(height: 12),
            CustomPaint(
              painter: _KisiBerlianPainter(),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.pasir,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.emas.withValues(alpha: .25),
                  ),
                ),
                child: Column(
                  children: [
                    _row('Subtotal', CurrencyFormatter.rp(_subtotal)),
                    _row(
                      'Ongkir',
                      CurrencyFormatter.rp(
                        CurrencyFormatter.parse(_shipping.text) ?? 0,
                      ),
                    ),
                    const Divider(),
                    _row(
                      'TOTAL (otomatis)',
                      CurrencyFormatter.rp(_total),
                      bold: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'SIMPAN NOTA & STOK',
              icon: Icons.inventory,
              onPressed: _save,
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Nota, rincian, dan mutasi stok disimpan sekali klik (atomik).',
                style: TextStyle(fontSize: 10.5),
              ),
            ),
          ], // !_scanMode
        ],
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.emerald,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );

  Widget _row(String k, String v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          k,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}
