import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/providers.dart';
import '../../../data/repositories/report_repository.dart';

final dashboardProvider = FutureProvider.autoDispose<DashboardSummary>(
  (ref) => ref.watch(reportRepositoryProvider).dashboard(),
);

final latestEoqProvider = FutureProvider.autoDispose<List<Map<String, Object>>>((ref) async {
  final items = await ref.watch(itemRepositoryProvider).getAll();
  final repo = ref.watch(eoqRepositoryProvider);
  final rows = <Map<String, Object>>[];
  for (final item in items.where((e) => e.isActive)) {
    final result = await repo.getActiveResult(item.id!);
    if (result != null) rows.add({'item': item.name, 'itemId': item.id!, 'q': result.qFinal, 'version': result.version, 'savedAt': result.savedAt, 'unit': item.unit});
  }
  rows.sort((a, b) => (b['savedAt'] as String).compareTo(a['savedAt'] as String));
  return rows.take(3).toList();
});
