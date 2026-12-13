import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../items/widgets/item_mini_card.dart';
import '../../../data/repositories/report_repository.dart';
import '../../sales/controllers/sale_controller.dart';
import '../../users/controllers/user_controller.dart';
import '../controllers/dashboard_controller.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dashboardProvider);
    final role = ref.watch(sessionRoleProvider);
    final isOwner = role.value == 'pemilik';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isOwner ? 'Halo, Pemilik' : 'Halo, Pegawai'),
            const Text(
              'Sistem Persediaan • EOQ',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                letterSpacing: .8,
                color: AppColors.emasMuda,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Mutasi Stok',
            icon: const Icon(Icons.swap_vert),
            onPressed: () => context.push('/stock'),
          ),
          IconButton(
            tooltip: 'Pengaturan & Keamanan',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) => RefreshIndicator(
          color: AppColors.emerald,
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                children: [
                  Row(children: [const Expanded(child: Text('Ringkasan stok', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.emas))), Text(s.lastStockAddedAt == null ? 'Belum ada stok masuk' : 'Stok terakhir • ${DateFormatter.ddMMyyyy(DateTime.parse(s.lastStockAddedAt!))}', style: const TextStyle(fontSize: 10, color: AppColors.tinta))]),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cardWidth = (constraints.maxWidth - 12) / 2;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: _statCard(
                              bg: AppColors.emerald,
                              fg: Colors.white,
                              title: 'TOTAL STOK',
                              value: '${s.totalStock}',
                              subtitle: '${s.itemCount} jenis barang aktif',
                              pattern: true,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _statCard(
                              bg: AppColors.emasMuda,
                              fg: AppColors.emeraldTua,
                              title: 'PERLU PERHATIAN',
                              value: '${s.lowStockCount}',
                              subtitle: 'barang cakupan pendek / stok menipis',
                              pattern: false,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _quickStats(s),
                  const SizedBox(height: 16),
                  _moduleGrid(isOwner: isOwner),
                  const SizedBox(height: 14),
                  _latestEoq(context, ref),
                  const SizedBox(height: 14),
                  const Text(
                    'Barang perlu perhatian',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (s.lowStockItems.isEmpty)
                    const Text(
                      'Semua stok aman 👍',
                      style: TextStyle(fontSize: 12),
                    )
                  else
                    ...s.lowStockItems.map((it) => ItemMiniCard(data: it)),
                  if (s.reorderAlerts.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.terakota.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SUDAH MENCAPAI TITIK PESAN ULANG (ROP)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.terakota,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...s.reorderAlerts.map(
                            (it) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.notifications_active,
                                    size: 16,
                                    color: AppColors.terakota,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${it['name']} — stok ${it['stock']} ${it['unit']} ≤ ROP ${it['reorder_point']}. '
                                      'Pesan ulang ${it['q_final']} ${it['unit']}.',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Text(
                    'Nilai pembelian per nota',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _MiniBarChart(data: s.purchasePerNote),
                  _coverageSection(s),
                  const SizedBox(height: 20),
                  _todaySales(context, ref),
                  const SizedBox(height: 20),
                  const Text(
                    'Transaksi terbaru',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ...s.recentPurchases.map(
                    (t) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(
                        Icons.receipt_long,
                        color: AppColors.emerald,
                      ),
                      title: Text(
                        '${t['invoice_no']} • ${DateFormatter.ddMMyyyy(DateTime.parse(t['purchase_date'] as String))}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      trailing: Text(
                        CurrencyFormatter.rp(t['total'] as int),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      onTap: () => context.push('/purchases'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Desain antarmuka berwarna, hal. 2: daftar cakupan stok.
  /// Kartu penjualan hari ini (mutasi KELUAR dari transaksi penjualan).
  Widget _todaySales(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todaySalesProvider);
    return today.when(
      loading: () => const SizedBox(height: 74),
      error: (_, _) => const SizedBox.shrink(),
      data: (t) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push('/sales'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.emerald.withValues(alpha: .25)),
          ),
          child: Row(
            children: [
              const Icon(Icons.point_of_sale, color: AppColors.emerald),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PENJUALAN HARI INI',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.rp(t.revenue),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emeraldTua,
                      ),
                    ),
                    Text(
                      '${t.count} transaksi • ${t.qty} barang keluar • '
                      'laba ${CurrencyFormatter.compact(t.profit)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  /// '-' = belum dapat dihitung (belum ada hasil EOQ aktif / d̄ belum ada).
  Widget _coverageSection(DashboardSummary s) {
    final rows = s.stockCoverage;
    String fmt(num? v) => v == null ? '—' : '${v.toStringAsFixed(0)} hari';
    Color bar(num? v) {
      if (v == null) return AppColors.pasir;
      if (v < 7) return AppColors.terakota;
      if (v < 14) return AppColors.emas;
      return AppColors.emerald;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text(
          'Cakupan stok',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 4),
        const Text(
          'Estimasi hari saldo bertahan pada laju pemakaian hasil EOQ aktif',
          style: TextStyle(fontSize: 10.5),
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const Text('Belum ada barang aktif.', style: TextStyle(fontSize: 12))
        else
          ...rows.map((r) {
            final days = r['coverage_days'] as num?;
            final stock = (r['stock'] as num?)?.toInt() ?? 0;
            final unit = r['unit'] as String? ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 480;
                  return Row(
                    children: [
                      SizedBox(
                        width: compact ? 92 : 140,
                        child: Text(
                          r['name'] as String? ?? '',
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: days == null
                                ? 0.0
                                : (days / 30).clamp(0.0, 1.0).toDouble(),
                            minHeight: 7,
                            color: bar(days),
                            backgroundColor: AppColors.pasir,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: compact ? 76 : 100,
                        child: Text(
                          '${fmt(days)} • $stock $unit',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 10,
                            color: days == null
                                ? AppColors.tinta.withValues(alpha: .55)
                                : AppColors.tinta,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          }),
      ],
    );
  }

  /// Peta navigasi Gambar A.2 — setiap modul diberi warna sendiri agar
  /// mudah dikenali; Pengaturan tetap dapat dibuka dari roda gigi.
  /// Modul "Akun Pegawai" hanya untuk pemilik; tile EOQ mengarah ke
  /// riwayat (baca-saja) bagi pegawai.
  Widget _moduleGrid({bool isOwner = true}) {
    final modules = [
      const _ModuleSpec('Penjualan', Icons.point_of_sale, AppColors.hijauSegar, '/sales', false),
      const _ModuleSpec('Pemasok', Icons.local_shipping_outlined, AppColors.biruAir, '/suppliers', false),
      const _ModuleSpec('Mutasi Stok', Icons.swap_vert, AppColors.terakota, '/stock', false),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'MENU MODUL',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: AppColors.emeraldTua,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            final perRow = c.maxWidth >= 620 ? 3 : 3;
            final width = (c.maxWidth - (perRow - 1) * 10) / perRow;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final m in modules)
                  SizedBox(
                    width: width,
                    child: _ModuleTile(
                      spec: m,
                      onTap: () =>
                          m.tab ? context.go(m.route) : context.push(m.route),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _latestEoq(BuildContext context, WidgetRef ref) {
    final latest = ref.watch(latestEoqProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Riwayat EOQ terakhir',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.emeraldTua,
          ),
        ),
        const SizedBox(height: 7),
        latest.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (_, _) => const Text(
            'Riwayat EOQ belum dapat dimuat.',
            style: TextStyle(fontSize: 11),
          ),
          data: (rows) {
            if (rows.isEmpty) {
              return const Text(
                'Belum ada hasil EOQ tersimpan.',
                style: TextStyle(fontSize: 11),
              );
            }
            return Column(
              children: rows.map((r) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    leading: const Icon(
                      Icons.calculate_outlined,
                      color: AppColors.emerald,
                    ),
                    title: Text(
                      r['item'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Versi ${r['version']} • ${r['savedAt'].toString().substring(0, 10)}',
                      style: const TextStyle(fontSize: 10),
                    ),
                    trailing: Text(
                      'Q ${r['q']} ${r['unit']}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.emerald,
                      ),
                    ),
                    onTap: () => context.push(
                      '/eoq/history?itemId=${r['itemId']}',
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _quickStats(DashboardSummary s) {
    Widget tile(String value, String label, IconData icon) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.emas.withValues(alpha: .25)),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: AppColors.emerald),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.emeraldTua,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: AppColors.tinta),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.55,
      children: [
        tile('${s.itemCount}', 'Barang', Icons.inventory_2_outlined),
        tile('${s.supplierCount}', 'Pemasok', Icons.local_shipping_outlined),
        tile('${s.purchaseCount}', 'Pembelian', Icons.receipt_long),
        tile('${s.saleCount}', 'Penjualan', Icons.point_of_sale),
      ],
    );
  }

  Widget _statCard({
    required Color bg,
    required Color fg,
    required String title,
    required String value,
    required String subtitle,
    required bool pattern,
  }) {
    return Container(
      height: 104,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: pattern
            ? const LinearGradient(
                colors: [
                  AppColors.emeraldTua,
                  AppColors.emerald,
                  AppColors.hijauSegar,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : LinearGradient(
                colors: [const Color(0xFFFFF3D2), bg],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: pattern
              ? AppColors.emas.withValues(alpha: .75)
              : AppColors.emas.withValues(alpha: .35),
        ),
        boxShadow: [
          BoxShadow(
            color: (pattern ? AppColors.emerald : AppColors.emas).withValues(
              alpha: .13,
            ),
            blurRadius: 15,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (pattern)
            Positioned.fill(
              child: CustomPaint(
                painter: MotifKhatamPainter(
                  color: AppColors.emas.withValues(alpha: .14),
                ),
              ),
            ),
          Positioned(
            right: -8,
            top: -18,
            child: Icon(
              pattern ? Icons.auto_awesome : Icons.warning_amber_rounded,
              size: 58,
              color: fg.withValues(alpha: .09),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: pattern
                          ? AppColors.emasMuda
                          : AppColors.cokelatKurma,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: fg.withValues(alpha: .9),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                value,
                style: TextStyle(
                  fontSize: 29,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              )),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: fg.withValues(alpha: .78),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModuleSpec {
  const _ModuleSpec(this.label, this.icon, this.color, this.route, this.tab);
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  final bool tab;
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.spec, required this.onTap});

  final _ModuleSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: spec.color.withValues(alpha: .35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: BoxDecoration(
                  color: spec.color.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(spec.icon, color: spec.color, size: 19),
              ),
              const SizedBox(height: 7),
              Text(
                spec.label.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .6,
                  color: AppColors.emeraldTua,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 3,
                width: 20,
                decoration: BoxDecoration(
                  color: spec.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBarChart extends StatelessWidget {
  const _MiniBarChart({required this.data});
  final List<Map<String, Object?>> data;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        child: const Text(
          'Belum ada pembelian',
          style: TextStyle(fontSize: 12),
        ),
      );
    }
    final maxTotal = data.fold<int>(
      0,
      (m, r) => (r['total'] as int) > m ? r['total'] as int : m,
    );
    // Tiga gaya batang sesuai panduan gaya (gambar A.1): solid emerald,
    // kisi berlian emas, titik bintang di atas emerald tua.
    final colors = [
      AppColors.emerald,
      AppColors.emasMuda,
      AppColors.emeraldTua,
    ];
    return Container(
      height: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          for (var i = 0; i < data.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    CurrencyFormatter.compact(data[i]['total'] as int),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height:
                        80 *
                        ((data[i]['total'] as int) /
                            (maxTotal == 0 ? 1 : maxTotal)),
                    width: 26,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                      child: Container(
                        color: colors[(i % 3)],
                        child: i % 3 == 1
                            ? CustomPaint(
                                painter: MotifKisiBerlianPainter(
                                  step: 6,
                                  color: AppColors.emas.withValues(alpha: .55),
                                ),
                                child: const SizedBox.expand(),
                              )
                            : i % 3 == 2
                            ? CustomPaint(
                                painter: MotifTitikBintangPainter(
                                  step: 7,
                                  color: AppColors.emasMuda,
                                ),
                                child: const SizedBox.expand(),
                              )
                            : const SizedBox.expand(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (data[i]['invoice_no'] as String).replaceAll('NOTA-', ''),
                    style: const TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
