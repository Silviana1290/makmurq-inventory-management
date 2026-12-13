import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/repositories/providers.dart';
import '../services/pdf_export_service.dart';
import '../controllers/report_controller.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportType _type = ReportType.stok;
  int _month = DateTime.now().month;
  int _year = DateTime.now().year;
  int? _itemId;

  String get _label => '${_month.toString().padLeft(2, '0')}/$_year';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'JENIS LAPORAN',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          RadioGroup<ReportType>(
            groupValue: _type,
            onChanged: (value) {
              if (value != null) {
                setState(() => _type = value);
              }
            },
            child: Column(
              children: ReportType.values.map((type) {
                return RadioListTile<ReportType>(
                  value: type,
                  activeColor: AppColors.emerald,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _titleOf(type),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                  subtitle: Text(
                    _subtitleOf(type),
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'PERIODE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _month,
                  decoration: const InputDecoration(labelText: 'Bulan'),
                  items: [
                    for (var month = 1; month <= 12; month++)
                      DropdownMenuItem<int>(
                        value: month,
                        child: Text('$month'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _month = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _year,
                  decoration: const InputDecoration(labelText: 'Tahun'),
                  items: [
                    for (var year = 2024; year <= DateTime.now().year; year++)
                      DropdownMenuItem<int>(value: year, child: Text('$year')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _year = value);
                    }
                  },
                ),
              ),
            ],
          ),
          if (_type == ReportType.eoq) ...[
            const SizedBox(height: 12),
            FutureBuilder(
              future: ref.read(itemRepositoryProvider).getAll(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const SizedBox(
                    height: 48,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final items = snapshot.data!;

                return DropdownButtonFormField<int?>(
                  initialValue: _itemId,
                  decoration: const InputDecoration(
                    labelText: 'Barang (opsional)',
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua barang'),
                    ),
                    ...items.map(
                      (item) => DropdownMenuItem<int?>(
                        value: item.id,
                        child: Text(
                          '${item.code} • ${item.name}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() => _itemId = value);
                  },
                );
              },
            ),
          ],
          const SizedBox(height: 16),
          _summaryCard(),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'EKSPOR',
                  icon: Icons.file_download_outlined,
                  type: AppButtonType.secondary,
                  onPressed: () async {
                    final from = DateTime(_year, _month, 1);
                    final to = DateTime(
                      _year,
                      _month + 1,
                      1,
                    ).subtract(const Duration(seconds: 1));
                    final req = ReportRequest(
                      type: _type,
                      label: _label,
                      fromIso: from.toIso8601String(),
                      toIso: to.toIso8601String(),
                      itemId: _itemId,
                    );
                    final repo = ref.read(reportRepositoryProvider);
                    try {
                      final rows = switch (_type) {
                        ReportType.stok => await repo.inventory(),
                        ReportType.pembelian => await repo.purchases(
                          req.fromIso!,
                          req.toIso!,
                        ),
                        ReportType.penjualan => await repo.sales(
                          req.fromIso!,
                          req.toIso!,
                        ),
                        ReportType.mutasi => await repo.movements(
                          req.fromIso!,
                          req.toIso!,
                        ),
                        ReportType.eoq => await repo.eoq(itemId: req.itemId),
                      };
                      await PdfExportService.share(rows, req);
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Ekspor gagal: $e'),
                          backgroundColor: AppColors.terakota,
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'TAMPILKAN',
                  icon: Icons.visibility,
                  onPressed: () {
                    final from = DateTime(_year, _month, 1);
                    final to = DateTime(
                      _year,
                      _month + 1,
                      1,
                    ).subtract(const Duration(seconds: 1));

                    context.push(
                      '/reports/detail',
                      extra: ReportRequest(
                        type: _type,
                        label: _label,
                        fromIso: from.toIso8601String(),
                        toIso: to.toIso8601String(),
                        itemId: _itemId,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Ringkasan cepat sesuai layar 16 (jumlah baris, nominal utama, status).
  Widget _summaryCard() {
    final from = DateTime(_year, _month, 1);
    final to = DateTime(
      _year,
      _month + 1,
      1,
    ).subtract(const Duration(seconds: 1));
    final repo = ref.read(reportRepositoryProvider);
    return FutureBuilder<List<Map<String, Object?>>>(
      key: ValueKey('${_type.name}-$_itemId-$_month-$_year'),
      future: _fetchRows(repo, from, to),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        int sumNum(String key) =>
            rows.fold<int>(0, (s, r) => s + ((r[key] as num?)?.toInt() ?? 0));
        final amount = [
          sumNum('total'),
          sumNum('line_total'),
          sumNum('nilai_persediaan'),
          sumNum('tic'),
        ].reduce((a, b) => a + b);
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.pasir,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.emas.withValues(alpha: .35)),
          ),
          child: snap.connectionState == ConnectionState.waiting
              ? const SizedBox(
                  height: 28,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _sumStat('${rows.length}', 'BARIS'),
                    if (amount > 0) _sumStat(_compactRp(amount), 'NILAI'),
                    _sumStat(_label, 'PERIODE'),
                    _sumStat(_titleOf(_type).toUpperCase(), 'JENIS'),
                  ],
                ),
        );
      },
    );
  }

  Future<List<Map<String, Object?>>> _fetchRows(
    dynamic repo,
    DateTime from,
    DateTime to,
  ) {
    final f = from.toIso8601String();
    final t = to.toIso8601String();
    return switch (_type) {
      ReportType.stok => repo.inventory() as Future<List<Map<String, Object?>>>,
      ReportType.pembelian =>
        repo.purchases(f, t) as Future<List<Map<String, Object?>>>,
      ReportType.penjualan =>
        repo.sales(f, t) as Future<List<Map<String, Object?>>>,
      ReportType.mutasi =>
        repo.movements(f, t) as Future<List<Map<String, Object?>>>,
      ReportType.eoq =>
        repo.eoq(itemId: _itemId) as Future<List<Map<String, Object?>>>,
    };
  }

  String _compactRp(int v) {
    if (v >= 1000000000) return 'Rp${(v / 1000000000).toStringAsFixed(2)} M';
    if (v >= 1000000) return 'Rp${(v / 1000000).toStringAsFixed(2)} jt';
    if (v >= 1000) return 'Rp${(v / 1000).toStringAsFixed(0)} rb';
    return 'Rp$v';
  }

  Widget _sumStat(String v, String l) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        v,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: AppColors.emeraldTua,
        ),
      ),
      Text(l, style: const TextStyle(fontSize: 8.5, letterSpacing: .8)),
    ],
  );

  String _titleOf(ReportType type) => switch (type) {
    ReportType.stok => 'Stok Barang',
    ReportType.pembelian => 'Riwayat Pembelian',
    ReportType.penjualan => 'Riwayat Penjualan',
    ReportType.mutasi => 'Mutasi Stok',
    ReportType.eoq => 'Hasil EOQ',
  };

  String _subtitleOf(ReportType type) => switch (type) {
    ReportType.stok => 'Saldo, nilai persediaan, status',
    ReportType.pembelian => 'Nota & total per periode',
    ReportType.penjualan => 'Barang terjual, omzet & laba per periode',
    ReportType.mutasi => 'Masuk, keluar & penyesuaian',
    ReportType.eoq => 'Q*, TIC & penghematan',
  };
}
