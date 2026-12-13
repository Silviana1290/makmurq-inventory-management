import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/utils/date_formatter.dart';
import '../../../data/models/sale_detail_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/providers.dart';
import '../../../data/repositories/sale_repository.dart';

/// Rentang periode daftar penjualan; (null, null) = 30 hari terakhir.
final saleRangeProvider = StateProvider.autoDispose<(DateTime?, DateTime?)>(
  (ref) => (null, null),
);

final saleListProvider = FutureProvider.autoDispose<List<SaleModel>>((
  ref,
) async {
  final (from, to) = ref.watch(saleRangeProvider);
  final fromD = from ?? DateTime.now().subtract(const Duration(days: 30));
  return ref
      .watch(saleRepositoryProvider)
      .getAll(
        fromIso: DateFormatter.iso(
          DateTime(fromD.year, fromD.month, fromD.day),
        ),
        toIso: to == null
            ? null
            : DateFormatter.iso(
                DateTime(to.year, to.month, to.day, 23, 59, 59),
              ),
      );
});

/// Ringkasan penjualan hari ini (Beranda).
final todaySalesProvider = FutureProvider.autoDispose<SalesSummary>((ref) {
  final n = DateTime.now();
  return ref
      .watch(saleRepositoryProvider)
      .summary(
        fromIso: DateFormatter.iso(DateTime(n.year, n.month, n.day)),
        toIso: DateFormatter.iso(DateTime(n.year, n.month, n.day, 23, 59, 59)),
      );
});

class SaleFull {
  const SaleFull({
    required this.sale,
    required this.details,
    required this.movements,
  });
  final SaleModel sale;
  final List<SaleDetailModel> details;
  final List<StockMovementModel> movements;
}

final saleDetailProvider = FutureProvider.autoDispose.family<SaleFull, int>((
  ref,
  id,
) async {
  final repo = ref.watch(saleRepositoryProvider);
  final stockRepo = ref.watch(stockRepositoryProvider);
  final sale = (await repo.getById(id))!;
  return SaleFull(
    sale: sale,
    details: await repo.getDetails(id),
    movements: await stockRepo.getMovements(refType: 'penjualan', refId: id),
  );
});
