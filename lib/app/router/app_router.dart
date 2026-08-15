import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'route_names.dart';
import '../../features/auth/presentation/pages/auth_welcome_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/otp_verify_page.dart';
import '../../features/main_navigation/presentation/pages/main_page.dart';
import '../../features/jobs/presentation/pages/jobs_page.dart';
import '../../features/jobs/presentation/pages/job_details_page.dart';
import '../../features/jobs/presentation/pages/post_job_page.dart';
import '../../features/jobs/presentation/pages/my_jobs_page.dart';
import '../../features/market/presentation/pages/products_page.dart';
import '../../features/market/presentation/pages/post_listing_page.dart';
import '../../features/market/presentation/pages/product_details_page.dart';
import '../../features/market/presentation/pages/my_products_page.dart';
import '../../features/services/presentation/pages/services_page.dart';
import '../../features/services/presentation/pages/service_details_page.dart';
import '../../features/services/presentation/pages/post_service_page.dart';
import '../../features/services/presentation/pages/my_services_page.dart';
import '../../features/map/domain/entities/map_marker.dart';
import '../../features/map/presentation/pages/map_page.dart';
import '../../features/map/presentation/pages/post_map_compose_page.dart';
import '../../features/chat/presentation/pages/conversations_page.dart';
import '../../features/chat/presentation/pages/chat_page.dart';
import '../../features/chat/presentation/pages/guest_support_chat_page.dart';
import '../../features/chat/presentation/pages/support_profile_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/profile/presentation/pages/profile_category_reviews_page.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/profile/presentation/pages/user_activity_page.dart';
import '../../features/market/presentation/pages/favorites_page.dart';
import '../../features/profile/presentation/pages/public_user_profile_page.dart';

/// Главный роутер приложения
/// Использует go_router для навигации
class AppRouter {
  AppRouter._();

