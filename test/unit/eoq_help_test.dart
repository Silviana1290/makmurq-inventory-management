import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/widgets/eoq_help.dart';

void main() {
  test('id topik bantuan unik dan lengkap', () {
    final ids = eoqHelpTopics.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length);
    for (final id in ['d', 's', 'h', 'q', 'tic', 'n', 't', 'stat', 'lt', 'ss', 'rop', 'status']) {
      expect(ids, contains(id));
    }
    for (final t in eoqHelpTopics) {
      expect(t.formula, isNotEmpty);
      expect(t.how, isNotEmpty);
      expect(t.example, isNotEmpty);
    }
  });
}
