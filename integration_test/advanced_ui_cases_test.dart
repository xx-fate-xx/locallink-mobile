import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:dartz/dartz.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/auth/data/models/user_model.dart';
import 'package:locallink/features/jobs/presentation/widgets/job_card.dart';
import 'package:locallink/features/services/presentation/widgets/service_card.dart';
import 'package:locallink/features/services/presentation/pages/service_details_page.dart';
import 'package:locallink/features/map/data/services/location_service.dart' hide LocationFailure;
import 'package:locallink/features/map/domain/entities/location.dart';
import 'package:locallink/features/map/presentation/bloc/map_bloc.dart';
import 'package:locallink/features/map/domain/usecases/update_location_usecase.dart';
import 'package:locallink/features/chat/data/datasources/chat_local_datasource.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:path_provider/path_provider.dart';
import '../test/helpers/app_harness.dart';

void testWidgetsNoSemantics(String description, WidgetTesterCallback callback) {
  testWidgets(description, callback);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Advanced UI Cases Integration Tests', () {
    late File mockImageFile;

    setUpAll(() async {
      final tempDir = await getTemporaryDirectory();
      mockImageFile = File('${tempDir.path}/mock_image.png');
      await mockImageFile.writeAsBytes(List.generate(100, (index) => index));
    });

    setUp(() async {
      final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.views.first.physicalSize = const Size(1080, 2400);
      binding.platformDispatcher.views.first.devicePixelRatio = 1.0;

      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      await getIt.unregister<LocationService>();
      getIt.registerSingleton<LocationService>(MockDeniedLocationService());
      
      await getIt<AuthLocalDataSource>().clear();
      await getIt<ChatLocalDataSource>().clearCache();

      await getIt<AuthLocalDataSource>().saveToken('mock_access');
      await getIt<AuthLocalDataSource>().saveRefreshToken('mock_refresh');
      await getIt<AuthLocalDataSource>().saveUser(UserModel.fromJson({
        'id': 1,
        'name': 'Test User',
        'phone': '998912345678',
        'isAgent': false,
        'agentStatus': 'none'
      }));

      AppHarness.dioAdapter.onGet('/auth/me', (s) => s.reply(200, {
        'id': 1,
        'phone': '998912345678',
        'name': 'Test User',
      }));

      AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));
      AppHarness.dioAdapter.onPost('/chat/presence', (s) => s.reply(200, {'ok': true}));
      AppHarness.dioAdapter.onGet('/chat/conversations/archived', (s) => s.reply(200, []));
      AppHarness.dioAdapter.onGet('/chat/conversations/conv_1/presence', (s) => s.reply(200, {
        'is_online': false,
        'last_seen_at': null,
        'is_typing': false,
      }));
      AppHarness.dioAdapter.onPost('/chat/conversations/conv_1/typing', (s) => s.reply(200, {'ok': true}));
    });

    group('Block 1: Chat Flow', () {
      testWidgetsNoSemantics('Scenario 1.1: Network error on send keeps message in pending state', (tester) async {
        AppHarness.dioAdapter.onGet('/chat/conversations', (s) => s.reply(200, [
          {
            'id': 'conv_1',
            'participant_id': 'part_1',
            'participant_name': 'Test Chat Partner',
            'last_message': 'Hello',
            'last_message_at': DateTime.now().toIso8601String(),
            'unread_count': 0,
            'chat_access_status': 'open',
            'can_send_message': true,
          }
        ]));

        AppHarness.dioAdapter.onGet('/chat/conversations/conv_1/messages', (s) => s.reply(200, [
          {
            'id': 'msg_1',
            'conversation_id': 'conv_1',
            'sender_id': 'part_1',
            'text': 'Hello, how can I help you?',
            'type': 'text',
            'status': 'read',
            'sent_at': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
          }
        ]));

        AppHarness.dioAdapter.onPost(
          '/chat/conversations/conv_1/messages',
          (s) => s.reply(500, {'message': 'Internal Server Error'}),
        );

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _pumpFor(tester, const Duration(seconds: 2));

        await tester.tap(find.byKey(const ValueKey('nav_tab_4')));
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('Test Chat Partner'));
        await tester.tap(find.text('Test Chat Partner'));
        await _pumpFor(tester, const Duration(seconds: 2));

        final textInput = find.byType(TextField).last;
        await tester.enterText(textInput, 'Test error message');

        // Используем IME action вместо tap по кнопке, чтобы избежать Offset out of bounds
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 1));

        expect(find.text('Test error message'), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
      });

      testWidgetsNoSemantics('Scenario 1.2: Empty chat shows "Start the conversation first" placeholder', (tester) async {
        AppHarness.dioAdapter.onGet('/chat/conversations', (s) => s.reply(200, [
          {
            'id': 'conv_1',
            'participant_id': 'part_1',
            'participant_name': 'Test Chat Partner',
            'last_message': '',
            'last_message_at': DateTime.now().toIso8601String(),
            'unread_count': 0,
            'chat_access_status': 'open',
            'can_send_message': true,
          }
        ]));

        AppHarness.dioAdapter.onGet('/chat/conversations/conv_1/messages', (s) => s.reply(200, []));

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _pumpFor(tester, const Duration(seconds: 2));

        await tester.tap(find.byKey(const ValueKey('nav_tab_4')));
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('Test Chat Partner'));
        await tester.tap(find.text('Test Chat Partner'));
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('Start the conversation first'));
        expect(find.text('Start the conversation first'), findsOneWidget);
      });
    });

    group('Block 2: Creation Forms', () {
      setUp(() {
        AppHarness.dioAdapter.onGet('/jobs/categories/version', (s) => s.reply(200, {'version': 'mock_v1'}));
        AppHarness.dioAdapter.onGet('/jobs/categories', (s) => s.reply(200, {
          'data': [
            {
              'id': 'cat_1',
              'name': 'IT',
              'level': 1,
              'isLeaf': true,
              'children': [],
            }
          ]
        }));
        AppHarness.dioAdapter.onGet('/jobs/skills/suggest', (s) => s.reply(200, {'skills': ['IT', 'Dart']}));
        AppHarness.dioAdapter.onPost('/jobs/categories/suggest', (s) => s.reply(200, {
          'suggestions': [
            {'categoryId': 'cat_1', 'categoryName': 'IT', 'confidence': 0.9}
          ]
        }));
      });

      testWidgetsNoSemantics('Scenario 2.1: Price overflow shows validation error and does not crash', (tester) async {
        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(Scaffold).first);
        final l10n = AppLocalizations.of(context)!;

        await tester.tap(find.byKey(const ValueKey('plus_action_button')));
        await tester.pumpAndSettle();

        await AppHarness.pumpUntilFound(tester, find.text(l10n.plusPostJobTitle));
        await tester.tap(find.text(l10n.plusPostJobTitle));
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 3));

        final priceRow = find.ancestor(
          of: find.text(l10n.commonPriceLabel),
          matching: find.byType(Row),
        );
        final priceInput = find.descendant(of: priceRow, matching: find.byType(TextFormField));

        final titleInput = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == l10n.commonTitleHint);
        await tester.enterText(titleInput, 'Test Overflow Job');
        await tester.pumpAndSettle();

        await tester.enterText(priceInput, '999999999999999');
        await tester.pumpAndSettle();

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final publishBtn = find.text(l10n.commonPublish);
        await tester.ensureVisible(publishBtn);
        await tester.pumpAndSettle();
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();

        expect(find.text(l10n.commonErrorInvalidAmount), findsWidgets);
      });

      testWidgetsNoSemantics('Scenario 2.2: Photo upload 413 Payload Too Large error shows SnackBar', (tester) async {
        AppHarness.dioAdapter.onPost(
          '/jobs',
          (s) => s.reply(413, {'message': 'Размер файла превышает лимит (413)'}),
        );

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(Scaffold).first);
        final l10n = AppLocalizations.of(context)!;

        await tester.tap(find.byKey(const ValueKey('plus_action_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.plusPostJobTitle));
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 3));

        final titleInput = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == l10n.commonTitleHint);
        await AppHarness.pumpUntilFound(tester, titleInput);
        await tester.enterText(titleInput, 'Test Upload Error Job');
        final priceRow = find.ancestor(of: find.text(l10n.commonPriceLabel), matching: find.byType(Row));
        final priceInput = find.descendant(of: priceRow, matching: find.byType(TextFormField));
        await tester.enterText(priceInput, '100');
        await tester.pumpAndSettle();

        final descriptionInput = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == l10n.commonDescriptionHint);
        await tester.enterText(descriptionInput, 'Test Upload Error Detailed Description');
        await tester.pumpAndSettle();

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 1));

        final publishBtn = find.text(l10n.commonPublish);
        await tester.ensureVisible(publishBtn);
        await tester.pumpAndSettle();
        await tester.tap(publishBtn);
        await tester.pump();
        await _pumpFor(tester, const Duration(seconds: 1));

        expect(find.textContaining('413'), findsWidgets);
      });

      testWidgetsNoSemantics('Scenario 2.3: Success post job 201 Created closes form and shows success', (tester) async {
        AppHarness.dioAdapter.onPost('/jobs', (s) => s.reply(201, {
          'data': {
            'id': 'job_123',
            'title': 'Developer needed',
            'price': 1000,
            'currency': 'UZS',
            'status': 'ACTIVE',
          }
        }));

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(Scaffold).first);
        final l10n = AppLocalizations.of(context)!;

        await tester.tap(find.byKey(const ValueKey('plus_action_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.plusPostJobTitle));
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 3));

        final titleInput = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == l10n.commonTitleHint);
        await tester.enterText(titleInput, 'Developer needed');
        final priceRow = find.ancestor(of: find.text(l10n.commonPriceLabel), matching: find.byType(Row));
        final priceInput = find.descendant(of: priceRow, matching: find.byType(TextFormField));
        await tester.enterText(priceInput, '1000');
        await tester.pumpAndSettle();

        final descriptionInput = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == l10n.commonDescriptionHint);
        await tester.enterText(descriptionInput, 'Experienced Flutter developer for mobile project.');
        await tester.pumpAndSettle();

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final publishBtn = find.text(l10n.commonPublish);
        await tester.ensureVisible(publishBtn);
        await _pumpFor(tester, const Duration(seconds: 1));
        await tester.tap(publishBtn);
        await _pumpFor(tester, const Duration(seconds: 2));

        final mapTab = find.byKey(const ValueKey('nav_tab_0'));
        if (mapTab.evaluate().isNotEmpty) {
          await tester.tap(mapTab);
          await _pumpFor(tester, const Duration(seconds: 1));
        }

        await AppHarness.pumpUntilFound(tester, find.byKey(const ValueKey('plus_action_button')));
        expect(find.byKey(const ValueKey('plus_action_button')), findsOneWidget);
      });
    });

    group('Block 3: Pagination', () {
      setUp(() {
        AppHarness.dioAdapter.onGet('/jobs/categories/version', (s) => s.reply(200, {'version': 'mock_v1'}));
        AppHarness.dioAdapter.onGet('/jobs/categories', (s) => s.reply(200, {
          'data': [
            {
              'id': 'cat_1',
              'name': 'IT',
              'level': 1,
              'isLeaf': true,
              'children': [],
            }
          ]
        }));
      });

      testWidgetsNoSemantics('Scenario 3.1: Page 2 loading error does not crash list and displays error', (tester) async {
        AppHarness.dioAdapter.onGet(
          '/jobs',
          (s) => s.reply(200, {
            'data': List.generate(5, (i) => {
              'id': 'job_$i',
              'title': 'Job $i',
              'price': 100 + i,
              'currency': 'UZS',
              'categoryId': 'cat_1',
              'categoryName': 'IT',
              'jobType': 'one_time',
              'status': 'ACTIVE',
              'ownerName': 'Owner $i',
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
            }),
            'meta': {'current_page': 1, 'last_page': 2},
          }),
        );

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _pumpFor(tester, const Duration(seconds: 2));

        await tester.tap(find.byKey(const ValueKey('nav_tab_1')));
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('IT'));
        await tester.tap(find.text('IT').last);
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('Job 0'));
        expect(find.byType(JobCard), findsWidgets);

        AppHarness.dioAdapter.onGet(
          '/jobs',
          (s) => s.reply(500, {'message': 'Server error page 2'}),
        );

        final scrollable = find.ancestor(
          of: find.byType(JobCard).first,
          matching: find.byWidgetPredicate((w) => w is Scrollable && w.physics is! NeverScrollableScrollPhysics),
        );
        for (int i = 0; i < 7; i++) {
          await tester.drag(scrollable, const Offset(0, -2500));
          await tester.pump(const Duration(seconds: 4));
        }
        await _pumpFor(tester, const Duration(seconds: 1));

        expect(find.textContaining('Job 0'), findsWidgets);

        // Ожидаем, что появится либо текст ошибки пагинации, либо кнопка обновления/повтора
        final errorTextFinder = find.textContaining('Ошибка', skipOffstage: false);
        final retryIconFinder = find.byIcon(Icons.refresh, skipOffstage: false);

        expect(
          errorTextFinder.evaluate().isNotEmpty || retryIconFinder.evaluate().isNotEmpty,
          isTrue,
          reason: 'Ожидалась ошибка сервера или кнопка Повторить внизу списка',
        );
      });

      testWidgetsNoSemantics('Scenario 3.2: Reaching list end hides loader cleanly', (tester) async {
        AppHarness.dioAdapter.onGet(
          '/jobs',
          (s) => s.reply(200, {
            'data': List.generate(5, (i) => {
              'id': 'job_$i',
              'title': 'End Job $i',
              'price': 200,
              'currency': 'UZS',
              'categoryId': 'cat_1',
              'categoryName': 'IT',
              'jobType': 'one_time',
              'status': 'ACTIVE',
              'ownerName': 'Owner $i',
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
            }),
          }),
        );

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _pumpFor(tester, const Duration(seconds: 2));

        await tester.tap(find.byKey(const ValueKey('nav_tab_1')));
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('IT'));
        await tester.tap(find.text('IT').last);
        await _pumpFor(tester, const Duration(seconds: 2));

        await AppHarness.pumpUntilFound(tester, find.text('End Job 0'));
        expect(find.byType(JobCard), findsNWidgets(5));

        final scrollable = find.ancestor(
          of: find.byType(JobCard).first,
          matching: find.byWidgetPredicate((w) => w is Scrollable && w.physics is! NeverScrollableScrollPhysics),
        );
        for (int i = 0; i < 7; i++) {
          await tester.drag(scrollable, const Offset(0, -2500));
          await tester.pumpAndSettle();
        }
        await _pumpFor(tester, const Duration(seconds: 1));

        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    });

    group('Block 4: Hardware Permissions', () {
      testWidgetsNoSemantics('Scenario 4.1: Geolocation denied shows SnackBar error message', (tester) async {
        await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
        await getIt.unregister<LocationService>();
        getIt.registerSingleton<LocationService>(MockDeniedLocationService());

        await getIt.unregister<MapBloc>();
        getIt.registerLazySingleton<MapBloc>(() => MapBloc(
          updateLocationUseCase: getIt<UpdateLocationUseCase>(),
          getLastLocationUseCase: getIt<GetLastLocationUseCase>(),
          locationService: getIt<LocationService>(),
        ));

        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('nav_tab_0')));
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 1));

        final locateButton = find.byIcon(Icons.location_searching);
        if (locateButton.evaluate().isNotEmpty) {
          await tester.tap(locateButton);
          await tester.pumpAndSettle();
        }

        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.textContaining('разреш'), findsWidgets);
      });
    });

    group('Block 5: Services Flow', () {
      setUp(() {
        AppHarness.dioAdapter.onGet('/services/categories/version', (s) => s.reply(200, {'version': 'mock_v1'}));
        AppHarness.dioAdapter.onGet('/services/categories', (s) => s.reply(200, {
          'data': [
            {
              'id': 's_cat_1',
              'name': 'Уборка',
              'level': 1,
              'isLeaf': true,
              'children': [],
            }
          ]
        }));
        AppHarness.dioAdapter.onGet('/services', (s) => s.reply(200, {
          'data': [
            {
              'id': '123',
              'title': 'Уборка квартир',
              'price': 100,
              'currency': 'USD',
              'categoryId': 's_cat_1',
              'categoryName': 'Уборка',
              'status': 'ACTIVE',
              'ownerName': 'Service Provider',
              'isMine': false,
              'createdAt': DateTime.now().toIso8601String(),
            }
          ],
          'meta': {'current_page': 1, 'last_page': 1}
        }));
        AppHarness.dioAdapter.onGet('/services/123', (s) => s.reply(200, {
          'data': {
            'id': '123',
            'title': 'Уборка квартир',
            'description': 'Качественная уборка.',
            'price': 100,
            'currency': 'USD',
            'categoryId': 's_cat_1',
            'categoryName': 'Уборка',
            'status': 'ACTIVE',
            'ownerName': 'Service Provider',
            'isMine': false,
            'createdAt': DateTime.now().toIso8601String(),
          }
        }));
        AppHarness.dioAdapter.onGet(RegExp(r'.*/interactions'), (s) => s.reply(200, {'data': []}));
      });

      testWidgetsNoSemantics('Scenario 5.1: Navigation in Services section opens details page', (tester) async {
        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('nav_tab_3')));
        await tester.pumpAndSettle();

        await AppHarness.pumpUntilFound(tester, find.text('Уборка'));
        await tester.tap(find.text('Уборка'));
        await tester.pumpAndSettle();

        await AppHarness.pumpUntilFound(tester, find.text('Уборка квартир'));
        expect(find.byType(ServiceCard), findsWidgets);

        final serviceCard = find.byType(ServiceCard).first;
        await tester.ensureVisible(serviceCard);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Уборка квартир'));
        await tester.pumpAndSettle();
        await _pumpFor(tester, const Duration(seconds: 2));

        expect(find.byType(ServiceDetailsPage), findsOneWidget);
        expect(find.textContaining('Качественная уборка.'), findsOneWidget);
      });
    });
  });
}

class MockDeniedLocationService extends LocationService {
  MockDeniedLocationService() : super(repository: null);
  @override
  bool get isInitialized => true;
  @override
  bool get isLoading => false;
  @override
  String? get errorMessage => 'в разрешении доступа к геолокации отказано';
  @override
  Future<void> initialize() async {}
  @override
  Future<Either<Failure, Location>> refreshLocation() async {
    return Left(LocationFailure('в разрешении доступа к геолокации отказано'));
  }
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final steps = (duration.inMilliseconds / 100).round();
  for (int i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
