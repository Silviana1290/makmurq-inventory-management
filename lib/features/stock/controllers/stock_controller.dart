import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/movement_type.dart';

/// Riwayat mutasi per barang + filter jenis.
final stockMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovementModel>, (int, String)>((ref, key) async {
      final (itemId, type) = key;
      return ref
          .watch(stockRepositoryProvider)
          .getMovements(itemId: itemId, type: type);
    });

class StockAdjustController extends StateNotifier<bool> {
  StockAdjustController(this._repo) : super(false);
  final dynamic _repo;

  /// true = sukses; string = pesan galat (mis. stok negatif ditolak).
  Future<Object> adjust({
    required int itemId,
    required MovementType type,
    required int qty,
    required String note,
    int? userId,
  }) async {
    state = true;
    try {
      await _repo.adjust(
        itemId: itemId,
        type: type,
        qty: qty,
        note: note,
        userId: userId,
      );
      return true;
    } on AppException catch (e) {
      return e.message;
    } finally {
      state = false;
    }
  }
}

final stockAdjustProvider = StateNotifierProvider<StockAdjustController, bool>(
  (ref) => StockAdjustController(ref.watch(stockRepositoryProvider)),
);
