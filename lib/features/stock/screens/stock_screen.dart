import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/item_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/movement_type.dart';
import '../../../shared/widgets/receipt_photo_area.dart';
import '../../../shared/widgets/receipt_review_dialog.dart';
import '../../purchases/services/receipt_apply_service.dart';
import '../../purchases/services/receipt_scan_service.dart';
import '../../items/controllers/item_controller.dart';
import '../controllers/stock_controller.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key, this.initialItemId, this.openAdjustment = false});
  final int? initialItemId;
  final bool openAdjustment;

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  int? _itemId;
  String _filter = 'semua';
  List<ItemModel> _items = [];
  bool _autoAdjustmentOpened = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _reload());
  }

  Future<void> _reload() async {
    final items = await ref.read(itemRepositoryProvider).getAll();
    if (!mounted) return;
    if (items.isEmpty) {
      setState(() {
        _items = items;
        _itemId = null;
      });
      return;
    }
    setState(() {
      _items = items;
      if (_itemId == null || !items.any((e) => e.id == _itemId)) {
        _itemId = (widget.initialItemId != null && items.any((e) => e.id == widget.initialItemId)) ? widget.initialItemId : items.first.id;
      }
    });
    if (widget.openAdjustment && !_autoAdjustmentOpened && _itemId != null) {
      _autoAdjustmentOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAdjustDialog();
      });
    }
  }

  /// Sheet "Tambah Stok Barang": manual untuk satu barang terdaftar,
  /// atau Scan Nota untuk memproses seluruh baris foto nota.
  Future<void> _showAddStockSheet() async {
    if (_items.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddStockSheet(
        items: _items,
        initialItemId: _itemId,
        onApplied: () async {
          await _reload();
          ref.invalidate(itemListProvider);
          if (_itemId != null) {
            ref.invalidate(stockMovementsProvider((_itemId!, _filter)));
          }
        },
      ),
    );
    if (!mounted) return;
    await _reload();
    setState(() {});
  }

  Future<void> _showRecordOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Catat Mutasi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.emeraldTua)),
          const SizedBox(height: 12),
          ListTile(leading: const CircleAvatar(backgroundColor: AppColors.mint, child: Icon(Icons.shopping_cart_outlined, color: AppColors.emerald)), title: const Text('Pembelian'), subtitle: const Text('Catat nota dan stok masuk'), onTap: () { Navigator.pop(sheetContext); context.push('/purchases/form'); }),
          ListTile(leading: const CircleAvatar(backgroundColor: AppColors.mint, child: Icon(Icons.point_of_sale, color: AppColors.emerald)), title: const Text('Penjualan'), subtitle: const Text('Catat transaksi dan stok keluar'), onTap: () { Navigator.pop(sheetContext); context.push('/sales/form?itemId=$_itemId'); }),
          ListTile(leading: const CircleAvatar(backgroundColor: AppColors.pasir, child: Icon(Icons.tune, color: AppColors.terakota)), title: const Text('Penyesuaian stok'), subtitle: const Text('Koreksi saldo stok'), onTap: () { Navigator.pop(sheetContext); _showAdjustDialog(); }),
        ]),
      )),
    );
  }

  Future<void> _showAdjustDialog() async {
    if (_itemId == null) return;
    final qtyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    MovementType type = MovementType.masuk;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(sheetContext).viewInsets.bottom + 18,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Catat Penyesuaian Stok',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.emeraldTua,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<MovementType>(
                    segments: const [
                      ButtonSegment(
                        value: MovementType.masuk,
                        label: Text('Masuk'),
                      ),
                      ButtonSegment(
                        value: MovementType.keluar,
                        label: Text('Penjualan'),
                      ),
                      ButtonSegment(
                        value: MovementType.penyesuaian,
                        label: Text('Koreksi'),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: (selected) =>
                        setSheetState(() => type = selected.first),
                  ),
                  const SizedBox(height: 12),
                  if (type == MovementType.keluar)
                    const Text(
                      'Penjualan dicatat melalui form Penjualan agar harga, pelanggan, laba, dan stok tetap terhubung.',
                      style: TextStyle(fontSize: 12, height: 1.35),
                    )
                  else ...[
                    TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: type == MovementType.penyesuaian
                            ? 'Jumlah koreksi (boleh minus)'
                            : 'Jumlah stok masuk',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan (opsional)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext, false),
                          child: const Text('BATAL'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(sheetContext, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            type == MovementType.keluar
                                ? 'BUKA PENJUALAN'
                                : 'SIMPAN MUTASI',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (ok != true) {
      qtyCtrl.dispose();
      noteCtrl.dispose();
      return;
    }
    if (type == MovementType.keluar) {
      qtyCtrl.dispose();
      noteCtrl.dispose();
      if (!mounted) return;
      await context.push('/sales/form?itemId=$_itemId');
      if (!mounted) return;
      await _reload();
      ref.invalidate(itemListProvider);
      return;
    }

    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    final note = noteCtrl.text.trim();
    qtyCtrl.dispose();
    noteCtrl.dispose();
    if (qty == 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jumlah harus diisi dan tidak boleh nol.')),
        );
      }
      return;
    }
    final signed = type == MovementType.penyesuaian ? qty : qty.abs();
    final result = await ref
        .read(stockAdjustProvider.notifier)
        .adjust(
          itemId: _itemId!,
          type: type,
          qty: signed,
          note: note,
        );
    if (!mounted) return;
    if (result is String) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result), backgroundColor: AppColors.terakota),
      );
    } else {
      await _reload();
      if (!mounted) return;
      ref.invalidate(itemListProvider);
      ref.invalidate(stockMovementsProvider((_itemId!, _filter)));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mutasi tersimpan. Stok diperbarui.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mutasi Stok')),
        body: const EmptyState(
          icon: Icons.swap_vert,
          title: 'Belum ada barang',
          subtitle: 'Tambahkan barang dahulu di modul Barang.',
        ),
      );
    }
    final item = _items.firstWhere(
      (e) => e.id == _itemId,
      orElse: () => _items.first,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mutasi Stok'),
        actions: [
          IconButton(
            tooltip: 'Daftar Penjualan',
            icon: const Icon(Icons.point_of_sale),
            onPressed: () => context.push('/sales'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        tooltip: 'Catat mutasi',
        onPressed: _showRecordOptions,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<int>(
              initialValue: _itemId,
              decoration: const InputDecoration(labelText: 'Barang'),
              items: _items
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.id,
                      child: Text(
                        '${e.code} • ${e.name}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _itemId = v),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.emerald,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.emas, width: 1.2),
            ),
            child: Row(
              children: [
                const Text(
                  'SALDO SAAT INI',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                Text(
                  '${item.stock} ${item.unit}',
                  style: const TextStyle(
                    color: AppColors.emasMuda,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _showAddStockSheet,
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('TAMBAH STOK BARANG / SCAN NOTA'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await context.push('/sales/form?itemId=$_itemId');
                  if (!mounted) return;
                  await _reload();
                  ref.invalidate(itemListProvider);
                },
                icon: const Icon(Icons.point_of_sale),
                label: const Text('CATAT PENJUALAN (BARANG KELUAR)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.terakota,
                  side: const BorderSide(color: AppColors.terakota),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: ['semua', 'masuk', 'keluar', 'penyesuaian']
                  .map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          (f == 'keluar' ? 'keluar (jual)' : f).toUpperCase(),
                          style: const TextStyle(fontSize: 10),
                        ),
                        selected: _filter == f,
                        selectedColor: AppColors.emerald,
                        labelStyle: TextStyle(
                          color: _filter == f ? Colors.white : AppColors.tinta,
                        ),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: _itemId == null
                ? const SizedBox()
                : ref
                      .watch(stockMovementsProvider((_itemId!, _filter)))
                      .when(
                        loading: () => const LoadingView(),
                        error: (e, _) => Center(child: Text('$e')),
                        data: (list) => list.isEmpty
                            ? const EmptyState(
                                icon: Icons.history,
                                title: 'Belum ada mutasi',
                              )
                            : RefreshIndicator(
                                color: AppColors.emerald,
                                onRefresh: _reload,
                                child: ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    80,
                                  ),
                                  itemCount: list.length,
                                  itemBuilder: (_, i) {
                                    final m = list[i];
                                    final masuk = m.type == MovementType.masuk;
                                    final keluar =
                                        m.type == MovementType.keluar;
                                    final color = masuk
                                        ? AppColors.emerald
                                        : (keluar
                                              ? AppColors.terakota
                                              : AppColors.emas);
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: m.refId == null
                                          ? null
                                          : m.refType == 'penjualan'
                                              ? () => context.push('/sales/detail/${m.refId}')
                                              : m.refType == 'pembelian'
                                                  ? () => context.push('/purchases/detail/${m.refId}')
                                                  : null,
                                      child: Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: color.withValues(
                                                alpha: 0.15,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              masuk
                                                  ? Icons.south_west
                                                  : (keluar
                                                        ? Icons.north_east
                                                        : Icons.tune),
                                              size: 18,
                                              color: color,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  m.type.label,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: color,
                                                  ),
                                                ),
                                                Text(
                                                  '${m.itemName ?? ''} • ${m.note ?? '-'}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                '${m.qty >= 0 ? '+' : ''}${m.qty}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: color,
                                                ),
                                              ),
                                              Text(
                                                '${m.occurredAt.substring(0, 10)} • saldo ${m.balanceAfter}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

/// Sheet tambah stok: tab "Manual" untuk satu barang terdaftar,
/// tab "Scan Nota" untuk OCR + pemasok/barang baru otomatis + mutasi masuk.
class _AddStockSheet extends ConsumerStatefulWidget {
  const _AddStockSheet({
    required this.items,
    required this.initialItemId,
    required this.onApplied,
  });

  final List<ItemModel> items;
  final int? initialItemId;
  final Future<void> Function() onApplied;

  @override
  ConsumerState<_AddStockSheet> createState() => _AddStockSheetState();
}

class _AddStockSheetState extends ConsumerState<_AddStockSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late ItemModel _selected = widget.items.firstWhere(
    (e) => e.id == widget.initialItemId,
    orElse: () => widget.items.first,
  );
  final _qtyCtrl = TextEditingController();
  final _noteCtrl = TextEditingController(text: 'Penambahan stok manual');
  final _manualFormKey = GlobalKey<FormState>();

  bool _busy = false;
  Uint8List? _photoBytes;
  String? _receiptText;

  @override
  void dispose() {
    _tabs.dispose();
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _toast(String msg, {bool error = false}) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppColors.terakota : null,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _saveManual() async {
    if (!_manualFormKey.currentState!.validate()) return;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(stockAdjustProvider.notifier)
          .adjust(
            itemId: _selected.id!,
            type: MovementType.masuk,
            qty: qty,
            note: _noteCtrl.text.trim(),
          );
      if (!mounted) return;
      if (result is String) {
        await _toast(result, error: true);
      } else {
        await widget.onApplied();
        if (!mounted) return;
        await _toast(
          'Stok ${_selected.code} • ${_selected.name} bertambah $qty '
          '${_selected.unit}. Mutasi masuk tercatat.',
        );
        if (!mounted) return;
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndScan(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final capture = await ReceiptScanService.captureAndOcr(source);
      if (!mounted || capture == null) return;
      setState(() {
        _photoBytes = capture.bytes;
        _receiptText = capture.hasText ? capture.text : null;
      });
      if (!capture.hasText) {
        await _toast(
          capture.error ??
              'Foto tersimpan, tetapi teks nota tidak terbaca. Tekan '
                  '"Isi manual dari foto" untuk mengetik baris barang.',
        );
        return;
      }
      await _reviewAndApply(capture.text);
    } catch (e) {
      await _toast('Gagal membaca nota: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewAndApply(String text) async {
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

    final confirmed = await showReceiptReviewDialog(
      context,
      drafts: parsed.drafts,
      rawText: text,
      supplierName: parsed.suggestedSupplierName,
      supplierPhone: parsed.matchedSupplier?.phone,
      supplierAddress: parsed.matchedSupplier?.address,
      title: 'Periksa hasil baca nota',
      applyLabel: 'Simpan & Tambah Stok',
      note:
          'Pemasok baru akan disimpan, barang baru dibuat dengan kode '
          'otomatis (stok awal 0), lalu setiap baris menambah stok melalui '
          'mutasi masuk.',
    );
    if (!mounted || confirmed == null) return;
    if (confirmed.lines.isEmpty) {
      await _toast(
        'Belum ada baris valid. Isi jumlah > 0 atau Tambah manual.',
        error: true,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final applied = await ref
          .read(receiptApplyServiceProvider)
          .apply(
            confirmed.lines,
            supplierName: confirmed.supplierName,
            supplierPhone: confirmed.supplierPhone,
            supplierAddress: confirmed.supplierAddress,
          );

      final stockRepo = ref.read(stockRepositoryProvider);
      final supplierLabel = confirmed.supplierName.trim();
      var movements = 0;
      for (final line in applied.lines) {
        await stockRepo.adjust(
          itemId: line.item.id!,
          type: MovementType.masuk,
          qty: line.qty,
          note:
              'Tambah stok dari scan nota'
              '${supplierLabel.isEmpty ? '' : ' • $supplierLabel'}',
        );
        movements++;
      }

      await widget.onApplied();
      if (!mounted) return;
      final extras = <String>[
        if (applied.supplierCreated) '1 pemasok baru tersimpan',
        if (applied.createdItems > 0)
          '${applied.createdItems} barang baru dibuat (kode otomatis)',
        if (applied.updatedItems > 0)
          '${applied.updatedItems} data barang diperbarui',
      ];
      await _toast(
        '$movements mutasi masuk tersimpan${extras.isEmpty ? '' : ' • ${extras.join(' • ')}'}.',
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      await _toast('Gagal menerapkan hasil scan: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Web / foto tanpa OCR: dialog kosong untuk mengetik baris manual,
  /// tetap melalui alur pemasok/barang baru otomatis.
  Future<void> _manualFromPhoto() async {
    await _reviewAndApply(_receiptText ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .82,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_box_outlined,
                      color: AppColors.emerald,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tambah Stok Barang / Sisa Barang',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabs,
                labelColor: AppColors.emerald,
                indicatorColor: AppColors.emas,
                tabs: const [
                  Tab(text: 'MANUAL'),
                  Tab(text: 'SCAN NOTA'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [_manualTab(), _scanTab()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _manualTab() {
    return Form(
      key: _manualFormKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            initialValue: _selected.id,
            decoration: const InputDecoration(labelText: 'Pilih Barang'),
            items: widget.items
                .map(
                  (it) => DropdownMenuItem<int>(
                    value: it.id,
                    child: Text(
                      '${it.code} • ${it.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (id) {
              final found = widget.items.where((it) => it.id == id);
              if (found.isNotEmpty) setState(() => _selected = found.first);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            initialValue: _selected.code,
            key: ValueKey('code-${_selected.id}'),
            readOnly: true,
            decoration: const InputDecoration(labelText: 'Kode Barang'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            initialValue: _selected.name,
            key: ValueKey('name-${_selected.id}'),
            readOnly: true,
            decoration: const InputDecoration(labelText: 'Nama Barang'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Jumlah Stok Masuk (${_selected.unit})',
            ),
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              return n == null || n <= 0
                  ? 'Masukkan jumlah lebih dari 0'
                  : null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Catatan / Sumber Stok',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Isi catatan mutasi' : null,
          ),
          const SizedBox(height: 10),
          Text(
            'Saldo saat ini: ${_selected.stock} ${_selected.unit}. '
            'Setelah disimpan, stok barang dengan kode yang sama bertambah.',
            style: const TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 18),
          _busy
              ? const Center(child: CircularProgressIndicator())
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saveManual,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('SIMPAN STOK MASUK'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _scanTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Scan nota otomatis di Android',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 4),
        const Text(
          'Foto dari kamera atau galeri diproses Google ML Kit untuk membaca '
          'teks nota. Pemasok dan barang yang belum ada dibuat otomatis '
          '(barang baru dengan kode per kategori, stok awal 0).',
          style: TextStyle(fontSize: 11.5),
        ),
        const SizedBox(height: 12),
        ReceiptPhotoArea(
          bytes: _photoBytes,
          busy: _busy,
          hint: 'Tekan + untuk ambil foto dari kamera atau unggah gambar nota',
          onPick: (source) => _pickAndScan(source),
          onClear: _photoBytes == null
              ? null
              : () => setState(() {
                  _photoBytes = null;
                  _receiptText = null;
                }),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _pickAndScan(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Ambil Foto', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _pickAndScan(ImageSource.gallery),
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text(
                  'Unggah Gambar',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        if (_photoBytes != null) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _manualFromPhoto,
            icon: const Icon(Icons.edit_note),
            label: const Text('ISI/MASUKKAN BARIS DARI FOTO (MANUAL)'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.emas,
              foregroundColor: Colors.white,
            ),
          ),
        ],
        if (_receiptText != null) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            shape: const Border(),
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
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Hasil scan bisa diedit pada dialog pemeriksaan: nama barang, '
            'jumlah, satuan, harga beli, kategori, serta nama/telepon/alamat '
            'pemasok. Ada tombol "Tambah manual" jika barang tidak terbaca '
            'dari foto. Stok bertambah saat kamu menekan "Simpan & Tambah Stok".',
            style: TextStyle(fontSize: 11),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : _addRowsManually,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('TAMBAH BARIS TANPA FOTO'),
          ),
        ),
      ],
    );
  }

  Future<void> _addRowsManually() async {
    final confirmed = await showReceiptReviewDialog(
      context,
      drafts: [],
      rawText: _receiptText ?? '(tidak ada foto — isi manual)',
      applyLabel: 'Simpan & Tambah Stok',
      note:
          'Tambahkan baris barang manual (barang/pemasok baru otomatis '
          'disimpan), lalu stok masuk langsung dicatat setelah Simpan.',
    );
    if (confirmed == null || !mounted) return;
    if (confirmed.lines.isEmpty) {
      await _toast('Belum ada baris valid diisi.', error: true);
      return;
    }
    await _applyConfirmed(confirmed);
  }

  Future<void> _applyConfirmed(ReceiptReviewResult confirmed) async {
    setState(() => _busy = true);
    try {
      final applied = await ref
          .read(receiptApplyServiceProvider)
          .apply(
            confirmed.lines,
            supplierName: confirmed.supplierName,
            supplierPhone: confirmed.supplierPhone,
            supplierAddress: confirmed.supplierAddress,
          );
      final stockRepo = ref.read(stockRepositoryProvider);
      var movements = 0;
      for (final line in applied.lines) {
        await stockRepo.adjust(
          itemId: line.item.id!,
          type: MovementType.masuk,
          qty: line.qty,
          note:
              'Tambah stok dari scan nota'
              '${confirmed.supplierName.trim().isEmpty ? '' : ' • ${confirmed.supplierName.trim()}'}',
        );
        movements++;
      }
      await widget.onApplied();
      if (!mounted) return;
      await _toast('$movements mutasi masuk tersimpan.');
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      await _toast('Gagal menyimpan: $e', error: true);
    }
  }
}
