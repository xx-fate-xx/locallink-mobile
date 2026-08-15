import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:dio/dio.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/auth/presentation/pages/login_page.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Full Auth Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt<AuthLocalDataSource>().clear();

      AppHarness.dioAdapter.onPost(
        '/auth/phone/send-otp',
        (server) => server.reply(200, {
          'success': true,
        }, delay: const Duration(milliseconds: 500)),
      );

      AppHarness.dioAdapter.onPost(
        '/auth/phone/verify-otp-only',
        (server) => server.reply(200, {
          'success': true,
        }, delay: const Duration(milliseconds: 500)),
      );

      AppHarness.dioAdapter.onPost(
        '/auth/phone/login',
        (server) => server.reply(200, {
          'access_token': 'mocked_jwt_token',
          'user': {
            'id': 1,
            'name': 'Test User',
            'phone': '998912345678',
            'avatarUrl': null,
          },
        }, delay: const Duration(milliseconds: 500)),
      );
    });

    testWidgets('Full auth cycle', (tester) async {
      print('--- Starting pumpApp ---');
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      print('--- pumpApp done ---');

      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      expect(find.byKey(const ValueKey('phone')), findsOneWidget);

      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));
 
      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('otp')),
      );
 
      expect(find.byKey(const ValueKey('otp')), findsOneWidget);
 
      final otpField = find.byKey(const ValueKey('otp'));
      await tester.enterText(otpField, '111111');
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('password')),
      );
 
      expect(find.byKey(const ValueKey('password')), findsOneWidget);
 
      final passwordField = find.byKey(const ValueKey('password'));
      await tester.enterText(passwordField, '123123Aa');
      await tester.pump(const Duration(milliseconds: 500));
      
      // After entering password, find the submit button on LoginPage and tap
      final loginSubmitButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(loginSubmitButton);
      await tester.pumpAndSettle();
      
      // Wait for the login process to complete and the password field to disappear
      await AppHarness.pumpUntilGone(tester, find.byKey(const ValueKey('password')));

      // Wait for navigation transition to finish
      await tester.pump(const Duration(seconds: 2));

      // The app redirects to the main route (which defaults to Jobs tab).
      // We need to tap the profile tab again to see the user profile.
      await tester.tap(find.byKey(const ValueKey('nav_tab_5')));
      await tester.pumpAndSettle();

      await AppHarness.pumpUntilFound(tester, find.text('Test User'));

      expect(find.text('Test User'), findsWidgets);
    });

    testWidgets('Empty fields validation (Negative Test)', (tester) async {
      print('--- Starting Empty fields validation test ---');
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      expect(find.byKey(const ValueKey('phone')), findsOneWidget);

      // Tap send code button with empty phone field
      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();

      // Verify that transition did not occur (we are still on the phone step of LoginPage)
      expect(find.byKey(const ValueKey('otp')), findsNothing);
      expect(find.byKey(const ValueKey('phone')), findsOneWidget);

      // Fill in phone to proceed to OTP
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('otp')),
      );

      expect(find.byKey(const ValueKey('otp')), findsOneWidget);

      // Proceed to password step
      final otpField = find.byKey(const ValueKey('otp'));
      await tester.enterText(otpField, '111111');
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('password')),
      );

      expect(find.byKey(const ValueKey('password')), findsOneWidget);

      // Tap login submit button with empty password field
      final loginSubmitButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(loginSubmitButton);
      await tester.pumpAndSettle();

      // Verify that we stay on the password step
      expect(find.byKey(const ValueKey('password')), findsOneWidget);
    });

    testWidgets('Invalid credentials API error (Negative Test)', (tester) async {
      // Mock login failure (422 Invalid Credentials)
      AppHarness.dioAdapter.onPost(
        '/auth/phone/login',
        (server) => server.reply(422, {
          'message': 'Неверный пароль',
        }, delay: const Duration(milliseconds: 500)),
      );

      print('--- Starting Invalid credentials API error test ---');
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      expect(find.byKey(const ValueKey('phone')), findsOneWidget);

      // Enter phone
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('otp')),
      );

      expect(find.byKey(const ValueKey('otp')), findsOneWidget);

      // Enter OTP
      final otpField = find.byKey(const ValueKey('otp'));
      await tester.enterText(otpField, '111111');
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('password')),
      );

      expect(find.byKey(const ValueKey('password')), findsOneWidget);

      // Enter incorrect password
      final passwordField = find.byKey(const ValueKey('password'));
      await tester.enterText(passwordField, 'wrong_password');
      await tester.pump(const Duration(milliseconds: 500));

      // Tap login submit button
      final loginSubmitButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(loginSubmitButton);
      await tester.pumpAndSettle();

      // Expect we stay on the login (password) screen, and a snackbar showing the error message appears
      expect(find.byKey(const ValueKey('password')), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Неверный пароль'), findsOneWidget);
    });

    testWidgets('429 Too Many Requests on Login (Negative Test)', (tester) async {
      // Mock login failure (429 Too Many Requests)
      AppHarness.dioAdapter.onPost(
        '/auth/phone/login',
        (server) => server.reply(429, {
          'message': 'Слишком много запросов. Попробуйте позже',
        }, delay: const Duration(milliseconds: 500)),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      // Enter phone
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('otp')),
      );

      // Enter OTP
      final otpField = find.byKey(const ValueKey('otp'));
      await tester.enterText(otpField, '111111');
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('password')),
      );

      // Enter password
      final passwordField = find.byKey(const ValueKey('password'));
      await tester.enterText(passwordField, '123123Aa');
      await tester.pump(const Duration(milliseconds: 500));

      // Tap login submit button
      final loginSubmitButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(loginSubmitButton);
      await tester.pumpAndSettle();

      // Expect a snackbar showing the too many requests warning appears
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Слишком много запросов. Попробуйте позже'), findsOneWidget);
    });

    testWidgets('Connection Timeout on Send OTP (Negative Test)', (tester) async {
      // Mock Send OTP timeout
      AppHarness.dioAdapter.onPost(
        '/auth/phone/send-otp',
        (server) => server.throws(
          500,
          DioException(
            requestOptions: RequestOptions(path: '/auth/phone/send-otp'),
            type: DioExceptionType.connectionTimeout,
            error: 'Connection Timeout',
          ),
        ),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      // Enter phone
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      // Tap send code button
      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();

      // Expect a SnackBar showing the connection timeout error message
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text('Connection timeout. Is the server running on 0.0.0.0:8000?'),
        findsOneWidget,
      );
    });

    testWidgets('Letters and special characters filtering in phone input (Validation)', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      // Enter letters and special characters mixed with digits
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, 'abc!#%901234567');
      await tester.pumpAndSettle();

      // Get the value of phone field. It should filter out non-digits, resulting in formatted '90 123-45-67'
      final TextField phoneTextField = tester.widget<TextField>(
        find.descendant(
          of: phoneField,
          matching: find.byType(TextField),
        ),
      );
      expect(phoneTextField.controller?.text, equals('90 123-45-67'));
    });

    testWidgets('Weak/empty password verification (Validation)', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      // Enter phone and proceed
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('otp')),
      );

      // Enter OTP
      final otpField = find.byKey(const ValueKey('otp'));
      await tester.enterText(otpField, '111111');
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('password')),
      );

      // Submit button should be disabled for empty password
      final loginSubmitButtonFinder = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      ElevatedButton loginSubmitButton = tester.widget<ElevatedButton>(loginSubmitButtonFinder);
      expect(loginSubmitButton.onPressed, isNull);

      // Enter spaces/empty chars
      final passwordField = find.byKey(const ValueKey('password'));
      await tester.enterText(passwordField, '    ');
      await tester.pumpAndSettle();

      loginSubmitButton = tester.widget<ElevatedButton>(loginSubmitButtonFinder);
      expect(loginSubmitButton.onPressed, isNull);
    });

    testWidgets('422 Backend Validation on Send OTP (Negative Test)', (tester) async {
      // Mock Send OTP returning 422 validation failure
      AppHarness.dioAdapter.onPost(
        '/auth/phone/send-otp',
        (server) => server.reply(422, {
          'message': 'Недопустимый формат номера телефона',
        }, delay: const Duration(milliseconds: 500)),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Go to Profile screen
      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(tester, find.text('Войти'));

      // Click Sign In button to open LoginPage
      final loginButton = find.text('Войти');
      await tester.tap(loginButton.first);
      await tester.pumpAndSettle();
      await AppHarness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('phone')),
      );

      // Enter phone
      final phoneField = find.byKey(const ValueKey('phone'));
      await tester.enterText(phoneField, '912345678');
      await tester.pump(const Duration(milliseconds: 500));

      // Tap send code button
      final sendCodeButton = find.descendant(
        of: find.byType(LoginPage),
        matching: find.byType(ElevatedButton),
      );
      await tester.tap(sendCodeButton);
      await tester.pumpAndSettle();

      // Expect a SnackBar showing the backend error message
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Недопустимый формат номера телефона'), findsOneWidget);
    });
  });
}
