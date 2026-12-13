import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/item_model.dart';
import '../../features/purchases/services/receipt_scan_service.dart';

/// Editor satu baris pada dialog pemeriksaan (controller tekstual).
class ReceiptLineEditor {
  ReceiptLineEditor({
    String name = '',
    String qty = '1',
    String unit = 'pcs',
    String price = '0',
    this.category = 'kurma',
    this.existingItem,
  }) : nameCtrl = TextEditingController(text: name),
       qtyCtrl = TextEditingController(text: qty),
       unitCtrl = TextEditingController(text: unit),
       priceCtrl = TextEditingController(text: price);

  factory ReceiptLineEditor.fromDraft(ReceiptLineDraft d) => ReceiptLineEditor(
    name: d.name,
    qty: '${d.qty}',
    unit: d.unit,
    price: '${d.price}',
    category: d.category,
    existingItem: d.existingItem,
  );

  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController unitCtrl;
  final TextEditingController priceCtrl;
  String category;
  final ItemModel? existingItem;

  static const categories = ['kurma', 'coklat', 'air'];

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();
  }
}

/// Hasil akhir dialog pemeriksaan.
class ReceiptReviewResult {
  const ReceiptReviewResult({
    required this.supplierName,
    required this.supplierPhone,
    required this.supplierAddress,
    required this.lines,
  });

  final String supplierName;
  final String supplierPhone;
  final String supplierAddress;
  final List<ReceiptLineDraft> lines;
}

/// Dialog "Periksa hasil baca nota": nama/jumlah/satuan/harga/kategori bisa
/// dikoreksi, ada tombol Tambah Manual, dan pemasok baru dapat diketik serta
/// dilengkapi telepon/alamatnya.
Future<ReceiptReviewResult?> showReceiptReviewDialog(
  BuildContext context, {
  required List<ReceiptLineDraft> drafts,
  required String rawText,
  String supplierName = '',
  String? supplierPhone,
  String? supplierAddress,
  String title = 'Periksa hasil baca nota',
  String applyLabel = 'Terapkan',
  String? note,
}) {
  final noteText =
      note ??
      'Periksa nama, jumlah, satuan, dan harga. Pemasok/barang baru '
          'disimpan setelah menekan $applyLabel.';
  return showDialog<ReceiptReviewResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReceiptReviewDialog(
      drafts: drafts,
      rawText: rawText,
      supplierName: supplierName,
      initialPhone: supplierPhone ?? '',
      initialAddress: supplierAddress ?? '',
      title: title,
      applyLabel: applyLabel,
      note: noteText,
    ),
  );
}

class _ReceiptReviewDialog extends StatefulWidget {
  const _ReceiptReviewDialog({
    required this.drafts,
    required this.rawText,
    required this.supplierName,
    required this.initialPhone,
    required this.initialAddress,
    required this.title,
    required this.applyLabel,
    required this.note,
  });

  final List<ReceiptLineDraft> drafts;
  final String rawText;
  final String supplierName;
  final String initialPhone;
  final String initialAddress;
  final String title;
  final String applyLabel;
  final String note;

  @override
  State<_ReceiptReviewDialog> createState() => _ReceiptReviewDialogState();
}

class _ReceiptReviewDialogState extends State<_ReceiptReviewDialog> {
  late final TextEditingController _supplier = TextEditingController(
    text: widget.supplierName,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.initialPhone,
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.initialAddress,
  );
  late final List<ReceiptLineEditor> _editors = widget.drafts
      .map(ReceiptLineEditor.fromDraft)
      .toList();

  void _addManualLine() => setState(() => _editors.add(ReceiptLineEditor()));

  @override
  void dispose() {
    _supplier.dispose();
    _phone.dispose();
    _address.dispose();
    for (final editor in _editors) {
      editor.dispose();
    }
    super.dispose();
  }

  List<ReceiptLineDraft> _collectLines() {
    final lines = <ReceiptLineDraft>[];
    for (final e in _editors) {
      final qty = int.tryParse(e.qtyCtrl.text.trim()) ?? 0;
      final price =
          int.tryParse(e.priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (e.nameCtrl.text.trim().isEmpty || qty <= 0) continue;
      lines.add(
        ReceiptLineDraft(
          existingItem: e.existingItem,
          name: e.nameCtrl.text.trim(),
          qty: qty,
          unit: e.unitCtrl.text.trim().isEmpty ? 'pcs' : e.unitCtrl.text.trim(),
          price: price,
          category: e.category,
        ),
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontSize: 15.5)),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pemasok (bisa nama baru)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _supplier,
                decoration: const InputDecoration(
                  labelText: 'Nama pemasok',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telepon (opsional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _address,
                decoration: const InputDecoration(
                  labelText: 'Alamat (opsional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'BARANG TERDETEKSI',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addManualLine,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text(
                      'Tambah manual',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              if (_editors.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Belum ada rincian yang terbaca. Tambahkan barang secara manual.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ..._editors.asMap().entries.map((entry) {
                final i = entry.key;
                final e = entry.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Barang ${i + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            if (e.existingItem != null)
                              Text(
                                e.existingItem!.code,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.emerald,
                                ),
                              ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                final removed = _editors.removeAt(i);
                                removed.dispose();
                              }),
                              icon: const Icon(Icons.delete_outline, size: 20),
                            ),
                          ],
                        ),
                        TextField(
                          controller: e.nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nama barang',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: e.qtyCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Jumlah',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: e.unitCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Satuan',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: e.priceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Harga beli / unit (Rp)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: e.category,
                                decoration: const InputDecoration(
                                  labelText: 'Kategori',
                                  isDense: true,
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
                                    child: Text('Air'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => e.category = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        if (e.existingItem != null)
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Text(
                                'Cocok dengan barang tersimpan',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
              ExpansionTile(
                title: const Text(
                  'Teks asli hasil OCR',
                  style: TextStyle(fontSize: 12),
                ),
                tilePadding: EdgeInsets.zero,
                children: [
                  SelectableText(
                    widget.rawText,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  widget.note,
                  style: const TextStyle(fontSize: 11, color: AppColors.tinta),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(
            context,
            ReceiptReviewResult(
              supplierName: _supplier.text,
              supplierPhone: _phone.text,
              supplierAddress: _address.text,
              lines: _collectLines(),
            ),
          ),
          icon: const Icon(Icons.check, size: 18),
          label: Text(widget.applyLabel),
        ),
      ],
    );
  }
}
