import 'dart:math' as math;

class EoqInput {
  const EoqInput({
    required this.demand,
    required this.orderCost,
    required this.itemCost,
    required this.holdingRate,
  });

  final double demand; // D
  final double orderCost; // S
  final double itemCost; // C
  final double holdingRate; // i

  double get holdingCost => itemCost * holdingRate; // H = C × i
}

class EoqResult {
  const EoqResult({
    required this.qStar,
    required this.qFinal,
    required this.orderingCost,
    required this.holdingCost,
    required this.tic,
    required this.totalCostWithPurchase,
    required this.frequencyPerYear,
    required this.intervalDays,
    this.actualQty,
    this.savingPercent,
  });

  final double qStar;
  final int qFinal;
  final double orderingCost, holdingCost, tic, totalCostWithPurchase;
  final double frequencyPerYear, intervalDays;
  final double? actualQty;
  final double? savingPercent;
}

class EoqCalculator {
  EoqCalculator._();

  /// Q* = √(2DS / H)
  static double qStar({
    required double demand,
    required double orderCost,
    required double holdingCost,
  }) => math.sqrt(2 * demand * orderCost / holdingCost);

  /// Biaya relevan tahunan = (D/Q)S + (Q/2)H — tanpa biaya pembelian DC.
  /// (Pada hasil akhir, TIC aplikasi = biaya relevan + D×C; lihat
  /// [EoqResult.totalCostWithPurchase].)
  static double tic({
    required double demand,
    required double orderCost,
    required double holdingCost,
    required double q,
  }) => (demand / q) * orderCost + (q / 2) * holdingCost;

  /// Biaya relevan untuk satu Q bulat: biaya pemesanan + biaya penyimpanan.
  static double relevantCost({
    required double demand,
    required double orderCost,
    required double holdingCost,
    required int q,
  }) => (demand / q) * orderCost + (q / 2.0) * holdingCost;

  /// Pembulatan Q* ke unit kemasan utuh berdasarkan PERBANDINGAN BIAYA
  /// RELEVAN pada kandidat floor dan ceil — sesuai subbab 4.4.3 proposal
  /// (bukan pembulatan matematika ke bilangan terdekat).
  /// Komponen biaya pembelian DC tidak ikut dibandingkan karena nilainya
  /// sama pada kedua kandidat. Bila biaya sama, dipilih kuantitas lebih
  /// kecil untuk menekan modal dan risiko umur simpan.
  static int roundQByRelevantCost({
    required double qStarValue,
    required double demand,
    required double orderCost,
    required double holdingCost,
  }) {
    // Q minimal 1 unit. Bila S = 0 maka Q* = 0; kandidat atas tidak boleh
    // lebih kecil dari kandidat bawah (hindari pembagian dengan nol).
    final lo = qStarValue.floor().clamp(1, 1 << 31).toInt();
    final hi = math.max(lo, qStarValue.ceil());
    if (lo == hi) return lo;
    final cLo = relevantCost(
      demand: demand,
      orderCost: orderCost,
      holdingCost: holdingCost,
      q: lo,
    );
    final cHi = relevantCost(
      demand: demand,
      orderCost: orderCost,
      holdingCost: holdingCost,
      q: hi,
    );
    return cHi < cLo ? hi : lo;
  }

  static EoqResult calculate(EoqInput input, {double? actualQty}) {
    if (!input.demand.isFinite || input.demand <= 0) {
      throw ArgumentError('D (permintaan) harus berupa angka terbatas dan > 0');
    }
    if (!input.orderCost.isFinite || input.orderCost < 0) {
      throw ArgumentError(
        'S (biaya pesan) harus berupa angka terbatas dan tidak boleh negatif',
      );
    }
    if (!input.itemCost.isFinite || input.itemCost <= 0) {
      throw ArgumentError(
        'C (harga satuan) harus berupa angka terbatas dan > 0',
      );
    }
    if (!input.holdingRate.isFinite || input.holdingRate <= 0) {
      throw ArgumentError(
        'i (biaya simpan %) harus berupa angka terbatas dan > 0',
      );
    }

    final h = input.holdingCost;
    final qs = qStar(
      demand: input.demand,
      orderCost: input.orderCost,
      holdingCost: h,
    );
    final qFinal = roundQByRelevantCost(
      qStarValue: qs,
      demand: input.demand,
      orderCost: input.orderCost,
      holdingCost: h,
    );
    final ordering = (input.demand / qFinal) * input.orderCost;
    final holding = (qFinal / 2) * h;
    final tic = ordering + holding;
    final total = tic + input.demand * input.itemCost;
    final frequency = input.demand / qFinal;
    final interval = 365 / frequency;

    double? saving;
    if (actualQty != null && (!actualQty.isFinite || actualQty <= 0)) {
      throw ArgumentError(
        'Kuantitas aktual harus berupa angka terbatas dan > 0',
      );
    }
    if (actualQty != null) {
      final ticActual =
          (input.demand / actualQty) * input.orderCost + (actualQty / 2) * h;
      saving = (ticActual - tic) / ticActual * 100;
    }

    return EoqResult(
      qStar: qs,
      qFinal: qFinal,
      orderingCost: ordering,
      holdingCost: holding,
      tic: tic,
      totalCostWithPurchase: total,
      frequencyPerYear: frequency,
      intervalDays: interval,
      actualQty: actualQty,
      savingPercent: saving,
    );
  }
}
