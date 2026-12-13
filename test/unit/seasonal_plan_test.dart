import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/services/replenishment_service.dart';
import 'package:makmurq/features/eoq/services/seasonal_plan_service.dart';

void main() {
  test('Σ prediksi bulanan = D dan bulan ramai terdeteksi', () {
    final hist = [8, 18, 22, 10, 12, 9, 8, 7, 8, 9, 10, 14];
    final periods = [
      for (var i = 0; i < 12; i++)
        DemandPeriod(
          label: '2025-${(i + 1).toString().padLeft(2, '0')}',
          qty: hist[i],
        ),
    ];
    final d = hist.reduce((a, b) => a + b).toDouble();
    final plan = SeasonalPlanService.build(
      periods: periods,
      annualDemand: d,
      q: 9,
    )!;
    expect(plan.totalForecast, closeTo(d, 0.001));
    expect(plan.annualCovered, isTrue);
    expect(plan.allMonthsCovered, isTrue);
    expect(plan.peaks.map((m) => m.month), containsAll([2, 3]));
  });
}
