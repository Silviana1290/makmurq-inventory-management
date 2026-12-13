import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();
  static final _nf = NumberFormat.decimalPattern('id_ID');

  /// 210000 -> Rp210.000
  static String rp(int value) => 'Rp${_nf.format(value)}';

  /// Nilai ringkas untuk kartu: 96258239 -> 96,26 jt
  static String compact(int value) {
    final v = value.abs();
    final sign = value < 0 ? '-' : '';
    if (v >= 1000000000) return '$sign${(v / 1000000000).toStringAsFixed(2)} M';
    if (v >= 1000000) return '$sign${(v / 1000000).toStringAsFixed(2)} jt';
    if (v >= 1000) return '$sign${(v / 1000).toStringAsFixed(1)} rb';
    return '$sign$v';
  }

  /// "210000" -> 210000 (null jika tidak valid). Menerima titik ribuan.
  static int? parse(String? raw) =>
      int.tryParse((raw ?? '').replaceAll('.', '').trim());
}
