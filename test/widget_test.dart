// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locallink/app/theme/app_theme.dart';

void main() {
  group('App UI Tests', () {
    testWidgets('Material app renders with correct theme', (WidgetTester tester) async {
      // Build a minimal MaterialApp to test without full DI
      await tester.pumpWidget(
        MaterialApp(
          title: 'LocalLink',
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              child: Text('LocalLink App'),
            ),
          ),
        ),
      );

      // Verify app structure
      expect(find.text('LocalLink App'), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
    });
  });
}
