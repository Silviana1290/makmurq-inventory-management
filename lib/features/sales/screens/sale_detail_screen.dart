import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/movement_type.dart';
import '../../../shared/enums/payment_method.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../items/controllers/item_controller.dart';
import '../controllers/sale_controller.dart';

class SaleDetailScreen extends ConsumerWidget {
  const SaleDetailScreen({super.key, required this.saleId});
  final int saleId;

  Future<void> _cancel(BuildContext context, WidgetRef ref, String no) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan penjualan?', style: TextStyle(fontSize: 16)),
        content: Text(
          '$no akan ditandai BATAL dan seluruh barangnya dikembalikan ke '
          'stok. Tindakan ini tidak dapat diulang.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('TIDAK'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.terakota),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('YA, BATALKAN'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final uid = await ref.read(sessionProvider).userId;
      await ref.read(saleRepositoryProvider).cancel(saleId, userId: uid);
      ref.invalidate(saleDetailProvider(saleId));
      ref.invalidate(saleListProvider);
      ref.invalidate(todaySalesProvider);
      ref.invalidate(itemListProvider);
      ref.invalidate(dashboardProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Penjualan dibatalkan. Stok dikembalikan.')),
      );
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.terakota),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(saleDetailProvider(saleId));
    return async.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('$e')),
      ),
      data: (full) {
        final s = full.sale;
        final cost = full.details.fold<int>(
          0,
          (a, d) => a + d.qty * d.costPrice,
        );
        return Scaffold(
          appBar: AppBar(title: Text('Detail ${s.invoiceNo}')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.emeraldTua,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          s.invoiceNo,
                          style: const TextStyle(
                            color: AppColors.emasMuda,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            letterSpacing: 1,
                          ),
                        ),
                        const Spacer(),
                        Chip(
                          label: Text(
                            s.isCancelled ? 'BATAL' : s.paymentMethod.label,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColors.emeraldTua,
                            ),
                          ),
                          backgroundColor: s.isCancelled
                              ? AppColors.terakota.withValues(alpha: .25)
                              : (s.paymentMethod == PaymentMethod.kredit
                                    ? AppColors.emasMuda
                                    : AppColors.mint),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    Text(
                      '${s.customerName ?? 'Pelanggan umum'} • '
                      '${DateFormatter.dMMMyyyy(DateTime.parse(s.saleDate))}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    if (s.note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          s.note!,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.pasir),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RINCIAN BARANG (${full.details.length} baris)',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .8,
                        color: AppColors.cokelatKurma,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final d in full.details)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d.itemName,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                  Text(
                                    '${d.qty} ${d.unit} × '
                                    '${CurrencyFormatter.rp(d.unitPrice)}',
                                    style: const TextStyle(fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              CurrencyFormatter.rp(d.lineTotal),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(),
                    _row('Subtotal', CurrencyFormatter.rp(s.subtotal)),
                    _row('Diskon', '- ${CurrencyFormatter.rp(s.discount)}'),
                    _row('TOTAL', CurrencyFormatter.rp(s.total), bold: true),
                    const SizedBox(height: 6),
                    _row('Harga pokok', CurrencyFormatter.rp(cost)),
                    _row(
                      'Laba kotor',
                      CurrencyFormatter.rp(s.total - cost),
                      color: AppColors.emerald,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'MUTASI STOK TERKAIT',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              for (final m in full.movements)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    m.type == MovementType.keluar
                        ? Icons.north_east
                        : Icons.tune,
                    color: m.type == MovementType.keluar
                        ? AppColors.terakota
                        : AppColors.emas,
                    size: 18,
                  ),
                  title: Text(
                    '${m.type.label} • ${m.itemName ?? ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  subtitle: Text(
                    m.note ?? '-',
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  trailing: Text(
                    '${m.qty >= 0 ? '+' : ''}${m.qty}  (saldo ${m.balanceAfter})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (!s.isCancelled)
                OutlinedButton.icon(
                  onPressed: () => _cancel(context, ref, s.invoiceNo),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.terakota,
                    side: const BorderSide(color: AppColors.terakota),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.undo),
                  label: const Text('BATALKAN PENJUALAN'),
                ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null)),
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
}
