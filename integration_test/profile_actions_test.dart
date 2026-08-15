import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/auth/data/models/user_model.dart';
import 'package:locallink/features/auth/presentation/pages/auth_welcome_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Profile Actions Integration Test (Authenticated)', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});

      final prefs = await SharedPreferences.getInstance();
      await getIt<AuthLocalDataSource>().saveToken('valid_mock_access');
      await getIt<AuthLocalDataSource>().saveRefreshToken('valid_mock_refresh');
      await getIt<AuthLocalDataSource>().saveUser(
        UserModel.fromJson({
          'id': 1,
          'name': 'Авторизованный Юзер',
          'phone': '998900000000',
          'isAgent': false,
          'agentStatus': 'none',
        }),
      );
      getIt<DioClient>().setAuthToken('valid_mock_access');

      AppHarness.dioAdapter.onGet(
        '/auth/me',
        (s) => s.reply(200, {
          'id': 1,
          'name': 'Авторизованный Юзер',
          'phone': '998900000000',
        }),
      );
      AppHarness.dioAdapter.onGet(
        '/user/profile/review-stats',
        (s) => s.reply(200, {'reviews': [], 'rating': 5.0}),
      );

      AppHarness.dioAdapter.onGet(
        RegExp(r'.*/categories.*'),
        (s) => s.reply(200, {'data': [], 'version': '1'}),
      );
      AppHarness.dioAdapter.onGet(
        '/jobs',
        (s) => s.reply(200, {'data': [], 'meta': {}}),
      );
      AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));
      AppHarness.dioAdapter.onGet(
        '/chat/conversations',
        (s) => s.reply(200, {'items': []}),
      );

      AppHarness.dioAdapter.onPost(
        '/auth/logout',
        (s) => s.reply(200, {'success': true}),
      );
    });

    testWidgets('Profile Viewing and Logout Process', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();

      expect(find.text('Авторизованный Юзер'), findsOneWidget);
      expect(find.text('Войти'), findsNothing);

      final logoutButton = find.byKey(const ValueKey('logout_button'));
      ;

      await tester.ensureVisible(logoutButton);
      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      final confirmDialogButton = find.text('Выйти');
      await tester.tap(confirmDialogButton.last);
      await tester.pumpAndSettle();

      expect(getIt<AuthLocalDataSource>().getToken(), isNull);
      expect(find.byType(AuthWelcomePage), findsOneWidget);
    });

    testWidgets('Change App Language', (tester) async {
      await AppHarness.pumpApp(tester);
      await tester.pumpAndSettle();

      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();

      final languageTile = find.byKey(const ValueKey('language_settings_tile'));

      if (languageTile.evaluate().isNotEmpty) {
        await tester.ensureVisible(languageTile);
        await tester.tap(languageTile);
        await tester.pumpAndSettle();

        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();

        expect(find.text('Jobs'), findsOneWidget);
      }
    });
  });
}
