import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../../shared/enums/payment_method.dart';
import '../controllers/purchase_controller.dart';

class PurchaseListScreen extends ConsumerWidget {
  const PurchaseListScreen({super.key});

  Future<DateTime?> _pickDate(
    BuildContext context, {
    required DateTime initial,
    required String label,
  }) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: label,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(purchaseListProvider);
    final (from, to) = ref.watch(purchaseRangeProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Pembelian'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Mutasi Stok',
            onPressed: () => context.push('/stock'),
          ),
          IconButton(
            icon: const Icon(Icons.people_alt_outlined),
            tooltip: 'Kelola pemasok',
            onPressed: () => context.push('/suppliers'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Pengaturan',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.emas,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () async {
          await context.push('/purchases/form');
          ref.invalidate(purchaseListProvider);
        },
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Column(
              children: [
                _rangeFilter(context, ref, from, to),
                const Expanded(
                  child: EmptyState(
                    icon: Icons.receipt_long,
                    title: 'Belum ada nota pada periode ini',
                    subtitle: 'Tekan + untuk mencatat nota pertama (stok akan bertambah otomatis).',
                  ),
                ),
              ],
            );
          }
          final totalAll = list.fold<int>(0, (s, p) => s + p.total);
          final totalLines = list.fold<int>(0, (s, p) => s + p.lineCount);
          final kreditCount = list
              .where((p) => p.paymentMethod == PaymentMethod.kredit)
              .length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _rangeFilter(context, ref, from, to),
              const SizedBox(height: 12),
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
                        _stat('${list.length}', 'NOTA'),
                        _stat('$totalLines', 'BARIS'),
                        _stat(CurrencyFormatter.compact(totalAll), 'NILAI'),
                        _stat('$kreditCount', 'KREDIT'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...list.map(
                (p) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => context.push('/purchases/detail/${p.id}'),
                    title: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emerald,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            p.invoiceNo.replaceAll('NOTA-', 'NOTA '),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DateFormatter.ddMMyyyy(
                            DateTime.parse(p.purchaseDate),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                        const Spacer(),
                        Chip(
                          label: Text(
                            p.paymentMethod.label,
                            style: const TextStyle(fontSize: 9),
                          ),
                          backgroundColor:
                              p.paymentMethod == PaymentMethod.kredit
                              ? AppColors.emasMuda
                              : AppColors.mint,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    subtitle: Text(
                      '${p.supplierName ?? '-'} • ${p.lineCount} baris • '
                      'subtotal ${CurrencyFormatter.compact(p.subtotal)} + ongkir ${CurrencyFormatter.compact(p.shippingCost)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Text(
                      CurrencyFormatter.rp(p.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Filter rentang tanggal; tombol Semua menghapus batas tanggal dan menampilkan seluruh nota.
  Widget _rangeFilter(
    BuildContext context,
    WidgetRef ref,
    DateTime? from,
    DateTime? to,
  ) {
    String fmt(DateTime? d) {
      if (d == null) return '—';
      final dd = d.day.toString().padLeft(2, '0');
      final mm = d.month.toString().padLeft(2, '0');
      return '$dd/$mm/${d.year}';
    }

    Future<void> set({bool isFrom = true}) async {
      final current = ref.read(purchaseRangeProvider);
      final d = await _pickDate(
        context,
        initial: (isFrom ? current.$1 : current.$2) ?? DateTime.now(),
        label: isFrom ? 'Dari tanggal' : 'Sampai tanggal',
      );
      if (d == null) return;
      if (isFrom) {
        final validTo = current.$2 != null && current.$2!.isBefore(d)
            ? d
            : current.$2;
        ref.read(purchaseRangeProvider.notifier).state = (d, validTo);
      } else {
        final validFrom = current.$1 != null && current.$1!.isAfter(d)
            ? d
            : (current.$1 ?? DateTime(2020));
        ref.read(purchaseRangeProvider.notifier).state = (validFrom, d);
      }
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
            onTap: () => set(isFrom: true),
            child: Text(
              'Dari ${fmt(from)}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Text('→', style: TextStyle(fontSize: 11.5)),
          InkWell(
            onTap: () => set(isFrom: false),
            child: Text(
              'Sampai ${fmt(to)}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          for (final preset in const [7, 30, 90])
            ChoiceChip(
              label: Text('$preset hari'),
              labelStyle: const TextStyle(fontSize: 10),
              visualDensity: VisualDensity.compact,
              selected: from != null && to != null && DateTime.now().difference(from).inDays >= preset - 1 && DateTime.now().difference(from).inDays <= preset + 1,
              selectedColor: AppColors.emerald,
              onSelected: (_) =>
                  ref.read(purchaseRangeProvider.notifier).state = (
                    DateTime.now().subtract(Duration(days: preset - 1)),
                    DateTime.now(),
                  ),
            ),
          TextButton(
            onPressed: () =>
                ref.read(purchaseRangeProvider.notifier).state = (null, null),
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
          fontSize: 18,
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
