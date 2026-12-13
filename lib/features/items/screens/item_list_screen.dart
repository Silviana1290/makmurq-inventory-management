import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../controllers/item_controller.dart';
import '../widgets/item_card.dart';

class ItemListScreen extends ConsumerWidget {
  const ItemListScreen({super.key});

  static const _categories = ['semua', 'kurma', 'coklat', 'air'];
  static const _labels = {
    'semua': 'Semua',
    'kurma': 'Kurma',
    'coklat': 'Coklat',
    'air': 'Air',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(itemListProvider);
    final controller = ref.read(itemListProvider.notifier);
    final stockSummary = ref.watch(activeStockSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Barang'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Mutasi Stok',
            onPressed: () => context.push('/stock'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.emas,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => context.push('/items/form'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: AppTextField(
              hint: 'Cari kode atau nama barang',
              prefixIcon: Icons.search,
              onChanged: controller.setQuery,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    stockSummary.when(
                      data: (summary) => '${summary.$1} barang aktif • total stok ${summary.$2}',
                      loading: () => 'Memuat ringkasan stok…',
                      error: (_, _) => 'Ringkasan stok tidak tersedia',
                    ),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.emeraldTua,
                    ),
                  ),
                ),
                FilterChip(avatar: Icon(Icons.warning_amber_rounded, size: 16, color: controller.filter.lowStockOnly ? Colors.white : AppColors.terakota), label: Text(controller.filter.lowStockOnly ? 'Tampilkan semua' : 'Stok menipis'), selected: controller.filter.lowStockOnly, onSelected: (_) => controller.toggleLowStock(), selectedColor: AppColors.emerald, labelStyle: TextStyle(fontSize: 10.5, color: controller.filter.lowStockOnly ? Colors.white : AppColors.tinta)),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_labels[c]!),
                      selected: controller.filter.category == c,
                      selectedColor: AppColors.emerald,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: controller.filter.category == c
                            ? Colors.white
                            : AppColors.tinta,
                      ),
                      onSelected: (_) => controller.setCategory(c),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const LoadingView(),
              error: (e, _) => Center(child: Text('$e')),
              data: (items) => items.isEmpty
                  ? EmptyState(
                      icon: Icons.inventory_2,
                      title: controller.filter.lowStockOnly ? 'Tidak ada stok menipis' : 'Belum ada barang',
                      subtitle: controller.filter.lowStockOnly ? 'Semua barang memiliki stok di atas batas minimum.' : 'Tekan tombol + untuk menambah barang pertama.',
                    )
                  : RefreshIndicator(
                      color: AppColors.emerald,
                      onRefresh: () => controller.reload(),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        itemBuilder: (_, i) => ItemCard(
                          item: items[i],
                          onTap: () =>
                              context.push('/items/detail/${items[i].id}'),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
