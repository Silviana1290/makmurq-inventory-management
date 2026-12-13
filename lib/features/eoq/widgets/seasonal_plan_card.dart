import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../services/seasonal_excel_export.dart';
import '../services/seasonal_plan_service.dart';

/// Kartu "Rencana Bulanan Musiman" + tombol unduh Excel.
///
/// Dipakai bersama oleh layar Hasil (versi baru) dan layar Hasil Tersimpan
/// (versi lama) agar tampilan dan angkanya selalu sama.
class SeasonalPlanCard extends StatelessWidget {
  const SeasonalPlanCard({
    super.key,
    required this.plan,
    required this.itemCode,
    required this.itemName,
    required this.unit,
    required this.period,
  });

  final SeasonalPlan? plan;
  final String itemCode;
  final String itemName;
  final String unit;
  final String period;

  @override
  Widget build(BuildContext context) {
    final plan = this.plan;
    final box = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    );
    if (plan == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: box,
        child: const Text(
          'Rencana bulanan musiman belum bisa dibuat: belum ada penjualan '
              'bulanan tercatat. Catat penjualan agar bulan ramai terdeteksi.',
          style: TextStyle(fontSize: 11.5),
        ),
      );
    }
    String f(double v) => v.toStringAsFixed(1);
    const head = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700);
    const cell = TextStyle(fontSize: 10.5);
    final peakNames = plan.peaks.map((m) => m.label).join(', ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: box,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rencana Bulanan Musiman',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Prediksi bulan = (D ÷ 12) × indeks musiman; '
                'pesanan mengikuti kebutuhan kumulatif, Q = ${plan.q} $unit '
                '(total ${plan.totalOrders}× setahun). "Jika merata" = stok bila '
                'barang datang rata D/12 per bulan; merah = kurang.',
            style: const TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 30,
              dataRowMinHeight: 26,
              dataRowMaxHeight: 30,
              columnSpacing: 14,
              horizontalMargin: 4,
              columns: const [
                DataColumn(label: Text('Bulan', style: head)),
                DataColumn(label: Text('Histori', style: head), numeric: true),
                DataColumn(label: Text('Indeks', style: head), numeric: true),
                DataColumn(label: Text('Prediksi', style: head), numeric: true),
                DataColumn(label: Text('Pesan', style: head), numeric: true),
                DataColumn(label: Text('Stok akhir', style: head), numeric: true),
                DataColumn(label: Text('Jika merata', style: head), numeric: true),
              ],
              rows: [
                for (final m in plan.months)
                  DataRow(
                    color: m.isPeak
                        ? WidgetStatePropertyAll(
                      AppColors.emasMuda.withValues(alpha: 0.35),
                    )
                        : null,
                    cells: [
                      DataCell(Text(m.isPeak ? '${m.label} ▲' : m.label, style: cell)),
                      DataCell(Text(m.history == null ? '-' : f(m.history!), style: cell)),
                      DataCell(Text(m.index.toStringAsFixed(2), style: cell)),
                      DataCell(Text(f(m.forecast), style: cell)),
                      DataCell(Text('${m.orders}×', style: cell)),
                      DataCell(Text(f(m.endStock), style: cell)),
                      DataCell(Text(
                        f(m.flatEndStock),
                        style: m.flatEndStock < 0
                            ? cell.copyWith(color: Colors.red.shade700)
                            : cell,
                      )),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Σ prediksi 12 bulan = ${f(plan.totalForecast)} $unit '
                '(D = ${f(plan.annualDemand)}) → '
                '${plan.annualCovered ? 'D tahunan sudah mencakup bulan ramai.' : 'periksa kembali D.'}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          if (peakNames.isNotEmpty)
            Text(
              'Bulan ramai (indeks ≥ ${SeasonalPlanService.peakThreshold.toStringAsFixed(2)}): '
                  '$peakNames. Pada bulan ini pesan lebih sering '
                  '(lihat kolom Pesan), bukan menambah Q.',
              style: const TextStyle(fontSize: 11),
            ),
          if (plan.flatShortMonths.isNotEmpty)
            Text(
              'Tanpa penyesuaian musim, kurang pada: '
                  '${plan.flatShortMonths.map((m) => m.label).join(', ')}.',
              style: TextStyle(fontSize: 11, color: Colors.red.shade700),
            ),
          Text(
            plan.allMonthsCovered
                ? 'Pasokan kumulatif selalu ≥ kebutuhan kumulatif: setiap bulan tercover.'
                : 'Ada bulan yang belum tercover; tambah frekuensi pesan pada bulan tersebut.',
            style: const TextStyle(fontSize: 11),
          ),
          Text(
            'Σ lonjakan di atas rata-rata = ${f(plan.totalSurplus)}; '
                'Σ kurang dari rata-rata = ${f(plan.totalDeficit)} → '
                '${plan.surplusBalanced ? 'seimbang dalam 1 tahun (tercover per tahun).' : 'tidak seimbang.'}',
            style: const TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Unduh prediksi (Excel)'),
              onPressed: () async {
                try {
                  await SeasonalExcelExport.share(
                    plan: plan,
                    itemCode: itemCode,
                    itemName: itemName,
                    unit: unit,
                    period: period,
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal membuat Excel: $e')),
                  );
                }
              },
            ),
          ),
          if (plan.preliminary)
            Text(
              'Catatan: histori baru ${plan.monthsWithData} bulan; bulan tanpa '
                  'data dianggap normal (indeks 1). Indeks lebih andal setelah 12 bulan.',
              style: const TextStyle(fontSize: 10.5, color: Colors.black54),
            ),
        ],
      ),
    );
  }
}
