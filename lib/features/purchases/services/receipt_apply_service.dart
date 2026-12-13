import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/seed_data.dart';
import '../../../data/models/item_model.dart';
import '../../../data/models/supplier_model.dart';
import '../../../data/repositories/providers.dart';
import 'receipt_scan_service.dart';

/// Satu baris yang sudah "diterapkan": barang master final + jumlah beli.
class AppliedReceiptLine {
  AppliedReceiptLine({required this.item, required this.qty});

  final ItemModel item;
  final int qty;
}

/// Hasil penerapan draf hasil scan ke master data.
class ReceiptApplyResult {
  ReceiptApplyResult({
    this.supplierId,
    this.supplierCreated = false,
    this.createdItems = 0,
    this.updatedItems = 0,
    required this.lines,
  });

  int? supplierId;
  bool supplierCreated;

  /// Banyak barang baru yang dibuat dari hasil scan (stok awal 0).
  int createdItems;

  /// Banyak barang lama yang datanya diperbarui dari hasil koreksi scan.
  int updatedItems;

  final List<AppliedReceiptLine> lines;
}

/// Menyimpan hasil dialog pemeriksaan scan nota ke database:
/// 1. Pemasok lama dicocokkan/diperkaya; pemasok baru otomatis disimpan.
/// 2. Barang lama dicocokkan; barang baru dibuat dengan kode otomatis
///    sesuai kategori (K/C/A) dan stok awal 0.
///
/// Dipakai bersama oleh form Pembelian, Tambah Stok, dan Tambah Barang.
class ReceiptApplyService {
  ReceiptApplyService(this._ref);

  final Ref _ref;

  Future<ReceiptApplyResult> apply(
    List<ReceiptLineDraft> drafts, {
    String supplierName = '',
    String supplierPhone = '',
    String supplierAddress = '',
  }) async {
    final itemRepo = _ref.read(itemRepositoryProvider);
    final supplierRepo = _ref.read(supplierRepositoryProvider);

    int? supplierId;
    var supplierCreated = false;
    final name = supplierName.trim();
    if (name.isNotEmpty) {
      final suppliers = await supplierRepo.getAll();
      final existing = suppliers
          .where(
            (s) =>
                ReceiptScanService.normalize(s.name) ==
                ReceiptScanService.normalize(name),
          )
          .toList();
      if (existing.isNotEmpty) {
        final old = existing.first;
        supplierId = old.id;
        final phone = supplierPhone.trim();
        final address = supplierAddress.trim();
        if (phone.isNotEmpty || address.isNotEmpty || old.name != name) {
          await supplierRepo.update(
            SupplierModel(
              id: old.id,
              name: name,
              phone: phone.isEmpty ? old.phone : phone,
              address: address.isEmpty ? old.address : address,
              usualItemCodes: old.usualItemCodes,
              isActive: old.isActive,
              createdAt: old.createdAt,
              updatedAt: DateTime.now().toIso8601String(),
            ),
          );
        }
      } else {
        supplierId = await supplierRepo.insert(
          SupplierModel(
            name: name,
            phone: supplierPhone.trim().isEmpty ? null : supplierPhone.trim(),
            address: supplierAddress.trim().isEmpty
                ? null
                : supplierAddress.trim(),
            createdAt: DateTime.now().toIso8601String(),
            updatedAt: DateTime.now().toIso8601String(),
          ),
        );
        supplierCreated = true;
      }
    }

    var createdItems = 0;
    var updatedItems = 0;
    final lines = <AppliedReceiptLine>[];
    final allItems = await itemRepo.getAll();

    for (final draft in drafts) {
      final itemName = draft.name.trim();
      if (itemName.isEmpty || draft.qty <= 0) continue;

      ItemModel? item = draft.existingItem;
      if (item == null) {
        final duplicate = allItems.where(
          (e) =>
              ReceiptScanService.normalize(e.name) ==
              ReceiptScanService.normalize(itemName),
        );
        if (duplicate.isNotEmpty) {
          item = duplicate.first;
        } else {
          // Kode otomatis mengikuti pola master (K/C/A + 3 digit) dan
          // dijamin unik oleh generator repository.
          final code = await itemRepo.generateNextCode(draft.category);
          final nowMs = DateTime.now().toIso8601String();
          final id = await itemRepo.insert(
            ItemModel(
              code: code,
              name: itemName,
              category: draft.category,
              unit: draft.unit.trim().isEmpty ? 'pcs' : draft.unit.trim(),
              purchasePrice: draft.price,
              // Data awal terisi otomatis & bisa disesuaikan nanti:
              // harga jual = harga beli + 15%, stok minimum 2.
              salePrice: SeedData.defaultSalePrice(draft.price),
              stock: 0,
              minStock: 2,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          );
          final created = await itemRepo.getById(id);
          if (created == null) continue;
          item = created;
          createdItems++;
          allItems.add(created);
        }
      }

      // Semua jalur di atas menjamin [item] terisi.
      final updated = item.copyWith(
        name: itemName,
        category: draft.category,
        unit: draft.unit.trim().isEmpty ? item.unit : draft.unit.trim(),
        purchasePrice: draft.price > 0 ? draft.price : item.purchasePrice,
        code: item.code,
        updatedAt: DateTime.now().toIso8601String(),
      );
      if (updated.name != item.name ||
          updated.unit != item.unit ||
          updated.category != item.category ||
          updated.purchasePrice != item.purchasePrice) {
        await itemRepo.update(updated);
        item = updated;
        if (draft.existingItem != null) updatedItems++;
      }
      lines.add(AppliedReceiptLine(item: item, qty: draft.qty));
    }

    return ReceiptApplyResult(
      supplierId: supplierId,
      supplierCreated: supplierCreated,
      createdItems: createdItems,
      updatedItems: updatedItems,
      lines: lines,
    );
  }
}

final receiptApplyServiceProvider = Provider<ReceiptApplyService>(
  (ref) => ReceiptApplyService(ref),
);
