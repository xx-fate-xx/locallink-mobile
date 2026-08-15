import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Guest Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt<AuthLocalDataSource>().clear();

      AppHarness.dioAdapter.onPost(
        '/support/guest',
        (server) => server.reply(200, {
          'id': 'guest_conversation_1',
          'device_id': 'mocked_device_id',
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/support/guest/messages',
        (server) => server.reply(200, []),
      );
    });

    testWidgets('Guest Startup and Navigation (Public vs Protected)', (
      tester,
    ) async {
      print('--- Starting Guest Navigation Test ---');
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nav_tab_0')), findsOneWidget);

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pumpAndSettle();

      expect(find.text('Добро пожаловать в LocalLink!'), findsNothing);

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pumpAndSettle();
      expect(find.text('Добро пожаловать в LocalLink!'), findsNothing);

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pumpAndSettle();
      expect(find.text('Добро пожаловать в LocalLink!'), findsNothing);

      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();

      await AppHarness.pumpUntilFound(
        tester,
        find.text('Добро пожаловать в LocalLink!'),
      );
      expect(find.text('Добро пожаловать в LocalLink!'), findsOneWidget);
      expect(find.text('Войти'), findsWidgets);
    });

    testWidgets('Guest Support Chat access', (tester) async {
      print('--- Starting Guest Support Chat Test ---');
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final chatTab = find.byKey(const ValueKey('nav_tab_4'));
      await tester.tap(chatTab);
      await tester.pumpAndSettle();

      expect(find.text('Добро пожаловать в LocalLink!'), findsNothing);

      final supportChatRow = find.byIcon(Icons.support_agent_rounded);
      await AppHarness.pumpUntilFound(tester, supportChatRow);
      expect(supportChatRow, findsOneWidget);

      await tester.tap(supportChatRow);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsWidgets);

      expect(find.text('Добро пожаловать в LocalLink!'), findsNothing);
    });
  });
}
