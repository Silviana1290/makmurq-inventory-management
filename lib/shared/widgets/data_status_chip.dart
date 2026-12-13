import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../enums/data_status.dart';

/// Penanda status data: faktual (solid emerald), perlu konfirmasi (garis
/// putus — border emas + latar pasir), simulasi (kisi emas). Tetap terbaca
/// saat dicetak hitam-putih karena dibedakan bentuk, bukan hanya warna.
class DataStatusChip extends StatelessWidget {
  const DataStatusChip({super.key, required this.status, this.small = false});
  final DataStatus status;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, outlined) = switch (status) {
      DataStatus.faktual => (AppColors.emerald, Colors.white, false),
      DataStatus.perluKonfirmasi => (
        AppColors.pasir,
        AppColors.emeraldTua,
        true,
      ),
      DataStatus.simulasi => (AppColors.emasMuda, AppColors.emeraldTua, false),
    };
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: outlined ? AppColors.emas : Colors.transparent,
          width: outlined ? 1.2 : 0,
        ),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: small ? 9 : 10,
          fontWeight: FontWeight.w700,
          letterSpacing: .5,
          color: fg,
        ),
      ),
    );
  }
}
