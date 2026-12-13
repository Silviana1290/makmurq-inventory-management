import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/repositories/providers.dart';
import '../controllers/report_controller.dart';
import '../services/pdf_export_service.dart';

class ReportDetailScreen extends ConsumerStatefulWidget {
  const ReportDetailScreen({super.key, required this.request});
  final ReportRequest request;

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  late final Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(reportRepositoryProvider);
    final r = widget.request;
    _future = switch (r.type) {
      ReportType.stok => repo.inventory(),
      ReportType.pembelian => repo.purchases(r.fromIso!, r.toIso!),
      ReportType.penjualan => repo.sales(r.fromIso!, r.toIso!),
      ReportType.mutasi => repo.movements(r.fromIso!, r.toIso!),
      ReportType.eoq => repo.eoq(itemId: r.itemId),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Laporan ${_titleOf(widget.request.type)} — ${widget.request.label}',
        ),
        actions: [
          IconButton(
            tooltip: 'Ekspor PDF',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () async {
              final rows = await _future;
              await PdfExportService.share(rows, widget.request);
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          final rows = snap.data ?? const [];
          if (rows.isEmpty) {
            return const Center(
              child: Text('Tidak ada data pada periode ini.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStatePropertyAll(AppColors.emeraldTua),
                  headingTextStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  columnSpacing: 18,
                  columns: _columns(rows.first),
                  rows: [for (final r in rows) DataRow(cells: _cells(r))],
                ),
              ),
              if (widget.request.type == ReportType.eoq) ...[
                const SizedBox(height: 12),
                _totalRow(rows),
              ],
              const SizedBox(height: 16),
              Text(
                'Sumber data: aplikasi (SQLite) • dicetak ${DateFormatter.full(DateTime.now())} ${DateFormatter.time(DateTime.now())}',
                style: const TextStyle(fontSize: 10),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _totalRow(List<Map<String, Object?>> rows) {
    final totalTic = rows.fold<int>(
      0,
      (s, r) => s + ((r['tic'] ?? 0) as num).toInt(),
    );
    final totalSaving = rows.fold<int>(
      0,
      (s, r) => s + (((r['saving'] ?? 0)) as num).toInt(),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pasir,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'TOTAL TIC',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                CurrencyFormatter.rp(totalTic),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Penghematan vs pola lama'),
              Text(
                CurrencyFormatter.rp(totalSaving),
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<DataColumn> _columns(Map<String, Object?> first) =>
      first.keys.map((k) => DataColumn(label: Text(_labelOf(k)))).toList();

  List<DataCell> _cells(Map<String, Object?> r) => r.values
      .map((v) => DataCell(Text(_fmt(v), style: const TextStyle(fontSize: 11))))
      .toList();

  String _fmt(Object? v) {
    if (v is int && (_moneyCols.contains(v) == false) == false) return '$v';
    return '$v';
  }

  String _labelOf(String k) => switch (k) {
    'code' => 'KODE BARANG',
    'name' => 'NAMA BARANG',
    'item' => 'BARANG',
    'unit' => 'SATUAN',
    'stock' => 'STOK',
    'min_stock' => 'STOK MINIMUM',
    'invoice_no' => 'NOMOR NOTA',
    'purchase_date' => 'TANGGAL',
    'sale_date' => 'TANGGAL',
    'supplier' => 'PEMASOK',
    'customer' => 'PELANGGAN',
    'payment_method' => 'METODE BAYAR',
    'subtotal' => 'SUBTOTAL',
    'shipping_cost' => 'ONGKOS KIRIM',
    'total' => 'TOTAL',
    'qty' => 'JUMLAH',
    'unit_price' => 'HARGA JUAL/SATUAN',
    'line_total' => 'TOTAL BARIS',
    'profit' => 'LABA',
    'occurred_at' => 'WAKTU MUTASI',
    'type' => 'JENIS MUTASI',
    'balance_after' => 'SALDO SETELAH',
    'note' => 'KETERANGAN',
    'purchase_price' => 'HARGA BELI/SATUAN',
    'stock_value' => 'NILAI PERSEDIAAN',
    'status' => 'STATUS STOK',
    'order_frequency' => 'FREKUENSI PESAN/THN',
    'q_star' => 'Q* TEORITIS',
    'q_final' => 'Q PESAN UTUH',
    'tic' => 'TOTAL BIAYA (TIC)',
    'demand' => 'KEBUTUHAN/THN (D)',
    'order_cost' => 'BIAYA PESAN (S)',
    'item_cost' => 'HARGA BARANG (C)',
    'holding_cost' => 'BIAYA SIMPAN (H)',
    'demand_status' => 'STATUS PERMINTAAN',
    'order_cost_status' => 'STATUS BIAYA PESAN',
    'item_cost_status' => 'STATUS HARGA BARANG',
    'holding_rate_status' => 'STATUS BIAYA SIMPAN',
    _ => k.replaceAll('_', ' ').toUpperCase(),
  };

  String _titleOf(ReportType t) => switch (t) {
    ReportType.stok => 'Stok',
    ReportType.pembelian => 'Pembelian',
    ReportType.penjualan => 'Penjualan',
    ReportType.mutasi => 'Mutasi',
    ReportType.eoq => 'EOQ',
  };
}

const _moneyCols = <int>[];
