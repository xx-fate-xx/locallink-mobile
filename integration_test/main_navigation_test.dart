import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Main Navigation Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {
        'auth_token': 'mocked_jwt_token',
        'auth_user': '{"id": 1, "name": "QA User", "phone": "998901234567"}'
      });
    });

    testWidgets('App start and tabs navigation', (tester) async {
      await AppHarness.pumpApp(tester);

      final tabs = [
        const ValueKey('nav_tab_0'),
        const ValueKey('nav_tab_1'),
        const ValueKey('nav_tab_2'),
        const ValueKey('nav_tab_3'),
        const ValueKey('nav_tab_4'),
        const ValueKey('nav_tab_5'),
      ];

      for (final key in tabs) {
        final tab = find.byKey(key);
        await tester.tap(tab);
        await tester.pump(const Duration(milliseconds: 500));
      }
    });
  });
}
