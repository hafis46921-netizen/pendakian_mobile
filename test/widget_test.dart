import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pendakian/theme/app_theme.dart';
import 'package:pendakian/widgets/status_badge.dart';

void main() {
  testWidgets('StatusBadge menampilkan label status', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: StatusBadge(label: 'Menunggu', tone: BadgeTone.warning),
          ),
        ),
      ),
    );

    expect(find.text('Menunggu'), findsOneWidget);
  });
}
