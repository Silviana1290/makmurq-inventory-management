import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/item_model.dart';
import '../../../data/models/sale_detail_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/payment_method.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../items/controllers/item_controller.dart';
import '../controllers/sale_controller.dart';

class _Line {
  _Line(this.item, {int price = 0})
    : qty = 1,
      priceCtrl = TextEditingController(text: price > 0 ? '$price' : '');
  ItemModel item; // diperbarui bila stok dimuat ulang
  int qty;
  final TextEditingController priceCtrl;

  int get price => CurrencyFormatter.parse(priceCtrl.text) ?? 0;
  int get total => qty * price;
  int get profit => qty * (price - item.purchasePrice);
}

/// Form Catat Penjualan: beberapa barang dalam satu transaksi.
/// Saat disimpan: stok berkurang dan mutasi KELUAR tercatat otomatis.
class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key, this.initialItemId});
  final int? initialItemId;

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  final _customer = TextEditingController();
  final _discount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  PaymentMethod _payment = PaymentMethod.tunai;
  final List<_Line> _lines = [];
  List<ItemModel> _items = [];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadItems);
  }

  Future<void> _loadItems() async {
    final all = await ref.read(itemRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _items = all.where((e) => e.isActive).toList();
      // Sinkronkan stok pada baris yang sudah ada (mis. setelah penolakan).
      for (final l in _lines) {
        final fresh = _items.where((e) => e.id == l.item.id);
        if (fresh.isNotEmpty) l.item = fresh.first;
      }
      final id = widget.initialItemId;
      if (id != null && _lines.isEmpty) {
        final match = _items.where((e) => e.id == id && e.stock > 0);
        if (match.isNotEmpty) _addItem(match.first);
      }
    });
  }

  @override
  void dispose() {
    _customer.dispose();
    _discount.dispose();
    _note.dispose();
    for (final l in _lines) {
      l.priceCtrl.dispose();
    }
    super.dispose();
  }

  int get _subtotal => _lines.fold(0, (s, l) => s + l.total);
  int get _disc => CurrencyFormatter.parse(_discount.text) ?? 0;
  int get _total => _subtotal - _disc;
  int get _profit => _lines.fold(0, (s, l) => s + l.profit) - _disc;

  void _addItem(ItemModel item) {
    final existing = _lines.where((l) => l.item.id == item.id);
    if (existing.isNotEmpty) {
      final l = existing.first;
      if (l.qty < item.stock) l.qty++;
    } else {
      _lines.add(_Line(item, price: item.salePrice));
    }
  }

  Future<void> _pickItem() async {
    final picked = await showModalBottomSheet<ItemModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ItemPicker(items: _items),
    );
    if (picked == null) return;
    setState(() {
      _addItem(picked);
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _date = d);
  }

  String? _validate() {
    if (_lines.isEmpty) return 'Tambahkan minimal satu barang.';
    for (final l in _lines) {
      if (l.qty <= 0) return 'Jumlah ${l.item.name} harus lebih dari nol.';
      if (l.qty > l.item.stock) {
        return 'Stok ${l.item.name} hanya ${l.item.stock} ${l.item.unit}.';
      }
      if (l.price <= 0) {
        return 'Isi harga jual ${l.item.name}.';
      }
    }
    if (_disc < 0 || _disc > _subtotal) {
      return 'Diskon tidak boleh melebihi subtotal.';
    }
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final now = DateFormatter.iso(DateTime.now());
      final sale = SaleModel(
        saleDate: DateFormatter.iso(DateTime(_date.year, _date.month, _date.day)),
        customerName: _customer.text,
        discount: _disc,
        paymentMethod: _payment,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        createdAt: now,
      );
      final details = [
        for (final l in _lines)
          SaleDetailModel(
            itemId: l.item.id!,
            itemName: l.item.name,
            unit: l.item.unit,
            qty: l.qty,
            unitPrice: l.price,
          ),
      ];
      final id = await ref
          .read(saleRepositoryProvider)
          .saveAtomic(sale: sale, details: details, userId: await session.userId);
      if (!mounted) return;
      ref.invalidate(saleListProvider);
      ref.invalidate(todaySalesProvider);
      ref.invalidate(itemListProvider);
      ref.invalidate(dashboardProvider);
      context.pushReplacement('/sales/detail/$id');
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
      // Muat ulang stok terbaru agar batas jumlah akurat.
      await _loadItems();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Gagal menyimpan penjualan: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.emeraldTua,
        foregroundColor: AppColors.krem,
        title: const Text('Catat Penjualan'),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.pasir)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOTAL',
                      style: TextStyle(fontSize: 9, letterSpacing: 1),
                    ),
                    Text(
                      CurrencyFormatter.rp(_total < 0 ? 0 : _total),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emeraldTua,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check),
                label: const Text('SIMPAN PENJUALAN'),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.emerald),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Penjualan mengurangi stok dan tercatat otomatis sebagai '
                    'mutasi KELUAR. Data ini dipakai sebagai permintaan (D) '
                    'pada perhitungan EOQ.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal',
                      suffixIcon: Icon(Icons.calendar_today, size: 18),
                    ),
                    child: Text(DateFormatter.ddMMyyyy(_date)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<PaymentMethod>(
                  initialValue: _payment,
                  decoration: const InputDecoration(labelText: 'Pembayaran'),
                  items: const [
                    DropdownMenuItem(
                      value: PaymentMethod.tunai,
                      child: Text('Tunai'),
                    ),
                    DropdownMenuItem(
                      value: PaymentMethod.kredit,
                      child: Text('Kredit'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _payment = v ?? _payment),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _customer,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Pelanggan (opsional)',
              hintText: 'Kosong = pelanggan umum',
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                'BARANG TERJUAL (${_lines.length})',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _items.isEmpty ? null : _pickItem,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tambah barang'),
              ),
            ],
          ),
          if (_lines.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.pasir),
              ),
              child: const Text(
                'Belum ada barang. Tekan "Tambah barang".',
                style: TextStyle(fontSize: 12),
              ),
            ),
          for (var i = 0; i < _lines.length; i++) _lineCard(i),
          const SizedBox(height: 14),
          TextField(
            controller: _discount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Diskon (Rp, opsional)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.pasir,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _sumRow('Subtotal', CurrencyFormatter.rp(_subtotal)),
                _sumRow('Diskon', '- ${CurrencyFormatter.rp(_disc)}'),
                const Divider(),
                _sumRow('Total', CurrencyFormatter.rp(_total), bold: true),
                _sumRow(
                  'Perkiraan laba',
                  CurrencyFormatter.rp(_profit),
                  color: _profit < 0 ? AppColors.terakota : AppColors.emerald,
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.terakota.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.terakota),
              ),
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: AppColors.terakota),
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _sumRow(String l, String v, {bool bold = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w700 : null)),
            Text(
              v,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );

  Widget _lineCard(int i) {
    final l = _lines[i];
    final over = l.qty > l.item.stock;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: over ? AppColors.terakota : AppColors.pasir),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l.item.code} • ${l.item.name}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _lines.removeAt(i)),
              ),
            ],
          ),
          Text(
            'Stok ${l.item.stock} ${l.item.unit} • harga beli '
            '${CurrencyFormatter.rp(l.item.purchasePrice)}',
            style: const TextStyle(fontSize: 10.5),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 16),
                onPressed: l.qty > 1 ? () => setState(() => l.qty--) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '${l.qty} ${l.item.unit}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 16),
                onPressed: l.qty < l.item.stock
                    ? () => setState(() => l.qty++)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: l.priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Harga jual/satuan',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Jumlah ${CurrencyFormatter.rp(l.total)}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemPicker extends StatefulWidget {
  const _ItemPicker({required this.items});
  final List<ItemModel> items;

  @override
  State<_ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<_ItemPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.items
        .where(
          (e) =>
              _q.isEmpty ||
              e.name.toLowerCase().contains(_q.toLowerCase()) ||
              e.code.toLowerCase().contains(_q.toLowerCase()),
        )
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari kode atau nama barang',
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final e = list[i];
                  final habis = e.stock <= 0;
                  return ListTile(
                    enabled: !habis,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.kategori(e.category),
                      child: Text(
                        e.code.substring(0, 1),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Text(e.name, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      habis
                          ? '${e.code} • STOK HABIS'
                          : '${e.code} • stok ${e.stock} ${e.unit}'
                                '${e.salePrice > 0 ? ' • ${CurrencyFormatter.rp(e.salePrice)}' : ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onTap: habis ? null : () => Navigator.pop(context, e),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
