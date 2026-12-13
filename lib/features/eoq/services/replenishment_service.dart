import 'dart:math' as math;

/// Perhitungan pengendalian lanjutan sesuai revisi penguji (2026):
/// safety stock (Persamaan 2.5) dan reorder point (Persamaan 2.6),
/// serta statistik fluktuasi penjualan (rata-rata bergerak & simpangan baku).
///
/// SS  = Z × σ_d × √LT                ... (2.5)
/// ROP = d̄ × LT + SS                  ... (2.6)
///
/// ATURAN VALIDITAS DATA (revisi Bab III, batasan 1.4 butir 5, catatan
/// 4.4.5 butir 6): SS dan ROP TIDAK BOLEH dihitung — apalagi disimpan
/// sebagai angka nol — sebelum tiga hal tersedia dan dikonfirmasi:
///   1. lead time aktual per pemasok (tanggal pesan → tanggal terima),
///   2. simpangan baku permintaan harian dari histori yang memadai,
///   3. tingkat layanan (service level) yang disepakati pengelola,
///      yang menentukan nilai Z.
/// Karena itu [compute] mengembalikan null bila salah satu belum lengkap,
/// dan kolom safety_stock/reorder_point pada basis data dibiarkan NULL.
class ReplenishmentService {
  ReplenishmentService._();

  /// Nilai Z (kuantil normal standar) untuk tingkat layanan tertentu.
  /// Sumber: tabel distribusi normal standar (Heizer dkk., 2023).
  /// Tidak ada nilai default — tingkat layanan adalah kebijakan yang
  /// harus dikonfirmasi, bukan asumsi peneliti.
  static const Map<int, double> serviceLevelZ = {
    90: 1.28,
    95: 1.65,
    97: 1.88,
    98: 2.05,
    99: 2.33,
  };

  /// null bila tingkat layanan belum dikonfirmasi / bukan pilihan baku.
  static double? zFor(int? serviceLevelPercent) =>
      serviceLevelPercent == null ? null : serviceLevelZ[serviceLevelPercent];

  /// SS = Z × σ_d × √LT — null bila input belum lengkap terkofirmasi.
  static int? safetyStock({
    double? demandStdDevDaily,
    int? leadTimeDays,
    double? z,
  }) {
    if (leadTimeDays == null || leadTimeDays <= 0) return null;
    if (demandStdDevDaily == null || demandStdDevDaily <= 0) return null;
    if (z == null || z <= 0) return null;
    return (z * demandStdDevDaily * math.sqrt(leadTimeDays.toDouble())).ceil();
  }

  /// ROP = d̄ × LT + SS — null bila salah satu komponennya null.
  static int? reorderPoint({
    double? dailyMean,
    int? leadTimeDays,
    int? safetyStock,
  }) {
    if (dailyMean == null || dailyMean <= 0) return null;
    if (leadTimeDays == null || leadTimeDays <= 0) return null;
    // null berarti data SS belum ada → ROP tidak boleh muncul.
    if (safetyStock == null) return null;
    final ss = safetyStock < 0 ? 0 : safetyStock;
    return (dailyMean * leadTimeDays + ss).ceil();
  }

  /// Conveniences lama — kini null-safe.
  static int? ssFrom({
    int? serviceLevel,
    double? demandStdDevDaily,
    int? leadTimeDays,
  }) => safetyStock(
    z: zFor(serviceLevel),
    demandStdDevDaily: demandStdDevDaily,
    leadTimeDays: leadTimeDays,
  );

  static int? ropFrom({
    double? dailyMean,
    int? leadTimeDays,
    int? safetyStockValue,
  }) => reorderPoint(
    dailyMean: dailyMean,
    leadTimeDays: leadTimeDays,
    safetyStock: safetyStockValue,
  );

  /// Semua input diambil dari EoqParameterModel (kolom nullable) agar
  /// keterlacakan terjamin: hasil computed ↔ kolom tersimpan.
  static ReorderModel? compute({
    double? dailyMean,
    double? demandStddev,
    int? leadTimeDays,
    int? serviceLevel,
  }) {
    if (dailyMean == null ||
        demandStddev == null ||
        leadTimeDays == null ||
        serviceLevel == null ||
        leadTimeDays <= 0 ||
        dailyMean <= 0 ||
        demandStddev <= 0) {
      return null;
    }
    final z = zFor(serviceLevel);
    final ss = safetyStock(
      z: z,
      demandStdDevDaily: demandStddev,
      leadTimeDays: leadTimeDays,
    );
    final rop = reorderPoint(
      dailyMean: dailyMean,
      leadTimeDays: leadTimeDays,
      safetyStock: ss,
    );
    if (z == null || ss == null || rop == null) return null;
    return ReorderModel(
      leadTimeDays: leadTimeDays,
      serviceLevel: serviceLevel,
      z: z,
      dailyMean: dailyMean,
      demandStddev: demandStddev,
      safetyStock: ss,
      reorderPoint: rop,
    );
  }
}

