import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/auth/data/models/user_model.dart';
import 'package:locallink/features/jobs/presentation/widgets/job_card.dart';
import 'package:locallink/features/jobs/presentation/pages/job_details_page.dart';
import 'package:locallink/features/jobs/presentation/bloc/jobs_list/jobs_list_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Jobs Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt<AuthLocalDataSource>().clear();

      AppHarness.dioAdapter.onGet(
        '/jobs/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs/categories',
        (s) => s.reply(200, {
          'data': [
            {
              'id': 'cat_1',
              'name': 'Строительство',
              'level': 1,
              'isLeaf': false,
              'children': [
                {
                  'id': 'cat_1_1',
                  'name': 'Ремонт квартир',
                  'level': 2,
                  'isLeaf': true,
                  'children': [],
                },
              ],
            },
            {
              'id': 'cat_2',
              'name': 'IT',
              'level': 1,
              'isLeaf': true,
              'children': [],
            },
          ],
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/jobs',
        (s) => s.reply(200, {
          'data': [
            {
              'id': '1',
              'title': 'Test Job 1',
              'price': 1000,
              'currency': 'UZS',
              'categoryId': 'cat_1_1',
              'categoryName': 'Ремонт квартир',
              'jobType': 'one_time',
              'status': 'ACTIVE',
              'ownerName': 'Test Owner',
              'ownerAvatarUrl': null,
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
            },
          ],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      // Mock specific job details request
      AppHarness.dioAdapter.onGet(
        '/jobs/1',
        (s) => s.reply(200, {
          'data': {
            'id': '1',
            'title': 'Test Job 1',
            'price': 1000,
            'currency': 'UZS',
            'categoryId': 'cat_1_1',
            'categoryName': 'Ремонт квартир',
            'jobType': 'one_time',
            'status': 'ACTIVE',
            'ownerName': 'Test Owner',
            'ownerAvatarUrl': null,
            'isMine': false,
            'createdAt': DateTime.now().toIso8601String(),
            'description': 'Test Detailed Description for Job 1',
            'location': 'Test Location',
            'latitude': 41.2995,
            'longitude': 69.2401,
            'workersNeeded': 1,
            'resolvedPhoneNumber': '+998901234567',
          },
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/jobs/1/applications',
        (s) => s.reply(200, []),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs/1/similar',
        (s) => s.reply(200, {'data': []}),
      );

      AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));
      AppHarness.dioAdapter.onGet(
        '/market/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/categories',
        (s) => s.reply(200, {'data': []}),
      );
      AppHarness.dioAdapter.onGet(
        '/services/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/services/categories',
        (s) => s.reply(200, {'data': []}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/products',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
      AppHarness.dioAdapter.onGet(
        '/services',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
    });

    testWidgets('Jobs tab loading and rendering', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 2));

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pump(const Duration(seconds: 2));

      // Select category 'Строительство' -> 'Ремонт квартир' to render feed
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Test Job 1'));
      expect(find.text('Test Job 1'), findsWidgets);
    });

    testWidgets('Jobs List and Category Tree Navigation', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      expect(find.text('Строительство'), findsOneWidget);
      expect(find.text('IT'), findsOneWidget);

      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      expect(find.text('Ремонт квартир'), findsWidgets);
      expect(find.text('IT'), findsNothing);

      final repairCategory = find.text('Ремонт квартир');
      await tester.tap(repairCategory.last);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(JobCard), findsWidgets);

      final closeButton = find.byIcon(Icons.close_rounded);
      if (closeButton.evaluate().isNotEmpty) {
        await tester.tap(closeButton.first);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('IT'), findsOneWidget);
      }
    });

    testWidgets('Job Details and Respond (Guest)', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pump(const Duration(seconds: 1));
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));

      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));
      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      final jobCard = find.byType(JobCard);
      expect(jobCard, findsWidgets);

      await tester.ensureVisible(jobCard.first);
      await tester.pump(const Duration(seconds: 1));

      final viewButton = find.descendant(
        of: jobCard.first,
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(viewButton);
      await tester.pump(const Duration(seconds: 2));

      expect(find.textContaining('Test Job 1'), findsWidgets);

      final context = tester.element(find.byType(JobDetailsPage).first);
      final l10n = AppLocalizations.of(context)!;
      final actionButton = find.text(l10n.jobsActionsTitle);

      expect(actionButton, findsOneWidget);
      await tester.tap(actionButton);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ElevatedButton), findsWidgets);
    });

    testWidgets('Post Job Validation Error', (tester) async {
      await getIt<AuthLocalDataSource>().saveToken('mock_access');
      await getIt<AuthLocalDataSource>().saveRefreshToken('mock_refresh');
      await getIt<AuthLocalDataSource>().saveUser(UserModel.fromJson({
        'id': 1,
        'name': 'Test User',
        'phone': '1234567890',
        'isAgent': false,
        'agentStatus': 'none'
      }));

      AppHarness.dioAdapter.onGet('/auth/me', (s) => s.reply(200, {
        'id': 1,
        'phone': '1234567890',
        'name': 'Test User',
      }));

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final context = tester.element(find.byType(Scaffold).first);
      final l10n = AppLocalizations.of(context)!;

      final plusButton = find.byKey(const ValueKey('plus_action_button'));
      expect(plusButton, findsOneWidget);
      await tester.tap(plusButton);
      await tester.pump(const Duration(seconds: 1));

      final postJobText = find.text(l10n.plusPostJobTitle);
      await AppHarness.pumpUntilFound(tester, postJobText);
      await tester.tap(postJobText);
      await tester.pump(const Duration(seconds: 1));

      final publishButton = find.text(l10n.commonPublish);
      await AppHarness.pumpUntilFound(tester, publishButton);
      
      await tester.ensureVisible(publishButton);
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(publishButton);
      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining(l10n.jobsErrorEnterTitle), findsWidgets);
    });

    testWidgets('Jobs List 500 Internal Server Error (Negative Test)', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/jobs',
        (s) => s.reply(500, {'message': 'Ошибка сервера'}),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Строительство' -> 'Ремонт квартир'
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ошибка сервера'));
      expect(find.text('Ошибка сервера'), findsWidgets);
    });

    testWidgets('Jobs List Empty State (Empty State)', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/jobs',
        (s) => s.reply(200, {
          'data': [],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Строительство' -> 'Ремонт квартир'
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      final context = tester.element(find.byKey(const ValueKey('nav_tab_1')));
      final l10n = AppLocalizations.of(context)!;

      await AppHarness.pumpUntilFound(tester, find.text(l10n.jobsNoJobsFound));
      expect(find.text(l10n.jobsNoJobsFound), findsWidgets);
    });
  });
}
