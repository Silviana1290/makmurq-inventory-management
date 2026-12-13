import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../../data/models/sale_model.dart';
import '../../../shared/enums/payment_method.dart';
import '../controllers/sale_controller.dart';

/// Daftar penjualan. Setiap penjualan otomatis menjadi mutasi KELUAR.
class SaleListScreen extends ConsumerWidget {
  const SaleListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(saleListProvider);
    final (from, to) = ref.watch(saleRangeProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Penjualan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Mutasi Stok',
            onPressed: () => context.push('/stock'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.emas,
        icon: const Icon(Icons.point_of_sale, color: Colors.white),
        label: const Text(
          'Catat Penjualan',
          style: TextStyle(color: Colors.white),
        ),
        onPressed: () async {
          await context.push('/sales/form');
          ref.invalidate(saleListProvider);
        },
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          final active = list.where((s) => !s.isCancelled).toList();
          final omzet = active.fold<int>(0, (s, e) => s + e.total);
          final laba = active.fold<int>(0, (s, e) => s + e.profit);
          final kredit = active
              .where((s) => s.paymentMethod == PaymentMethod.kredit)
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              _rangeFilter(ref, context, from, to),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.point_of_sale,
                    title: 'Belum ada penjualan pada periode ini',
                    subtitle:
                        'Tekan "Catat Penjualan". Stok berkurang otomatis dan '
                        'tercatat sebagai mutasi KELUAR.',
                  ),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.emeraldTua, AppColors.emerald],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.emas.withValues(alpha: .5),
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: MotifKhatamPainter(
                            color: AppColors.emas.withValues(alpha: .13),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _stat('${active.length}', 'TRANSAKSI'),
                          _stat(CurrencyFormatter.compact(omzet), 'OMZET'),
                          _stat(CurrencyFormatter.compact(laba), 'LABA'),
                          _stat('$kredit', 'KREDIT'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...list.map((s) => _SaleCard(sale: s)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _rangeFilter(
    WidgetRef ref,
    BuildContext context,
    DateTime? from,
    DateTime? to,
  ) {
    String fmt(DateTime? d) => d == null ? '—' : DateFormatter.ddMMyyyy(d);

    Future<void> pick({required bool isFrom}) async {
      final cur = ref.read(saleRangeProvider);
      final d = await showDatePicker(
        context: context,
        initialDate: (isFrom ? cur.$1 : cur.$2) ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        helpText: isFrom ? 'Dari tanggal' : 'Sampai tanggal',
      );
      if (d == null) return;
      ref.read(saleRangeProvider.notifier).state = isFrom
          ? (d, cur.$2)
          : (cur.$1 ?? DateTime(2020), d);
    }

    bool isPreset(int days) {
      if (from == null || to == null) return false;
      final n = DateTime.now();
      final start = DateTime(n.year, n.month, n.day - days);
      return from.year == start.year &&
          from.month == start.month &&
          from.day == start.day &&
          to.year == n.year &&
          to.month == n.month &&
          to.day == n.day;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.pasir,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.date_range, size: 16, color: AppColors.emerald),
          InkWell(
            onTap: () => pick(isFrom: true),
            child: Text(
              'Dari ${from == null ? '30 hari lalu' : fmt(from)}',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
          const Text('→', style: TextStyle(fontSize: 11.5)),
          InkWell(
            onTap: () => pick(isFrom: false),
            child: Text(
              'Sampai ${to == null ? 'hari ini' : fmt(to)}',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
          for (final preset in const [0, 7, 30, 90])
            ChoiceChip(
              label: Text(preset == 0 ? 'Hari ini' : '$preset hari'),
              labelStyle: const TextStyle(fontSize: 10),
              visualDensity: VisualDensity.compact,
              selected:
                  (from == null && to == null && preset == 30) ||
                  isPreset(preset),
              selectedColor: AppColors.emerald,
              onSelected: (_) => ref.read(saleRangeProvider.notifier).state = (
                DateTime.now().subtract(Duration(days: preset)),
                DateTime.now(),
              ),
            ),
          TextButton(
            onPressed: () => ref.read(saleRangeProvider.notifier).state = (
              DateTime(2020),
              null,
            ),
            child: const Text('Semua', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _stat(String v, String l) => Column(
    children: [
      Text(
        v,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      Text(
        l,
        style: const TextStyle(
          fontSize: 9,
          letterSpacing: 1,
          color: Colors.white70,
        ),
      ),
    ],
  );
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({required this.sale});
  final SaleModel sale;

  @override
  Widget build(BuildContext context) {
    final s = sale;
    final batal = s.isCancelled;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => context.push('/sales/detail/${s.id}'),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: batal ? AppColors.tinta.withValues(alpha: .5) : AppColors.terakota,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                s.invoiceNo.replaceAll('JUAL-', 'JUAL '),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              DateFormatter.ddMMyyyy(DateTime.parse(s.saleDate)),
              style: const TextStyle(fontSize: 12),
            ),
            const Spacer(),
            Chip(
              label: Text(
                batal ? 'BATAL' : s.paymentMethod.label,
                style: const TextStyle(fontSize: 9),
              ),
              backgroundColor: batal
                  ? AppColors.pasir
                  : (s.paymentMethod == PaymentMethod.kredit
                        ? AppColors.emasMuda
                        : AppColors.mint),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        subtitle: Text(
          '${s.customerName ?? 'Pelanggan umum'} • '
          '${s.lineCount} baris'
          '${batal ? '' : ' • laba ${CurrencyFormatter.compact(s.profit)}'}',
          style: const TextStyle(fontSize: 11),
        ),
        trailing: Text(
          CurrencyFormatter.rp(s.total),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            decoration: batal ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}
