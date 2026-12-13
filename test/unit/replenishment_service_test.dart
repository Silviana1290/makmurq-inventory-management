import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/services/replenishment_service.dart';
import 'package:makmurq/features/eoq/services/eoq_calculator.dart';

void main() {
  group('ReplenishmentService — Persamaan (2.5) & (2.6)', () {
    test('Z untuk service level umum', () {
      expect(ReplenishmentService.zFor(95), 1.65);
      expect(ReplenishmentService.zFor(99), 2.33);
      expect(
        ReplenishmentService.zFor(1234),
        isNull,
      ); // tingkat layanan tak dikenal tidak diasumsikan
    });

    test('SS = Z × σ_d × √LT dibulatkan ke atas', () {
      // 1.65 × 2.0 × √9 = 9.9 → 10
      expect(
        ReplenishmentService.safetyStock(
          z: ReplenishmentService.zFor(95),
          demandStdDevDaily: 2.0,
          leadTimeDays: 9,
        ),
        10,
      );
      // σ = 0 → tidak ada safety stock
      expect(
        ReplenishmentService.safetyStock(
          z: ReplenishmentService.zFor(95),
          demandStdDevDaily: 0,
          leadTimeDays: 9,
        ),
        isNull,
      );
    });

    test('ROP = d̄ × LT + SS', () {
      // 2.5 × 4 + 10 = 20
      expect(
        ReplenishmentService.reorderPoint(
          dailyMean: 2.5,
          leadTimeDays: 4,
          safetyStock: 10,
        ),
        20,
      );
    });

    test('Statistik fluktuasi permintaan harian', () {
      final base = DateTime(2026, 1, 1);
      final stats = DemandStats.fromDaily([
        MapEntry(base, 3),
        MapEntry(base.add(const Duration(days: 1)), 5),
        MapEntry(base.add(const Duration(days: 2)), 4),
      ]);
      expect(stats.dailyMean, closeTo(4, 1e-9));
      // Simpangan baku SAMPEL (n − 1): sqrt(((−1)² + 1² + 0²) / 2) = 1.
      expect(stats.stdDevDaily, closeTo(1.0, 1e-9));
      expect(stats.periods.length, 1); // satu bulan yang sama
    });

    test('Hari tanpa penjualan dihitung 0 (tidak dilewati)', () {
      // Hari 1 = 6, hari 2 = tidak ada penjualan, hari 3 = 6.
      final stats = DemandStats.fromDaily([
        MapEntry(DateTime(2026, 3, 1), 6),
        MapEntry(DateTime(2026, 3, 3), 6),
      ]);
      expect(stats.dailyMean, closeTo(4, 1e-9)); // bukan 6
      // sqrt(((6−4)² + (0−4)² + (6−4)²) / 2) = sqrt(12)
      expect(stats.stdDevDaily, closeTo(3.4641, 1e-3));
    });

    test('Beberapa penjualan pada hari yang sama dijumlahkan', () {
      final stats = DemandStats.fromDaily([
        MapEntry(DateTime(2026, 3, 1, 9, 30), 2),
        MapEntry(DateTime(2026, 3, 1, 15, 10), 3),
        MapEntry(DateTime(2026, 3, 2, 11, 0), 5),
      ]);
      // Dua hari, masing-masing 5 → rata-rata 5, simpangan baku 0.
      expect(stats.dailyMean, closeTo(5, 1e-9));
      expect(stats.stdDevDaily, closeTo(0, 1e-9));
    });

    test('Rentang hari dapat diperpanjang sampai hari ini (to)', () {
      final stats = DemandStats.fromDaily(
        [MapEntry(DateTime(2026, 3, 1), 10)],
        to: DateTime(2026, 3, 5), // 5 hari: 10, 0, 0, 0, 0
      );
      expect(stats.dailyMean, closeTo(2, 1e-9));
    });

    test('Rata-rata bergerak 3 periode & penandaan periode ramai', () {
      final base = DateTime(2026, 1, 15);
      final entries = <MapEntry<DateTime, int>>[];
      for (var m = 0; m < 5; m++) {
        for (var d = 0; d < 4; d++) {
          entries.add(
            MapEntry(
              DateTime(base.year, base.month + m, base.day + d),
              m == 3 ? 20 : 5, // bulan ke-4 jauh lebih ramai
            ),
          );
        }
      }
      final stats = DemandStats.fromDaily(entries);
      // 3 bulan terakhir: 20 + 80 + 20 (total bulanan) → MA-3 = 40.
      expect(stats.movingAverage, closeTo(40, 1e-6));
      expect(stats.flaggedPeriods.length, 1);
      expect(stats.flaggedPeriods.single.label, '2026-04');
    });
  });

  group('EoqCalculator — konsistensi dasar', () {
    test('Q* meminimalkan TIC (cek turunan: Q* saat ordering = holding)', () {
      const input = EoqInput(
        demand: 1200,
        orderCost: 100000,
        itemCost: 50000,
        holdingRate: 0.2,
      );
      final r = EoqCalculator.calculate(input);
      final ordering = (input.demand / r.qFinal) * input.orderCost;
      final holding = (r.qFinal / 2) * input.holdingCost;
      // Pada Q optimum kedua komponen hampir sama.
      expect((ordering - holding).abs(), lessThan(input.orderCost));
      expect(r.frequencyPerYear, closeTo(input.demand / r.qFinal, 1e-9));
      expect(r.intervalDays, closeTo(365 / r.frequencyPerYear, 1e-9));
    });
  });
}
