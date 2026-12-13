import 'dart:math' as math;

import 'replenishment_service.dart';

/// Revisi seminar hasil no. 2 & 3:
/// "Apakah bulan-bulan yang tiba-tiba naik (musiman) tercover oleh D per
/// tahun?" dan "prediksi bulan-bulan yang memang khusus musiman".
///
/// EOQ klasik menganggap permintaan merata sepanjang tahun (D/12 per bulan).
/// D tahunan sudah MENJUMLAHKAN bulan ramai, jadi jumlah setahun tercover,
/// tetapi Q dan jadwal pesan belum tentu cukup PADA bulan ramai.
/// Layanan ini memecah D menjadi rencana bulanan dengan indeks musiman:
///
///   Indeks musiman (IM) bulan m = rata-rata penjualan bulan m
///                                  ÷ rata-rata penjualan seluruh bulan
///   Prediksi bulan m            = (D / 12) × IM_m
///   Jumlah pesan bulan m        = ⌈ Σprediksi s.d. m ÷ Q ⌉
///                                  − ⌈ Σprediksi s.d. m−1 ÷ Q ⌉
///   (pesanan kumulatif mengikuti kebutuhan kumulatif, sehingga total
///   pesanan setahun = ⌈D ÷ Q⌉ ≈ N EOQ, tetapi menumpuk di bulan ramai)
///
/// Σ prediksi = D (karena rata-rata IM = 1), sehingga rencana bulanan tetap
/// konsisten dengan D yang dipakai pada EOQ.
class SeasonalPlanService {
  SeasonalPlanService._();

  /// Batas bulan ramai: IM ≥ 1,20 (20% di atas rata-rata).
  static const double peakThreshold = 1.20;

  static const List<String> monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  /// Indeks musiman per bulan kalender (1..12) dari periode 'YYYY-MM'.
  /// Bulan tanpa data diberi indeks 1 (dianggap normal) dan ditandai.
  static SeasonalPlan? build({
    required List<DemandPeriod> periods,
    required double annualDemand,
    required int q,
  }) {
    if (periods.isEmpty || annualDemand <= 0 || q <= 0) return null;

    final sums = List<double>.filled(12, 0);
    final counts = List<int>.filled(12, 0);
    for (final p in periods) {
      final m = int.tryParse(p.label.split('-').last);
      if (m == null || m < 1 || m > 12) continue;
      sums[m - 1] += p.qty;
      counts[m - 1]++;
    }
    final observed = <int>[
      for (var i = 0; i < 12; i++)
        if (counts[i] > 0) i,
    ];
    if (observed.isEmpty) return null;

    final monthAvg = List<double>.generate(
      12,
      (i) => counts[i] == 0 ? 0 : sums[i] / counts[i],
    );
    final overall =
        observed.map((i) => monthAvg[i]).reduce((a, b) => a + b) /
        observed.length;
    if (overall <= 0) return null;

    final raw = List<double>.generate(
      12,
      (i) => counts[i] == 0 ? 1.0 : monthAvg[i] / overall,
    );
    // Normalisasi agar rata-rata IM = 1 → Σ prediksi = D.
    final meanIdx = raw.reduce((a, b) => a + b) / 12;
    final idx = raw.map((v) => v / meanIdx).toList();

    final base = annualDemand / 12;
    final months = <SeasonalMonth>[];
    var cumDemand = 0.0;
    var prevOrders = 0;
    for (var i = 0; i < 12; i++) {
      final forecast = base * idx[i];
      cumDemand += forecast;
      // Dibulatkan 6 desimal agar galat floating point tidak menambah pesanan.
      final cumOrders =
          ((cumDemand * 1e6).roundToDouble() / 1e6 / q).ceil();
      final orders = cumOrders - prevOrders;
      prevOrders = cumOrders;
      final cumSupply = cumOrders * q;
      months.add(
        SeasonalMonth(
          month: i + 1,
          label: monthNames[i],
          history: counts[i] == 0 ? null : monthAvg[i],
          index: idx[i],
          forecast: forecast,
          orders: orders,
          supply: orders * q,
          endStock: cumSupply - cumDemand,
          flatEndStock: base * (i + 1) - cumDemand,
          covered: cumSupply + 1e-6 >= cumDemand,
          isPeak: idx[i] >= peakThreshold,
          average: base,
        ),
      );
    }
    return SeasonalPlan(
      months: months,
      annualDemand: annualDemand,
      q: q,
      monthsWithData: observed.length,
    );
  }
}

class SeasonalMonth {
  const SeasonalMonth({
    required this.month,
    required this.label,
    required this.history,
    required this.index,
    required this.forecast,
    required this.orders,
    required this.supply,
    required this.endStock,
    required this.flatEndStock,
    required this.covered,
    required this.isPeak,
    required this.average,
  });

  final int month;
  final String label;
  final double? history; // rata-rata penjualan bulan ini (null = belum ada)
  final double index; // indeks musiman
  final double forecast; // prediksi kebutuhan bulan ini
  final int orders; // berapa kali pesan Q
  final int supply; // orders × Q
  final double endStock; // stok akhir bulan dengan rencana musiman
  /// Stok akhir bila barang datang MERATA D/12 per bulan (EOQ tanpa
  /// penyesuaian musim). Negatif = kekurangan pada bulan ramai.
  final double flatEndStock;
  final bool covered; // pasokan kumulatif ≥ kebutuhan kumulatif
  final bool isPeak;

  /// Rata-rata bulanan D/12 (pembanding bila permintaan merata).
  final double average;

  /// Kelebihan di atas rata-rata (bulan ramai).
  double get surplus => math.max(0, forecast - average);

  /// Kekurangan di bawah rata-rata (bulan sepi).
  double get deficit => math.max(0, average - forecast);
}

class SeasonalPlan {
  const SeasonalPlan({
    required this.months,
    required this.annualDemand,
    required this.q,
    required this.monthsWithData,
  });

  final List<SeasonalMonth> months;
  final double annualDemand;
  final int q;
  final int monthsWithData;

  double get totalForecast =>
      months.fold(0.0, (a, m) => a + m.forecast);
  int get totalOrders => months.fold(0, (a, m) => a + m.orders);
  List<SeasonalMonth> get peaks => months.where((m) => m.isPeak).toList();
  double get maxMonthly =>
      months.map((m) => m.forecast).reduce(math.max);

  /// D tahunan tercover bila Σ prediksi = D (selisih pembulatan < 0,5).
  bool get annualCovered => (totalForecast - annualDemand).abs() < 0.5;

  /// Seluruh bulan tercover bila pasokan kumulatif tidak pernah kurang.
  bool get allMonthsCovered => months.every((m) => m.covered);

  double get base => annualDemand / 12;
  double get totalSurplus => months.fold(0.0, (a, m) => a + m.surplus);
  double get totalDeficit => months.fold(0.0, (a, m) => a + m.deficit);

  /// Lonjakan bulan ramai diimbangi bulan sepi dalam satu tahun.
  bool get surplusBalanced => (totalSurplus - totalDeficit).abs() < 0.01;

  /// Bulan yang kurang bila pasokan dibuat merata (tanpa rencana musiman).
  List<SeasonalMonth> get flatShortMonths =>
      months.where((m) => m.flatEndStock < -1e-6).toList();

  /// Data < 12 bulan → indeks musiman masih sementara.
  bool get preliminary => monthsWithData < 12;
}
