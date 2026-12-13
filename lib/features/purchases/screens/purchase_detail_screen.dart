import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../../shared/enums/payment_method.dart';
import '../controllers/purchase_controller.dart';

class PurchaseDetailScreen extends ConsumerWidget {
  const PurchaseDetailScreen({super.key, required this.purchaseId});
  final int purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(purchaseDetailProvider(purchaseId));
    return async.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (full) {
        final p = full.purchase;
        final diff =
            full.details.fold<int>(0, (s, d) => s + d.lineTotal) - p.subtotal;
        return Scaffold(
          appBar: AppBar(title: Text('Detail ${p.invoiceNo}')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header audit sesuai gambar 3.12 layar 10.
              Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: AppColors.emerald,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'AUDIT TRANSAKSI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  Chip(
                    label: Text(
                      diff == 0 ? 'TERVERIFIKASI' : 'PERLU KONFIRMASI',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: diff == 0
                            ? AppColors.emeraldTua
                            : AppColors.terakota,
                      ),
                    ),
                    backgroundColor: diff == 0
                        ? AppColors.mint
                        : AppColors.pasir,
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(
                      color: diff == 0 ? AppColors.emerald : AppColors.terakota,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Struk pembelian bergerigi.
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFFFFDF4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          color: AppColors.emeraldTua,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    p.invoiceNo,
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
                                      p.paymentMethod.label.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.emeraldTua,
                                      ),
                                    ),
                                    backgroundColor:
                                        p.paymentMethod == PaymentMethod.kredit
                                        ? AppColors.emasMuda
                                        : AppColors.mint,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                              Text(
                                '${p.supplierName ?? '-'} • '
                                '${DateFormatter.dMMMyyyy(DateTime.parse(p.purchaseDate))}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: MotifKhatamPainter(
                                color: AppColors.emas.withValues(alpha: .12),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: SizedBox(
                            height: 8,
                            child: CustomPaint(
                              painter: MotifSisikPainter(
                                color: const Color(0xFFFFFDF4),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'RINCIAN BARANG (${full.details.length} baris)',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: .8,
                                color: AppColors.cokelatKurma,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...full.details.map(
                            (d) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          d.itemName,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                          ),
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
                                  Row(
                                    children: [
                                      Text(
                                        '${d.qty} ${d.unit} × ${CurrencyFormatter.rp(d.unitPrice)}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.tinta.withValues(
                                            alpha: .65,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                    ],
                                  ),
                                  const Divider(
                                    height: 12,
                                    thickness: .6,
                                    color: AppColors.pasir,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          _row('Subtotal', CurrencyFormatter.rp(p.subtotal)),
                          _row('Ongkir', CurrencyFormatter.rp(p.shippingCost)),
                          const Divider(height: 16),
                          _row(
                            'TOTAL',
                            CurrencyFormatter.rp(p.total),
                            bold: true,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: diff == 0
                                  ? AppColors.mint
                                  : AppColors.terakota.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: diff == 0
                                    ? AppColors.emerald.withValues(alpha: .35)
                                    : AppColors.terakota,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  diff == 0
                                      ? Icons.check_circle
                                      : Icons.error_outline,
                                  size: 16,
                                  color: diff == 0
                                      ? AppColors.emerald
                                      : AppColors.terakota,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    diff == 0
                                        ? 'Σ baris = subtotal dokumen '
                                              '(selisih Rp0)'
                                        : 'Selisih terdeteksi: '
                                              '${CurrencyFormatter.rp(diff)}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),
                    // Gerigi bawah struk.
                    SizedBox(
                      height: 10,
                      child: CustomPaint(
                        painter: _ZigzagPainter(
                          color: Theme.of(context).scaffoldBackgroundColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Tersimpan atomik bersama nota — ${full.movements.length} '
                  'mutasi MASUK tercatat',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Divider(color: AppColors.pasir, thickness: 1),
              // Timeline mutasi terkait: tautan ke halaman mutasi barang.
              ...full.movements.map(
                (m) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.south_west,
                    color: AppColors.emerald,
                    size: 20,
                  ),
                  title: Text(
                    '${m.itemName ?? ''} +${m.qty}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  subtitle: Text(
                    'saldo ${m.balanceBefore} → ${m.balanceAfter}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 12),
                  onTap: () => context.push('/stock?itemId=${m.itemId}'),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'KEMBALI',
                      type: AppButtonType.secondary,
                      icon: Icons.arrow_back,
                      onPressed: () => context.pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'KOREKSI',
                      type: AppButtonType.accent,
                      icon: Icons.tune,
                      onPressed: () => _showCorrectionSheet(
                        context,
                        ref,
                        p,
                        full.details.isEmpty ? null : full.details.first.itemId,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  /// KOREKSI: menuju sheet Penyesuaian Mutasi Stok (mutasi koreksi tercatat
  /// sebagai jejak audit; nota asli tidak pernah ditimpa — desain hal. 10).
  Future<void> _showCorrectionSheet(
    BuildContext context,
    WidgetRef ref,
    dynamic purchase,
    int? itemId,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.krem,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.tune, color: AppColors.emas),
                  const SizedBox(width: 8),
                  Text(
                    'Koreksi ${purchase.invoiceNo}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Nota tersimpan atomik dan riwayat versi tidak ditimpa. '
                'Untuk salah jumlah/harga, catat mutasi KOREKSI pada barang '
                'terkait melalui menu Mutasi Stok — selisih akan tercatat '
                'rapat dengan audit log.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    context.push(
                      itemId == null
                          ? '/stock?adjust=1'
                          : '/stock?itemId=$itemId&adjust=1',
                    );
                  },
                  icon: const Icon(Icons.swap_vert),
                  label: const Text('BUKA MUTASI STOK'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String k, String v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          k,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: bold ? 14 : 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}

/// Gerigi bawah struk pembelian (gambar 3.12 layar 10).
/// Menggambar segitida-segitiga warna latar layar di tepi atas kanvas,
/// seolah kertas struk robek bergerigi.
class _ZigzagPainter extends CustomPainter {
  _ZigzagPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const tooth = 10.0;
    final path = Path();
    path.moveTo(0, 0);
    for (double x = 0; x < size.width; x += tooth) {
      path.lineTo(x + tooth / 2, size.height);
      path.lineTo(x + tooth, 0);
    }
    path.lineTo(size.width, 0);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ZigzagPainter oldDelegate) =>
      oldDelegate.color != color;
}
