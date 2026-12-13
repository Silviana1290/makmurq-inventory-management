import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../data/models/supplier_model.dart';
import '../../../data/repositories/providers.dart';

final supplierListProvider = FutureProvider.autoDispose<List<SupplierModel>>(
  (ref) => ref.watch(supplierRepositoryProvider).getAll(),
);

final activeSuppliersProvider = FutureProvider.autoDispose<List<SupplierModel>>(
  (ref) => ref.watch(supplierRepositoryProvider).getActive(),
);

class SupplierFormController extends StateNotifier<bool> {
  SupplierFormController(this._repo) : super(false);

  final dynamic _repo;

  Future<String?> save(SupplierModel supplier, {bool isNew = true}) async {
    state = true;

    try {
      if (isNew) {
        await _repo.insert(supplier.copyWith(id: null));
      } else {
        await _repo.update(supplier);
      }

      return null;
    } catch (e) {
      return e.toString();
    } finally {
      state = false;
    }
  }
}

final supplierFormProvider =
    StateNotifierProvider<SupplierFormController, bool>(
      (ref) => SupplierFormController(ref.watch(supplierRepositoryProvider)),
    );
