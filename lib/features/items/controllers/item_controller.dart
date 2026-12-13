import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../data/models/item_model.dart';
import '../../../data/repositories/providers.dart';

class ItemFilterState {
  const ItemFilterState({this.query = '', this.category = 'semua', this.lowStockOnly = false});

  final String query;
  final String category;
  final bool lowStockOnly;

  ItemFilterState copyWith({String? query, String? category, bool? lowStockOnly}) {
    return ItemFilterState(
      query: query ?? this.query,
      category: category ?? this.category,
      lowStockOnly: lowStockOnly ?? this.lowStockOnly,
    );
  }
}

class ItemListController extends StateNotifier<AsyncValue<List<ItemModel>>> {
  ItemListController(this._repo) : super(const AsyncLoading());

  final dynamic _repo;

  ItemFilterState filter = const ItemFilterState();

  Future<void> reload() async {
    state = const AsyncLoading();

    try {
      final items = await _repo.getAll(
        query: filter.query,
        category: filter.category,
      );

      state = AsyncData(filter.lowStockOnly ? items.where((e) => e.isActive && e.isLowStock).toList() : items);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  void setQuery(String query) {
    filter = filter.copyWith(query: query);
    reload();
  }

  void setCategory(String category) {
    filter = filter.copyWith(category: category);
    reload();
  }

  void toggleLowStock() {
    filter = filter.copyWith(lowStockOnly: !filter.lowStockOnly);
    reload();
  }

  Future<String?> save(ItemModel item, {bool isNew = true}) async {
    try {
      // Jangan mengosongkan field master barang saat insert.
      // Sebelumnya copyWith(... code: '', name: '', category: '', unit: '')
      // mengirim string kosong ke kolom NOT NULL/CHECK dan memicu
      // SQLITE_CONSTRAINT_CHECK pada tabel items.
      if (isNew) {
        await _repo.insert(item);
      } else {
        await _repo.update(item);
      }

      await reload();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> toggleActive(ItemModel item) async {
    await _repo.setActive(item.id!, !item.isActive);
    await reload();
  }
}

final itemListProvider =
    StateNotifierProvider<ItemListController, AsyncValue<List<ItemModel>>>(
      (ref) => ItemListController(ref.watch(itemRepositoryProvider))..reload(),
    );

final itemByIdProvider = FutureProvider.autoDispose.family<ItemModel?, int>(
  (ref, id) => ref.watch(itemRepositoryProvider).getById(id),
);

final activeItemCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final items = await ref.watch(itemRepositoryProvider).getAll();
  return items.where((item) => item.isActive).length;
});


/// Ringkasan barang aktif dan total kuantitas stoknya (tidak terpengaruh filter).
final activeStockSummaryProvider = FutureProvider.autoDispose<(int, int)>((ref) async {
  // Ikuti refresh daftar ketika barang/stok berubah di modul transaksi.
  ref.watch(itemListProvider);
  final items = await ref.watch(itemRepositoryProvider).getAll();
  final active = items.where((item) => item.isActive).toList();
  final totalStock = active.fold<int>(0, (sum, item) => sum + item.stock);
  return (active.length, totalStock);
});
