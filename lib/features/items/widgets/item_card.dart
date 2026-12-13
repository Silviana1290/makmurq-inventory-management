import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/item_model.dart';

class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, this.onTap});
  final ItemModel item;
  final VoidCallback? onTap;

  Color get _categoryColor => AppColors.kategori(item.category);

  @override
  Widget build(BuildContext context) {
    final low = item.isLowStock;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: _categoryColor, width: 6)),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.pasir,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                item.code,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${CurrencyFormatter.rp(item.purchasePrice)} /${item.unit}',
                style: const TextStyle(fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: item.minStock == 0
                            ? 1.0
                            : (item.stock / (item.minStock * 5))
                                  .clamp(0, 1)
                                  .toDouble(),
                        minHeight: 6,
                        backgroundColor: AppColors.pasir,
                        color: low ? AppColors.terakota : AppColors.emerald,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    low
                        ? 'stok ${item.stock} • min. ${item.minStock} • ▲ menipis'
                        : 'stok ${item.stock} ${item.unit} • min. ${item.minStock}',
                    style: TextStyle(
                      fontSize: 10,
                      color: low ? AppColors.terakota : AppColors.tinta,
                      fontWeight: low ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
