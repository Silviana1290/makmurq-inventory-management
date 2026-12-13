import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/core/widgets/empty_state.dart';

void main() {
  testWidgets('EmptyState menampilkan judul', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EmptyState(
          icon: Icons.inbox,
          title: 'Kosong',
          subtitle: 'Belum ada data',
        ),
      ),
    );
    expect(find.text('Kosong'), findsOneWidget);
    expect(find.text('Belum ada data'), findsOneWidget);
  });
}
