import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();
  static bool _ready = false;

  /// Panggil sekali di main() sebelum memakai locale id_ID.
  static Future<void> init() async {
    if (_ready) return;
    await initializeDateFormatting('id_ID', null);
    _ready = true;
  }

  static String ddMMyyyy(DateTime d) => DateFormat('dd/MM/yyyy').format(d);
  static String dMMMyyyy(DateTime d) =>
      DateFormat('d MMM yyyy', 'id_ID').format(d);
  static String full(DateTime d) =>
      DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(d);
  static String time(DateTime d) => DateFormat('HH:mm').format(d);
  static String monthYear(DateTime d) => DateFormat('MM/yyyy').format(d);
  static String iso(DateTime d) => d.toIso8601String();

  static DateTime? parseIso(String? s) =>
      s == null ? null : DateTime.tryParse(s);
}
