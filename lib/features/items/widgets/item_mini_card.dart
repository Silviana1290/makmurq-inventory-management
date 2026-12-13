import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';

/// Kartu ringkas barang untuk dashboard & daftar — sisi kiri berkode warna
/// kategori (kurma/coklat/air) sesuai Tabel 2.1.
class ItemMiniCard extends StatelessWidget {
  const ItemMiniCard({super.key, required this.data, this.onTap});
  final Map<String, Object?> data;
  final VoidCallback? onTap;

  Color get _categoryColor =>
      switch (data['code']?.toString().startsWith('A') ?? false) {
        true => AppColors.biruAir,
        false => AppColors.cokelatKurma,
      };

  @override
  Widget build(BuildContext context) {
    final stock = data['stock'] as int;
    final minStock = data['min_stock'] as int;
    final low = stock <= minStock;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: _categoryColor, width: 5)),
      ),
      child: ListTile(
        onTap: onTap,
        dense: true,
        title: Text(
          data['name'] as String,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${data['code']} • stok $stock ${data['unit']} / min $minStock',
          style: const TextStyle(fontSize: 11),
        ),
        trailing: data.containsKey('purchase_price')
            ? Text(
                CurrencyFormatter.rp(data['purchase_price'] as int),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Icon(
                low ? Icons.warning_amber_rounded : Icons.check_circle,
                color: low ? AppColors.terakota : AppColors.emerald,
                size: 20,
              ),
      ),
    );
  }
}
