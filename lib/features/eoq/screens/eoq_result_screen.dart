import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../../../shared/enums/data_status.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../controllers/eoq_controller.dart';
import '../services/replenishment_service.dart';
import '../services/seasonal_plan_service.dart';
import '../widgets/eoq_help.dart';
import '../widgets/seasonal_plan_card.dart';

class EoqResultScreen extends ConsumerWidget {
  const EoqResultScreen({super.key, required this.payload});

  final EoqPayload payload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = payload.draft;
    final r = payload.result!;
    final status = d.overallStatus;
    final actual = d.actualQty ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('Hasil & Rekomendasi — ${d.item.name}'),
        actions: const [EoqHelpButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.emeraldTua,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.emas, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text(
                        'REKOMENDASI PEMESANAN',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    DataStatusChip(status: status, small: true),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${r.qFinal}',
                      style: const TextStyle(
                        color: AppColors.emasMuda,
                        fontSize: 52,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '${d.item.unit} / pesanan',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Hasil rumus Q* = ${r.qStar.toStringAsFixed(2)}, dibulatkan menjadi '
                      '${r.qFinal} ${d.item.unit} karena biaya pesan + simpannya paling murah.',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _metric(
                'TIC',
                CurrencyFormatter.rp(r.totalCostWithPurchase.round()),
                caption: 'Total biaya setahun: pesan + simpan + beli barang',
              ),
              _metric(
                'N',
                '${r.frequencyPerYear.toStringAsFixed(2)}×',
                caption: 'Kali pesan per tahun (D ÷ Q)',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(
                'T',
                '${r.intervalDays.toStringAsFixed(1)} hari',
                caption: 'Jarak rata-rata antar pesanan (365 ÷ N)',
              ),
              _metric(
                'HEMAT',
                r.savingPercent == null
                    ? '-'
                    : '${r.savingPercent!.toStringAsFixed(1)} %',
                caption: 'Biaya pesan + simpan dibanding pola pesan Anda saat ini',
              ),
            ],
          ),
          if (payload.reorder != null && payload.reorder!.leadTimeDays > 0) ...[
            const SizedBox(height: 14),
            _reorderCard(payload.reorder!),
          ],
          const SizedBox(height: 14),
          SeasonalPlanCard(
            plan: SeasonalPlanService.build(
              periods: d.demandStats?.periods ?? const [],
              annualDemand: d.demand,
              q: r.qFinal,
            ),
            itemCode: d.item.code,
            itemName: d.item.name,
            unit: d.item.unit,
            period: d.period,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aktual vs EOQ (${d.item.unit} per pesanan)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                _bar(
                  'Aktual',
                  actual.toDouble(),
                  r.qFinal.toDouble(),
                  AppColors.emasMuda,
                ),
                _bar(
                  'EOQ',
                  r.qFinal.toDouble(),
                  r.qFinal.toDouble(),
                  AppColors.emerald,
                ),
                const SizedBox(height: 8),
                const Divider(height: 20),
                const Text('SUMBER & PERIODE PARAMETER', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .8, color: AppColors.emeraldTua)),
                const SizedBox(height: 6),
                _sourceRow('Periode data', d.period),
                _sourceRow('Permintaan (D)', d.demandStatus.label),
                _sourceRow('Biaya pesan (S)', d.orderCostStatus.label),
                _sourceRow('Harga barang (C)', d.itemCostStatus.label),
                _sourceRow('Biaya simpan (i)', d.holdingRateStatus.label),
                _sourceRow('Lead time / SS / ROP', d.leadTimeDays == null ? 'Belum dikonfirmasi' : '${d.leadTimeDays} hari • layanan ${d.serviceLevel ?? '-'}%'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'ULANGI',
                  type: AppButtonType.secondary,
                  onPressed: () {
                    context.pushReplacement(
                      '/eoq/calculation',
                      extra: EoqPayload(draft: d),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'SIMPAN HASIL',
                  icon: Icons.save,
                  onPressed: () async {
                    final err = await ref
                        .read(eoqControllerProvider.notifier)
                        .saveVersion(
                      d,
                      userId: await ref.read(sessionProvider).userId,
                    );

                    if (!context.mounted) return;

                    if (err != null) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(err)));
                    } else {
                      // Provider riwayat bersifat autoDispose, tetapi layar
                      // Riwayat di tab EOQ masih hidup sehingga cache lama
                      // dipakai ulang. Wajib di-invalidate agar versi baru
                      // langsung tampil.
                      final id = d.item.id!;
                      ref.invalidate(eoqHistoryProvider(id));
                      ref.invalidate(eoqActiveResultProvider(id));
                      ref.invalidate(savedEoqDetailProvider);
                      ref.invalidate(latestEoqProvider);
                      context.pushReplacement(
                        '/eoq/history?itemId=${d.item.id}',
                      );
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                  'CARA MEMBACA HASIL',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Setiap kali memesan, belilah ${r.qFinal} ${d.item.unit}. '
                      'Dengan jumlah itu Anda memesan sekitar ${r.frequencyPerYear.toStringAsFixed(1)} kali setahun, '
                      'atau tiap ${r.intervalDays.toStringAsFixed(0)} hari. '
                      'Kapan persisnya memesan ditentukan oleh titik pemesanan ulang (ROP) di atas. '
                      'Menyimpan hasil membuat versi baru; versi lama tetap ada di Riwayat.',
                  style: const TextStyle(fontSize: 11.5, height: 1.4),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => showEoqHelp(context),
                  icon: const Icon(Icons.help_outline, size: 16),
                  label: const Text(
                    'Penjelasan lengkap tiap rumus',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Kartu "kapan pesan ulang" — revisi penguji no. 3 (Persamaan 2.5-2.6).
  Widget _reorderCard(ReorderModel r) {
    final stok = payload.draft.item.stock;
    final perlu = stok <= r.reorderPoint;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: perlu ? AppColors.terakota : AppColors.emerald,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KAPAN PESAN ULANG? — TITIK PEMESANAN (ROP)',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ROP = ${r.reorderPoint} ${payload.draft.item.unit}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'd̄ ${r.dailyMean.toStringAsFixed(2)}/hari × LT ${r.leadTimeDays} hari + SS ${r.safetyStock}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  perlu ? 'STOK $stok — PESAN SEKARANG' : 'STOK $stok — AMAN',
                  style: TextStyle(
                    color: perlu ? AppColors.terakota : AppColors.emerald,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'ROP = barang yang terjual selama menunggu kiriman (${r.leadTimeDays} hari) + stok pengaman ${r.safetyStock} ${payload.draft.item.unit} '
                '(layanan ${r.serviceLevel}%). Saat stok menyentuh ROP, pesan ${payload.result?.qFinal ?? '-'} ${payload.draft.item.unit}.',
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _sourceRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [Expanded(child: Text(label, style: const TextStyle(fontSize: 11))), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emeraldTua))) ]),
  );

  Widget _metric(String label, String value, {String? caption}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.emeraldTua,
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(
                caption,
                style: const TextStyle(fontSize: 9.5, color: AppColors.tinta),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar(String label, double value, double max, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(label, style: const TextStyle(fontSize: 11)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: max <= 0
                    ? 0.0
                    : (value / max).clamp(0.0, 1.0).toDouble(),
                minHeight: 14,
                backgroundColor: AppColors.pasir,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 30,
            child: Text(
              value == 0 ? '-' : '${value.round()}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
