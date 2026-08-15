import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/services/presentation/pages/service_details_page.dart';
import 'package:locallink/features/services/presentation/widgets/service_card.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Services Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt<AuthLocalDataSource>().clear();

      AppHarness.dioAdapter.onGet(
        '/services/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/services/categories',
        (s) => s.reply(200, {
          'data': [
            {
              'id': 'svc_cat_1',
              'name': 'Строительство',
              'level': 1,
              'isLeaf': false,
              'children': [
                {
                  'id': 'svc_cat_1_1',
                  'name': 'Ремонт квартир',
                  'level': 2,
                  'isLeaf': true,
                  'children': [],
                },
                {
                  'id': 'svc_cat_1_2',
                  'name': 'Отделка',
                  'level': 2,
                  'isLeaf': true,
                  'children': [],
                },
              ],
            },
            {
              'id': 'svc_cat_2',
              'name': 'Уборка',
              'level': 1,
              'isLeaf': true,
              'children': [],
            },
            {
              'id': 'svc_cat_3',
              'name': 'Ремонт техники',
              'level': 1,
              'isLeaf': true,
              'children': [],
            },
          ],
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/services',
        (s) => s.reply(200, {
          'data': [
            {
              'id': '1',
              'title': 'Капитальный ремонт',
              'price': 5000,
              'currency': 'UZS',
              'categoryId': 'svc_cat_1_1',
              'categoryName': 'Ремонт квартир',
              'status': 'ACTIVE',
              'ownerName': 'Строитель Про',
              'ownerAvatarUrl': null,
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
              'latitude': 41.2995,
              'longitude': 69.2401,
              'location': 'Ташкент, Мирабад',
              'rating': 4.5,
              'reviewsCount': 12,
              'listingType': 'offer',
              'locationType': 'static',
              'schedule': [
                {'day': 'monday', 'from': '09:00', 'to': '18:00'},
                {'day': 'tuesday', 'from': '09:00', 'to': '18:00'},
              ],
            },
            {
              'id': '2',
              'title': 'Косметический ремонт',
              'price': 2000,
              'currency': 'UZS',
              'categoryId': 'svc_cat_1_1',
              'categoryName': 'Ремонт квартир',
              'status': 'ACTIVE',
              'ownerName': 'Мастер Алексей',
              'ownerAvatarUrl': null,
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
              'latitude': 41.3100,
              'longitude': 69.2500,
              'location': 'Ташкент, Юнусабад',
              'rating': 4.2,
              'reviewsCount': 8,
              'listingType': 'offer',
              'locationType': 'static',
              'schedule': [],
            },
            {
              'id': '3',
              'title': 'Генеральная уборка',
              'price': 300,
              'currency': 'UZS',
              'categoryId': 'svc_cat_2',
              'categoryName': 'Уборка',
              'status': 'ACTIVE',
              'ownerName': 'Clean Service',
              'ownerAvatarUrl': null,
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
              'latitude': 41.3200,
              'longitude': 69.2350,
              'location': 'Ташкент, Чиланзар',
              'rating': 4.8,
              'reviewsCount': 25,
              'listingType': 'offer',
              'locationType': 'static',
              'schedule': [],
            },
          ],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      // Mock specific service details request
      AppHarness.dioAdapter.onGet(
        '/services/1',
        (s) => s.reply(200, {
          'data': {
            'id': '1',
            'title': 'Капитальный ремонт',
            'description': 'Полный капитальный ремонт квартир и домов.',
            'price': 5000,
            'currency': 'UZS',
            'categoryId': 'svc_cat_1_1',
            'categoryName': 'Ремонт квартир',
            'status': 'ACTIVE',
            'ownerName': 'Строитель Про',
            'ownerAvatarUrl': null,
            'isMine': false,
            'createdAt': DateTime.now().toIso8601String(),
            'latitude': 41.2995,
            'longitude': 69.2401,
            'location': 'Ташкент, Мирабад',
            'rating': 4.5,
            'reviewsCount': 12,
            'listingType': 'offer',
            'locationType': 'static',
            'schedule': [
              {'day': 'monday', 'from': '09:00', 'to': '18:00'},
              {'day': 'tuesday', 'from': '09:00', 'to': '18:00'},
            ],
            'images': [],
          },
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/services/1/applications',
        (s) => s.reply(200, []),
      );
      AppHarness.dioAdapter.onGet(
        '/services/1/interactions',
        (s) => s.reply(200, []),
      );

      AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));
      AppHarness.dioAdapter.onGet(
        '/jobs/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs/categories',
        (s) => s.reply(200, {'data': []}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/categories',
        (s) => s.reply(200, {'data': []}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/products',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
    });

    testWidgets('Services tab loading and rendering', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 2));

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pump(const Duration(seconds: 2));

      // Root categories should be visible
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      expect(find.text('Строительство'), findsOneWidget);
      expect(find.text('Уборка'), findsOneWidget);
      expect(find.text('Ремонт техники'), findsOneWidget);
    });

    testWidgets('Services Category Tree Navigation', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      expect(find.text('Строительство'), findsOneWidget);
      expect(find.text('Уборка'), findsOneWidget);

      // Tap on 'Строительство' to see subcategories
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      // Subcategories should appear
      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      expect(find.text('Ремонт квартир'), findsWidgets);
      expect(find.text('Отделка'), findsWidgets);

      // Root categories should be gone
      expect(find.text('Уборка'), findsNothing);

      // Tap on 'Ремонт квартир' leaf to load the feed
      final repairCategory = find.text('Ремонт квартир');
      await tester.tap(repairCategory.last);
      await tester.pump(const Duration(seconds: 1));

      // Services list should appear with ServiceCard widgets
      await AppHarness.pumpUntilFound(tester, find.text('Капитальный ремонт'));
      expect(find.text('Капитальный ремонт'), findsWidgets);
      expect(find.byType(ServiceCard), findsWidgets);
    });

    testWidgets('Services List and Details (Guest)', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pump(const Duration(seconds: 1));

      // Select 'Строительство' -> 'Ремонт квартир'
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      // Find a ServiceCard and tap the View button
      final serviceCard = find.byType(ServiceCard).first;
      await tester.ensureVisible(serviceCard);
      await tester.pump(const Duration(seconds: 1));

      final viewButton = find.descendant(
        of: serviceCard,
        matching: find.byType(ElevatedButton),
      );
      expect(viewButton, findsWidgets);

      await tester.tap(viewButton.first);
      await tester.pump(const Duration(seconds: 2));

      // Should navigate to ServiceDetailsPage
      expect(find.byType(ServiceDetailsPage), findsOneWidget);

      // Check that details are loaded
      await AppHarness.pumpUntilFound(
        tester,
        find.textContaining('Полный капитальный ремонт'),
      );
      expect(
        find.textContaining('Полный капитальный ремонт'),
        findsWidgets,
      );
    });

    testWidgets('Services List 500 Internal Server Error (Negative Test)',
        (tester) async {
      AppHarness.dioAdapter.onGet(
        '/services',
        (s) => s.reply(500, {'message': 'Ошибка сервера'}),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Строительство' -> 'Ремонт квартир'
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      // Services page doesn't crash — at least one Scaffold is still visible
      expect(find.byType(Scaffold), findsWidgets);
    });

    testWidgets('Services List Empty State (Empty State)', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/services',
        (s) => s.reply(200, {
          'data': [],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final servicesTab = find.byKey(const ValueKey('nav_tab_3'));
      await tester.tap(servicesTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Строительство' -> 'Ремонт квартир'
      await AppHarness.pumpUntilFound(tester, find.text('Строительство'));
      await tester.tap(find.text('Строительство'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ремонт квартир'));
      await tester.tap(find.text('Ремонт квартир').last);
      await tester.pump(const Duration(seconds: 1));

      final context = tester.element(find.byKey(const ValueKey('nav_tab_3')));
      final l10n = AppLocalizations.of(context)!;

      await AppHarness.pumpUntilFound(
          tester, find.text(l10n.servicesNoServicesFound));
      expect(find.text(l10n.servicesNoServicesFound), findsWidgets);
    });
  });
}
