import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:locallink/features/auth/presentation/pages/login_page.dart';
import 'package:locallink/features/jobs/presentation/pages/job_details_page.dart';
import 'package:locallink/features/jobs/presentation/widgets/job_card.dart';
import 'package:locallink/features/jobs/presentation/widgets/job_category_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../test/helpers/app_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('E2E Real Server Integration Test', () {
    setUp(() async {
      await getIt.reset();
      await Hive.initFlutter();
      SharedPreferences.setMockInitialValues({'app_language_code': 'ru'});
      await configureDependencies();

      getIt<DioClient>().setBaseUrlOverride('http://10.0.2.2:8000/api');
    });

    testWidgets('E2E: Login -> View Jobs -> View Job Details', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final profileTab = find.byKey(const ValueKey('nav_tab_5'));
      await tester.tap(profileTab);
      await tester.pumpAndSettle();

      final loginButtonFinder = find.text('Войти');
      if (loginButtonFinder.evaluate().isNotEmpty) {
        await tester.tap(loginButtonFinder.first);
        await tester.pumpAndSettle();

        await AppHarness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('phone')),
        );
        final phoneField = find.byKey(const ValueKey('phone'));
        await tester.enterText(phoneField, '912345678');
        await tester.pump(const Duration(milliseconds: 500));

        final sendCodeButton = find.descendant(
          of: find.byType(LoginPage),
          matching: find.byType(ElevatedButton),
        );
        await tester.tap(sendCodeButton);
        await tester.pump(const Duration(milliseconds: 500));

        await AppHarness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('otp')),
        );
        final otpField = find.byKey(const ValueKey('otp'));
        await tester.enterText(otpField, '111111');
        await tester.pump(const Duration(milliseconds: 500));

        await AppHarness.pumpUntilGone(
          tester,
          find.byKey(const ValueKey('otp')),
        );

        await AppHarness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('password')),
        );
        final passwordField = find.byKey(const ValueKey('password'));
        await tester.enterText(passwordField, '123123Aa');
        await tester.pump(const Duration(milliseconds: 500));

        final loginSubmitButton = find.descendant(
          of: find.byType(LoginPage),
          matching: find.byType(ElevatedButton),
        );
        await tester.tap(loginSubmitButton);
        await tester.pump(const Duration(milliseconds: 500));

        await AppHarness.pumpUntilGone(
          tester,
          find.byKey(const ValueKey('password')),
        );
        await tester.pump(const Duration(seconds: 2));
      }

      final jobsTab = find.byKey(const ValueKey('nav_tab_1'));
      await tester.tap(jobsTab);
      await tester.pumpAndSettle();

      await AppHarness.pumpUntilFound(
        tester,
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'JobCategoryCard',
        ),
      );
      final rootCards = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'JobCategoryCard',
      );
      final dynamic firstRoot = rootCards.first.evaluate().single.widget;
      debugPrint('🧪 Tapping root category: ${firstRoot.category.name}');
      await tester.tap(rootCards.first);
      await tester.pump(const Duration(seconds: 1));

      final viewAllButton = find.byIcon(Icons.list_alt_rounded);
      if (viewAllButton.evaluate().isNotEmpty) {
        debugPrint('🧪 Tapping "View all in section" button');
        await tester.tap(viewAllButton);
        await tester.pump(const Duration(seconds: 2));
      } else {
        debugPrint('🧪 "View all" not found, drilling into subcategories');
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          if (find.byType(JobCard).evaluate().isNotEmpty) break;

          final subCards = find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'JobCategoryCard',
          );
          if (subCards.evaluate().isNotEmpty) {
            await tester.tap(subCards.first);
            await tester.pump(const Duration(seconds: 1));
            final viewAll2 = find.byIcon(Icons.list_alt_rounded);
            if (viewAll2.evaluate().isNotEmpty) {
              await tester.tap(viewAll2);
              await tester.pump(const Duration(seconds: 2));
              break;
            }
          }
        }
      }

      await AppHarness.pumpUntilFound(tester, find.byType(JobCard));
      expect(find.byType(JobCard), findsWidgets);

      final jobCard = find.byType(JobCard).first;
      await tester.ensureVisible(jobCard);
      await tester.pump(const Duration(seconds: 2));

      final viewButton = find.descendant(
        of: jobCard,
        matching: find.byType(ElevatedButton),
      );
      if (viewButton.evaluate().isNotEmpty) {
        await tester.tap(viewButton);
      } else {
        await tester.tap(jobCard);
      }
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(JobDetailsPage), findsOneWidget);
    });
  });
}
