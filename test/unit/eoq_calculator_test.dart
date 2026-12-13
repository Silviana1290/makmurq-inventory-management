import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/services/eoq_calculator.dart';

void main() {
  // Kasus Bab IV — Kurma Libya Madu 5 kg:
  // D = 113 dus, S = Rp17.582, C = Rp210.000, i = 20% → H = Rp42.000
  const input = EoqInput(
    demand: 113,
    orderCost: 17582,
    itemCost: 210000,
    holdingRate: 0.20,
  );

  test('H = C × i', () {
    expect(input.holdingCost, 42000);
  });

  test('Q* = sqrt(2DS/H) ≈ 9.73 dan dibulatkan 10 dus', () {
    final r = EoqCalculator.calculate(input);
    expect(r.qStar, closeTo(9.73, 0.01));
    expect(r.qFinal, 10);
  });

  test('TIC (Q bulat 10) dan total biaya dengan pembelian', () {
    final r = EoqCalculator.calculate(input);
    // (113/10)*17582 + (10/2)*42000 = 198.676,6 + 210.000 = 408.676,6
    expect(r.tic, closeTo(408677, 1));
    // + D×C = 113 × 210.000 = 23.730.000 → 24.138.676,6 (sesuai dokumen 24.138.677)
    expect(r.totalCostWithPurchase, closeTo(24138677, 1));
  });

  test('Frekuensi dan interval', () {
    final r = EoqCalculator.calculate(input);
    expect(r.frequencyPerYear, closeTo(11.30, 0.001));
    expect(r.intervalDays, closeTo(32.3, 0.01));
  });

  test('Penghematan vs pola lama Q aktual = 3 dus ≈ 43,7%', () {
    final r = EoqCalculator.calculate(input, actualQty: 3);
    expect(r.savingPercent, closeTo(43.7, 0.1));
  });

  test('S = 0 (Q* = 0) tidak menyebabkan pembagian nol; Q minimal 1', () {
    final r = EoqCalculator.calculate(
      const EoqInput(demand: 100, orderCost: 0, itemCost: 1000, holdingRate: .2),
    );
    expect(r.qFinal, 1);
    expect(r.tic.isFinite, isTrue);
  });

  test('Q bulat dipilih dari biaya relevan terendah (floor vs ceil)', () {
    // Q* = 9.73 → kandidat 9 dan 10; biaya relevan Q=10 lebih murah.
    final q = EoqCalculator.roundQByRelevantCost(
      qStarValue: 9.73,
      demand: 113,
      orderCost: 17582,
      holdingCost: 42000,
    );
    expect(q, 10);
  });

  test('Input tidak valid ditolak', () {
    expect(
      () => EoqCalculator.calculate(
        const EoqInput(demand: 0, orderCost: 1, itemCost: 1, holdingRate: .1),
      ),
      throwsArgumentError,
    );
    expect(
      () => EoqCalculator.calculate(
        const EoqInput(demand: 10, orderCost: 1, itemCost: 1, holdingRate: 0),
      ),
      throwsArgumentError,
    );
  });
}
