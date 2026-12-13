import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/utils/date_formatter.dart';
import '../../../data/models/purchase_detail_model.dart';
import '../../../data/models/purchase_model.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/providers.dart';

/// Rentang periode daftar nota (peta desain gambar 3.11 layar 8).
/// (null, null) = seluruh periode (tanpa batas tanggal).
final purchaseRangeProvider = StateProvider.autoDispose<(DateTime?, DateTime?)>(
  (ref) => (null, null),
);

final purchaseListProvider = FutureProvider.autoDispose<List<PurchaseModel>>((
  ref,
) async {
  final (from, to) = ref.watch(purchaseRangeProvider);
  return ref.watch(purchaseRepositoryProvider).getAll(
    fromIso: from == null ? null : DateFormatter.iso(DateTime(from.year, from.month, from.day)),
    toIso: to == null ? null : DateFormatter.iso(DateTime(to.year, to.month, to.day, 23, 59, 59)),
  );
});

class PurchaseFull {
  const PurchaseFull({
    required this.purchase,
    required this.details,
    required this.movements,
  });
  final PurchaseModel purchase;
  final List<PurchaseDetailModel> details;
  final List<StockMovementModel> movements;
}

final purchaseDetailProvider = FutureProvider.autoDispose
    .family<PurchaseFull, int>((ref, id) async {
      final purchaseRepo = ref.watch(purchaseRepositoryProvider);
      final stockRepo = ref.watch(stockRepositoryProvider);
      final purchase = (await purchaseRepo.getById(id))!;
      return PurchaseFull(
        purchase: purchase,
        details: await purchaseRepo.getDetails(id),
        movements: await stockRepo.getMovements(
          refType: 'pembelian',
          refId: id,
        ),
      );
    });

class PurchaseFormController extends StateNotifier<bool> {
  PurchaseFormController(this._repo) : super(false);
  final dynamic _repo;

  /// Simpan atomik: nota + detail + mutasi + saldo. Mengembalikan id nota.
  Future<int> save({
    required PurchaseModel purchase,
    required List<PurchaseDetailModel> details,
    int? userId,
  }) async {
    state = true;
    try {
      return await _repo.saveAtomic(
        purchase: purchase,
        details: details,
        userId: userId,
      );
    } finally {
      state = false;
    }
  }
}

final purchaseFormProvider =
    StateNotifierProvider<PurchaseFormController, bool>(
      (ref) => PurchaseFormController(ref.watch(purchaseRepositoryProvider)),
    );