/// Hasil SS & ROP yang SAH (seluruh input terkonfirmasi).
class ReorderModel {
  const ReorderModel({
    required this.leadTimeDays,
    required this.serviceLevel,
    required this.z,
    required this.dailyMean,
    required this.demandStddev,
    required this.safetyStock,
    required this.reorderPoint,
  });

  final int leadTimeDays;
  final int serviceLevel; // persen
  final double z; // nilai kuantil yang dipakai
  final double dailyMean;
  final double demandStddev;
  final int safetyStock;
  final int reorderPoint;
}

/// Statistik fluktuasi permintaan dari catatan harian.
/// [dailyMean] dan [demandStddev] adalah perkiraan yang valid hanya bila
/// histori memadai (revisi penguji no. 2: minimal ±6 bulan). [months]
/// memberi tahu berapa bulan data yang benar-benar ada.
class DemandStats {
  const DemandStats({
    required this.dailyMean,
    required this.demandStddev,
    required this.periods,
    required this.movingAverage,
  });

  final double dailyMean;
  final double demandStddev;
  final List<DemandPeriod> periods;
  final double? movingAverage;

  /// Rata-rata bergerak 3 periode terakhir.
  double? get threePeriodMovingAverage => movingAverage;

  /// Simpangan baku permintaan harian — masukan Persamaan (2.5).
  double get stdDevDaily => demandStddev;

  /// Bulanan data historis yang mendasari simpangan baku.
  int get months => periods.length;

  /// Status jujur untuk keterangan UI: σ_d hasil data sangat terbatas bila < 6 bulan.
  bool get statsArePreliminary => periods.length < 6;

  bool get fluctuates => periods.length >= 2 && demandStddev > 0;

  /// Periode yang menyimpang lebih dari 1,5 simpangan baku dari rata-rata
  /// bulanan (kandidat musim/Ramadan — revisi penguji no. 2).
  List<DemandPeriod> get flaggedPeriods {
    if (periods.length < 3) return const [];
    final mean =
        periods.map((e) => e.qty).reduce((a, b) => a + b) / periods.length;
    final dev = math.sqrt(
      periods.map((e) => math.pow(e.qty - mean, 2)).reduce((a, b) => a + b) /
          periods.length,
    );
    if (dev == 0) return const [];
    return periods.where((e) => (e.qty - mean).abs() > 1.5 * dev).toList();
  }

  /// Statistik permintaan HARIAN dari catatan penjualan.
  ///
  /// - Beberapa penjualan pada hari kalender yang sama dijumlahkan
  ///   (jam diabaikan), sehingga satu hari = satu pengamatan.
  /// - Hari tanpa penjualan di antara [from] dan [to] dihitung sebagai
  ///   permintaan 0. Tanpa ini d̄ terlalu besar dan σ_d terlalu kecil
  ///   karena hanya hari yang ada penjualannya yang ikut dihitung.
  ///   Bila [from]/[to] tidak diberikan, dipakai hari penjualan pertama
  ///   dan terakhir.
  /// - σ_d adalah simpangan baku SAMPEL (pembagi n − 1), karena data
  ///   historis hanyalah contoh dari permintaan sebenarnya.
  static DemandStats fromDaily(
    Iterable<MapEntry<DateTime, int>> dailyQty, {
    DateTime? from,
    DateTime? to,
  }) {
    DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
    final byDate = <DateTime, int>{};
    for (final e in dailyQty) {
      byDate.update(
        dayOf(e.key),
        (v) => v + e.value,
        ifAbsent: () => e.value,
      );
    }
    final entries = byDate.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) {
      return const DemandStats(
        dailyMean: 0,
        demandStddev: 0,
        periods: [],
        movingAverage: null,
      );
    }
    var start = dayOf(from ?? entries.first.key);
    var end = dayOf(to ?? entries.last.key);
    if (start.isAfter(entries.first.key)) start = entries.first.key;
    if (end.isBefore(entries.last.key)) end = entries.last.key;
    final values = <double>[];
    for (
      var day = start;
      !day.isAfter(end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      values.add((byDate[day] ?? 0).toDouble());
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    final sd = values.length < 2
        ? 0.0
        : math.sqrt(
            values.map((v) => math.pow(v - mean, 2)).reduce((a, b) => a + b) /
                (values.length - 1),
          );
    final byMonth = <String, int>{};
    for (final e in entries) {
      final key = '${e.key.year}-${e.key.month.toString().padLeft(2, '0')}';
      byMonth.update(key, (v) => v + e.value, ifAbsent: () => e.value);
    }
    final periods =
        byMonth.entries
            .map((e) => DemandPeriod(label: e.key, qty: e.value))
            .toList()
          ..sort((a, b) => a.label.compareTo(b.label));
    final ma = periods.length < 2
        ? null
        : periods
                  .sublist(periods.length > 3 ? periods.length - 3 : 0)
                  .map((e) => e.qty)
                  .reduce((a, b) => a + b) /
              math.min(3, periods.length);
    return DemandStats(
      dailyMean: mean,
      demandStddev: sd,
      periods: periods,
      movingAverage: ma,
    );
  }
}

class DemandPeriod {
  const DemandPeriod({required this.label, required this.qty});
  final String label; // 'YYYY-MM'
  final int qty;
}
