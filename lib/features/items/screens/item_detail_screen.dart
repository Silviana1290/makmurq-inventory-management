import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motif_decor.dart';
import '../../../data/models/item_model.dart';
import '../../../shared/enums/data_status.dart';
import '../../../shared/enums/movement_type.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../../eoq/controllers/eoq_controller.dart';
import '../../stock/controllers/stock_controller.dart';
import '../controllers/item_controller.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.itemId});

  final int itemId;

  Future<void> _confirmToggle(
    BuildContext context,
    WidgetRef ref,
    ItemModel item,
    int itemId,
  ) async {
    final activating = !item.isActive;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          activating ? 'Aktifkan kembali barang?' : 'Hapus barang?',
          style: const TextStyle(fontSize: 16),
        ),
        content: Text(
          activating
              ? 'Barang "${item.name}" akan muncul kembali saat mencatat '
                    'pembelian dan penjualan.'
              : 'Barang "${item.name}" disembunyikan dari transaksi baru. '
                    'Riwayat pembelian, penjualan, mutasi, dan EOQ tetap '
                    'tersimpan — bisa diaktifkan kembali kapan saja.',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: activating
                  ? AppColors.emerald
                  : AppColors.terakota,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(activating ? 'Aktifkan' : 'Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(itemListProvider.notifier).toggleActive(item);
    if (context.mounted) {
      ref.invalidate(itemByIdProvider(itemId));
      ref.invalidate(itemListProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            activating
                ? 'Barang "${item.name}" aktif kembali.'
                : 'Barang "${item.name}" dinonaktifkan. Riwayat tetap '
                      'tersimpan dan bisa dipulihkan kapan saja.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemAsync = ref.watch(itemByIdProvider(itemId));

    return itemAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (error, stackTrace) => Scaffold(
        appBar: AppBar(title: const Text('Detail Barang')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Gagal memuat barang: $error'),
          ),
        ),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Barang')),
            body: const Center(child: Text('Barang tidak ditemukan')),
          );
        }

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Detail Barang'),
              actions: [
                IconButton(
                  tooltip: 'Edit barang',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    await context.push('/items/form?itemId=$itemId');

                    if (context.mounted) {
                      ref.invalidate(itemByIdProvider(itemId));
                    }
                  },
                ),
                // HAPUS = nonaktifkan (soft delete): riwayat pembelian,
                // penjualan, mutasi, dan hasil EOQ tetap tersimpan utuh;
                // barang hanya hilang dari pilihan transaksi. Bisa
                // diaktifkan kembali kapan saja.
                IconButton(
                  tooltip: item.isActive
                      ? 'Hapus (nonaktifkan) barang'
                      : 'Aktifkan kembali barang',
                  icon: Icon(
                    item.isActive
                        ? Icons.delete_outline
                        : Icons.restore_from_trash_outlined,
                  ),
                  onPressed: () => _confirmToggle(
                    context,
                    ref,
                    item,
                    itemId,
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldTua,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.emas, width: 1.2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: MotifKhatamPainter(
                            color: AppColors.emas.withValues(alpha: .12),
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.emas,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.code,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                item.isActive ? 'AKTIF' : 'NONAKTIF',
                                style: const TextStyle(
                                  color: AppColors.emasMuda,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                '${item.stock}',
                                style: const TextStyle(
                                  color: AppColors.emasMuda,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                item.unit,
                                style: const TextStyle(color: Colors.white70),
                              ),
                              const Spacer(),
                              Flexible(
                                child: Text(
                                  '${CurrencyFormatter.rp(item.purchasePrice)} /${item.unit}',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (item.isLowStock) ...[
                            const SizedBox(height: 8),
                            const Align(
                              alignment: Alignment.centerRight,
                              child: DataStatusChip(
                                status: DataStatus.perluKonfirmasi,
                                small: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppColors.pasir,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const TabBar(
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: AppColors.emerald,
                      borderRadius: BorderRadius.all(Radius.circular(27)),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: AppColors.tinta,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    tabs: [
                      Tab(text: 'Mutasi'),
                      Tab(text: 'EOQ'),
                      Tab(text: 'Info'),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _MovementsTab(itemId: itemId),
                      _EoqTab(itemId: itemId),
                      _InfoTab(itemId: itemId),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MovementsTab extends ConsumerWidget {
  const _MovementsTab({required this.itemId});

  final int itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movements = ref.watch(stockMovementsProvider((itemId, 'semua')));

    return movements.when(
      loading: () => const LoadingView(),
      error: (error, stackTrace) =>
          Center(child: Text('Gagal memuat mutasi: $error')),
      data: (list) {
        if (list.isEmpty) {
          return const Center(child: Text('Belum ada riwayat mutasi stok.'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (context, index) {
            final movement = list[index];
            final isIncoming = movement.type == MovementType.masuk;
            final isOutgoing = movement.type == MovementType.keluar;

            final color = isIncoming
                ? AppColors.emerald
                : isOutgoing
                ? AppColors.terakota
                : AppColors.emas;

            final icon = isIncoming
                ? Icons.south_west
                : isOutgoing
                ? Icons.north_east
                : Icons.sync_alt;

            final signedQty = movement.qty > 0
                ? '+${movement.qty}'
                : '${movement.qty}';

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                onTap: movement.refId == null
                    ? null
                    : movement.refType == 'pembelian'
                        ? () => context.push('/purchases/detail/${movement.refId}')
                        : movement.refType == 'penjualan'
                            ? () => context.push('/sales/detail/${movement.refId}')
                            : null,
                leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Icon(icon, color: color),
                ),
                title: Text(
                  '${movement.type.label} $signedQty',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${movement.note ?? '-'} • Saldo ${movement.balanceAfter}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Text(
                  movement.occurredAt.length >= 10
                      ? movement.occurredAt.substring(0, 10)
                      : movement.occurredAt,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _EoqTab extends ConsumerWidget {
  const _EoqTab({required this.itemId});

  final int itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(eoqActiveResultProvider(itemId));

    return result.when(
      loading: () => const LoadingView(),
      error: (error, stackTrace) =>
          Center(child: Text('Gagal memuat hasil EOQ: $error')),
      data: (result) {
        if (result == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calculate_outlined,
                  size: 44,
                  color: AppColors.emerald,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Belum ada hasil EOQ aktif',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.push('/eoq'),
                  child: const Text('Hitung EOQ'),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                DataStatusChip(status: result.status),
                const SizedBox(width: 8),
                Text(
                  'Versi ${result.version}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Pesan ${result.qFinal} /pesanan',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.emeraldTua,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Q* ${result.qStar.toStringAsFixed(2)} '
              '→ dibulatkan ${result.qFinal}',
              style: const TextStyle(fontSize: 12),
            ),
            const Divider(height: 28),
            _kv('TIC (sesuai hasil tersimpan)', '${result.tic}'),
            _kv(
              'Frekuensi pemesanan',
              '${result.orderFrequency.toStringAsFixed(2)}× /tahun',
            ),
            _kv(
              'Interval pemesanan',
              '${result.intervalDays.toStringAsFixed(1)} hari',
            ),
          ],
        );
      },
    );
  }

  Widget _kv(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(key, style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTab extends ConsumerWidget {
  const _InfoTab({required this.itemId});

  final int itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(itemByIdProvider(itemId))
        .when(
          loading: () => const LoadingView(),
          error: (error, stackTrace) =>
              Center(child: Text('Gagal memuat informasi: $error')),
          data: (item) {
            if (item == null) {
              return const Center(child: Text('Barang tidak ditemukan'));
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _row('Kode barang', item.code),
                _row('Nama barang', item.name),
                _row('Kategori', item.category),
                _row('Satuan', item.unit),
                _row('Harga beli', CurrencyFormatter.rp(item.purchasePrice)),
                _row('Stok sekarang', '${item.stock} ${item.unit}'),
                _row('Stok minimum', '${item.minStock} ${item.unit}'),
                _row('Status', item.isActive ? 'Aktif' : 'Nonaktif'),
                if ((item.note ?? '').trim().isNotEmpty)
                  Card(
                    color: AppColors.mint,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'KETERANGAN BARANG',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.emeraldTua,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.note!,
                            style: const TextStyle(fontSize: 12, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                _row(
                  'Dibuat',
                  item.createdAt.length >= 10
                      ? item.createdAt.substring(0, 10)
                      : item.createdAt,
                ),
              ],
            );
          },
        );
  }

  Widget _row(String key, String value) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(key, style: const TextStyle(fontSize: 12)),
      trailing: Text(
        value,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
