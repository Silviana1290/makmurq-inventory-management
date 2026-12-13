import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../controllers/eoq_controller.dart';
import '../widgets/seasonal_plan_card.dart';

class EoqSavedResultScreen extends ConsumerWidget {
  const EoqSavedResultScreen({super.key, required this.resultId});
  final int resultId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(savedEoqDetailProvider(resultId));
    return async.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Hasil EOQ')),
        body: Center(child: Text('Gagal memuat hasil: $e')),
      ),
      data: (data) {
        if (data == null) {
          return const Scaffold(
            body: Center(
              child: Text('Versi EOQ tidak ditemukan.'),
            ),
          );
        }
        final r = data.result;
        final p = data.parameter;
        final item = data.item;
        Widget metric(
            String title,
            String value,
            String caption, {
              bool gold = false,
            }) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: gold ? AppColors.pasir : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: gold ? AppColors.emas : AppColors.pasir,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cokelatKurma,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.emeraldTua,
                  ),
                ),
                Text(
                  caption,
                  style: const TextStyle(fontSize: 8.5, color: AppColors.tinta),
                ),
              ],
            ),
          ),
        );
        Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 11)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emeraldTua,
                  ),
                ),
              ),
            ],
          ),
        );

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Hasil & Rekomendasi'),
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.emeraldTua,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.emas),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'REKOMENDASI PESAN',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppColors.emasMuda,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .7,
                            ),
                          ),
                        ),
                        DataStatusChip(status: r.status, small: true),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${r.qFinal}',
                          style: const TextStyle(
                            fontSize: 43,
                            height: 1,
                            color: AppColors.emasMuda,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            '${item.unit} / pesanan',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Q* matematis ${r.qStar.toStringAsFixed(2)} ${item.unit}. Rekomendasi dibulatkan berdasarkan biaya relevan terendah.',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Versi ${r.version} • ${p.period}',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  metric('TIC', CurrencyFormatter.rp(r.tic), 'per tahun'),
                  const SizedBox(width: 7),
                  metric(
                    'N',
                    '${r.orderFrequency.toStringAsFixed(2)}×',
                    'pesanan/tahun',
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  metric(
                    'T',
                    '${r.intervalDays.toStringAsFixed(1)} hari',
                    'antar pesanan',
                  ),
                  const SizedBox(width: 7),
                  metric(
                    'STATUS VERSI',
                    r.isActive ? 'AKTIF' : 'LAMA',
                    'riwayat tersimpan',
                    gold: true,
                  ),
                ],
              ),
              if (r.hasReorder) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'STOK PENGAMAN & PESAN ULANG',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      row('Safety stock (SS)', '${r.safetyStock} ${item.unit}'),
                      row(
                        'Reorder point (ROP)',
                        '${r.reorderPoint} ${item.unit}',
                      ),
                      const Text(
                        'Lakukan pemesanan kembali saat stok mencapai ROP.',
                        style: TextStyle(fontSize: 9.5),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SeasonalPlanCard(
                plan: data.plan,
                itemCode: item.code,
                itemName: item.name,
                unit: item.unit,
                period: p.period,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PARAMETER & SUMBER DATA',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emeraldTua,
                      ),
                    ),
                    const SizedBox(height: 5),
                    row('Periode data', p.period),
                    row(
                      'Kebutuhan (D)',
                      '${p.demand.toStringAsFixed(2)} ${item.unit}/tahun',
                    ),
                    row('Biaya pesan (S)', CurrencyFormatter.rp(p.orderCost)),
                    row('Harga satuan (C)', CurrencyFormatter.rp(p.itemCost)),
                    row(
                      'Persentase simpan (i)',
                      '${(p.holdingRate * 100).toStringAsFixed(1)}%',
                    ),
                    row(
                      'Biaya simpan (H)',
                      CurrencyFormatter.rp(p.holdingCost),
                    ),
                    row(
                      'Lead time',
                      p.leadTimeDays == null
                          ? 'Belum dikonfirmasi'
                          : '${p.leadTimeDays} hari',
                    ),
                    row(
                      'Tingkat layanan',
                      p.serviceLevel == null
                          ? 'Belum dikonfirmasi'
                          : '${p.serviceLevel}%',
                    ),
                    const Divider(height: 14),
                    row('Status D', p.demandStatus.toString().split('.').last),
                    row(
                      'Status S',
                      p.orderCostStatus.toString().split('.').last,
                    ),
                    row(
                      'Status C',
                      p.itemCostStatus.toString().split('.').last,
                    ),
                    row(
                      'Status H / i',
                      p.holdingRateStatus.toString().split('.').last,
                    ),
                    row('Disimpan', r.savedAt.replaceFirst('T', ' ')),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('KEMBALI KE RIWAYAT'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.emerald,
                  side: const BorderSide(color: AppColors.emerald),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