  /// Создать роутер.
  ///
  /// [isAuthenticated] is a getter so the router always reads the current auth
  /// value at redirect time without needing to be recreated on login/logout.
  /// [refreshListenable] should be notified whenever auth state changes so
  /// GoRouter re-evaluates its redirect and updates protected routes.
  static GoRouter createRouter({
    required bool Function() isAuthenticated,
    Listenable? refreshListenable,
    String? initialLocation,
  }) {
    return GoRouter(
      initialLocation: initialLocation ?? RouteNames.main,
      debugLogDiagnostics: kDebugMode && false,
      refreshListenable: refreshListenable,

      // Redirect logic для защиты роутов
      redirect: (BuildContext context, GoRouterState state) {
        final isAuthRoute =
            state.matchedLocation == RouteNames.login ||
            state.matchedLocation == RouteNames.register ||
            state.matchedLocation == RouteNames.profileLogin ||
            state.matchedLocation == RouteNames.profileRegister ||
            state.matchedLocation == RouteNames.profileForgotPassword ||
            state.matchedLocation == RouteNames.forgotPassword ||
            state.matchedLocation == RouteNames.phoneLogin ||
            state.matchedLocation == RouteNames.phoneRegister ||
            state.matchedLocation == RouteNames.otpVerify;

        final isWelcomeRoute = state.matchedLocation == RouteNames.authWelcome;

        final isPublicRoute =
            isAuthRoute ||
            isWelcomeRoute ||
            state.matchedLocation == RouteNames.main ||
            state.matchedLocation == RouteNames.jobs ||
            state.matchedLocation == RouteNames.market ||
            state.matchedLocation == RouteNames.services ||
            state.matchedLocation == RouteNames.map ||
            state.matchedLocation == RouteNames.conversations ||
            state.matchedLocation == RouteNames.guestSupportChat ||
            state.matchedLocation == RouteNames.supportProfile ||
            state.matchedLocation == RouteNames.profile ||
            state.matchedLocation.startsWith('/jobs/') ||
            state.matchedLocation.startsWith('/market/products/') ||
            state.matchedLocation.startsWith('/services/');

        final authenticated = isAuthenticated();

        // Если не авторизован и пытается попасть на защищенный роут
        if (!authenticated && !isPublicRoute) {
          return RouteNames.profile;
        }

        // Если авторизован и пытается попасть на auth роут
        if (authenticated && isAuthRoute) {
          return RouteNames.profile;
        }

        // Иначе не редиректим
        return null;
      },

      routes: [
        // ═══════════════════════════════════════════════════════════════
        //                          AUTH ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.authWelcome,
          name: 'auth-welcome',
          builder: (context, state) => const AuthWelcomePage(),
        ),

        GoRoute(
          path: RouteNames.main,
          name: 'main',
          redirect: (_, state) => RouteNames.map,
        ),

        GoRoute(
          path: RouteNames.login,
          name: 'login',
          redirect: (_, _) => RouteNames.profileLogin,
        ),

        GoRoute(
          path: RouteNames.register,
          name: 'register',
          redirect: (_, _) => RouteNames.profileRegister,
        ),
        GoRoute(
          path: RouteNames.forgotPassword,
          name: 'forgot-password',
          builder: (context, state) => const ForgotPasswordPage(),
        ),

        GoRoute(
          path: RouteNames.phoneLogin,
          name: 'phone-login',
          builder: (context, state) => LoginPage(
            authSource: state.uri.queryParameters['source'],
            socialProvider: state.uri.queryParameters['social_provider'],
            mode: state.uri.queryParameters['mode'],
          ),
        ),

        GoRoute(
          path: RouteNames.phoneRegister,
          name: 'phone-register',
          builder: (context, state) => RegisterPage(
            authSource: state.uri.queryParameters['source'],
            pendingSocialProvider: state.uri.queryParameters['social_provider'],
            pendingSocialEmail: state.uri.queryParameters['social_email'],
          ),
        ),

        GoRoute(
          path: RouteNames.otpVerify,
          name: 'otp-verify',
          builder: (context, state) {
            final phone = state.extra as String? ?? '';
            return OtpVerifyPage(phone: phone);
          },
        ),

        // ═══════════════════════════════════════════════════════════════
        //                       MAIN SHELL (TABS)
        // ═══════════════════════════════════════════════════════════════
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return MainPage(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.map,
                  name: 'map',
                  builder: (context, state) {
                    final lat = double.tryParse(
                      state.uri.queryParameters['lat'] ?? '',
                    );
                    final lon = double.tryParse(
                      state.uri.queryParameters['lon'] ?? '',
                    );
                    final compose = state.uri.queryParameters['compose'];
                    final focusType = state.uri.queryParameters['focusType'];
                    final focusId = state.uri.queryParameters['focusId'];
                    final focusMode = state.uri.queryParameters['focusMode'];
                    final extra = state.extra;
                    List<Map<String, dynamic>> interactionPoints = const [];
                    var showInteractionPointsOnly = false;
                    MapMarker? initialFocusMarker;

                    if (extra is Map<String, dynamic>) {
                      final rawPoints = extra['interactionPoints'];
                      if (rawPoints is List) {
                        interactionPoints = rawPoints
                            .whereType<Map>()
                            .map(
                              (item) => item.map(
                                (key, value) => MapEntry(key.toString(), value),
                              ),
                            )
                            .toList(growable: false);
                      }

                      showInteractionPointsOnly =
                          extra['showInteractionPointsOnly'] == true;
                      final focus = extra['focusMarker'];
                      if (focus is MapMarker) {
                        initialFocusMarker = focus;
                      }
                    }

                    return MapPage(
                      initialLatitude: lat,
                      initialLongitude: lon,
                      composeType: compose,
                      interactionPoints: interactionPoints,
                      showInteractionPointsOnly: showInteractionPointsOnly,
                      focusMarkerType: focusType,
                      focusMarkerId: focusId,
                      focusMode: focusMode,
                      initialFocusMarker: initialFocusMarker,
                    );
                  },
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.jobs,
                  name: 'jobs',
                  builder: (context, state) => const JobsPage(),
                  routes: [
                    GoRoute(
                      path: ':id(\\d+)',
                      name: 'job-details',
                      builder: (context, state) {
                        final jobId = state.pathParameters['id']!;
                        return JobDetailsPage(jobId: jobId);
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.market,
                  name: 'market',
                  builder: (context, state) => const ProductsPage(),
                  routes: [
                    GoRoute(
                      path: 'products/:id',
                      name: 'product-details',
                      builder: (context, state) {
                        final productId = state.pathParameters['id']!;
                        return ProductDetailsPage(productId: productId);
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.services,
                  name: 'services',
                  builder: (context, state) => const ServicesPage(),
                  routes: [
                    GoRoute(
                      path: ':id(\\d+)',
                      name: 'service-details',
                      builder: (context, state) {
                        final serviceId = state.pathParameters['id']!;
                        return ServiceDetailsPage(serviceId: serviceId);
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.conversations,
                  name: 'conversations',
                  builder: (context, state) => const ConversationsPage(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: RouteNames.profile,
                  name: 'profile',
                  builder: (context, state) =>
                      BlocBuilder<AuthBloc, AuthState>(
                        builder: (context, authState) =>
                            authState is AuthAuthenticated
                                ? const ProfilePage()
                                : const AuthWelcomePage(),
                      ),
                  routes: [
                    GoRoute(
                      path: 'login',
                      name: 'profile-login',
                      builder: (context, state) => isAuthenticated()
                          ? const ProfilePage()
                          : LoginPage(
                              authSource: state.uri.queryParameters['source'],
                              socialProvider: state.uri.queryParameters['social_provider'],
                              mode: state.uri.queryParameters['mode'],
                            ),
                    ),
                    GoRoute(
                      path: 'register',
                      name: 'profile-register',
                      builder: (context, state) => isAuthenticated()
                          ? const ProfilePage()
                          : RegisterPage(
                              authSource: state.uri.queryParameters['source'],
                              pendingSocialProvider: state.uri.queryParameters['social_provider'],
                              pendingSocialEmail: state.uri.queryParameters['social_email'],
                            ),
                    ),
                    GoRoute(
                      path: 'forgot-password',
                      name: 'profile-forgot-password',
                      builder: (context, state) => const ForgotPasswordPage(),
                    ),
                    GoRoute(
                      path: 'reviews/:category',
                      name: 'profile-category-reviews',
                      builder: (context, state) {
                        final category = state.pathParameters['category']!;
                        return ProfileCategoryReviewsPage(category: category);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),

        // ═══════════════════════════════════════════════════════════════
        //                          JOBS ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.postJob,
          name: 'post-job',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostJobPage(
              initialCategoryId: state.uri.queryParameters['categoryId'],
              initialCategoryName: state.uri.queryParameters['categoryName'],
              jobId: state.uri.queryParameters['jobId'],
              initialLatitude: lat,
              initialLongitude: lon,
            );
          },
        ),

        GoRoute(
          path: RouteNames.myJobs,
          name: 'my-jobs',
          builder: (context, state) => const MyJobsPage(),
        ),

        // ═══════════════════════════════════════════════════════════════
        //                         MARKET ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.postProduct,
          name: 'post-product',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostListingPage(
              initialCategoryId: state.uri.queryParameters['categoryId'],
              initialCategoryName: state.uri.queryParameters['categoryName'],
              initialListingType: state.uri.queryParameters['listingType'],
              productId: state.uri.queryParameters['productId'],
              isRequest: state.uri.queryParameters['isRequest'] == 'true',
              initialLatitude: lat,
              initialLongitude: lon,
            );
          },
        ),

        GoRoute(
          path: RouteNames.myProducts,
          name: 'my-products',
          builder: (context, state) => const MyProductsPage(),
        ),

        GoRoute(
          path: RouteNames.favorites,
          name: 'favorites',
          builder: (context, state) => const FavoritesPage(),
        ),

        // ═══════════════════════════════════════════════════════════════
        //                        SERVICES ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.postService,
          name: 'post-service',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostServicePage(
              initialLatitude: lat,
              initialLongitude: lon,
              serviceId: state.uri.queryParameters['serviceId'],
            );
          },
        ),

        GoRoute(
          path: RouteNames.myServices,
          name: 'my-services',
          builder: (context, state) => const MyServicesPage(),
        ),

        GoRoute(
          path: RouteNames.postNote,
          name: 'post-note',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostMapComposePage.note(
              initialLatitude: lat,
              initialLongitude: lon,
            );
          },
        ),

        GoRoute(
          path: RouteNames.postRequest,
          name: 'post-request',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostMapComposePage.request(
              initialLatitude: lat,
              initialLongitude: lon,
            );
          },
        ),

        GoRoute(
          path: RouteNames.postEvent,
          name: 'post-event',
          builder: (context, state) {
            final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
            final lon = double.tryParse(state.uri.queryParameters['lon'] ?? '');
            return PostMapComposePage.event(
              initialLatitude: lat,
              initialLongitude: lon,
            );
          },
        ),

        // ═══════════════════════════════════════════════════════════════
        //                          CHAT ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.guestSupportChat,
          name: 'guestSupportChat',
          pageBuilder: (context, state) => const MaterialPage<void>(
            child: GuestSupportChatPage(),
          ),
        ),
        GoRoute(
          path: RouteNames.supportProfile,
          name: 'supportProfile',
          pageBuilder: (context, state) => const MaterialPage<void>(
            child: SupportProfilePage(),
          ),
        ),
        GoRoute(
          path: RouteNames.chat,
          name: 'chat',
          pageBuilder: (context, state) {
            final conversationId = state.pathParameters['id']!;
            final title = state.uri.queryParameters['title'] ?? AppLocalizations.of(context)!.routeChat;
            final listingAttachmentRaw =
                state.uri.queryParameters['listing_attachment'];
            final isArchived =
                state.uri.queryParameters['is_archived'] == 'true';
            final archivedByMe =
                state.uri.queryParameters['archived_by_me'] == 'true';
            final isSupportChat =
                state.uri.queryParameters['is_support_chat'] == 'true';
            return MaterialPage<void>(
              key: state.pageKey,
              child: ChatPage(
                conversationId: conversationId,
                title: title,
                initialListingAttachmentRaw: listingAttachmentRaw,
                isArchived: isArchived,
                archivedByMe: archivedByMe,
                isSupportChat: isSupportChat,
              ),
            );
          },
        ),

        // ═══════════════════════════════════════════════════════════════
        //                        PROFILE ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.editProfile,
          name: 'edit-profile',
          builder: (context, state) => _buildPlaceholder(AppLocalizations.of(context)!.routeEditProfile),
          // TODO: заменить на реальную страницу
        ),

        GoRoute(
          path: RouteNames.settings,
          name: 'settings',
          builder: (context, state) => _buildPlaceholder(AppLocalizations.of(context)!.routeSettings),
          // TODO: заменить на реальную страницу
        ),

        GoRoute(
          path: RouteNames.changePassword,
          name: 'change-password',
          builder: (context, state) =>
              _buildPlaceholder(AppLocalizations.of(context)!.routeChangePassword),
          // TODO: заменить на реальную страницу
        ),

        GoRoute(
          path: RouteNames.myActivity,
          name: 'my-activity',
          builder: (context, state) => const UserActivityPage(),
        ),

        GoRoute(
          path: RouteNames.userProfile,
          name: 'user-profile',
          builder: (context, state) {
            final userId = state.pathParameters['id']!;
            return PublicUserProfilePage(userId: userId);
          },
        ),

        // ═══════════════════════════════════════════════════════════════
        //                      NOTIFICATIONS ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.notifications,
          name: 'notifications',
          builder: (context, state) => const NotificationsPage(),
        ),

        // ═══════════════════════════════════════════════════════════════
        //                         OTHER ROUTES
        // ═══════════════════════════════════════════════════════════════
        GoRoute(
          path: RouteNames.search,
          name: 'search',
          builder: (context, state) => _buildPlaceholder(AppLocalizations.of(context)!.routeSearch),
          // TODO: заменить на реальную страницу
        ),
      ],

      // Error page
      errorBuilder: (context, state) => _buildErrorPage(state.error.toString()),
    );
  }

  /// Placeholder for pages not yet implemented
  static Widget _buildPlaceholder(String pageName) {
    return Scaffold(
      appBar: AppBar(
        title: Text(pageName),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context)!;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.schedule_rounded, size: 64, color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text(
                    l10n.comingSoon,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.comingSoonBody,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondaryLight),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Error page
  static Widget _buildErrorPage(String error) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ошибка')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: AppColors.error),
            const SizedBox(height: 16),
            const Text(
              'Страница не найдена',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: const TextStyle(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
