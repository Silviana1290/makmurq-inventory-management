import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../controllers/supplier_controller.dart';

class SupplierListScreen extends ConsumerWidget {
  const SupplierListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(supplierListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Pemasok')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.emas,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () async {
          await context.push('/suppliers/form');
          ref.invalidate(supplierListProvider);
        },
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.local_shipping,
                title: 'Belum ada pemasok',
                subtitle:
                    'Tambahkan pemasok untuk memudahkan pencatatan pembelian.',
              )
            : RefreshIndicator(
                color: AppColors.emerald,
                onRefresh: () => ref.refresh(supplierListProvider.future),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final colors = [
                      AppColors.emerald,
                      AppColors.emas,
                      AppColors.biruAir,
                    ];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          onTap: () async {
                            await context.push('/suppliers/form?id=${s.id}');
                            ref.invalidate(supplierListProvider);
                          },
                          leading: CircleAvatar(
                            backgroundColor: colors[i % 3],
                            child: Text(
                              s.initial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            s.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${s.phone ?? 'tanpa telepon'} • ${s.notaCount} nota • barang klasik ${s.usualItemCodes.length}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Chip(
                            label: Text(
                              s.isActive ? 'AKTIF' : 'NONAKTIF',
                              style: TextStyle(
                                fontSize: 9,
                                color: s.isActive
                                    ? Colors.white
                                    : AppColors.tinta,
                              ),
                            ),
                            backgroundColor: s.isActive
                                ? AppColors.emerald
                                : AppColors.pasir,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AppButton(
            label: '+ TAMBAH PEMASOK',
            icon: Icons.add_business,
            onPressed: () async {
              await context.push('/suppliers/form');
              ref.invalidate(supplierListProvider);
            },
          ),
        ),
      ),
    );
  }
}
