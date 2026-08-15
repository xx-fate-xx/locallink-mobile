import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:dio/dio.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:locallink/features/auth/data/models/user_model.dart';
import 'package:locallink/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:locallink/features/auth/presentation/bloc/auth_state.dart';
import 'package:locallink/features/auth/presentation/pages/auth_welcome_page.dart';
import 'package:locallink/features/chat/presentation/services/chat_presence_service.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../test/helpers/app_harness.dart';

class StubChatPresenceService extends ChatPresenceService {
  StubChatPresenceService() : super(getIt<DioClient>());

  @override
  Future<void> setOnlineStatus({required bool isOnline}) async {}
  
  @override
  Future<void> setTyping({required String conversationId, required bool isTyping}) async {}
}

class HeaderAwareUrlRequestMatcher extends HttpRequestMatcher {
  const HeaderAwareUrlRequestMatcher();

  @override
  bool matches(RequestOptions ongoingRequest, Request matcher) {
    final actual = ongoingRequest.path;
    final expected = matcher.route;
    
    bool routeMatches = false;
    if (expected is String) {
      routeMatches = actual == expected;
    } else if (expected is RegExp) {
      routeMatches = expected.hasMatch(actual);
    }

    if (!routeMatches) return false;

    if (matcher.method != null) {
      if (ongoingRequest.method.toLowerCase() != matcher.method!.name.toLowerCase()) {
        return false;
      }
    }

    if (matcher.headers != null && matcher.headers!.isNotEmpty) {
      for (final key in matcher.headers!.keys) {
        if (!ongoingRequest.headers.containsKey(key)) {
          return false;
        }
        if (ongoingRequest.headers[key]?.toString() != matcher.headers![key]?.toString()) {
          return false;
        }
      }
    }

    return true;
  }
}

void setupMocksForTest({
  bool reviewStats401 = false,
  bool refreshSuccess = false,
  bool refreshExpired = false,
  bool concurrent401 = false,
}) {
  AppHarness.dioAdapter = DioAdapter(
    dio: getIt<DioClient>().dio,
    matcher: const HeaderAwareUrlRequestMatcher(),
  );

  AppHarness.dioAdapter.onGet('/jobs/categories/version', (s) => s.reply(200, {'version': '1'}));
  AppHarness.dioAdapter.onGet('/market/categories/version', (s) => s.reply(200, {'version': '1'}));
  AppHarness.dioAdapter.onGet('/services/categories/version', (s) => s.reply(200, {'version': '1'}));
  AppHarness.dioAdapter.onGet('/jobs/categories', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/market/categories', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/services/categories', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/jobs', (s) => s.reply(200, {'items': [], 'total': 0}));
  AppHarness.dioAdapter.onGet('/market/products', (s) => s.reply(200, {'items': [], 'total': 0}));
  AppHarness.dioAdapter.onGet('/services', (s) => s.reply(200, {'items': [], 'total': 0}));
  AppHarness.dioAdapter.onGet('/map/heatmap', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/map/pins', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/map/zones', (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet('/map/notes', (s) => s.reply(200, {'items': []}));
  AppHarness.dioAdapter.onGet('/map/requests', (s) => s.reply(200, {'items': []}));
  AppHarness.dioAdapter.onGet('/map/events', (s) => s.reply(200, {'items': []}));
  AppHarness.dioAdapter.onGet('/auth/me', (s) => s.reply(401, {'message': 'Unauthenticated'}));
  if (!reviewStats401) {
    AppHarness.dioAdapter.onGet(
      '/user/profile/review-stats',
      (s) => s.reply(200, {'reviews': [], 'rating': 0}),
    );
  }
  AppHarness.dioAdapter.onGet('https://open.er-api.com/v6/latest/USD', (s) => s.reply(200, {
    'result': 'success',
    'rates': {'UZS': 12500.0, 'RUB': 90.0, 'USD': 1.0}
  }));
  AppHarness.dioAdapter.onPost('/chat/presence', (s) => s.reply(200, {'ok': true}));
  AppHarness.dioAdapter.onGet('/chat/conversations', (s) => s.reply(200, {'items': []}));

  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/auth/me'),
    (s) => s.reply(200, {'id': 1, 'phone': '1234567890', 'name': 'Test User'}),
  );

  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/jobs/categories/version'),
    (s) => s.reply(200, {'version': 'mock_v1'}),
  );
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/jobs/categories'),
    (s) => s.reply(200, {'data': []}),
  );
  AppHarness.dioAdapter.onGet(RegExp(r'.*/map/heatmap'), (s) => s.reply(200, []));
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/market/categories/version'),
    (s) => s.reply(200, {'version': 'mock_v1'}),
  );
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/market/categories'),
    (s) => s.reply(200, {'data': []}),
  );
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/services/categories/version'),
    (s) => s.reply(200, {'version': 'mock_v1'}),
  );
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/services/categories'),
    (s) => s.reply(200, {'data': []}),
  );
  AppHarness.dioAdapter.onGet(
    RegExp(r'.*/chat/conversations/archived'),
    (s) => s.reply(200, {'items': []}),
  );

  if (reviewStats401) {
    if (refreshSuccess) {
      AppHarness.dioAdapter.onGet(
        RegExp(r'.*/user/profile/review-stats'),
        (s) => s.reply(401, {'error': 'Unauthorized'}),
        headers: {'Authorization': 'Bearer mock_access'},
      );
      AppHarness.dioAdapter.onGet(
        RegExp(r'.*/user/profile/review-stats'),
        (s) => s.reply(200, {'provider_ratings': {}, 'client_ratings': {}}),
        headers: {'Authorization': 'Bearer new_access_token'},
      );
    } else {
      AppHarness.dioAdapter.onGet(
        RegExp(r'.*/user/profile/review-stats'),
        (s) => s.reply(401, {'error': 'Unauthorized'}),
      );
    }
  }

  if (refreshSuccess) {
    AppHarness.dioAdapter.onPost(
      RegExp(r'.*/auth/refresh'),
      (s) => s.reply(200, {
        'access_token': 'new_access_token',
        'refresh_token': 'new_refresh_token',
      }),
    );
  } else if (refreshExpired) {
    AppHarness.dioAdapter.onPost(
      RegExp(r'.*/auth/refresh'),
      (s) => s.reply(401, {'error': 'Refresh token expired'}),
    );
  }

  if (concurrent401) {
    AppHarness.dioAdapter.onPost(
      RegExp(r'.*/auth/refresh'),
      (s) => s.reply(200, {
        'access_token': 'new_access_token2',
        'refresh_token': 'new_refresh_token2',
      }),
    );

    AppHarness.dioAdapter.onGet(
      RegExp(r'.*/endpoint_a'),
      (s) => s.reply(401, {'error': 'Unauthorized'}),
      headers: {'Authorization': 'Bearer mock_access'},
    );
    AppHarness.dioAdapter.onGet(
      RegExp(r'.*/endpoint_a'),
      (s) => s.reply(200, {'data': 'result_a'}),
      headers: {'Authorization': 'Bearer new_access_token2'},
    );

    AppHarness.dioAdapter.onGet(
      RegExp(r'.*/endpoint_b'),
      (s) => s.reply(401, {'error': 'Unauthorized'}),
      headers: {'Authorization': 'Bearer mock_access'},
    );
    AppHarness.dioAdapter.onGet(
      RegExp(r'.*/endpoint_b'),
      (s) => s.reply(200, {'data': 'result_b'}),
      headers: {'Authorization': 'Bearer new_access_token2'},
    );
  }
}

