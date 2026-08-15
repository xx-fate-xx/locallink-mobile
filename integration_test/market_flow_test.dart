import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/market/presentation/pages/product_details_page.dart';
import 'package:locallink/features/market/presentation/widgets/product_card.dart';
import 'package:locallink/features/market/presentation/bloc/products_list_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Market Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt<AuthLocalDataSource>().clear();

      AppHarness.dioAdapter.onGet(
        '/jobs/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs/categories',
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
        '/jobs',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
      AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));

      AppHarness.dioAdapter.onGet(
        '/market/categories/version',
        (s) => s.reply(200, {'version': 'mock_v1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/market/categories',
        (s) => s.reply(200, {
          'data': [
            {
              'id': 'm_cat_1',
              'name': 'Электроника',
              'level': 1,
              'isLeaf': false,
              'children': [
                {
                  'id': 'm_cat_1_1',
                  'name': 'Смартфоны',
                  'level': 2,
                  'isLeaf': true,
                  'children': [],
                },
              ],
            },
          ],
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/market/products',
        (s) => s.reply(200, {
          'data': [
            {
              'id': 'prod_1',
              'title': 'iPhone 13',
              'price': 500,
              'currency': 'USD',
              'categoryId': 'm_cat_1_1',
              'categoryName': 'Смартфоны',
              'condition': 'NEW',
              'status': 'ACTIVE',
              'ownerName': 'Market Seller',
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
            },
          ],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      AppHarness.dioAdapter.onGet(
        '/market/products/prod_1',
        (s) => s.reply(200, {
          'data': {
            'id': 'prod_1',
            'title': 'iPhone 13',
            'description': 'Абсолютно новый, в коробке.',
            'price': 500,
            'currency': 'USD',
            'categoryId': 'm_cat_1_1',
            'categoryName': 'Смартфоны',
            'condition': 'NEW',
            'status': 'ACTIVE',
            'ownerName': 'Market Seller',
            'isMine': false,
            'createdAt': DateTime.now().toIso8601String(),
            'images': [],
            'location': 'Ташкент',
          },
        }),
      );
    });

    testWidgets('Market tab loading and rendering', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 2));

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pump(const Duration(seconds: 2));

      // Select category 'Электроника' -> 'Смартфоны' to render feed
      await AppHarness.pumpUntilFound(tester, find.text('Электроника'));
      await tester.tap(find.text('Электроника'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Смартфоны'));
      await tester.tap(find.text('Смартфоны').last);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('iPhone 13'));
      expect(find.text('iPhone 13'), findsWidgets);
    });

    testWidgets('Market List and Category Navigation', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Электроника'));
      expect(find.text('Электроника'), findsOneWidget);

      await tester.tap(find.text('Электроника'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Смартфоны'));
      expect(find.text('Смартфоны'), findsWidgets);

      final phoneCategory = find.text('Смартфоны');
      await tester.tap(phoneCategory.last);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ProductCard), findsWidgets);
      expect(find.text('iPhone 13'), findsWidgets);
    });

    testWidgets('Product Details and Contact Action (Guest)', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Электроника'));
      await tester.tap(find.text('Электроника'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Смартфоны'));
      await tester.tap(find.text('Смартфоны').last);
      await tester.pump(const Duration(seconds: 1));

      final productCard = find.byType(ProductCard).first;
      await tester.ensureVisible(productCard);
      await tester.pump(const Duration(seconds: 1));

      final viewButton = find.descendant(
        of: productCard,
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(viewButton);
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(ProductDetailsPage), findsOneWidget);
      await AppHarness.pumpUntilFound(
        tester,
        find.textContaining('Абсолютно новый, в коробке.'),
      );
      expect(
        find.textContaining('Абсолютно новый, в коробке.'),
        findsOneWidget,
      );

      final context = tester.element(find.byType(ProductDetailsPage).first);
      final l10n = AppLocalizations.of(context)!;
      final contactButton = find.text(l10n.marketContactSeller);

      if (contactButton.evaluate().isNotEmpty) {
        await tester.tap(contactButton);
        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(ElevatedButton), findsWidgets);
        expect(find.text('Войти'), findsWidgets);
      }
    });

    testWidgets('Market List 500 Internal Server Error (Negative Test)', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/market/products',
        (s) => s.reply(500, {'message': 'Ошибка сервера'}),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Электроника' -> 'Смартфоны' to render feed
      await AppHarness.pumpUntilFound(tester, find.text('Электроника'));
      await tester.tap(find.text('Электроника'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Смартфоны'));
      await tester.tap(find.text('Смартфоны').last);
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Ошибка сервера'));
      expect(find.text('Ошибка сервера'), findsWidgets);
    });

    testWidgets('Market List Empty State (Empty State)', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/market/products',
        (s) => s.reply(200, {
          'data': [],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      final marketTab = find.byKey(const ValueKey('nav_tab_2'));
      await tester.tap(marketTab);
      await tester.pump(const Duration(seconds: 1));

      // Select category 'Электроника' -> 'Смартфоны' to render feed
      await AppHarness.pumpUntilFound(tester, find.text('Электроника'));
      await tester.tap(find.text('Электроника'));
      await tester.pump(const Duration(seconds: 1));

      await AppHarness.pumpUntilFound(tester, find.text('Смартфоны'));
      await tester.tap(find.text('Смартфоны').last);
      await tester.pump(const Duration(seconds: 1));

      final context = tester.element(find.byKey(const ValueKey('nav_tab_2')));
      final l10n = AppLocalizations.of(context)!;

      await AppHarness.pumpUntilFound(tester, find.text(l10n.marketNoListings));
      expect(find.text(l10n.marketNoListings), findsWidgets);
    });
  });
}