/// Triggers the same endpoint ProfilePage loads in the background. Using a
/// direct await avoids racing pumpAndSettle(), which does not wait for
/// initState futures.
Future<void> triggerReviewStats401() async {
  try {
    await getIt<DioClient>().dio.get(ApiConstants.userProfileReviewStats);
  } on DioException {
    // Expected when refresh fails and the retried request is rejected.
  }
}

Future<void> openProfileTab(WidgetTester tester) async {
  final profileTab = find.byKey(const ValueKey('nav_tab_5'));
  await tester.ensureVisible(profileTab);
  await tester.tap(profileTab);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('401 Session Expiration Test Suite', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});
      
      await getIt.unregister<ChatPresenceService>();
      getIt.registerSingleton<ChatPresenceService>(StubChatPresenceService());

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await getIt<AuthLocalDataSource>().clear();

      await getIt<AuthLocalDataSource>().saveToken('mock_access');
      await getIt<AuthLocalDataSource>().saveRefreshToken('mock_refresh');
      await getIt<AuthLocalDataSource>().saveUser(
        UserModel.fromJson({
          'id': 1,
          'name': 'Test User',
          'phone': '1234567890',
          'isAgent': false,
          'agentStatus': 'none',
        }),
      );

      getIt<DioClient>().setAuthToken('mock_access');
    });

    tearDown(() async {
      // Let any in-flight interceptor work finish before the next setUp resets DI.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    testWidgets('1. Successful transparent token refresh', (tester) async {
      setupMocksForTest(reviewStats401: true, refreshSuccess: true);

      await AppHarness.pumpApp(tester);

      await triggerReviewStats401();

      expect(getIt<AuthLocalDataSource>().getToken(), 'new_access_token');
      expect(getIt<AuthLocalDataSource>().getRefreshToken(), 'new_refresh_token');
      expect(getIt<AuthBloc>().state, isA<AuthAuthenticated>());
    });

    testWidgets(
      '2. Expired refresh token triggers logout and Welcome redirect',
      (tester) async {
        setupMocksForTest(reviewStats401: true, refreshExpired: true);

        await AppHarness.pumpApp(tester);

        await triggerReviewStats401();
        await tester.pumpAndSettle();

        expect(getIt<AuthLocalDataSource>().getToken(), isNull);
        expect(getIt<AuthBloc>().state, isA<AuthUnauthenticated>());

        await openProfileTab(tester);
        expect(find.byType(AuthWelcomePage), findsOneWidget);
      },
    );

    testWidgets('3. Missing refresh token triggers immediate logout', (
      tester,
    ) async {
      setupMocksForTest(reviewStats401: true);

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_refresh_token');

      await AppHarness.pumpApp(tester);

      await triggerReviewStats401();
      await tester.pumpAndSettle();

      expect(getIt<AuthLocalDataSource>().getToken(), isNull);
      expect(getIt<AuthBloc>().state, isA<AuthUnauthenticated>());

      await openProfileTab(tester);
      expect(find.byType(AuthWelcomePage), findsOneWidget);
    });

    testWidgets('4. Concurrent requests queueing on 401', (tester) async {
      setupMocksForTest(concurrent401: true);

      await AppHarness.pumpApp(tester);

      final dio = getIt<DioClient>().dio;

      final futureA = dio.get<dynamic>('/endpoint_a');
      final futureB = dio.get<dynamic>('/endpoint_b');

      final results = await Future.wait([futureA, futureB]);

      expect(results[0].statusCode, 200);
      expect(results[1].statusCode, 200);
      expect(results[0].data, {'data': 'result_a'});
      expect(results[1].data, {'data': 'result_b'});
      expect(getIt<AuthLocalDataSource>().getToken(), 'new_access_token2');
    });
  });
}
