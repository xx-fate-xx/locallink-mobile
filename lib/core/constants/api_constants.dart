import 'package:flutter/foundation.dart';

/// API Constants
/// Содержит все endpoints и базовые URL для API
class ApiConstants {
  // Prevent instantiation
  ApiConstants._();

  /// Base URL для всех API запросов
  /// Приоритет:
  /// 1) --dart-define=API_BASE_URL=...
  /// 2) Android emulator: http://10.0.2.2:8000/api
  /// 3) Остальное: http://127.0.0.1:8000/api
  static String get baseUrl {
    const overridden = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (overridden.isNotEmpty) {
      return overridden;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }

    return 'http://10.0.2.2:8000/api';
  }

  /// URL для физического Android-устройства (fallback).
  ///
  /// Примеры:
  /// - ADB reverse: http://127.0.0.1:8000/api
  /// - LAN backend: http://192.168.1.7:8000/api
  static String get deviceBaseUrl {
    const overridden = String.fromEnvironment(
      'API_BASE_URL_DEVICE',
      defaultValue: '',
    );
    if (overridden.isNotEmpty) {
      return overridden;
    }
    return 'http://192.168.1.7:8000/api';
  }

  /// True when base URL points to Android emulator host alias.
  static bool get isEmulatorHostBaseUrl {
    final host = Uri.tryParse(baseUrl)?.host.toLowerCase();
    return host == '10.0.2.2';
  }

  static String get baseOrigin {
    final uri = Uri.parse(baseUrl);
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  /// Replaces the server-side APP_URL origin with the Flutter-accessible origin.
  ///
  /// The server stores media URLs using APP_URL (e.g. http://locallink), but
  /// Flutter clients reach the server via a different host (e.g. http://10.0.2.2:8000).
  /// This method swaps the origin so images load correctly.
  static String resolveMediaUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return url;
    final clientOrigin = Uri.parse(baseUrl);
    return uri
        .replace(
          scheme: clientOrigin.scheme,
          host: clientOrigin.host,
          port: clientOrigin.hasPort ? clientOrigin.port : null,
        )
        .toString();
  }

  static String get websocketHost {
    final overridden = const String.fromEnvironment(
      'WS_HOST',
      defaultValue: '',
    );
    if (overridden.isNotEmpty) {
      return overridden;
    }
    return Uri.parse(baseUrl).host;
  }

  static int get websocketPort {
    const overridden = String.fromEnvironment('WS_PORT', defaultValue: '');
    if (overridden.isNotEmpty) {
      return int.tryParse(overridden) ?? 8080;
    }
    return 8080;
  }

  static bool get websocketUseTls {
    const overridden = String.fromEnvironment('WS_USE_TLS', defaultValue: '');
    if (overridden.isNotEmpty) {
      return overridden.toLowerCase() == 'true';
    }
    return false;
  }

  static String get websocketAppKey {
    const overridden = String.fromEnvironment('WS_APP_KEY', defaultValue: '');
    return overridden.isNotEmpty ? overridden : 'locallink-key';
  }

  static String get websocketCluster {
    const overridden = String.fromEnvironment('WS_CLUSTER', defaultValue: '');
    return overridden.isNotEmpty ? overridden : 'mt1';
  }

  static String get broadcastAuthEndpoint => '$baseOrigin/broadcasting/auth';

  /// Timeout для запросов (в миллисекундах)
  static const int connectionTimeout = 30000; // 30 секунд
  static const int receiveTimeout = 30000; // 30 секунд

  // ═══════════════════════════════════════════════════════════════
  //                    GOOGLE MAPS API
  // ═══════════════════════════════════════════════════════════════

  /// Google Maps API Key — передаётся через --dart-define=GOOGLE_MAPS_API_KEY=...
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
  );

  /// Google Geocoding API base URL
  static const String googleGeocodingBaseUrl =
      'https://maps.googleapis.com/maps/api/geocode';

  /// Google Places API base URL
  static const String googlePlacesBaseUrl =
      'https://maps.googleapis.com/maps/api/place';

  // ═══════════════════════════════════════════════════════════════
  //                    YANDEX MAPS API
  // ═══════════════════════════════════════════════════════════════

  /// Yandex Geocoder API Key — передаётся через --dart-define=YANDEX_GEOCODER_API_KEY=...
  static const String yandexGeocoderApiKey = String.fromEnvironment(
    'YANDEX_GEOCODER_API_KEY',
    defaultValue: '',
  );

  /// Yandex Suggest API Key — передаётся через --dart-define=YANDEX_SUGGEST_API_KEY=...
  static const String yandexSuggestApiKey = String.fromEnvironment(
    'YANDEX_SUGGEST_API_KEY',
    defaultValue: '',
  );

  /// Yandex Geocoder API base URL
  static const String yandexGeocoderBaseUrl =
      'https://geocode-maps.yandex.ru/1.x/';

  /// Yandex Suggest API base URL (autocomplete / address suggestions)
  static const String yandexSuggestBaseUrl =
      'https://suggest-maps.yandex.ru/v1/suggest';

  /// Yandex MapKit API Key — передаётся через --dart-define=YANDEX_MAPKIT_API_KEY=...
  static const String yandexMapKitApiKey = String.fromEnvironment(
    'YANDEX_MAPKIT_API_KEY',
  );

  // ═══════════════════════════════════════════════════════════════
  //                          AUTH ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String logout = '/auth/logout';
  static const String refreshToken = '/auth/refresh';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String verifyEmail = '/auth/verify-email';
  static const String me = '/auth/me'; // Получение текущего пользователя
  static const String deleteAccount = '/user/account';

  // Phone OTP auth
  static const String sendOtp = '/auth/phone/send-otp';
  static const String verifyOtp = '/auth/phone/verify-otp';
  static const String verifyOtpOnly = '/auth/phone/verify-otp-only';
  static const String phonePeekOtp = '/auth/phone/peek-otp';
  static const String phoneLogin = '/auth/phone/login';
  static const String phoneResetPassword = '/auth/phone/reset-password';

  // Social auth — Google + Apple (Authorization Code Flow + PKCE)
  static const String socialAuth = '/auth/social';

  // Sessions
  static const String sessions = '/auth/sessions';
  static const String linkedProviders = '/auth/linked-providers';
  static const String socialLink = '/auth/social/link';

  // Step-by-step phone registration
  static const String regValidateName = '/registration/validate-name';
  static const String regSendOtp = '/registration/send-otp';
  static const String regVerifyOtp = '/registration/verify-otp';
  static const String regComplete = '/registration/complete';

  // Agent
  static const String agentMe = '/agent/me';
  static const String agentStats = '/agent/me/stats';
  static const String agentCheckCode = '/agent/check-code';
  static const String agentApplication = '/agent/application';
  static const String agentActivity = '/agent/activity';

  // User profile
  static const String userProfile = '/user/profile';
  static const String userProfileAvatar = '/user/profile/avatar';
  static const String userProfileNameHistory = '/user/profile/name-history';
  static const String userProfilePhoneSendOtp = '/user/profile/phone/send-otp';
  static const String userProfilePhoneChange = '/user/profile/phone/change';
  static const String userProfileEmailSendVerify =
      '/user/profile/email/send-verification';
  static const String userProfileEmailVerify = '/user/profile/email/verify';
  static const String userProfilePrivacy = '/user/profile/privacy';
  static const String userProfileReviewStats = '/user/profile/review-stats';
  static const String userProfileReviewsByCategory = '/user/profile/reviews';

  // ═══════════════════════════════════════════════════════════════
  //                          JOBS ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String jobs = '/jobs';
  static const String jobSkillsSuggest = '/jobs/skills/suggest';
  static const String jobCategorySuggest = '/jobs/categories/suggest';
  static const String jobDetails = '/jobs/{id}';
  static const String jobCategories = '/jobs/categories';
  static const String jobCategoriesVersion = '/jobs/categories/version';
  static const String jobCategoryResolveById = '/jobs/categories/{id}/resolve';
  static const String jobCategoryLeaves = '/jobs/categories/{id}/leaves';
  static const String myJobs = '/jobs/my';
  static const String applyForJob = '/jobs/{id}/apply';
  static const String jobApplications = '/jobs/{id}/applications';
  static const String jobDealDetails = '/jobs/deals/{id}';
  static const String jobDealStart = '/jobs/deals/{id}/start';
  static const String jobDealConfirmCompletion =
      '/jobs/deals/{id}/confirm-completion';
  static const String jobDealCancel = '/jobs/deals/{id}/cancel';
  static const String jobDealConflict = '/jobs/deals/{id}/conflict';
  static const String jobSimilar = '/jobs/{id}/similar';
  static const String jobInteractionReply = '/jobs/interactions/{id}/reply';
  static const String jobInteractionConfirm = '/jobs/interactions/{id}/confirm';
  static const String jobInteractionReject = '/jobs/interactions/{id}/reject';
  static const String dealReviewsByDeal = '/deals/{dealType}/{dealId}/reviews';
  static const String dealReviewById = '/deals/reviews/{id}';

  // ═══════════════════════════════════════════════════════════════
  //                         MARKET ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String products = '/market/products';
  static const String productDetails = '/market/products/{id}';
  static const String productSimilar = '/market/products/{id}/similar';
  static const String productInteractions =
      '/market/products/{id}/interactions';
  static const String applyForProduct = '/market/products/{id}/apply';
  static const String marketInteractionReply =
      '/market/interactions/{id}/reply';
  static const String marketInteractionConfirm =
      '/market/interactions/{id}/confirm';
  static const String marketInteractionReject =
      '/market/interactions/{id}/reject';
  static const String marketDealDetails = '/market/deals/{id}';
  static const String marketDealStart = '/market/deals/{id}/start';
  static const String marketDealConfirmCompletion =
      '/market/deals/{id}/confirm-completion';
  static const String marketDealCancel = '/market/deals/{id}/cancel';
  static const String marketDealConflict = '/market/deals/{id}/conflict';
  static const String marketDealProposeQuantity =
      '/market/deals/{id}/propose-quantity';
  static const String marketDealConfirmQuantityProposal =
      '/market/deals/{id}/confirm-quantity-proposal';
  static const String marketDealRejectQuantityProposal =
      '/market/deals/{id}/reject-quantity-proposal';
  static const String productCategories = '/market/categories';
  static const String marketCategoriesVersion = '/market/categories/version';
  static const String marketCategoryLeaves = '/market/categories/{id}/leaves';
  static const String myProducts = '/market/products/my';
  static const String favoriteProducts = '/market/products/favorites';
  static const String toggleFavorite = '/market/products/{id}/favorite';

  // ═══════════════════════════════════════════════════════════════
  //                        SERVICES ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String services = '/services';
  static const String serviceDetails = '/services/{id}';
  static const String serviceSimilar = '/services/{id}/similar';
  static const String serviceInteractions = '/services/{id}/interactions';
  static const String applyForService = '/services/{id}/apply';
  static const String serviceInteractionReply =
      '/services/interactions/{id}/reply';
  static const String serviceInteractionAccept =
      '/services/interactions/{id}/confirm';
  static const String serviceInteractionDecline =
      '/services/interactions/{id}/reject';
  static const String serviceDealDetails = '/services/deals/{id}';
  static const String serviceDealStart = '/services/deals/{id}/start';
  static const String serviceDealConfirmCompletion =
      '/services/deals/{id}/confirm-completion';
  static const String serviceDealCancel = '/services/deals/{id}/cancel';
  static const String serviceDealConflict = '/services/deals/{id}/conflict';
  static const String serviceCategories = '/services/categories';
  static const String serviceCategoriesVersion = '/services/categories/version';
  static const String serviceCategoryLeaves =
      '/services/categories/{id}/leaves';
  static const String myServices = '/services/my';
  static const String bookService = '/services/{id}/book';

  // ═══════════════════════════════════════════════════════════════
  //                       LIVE LOCATION
  // ═══════════════════════════════════════════════════════════════
  /// PATCH /listings/{type}/{id}/live-location
  static const String liveLocationUpdate =
      '/listings/{type}/{id}/live-location';

  /// POST /listings/{type}/{id}/stop-live-tracking
  static const String stopLiveTracking =
      '/listings/{type}/{id}/stop-live-tracking';

  /// POST /listings/{type}/{id}/extend-live-tracking
  static const String extendLiveTracking =
      '/listings/{type}/{id}/extend-live-tracking';

  /// POST /listings/{type}/{id}/start-live-tracking
  static const String startLiveTracking =
      '/listings/{type}/{id}/start-live-tracking';

  // ═══════════════════════════════════════════════════════════════
  //                          MAP ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String semanticSearch = '/search/semantic';
  static const String mapNotes = '/map/notes';
  static const String mapRequests = '/map/requests';
  static const String mapEvents = '/map/events';
  static const String mapPins = '/map/pins';
  static const String mapZones = '/map/zones';
  static const String mapHeatmap = '/map/heatmap';
  static const String mapRequestAssignments = '/map/requests/{id}/assignments';
  static const String assignToMapRequest = '/map/requests/{id}/assign';
  static const String mapRequestAssignmentAccept =
      '/map/requests/assignments/{id}/accept';
  static const String mapRequestAssignmentDecline =
      '/map/requests/assignments/{id}/decline';
  static const String mapRequestDealDetails = '/map/requests/deals/{id}';
  static const String mapRequestDealStart = '/map/requests/deals/{id}/start';
  static const String mapRequestDealConfirmCompletion =
      '/map/requests/deals/{id}/confirm-completion';
  static const String mapRequestDealCancel = '/map/requests/deals/{id}/cancel';
  static const String mapRequestDealConflict =
      '/map/requests/deals/{id}/conflict';
  static const String mapNoteInteractions = '/map/notes/{id}/interactions';
  static const String mapNoteInteractionReply =
      '/map/notes/interactions/{id}/reply';
  static const String mapRequestInteractions =
      '/map/requests/{id}/interactions';
  static const String mapRequestInteractionReply =
      '/map/requests/interactions/{id}/reply';
  static const String mapEventInteractions = '/map/events/{id}/interactions';
  static const String mapEventInteractionReply =
      '/map/events/interactions/{id}/reply';
  static const String mapEventParticipants = '/map/events/{id}/participants';
  static const String joinMapEvent = '/map/events/{id}/join';
  static const String mapEventParticipantAccept =
      '/map/events/participants/{id}/accept';
  static const String mapEventParticipantDecline =
      '/map/events/participants/{id}/decline';
  static const String mapEventDealDetails = '/map/events/deals/{id}';
  static const String mapEventDealStart = '/map/events/deals/{id}/start';
  static const String mapEventDealConfirmCompletion =
      '/map/events/deals/{id}/confirm-completion';
  static const String mapEventDealCancel = '/map/events/deals/{id}/cancel';
  static const String mapEventDealConflict = '/map/events/deals/{id}/conflict';

  // ═══════════════════════════════════════════════════════════════
  //                          CHAT ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String conversations = '/chat/conversations';
  static const String archivedConversations = '/chat/conversations/archived';
  static const String chatStream = '/chat/stream';
  static const String chatOnlinePresence = '/chat/presence';
  static const String conversationDetails = '/chat/conversations/{id}';
  static const String messages = '/chat/conversations/{id}/messages';
  static const String chatPresence = '/chat/conversations/{id}/presence';
  static const String chatTyping = '/chat/conversations/{id}/typing';
  static const String sendMessage = '/chat/conversations/{id}/messages';
  static const String reviewChatAccess = '/chat/conversations/{id}/access';
  static const String markAsRead = '/chat/conversations/{id}/read';
  static const String archiveConversation = '/chat/conversations/{id}/archive';
  static const String unarchiveConversation =
      '/chat/conversations/{id}/unarchive';
  static const String requestAccessForArchivedConversation =
      '/chat/conversations/{id}/request-access';

  static const String supportConversation = '/support/conversation';
  static const String guestSupportStart = '/support/guest';
  static const String guestSupportMessages = '/support/guest/messages';
  static const String guestSupportSend = '/support/guest/send';

  // ═══════════════════════════════════════════════════════════════
  //                        USER ACTIONS
  // ═══════════════════════════════════════════════════════════════
  static const String blockUser = '/users/{id}/block';
  static const String unblockUser = '/users/{id}/block';
  static const String publicUserProfile = '/users/{id}/profile';
  static const String reportUser = '/users/{id}/report';

  // ═══════════════════════════════════════════════════════════════
  //                        PROFILE ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String profile = '/profile';
  static const String updateProfile = '/profile';
  static const String uploadAvatar = '/profile/avatar';
  static const String changePassword = '/profile/change-password';
  static const String myActivity = '/profile/activity';

  // ═══════════════════════════════════════════════════════════════
  //                     NOTIFICATIONS ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String notifications = '/notifications';
  static const String markNotificationAsRead = '/notifications/{id}/read';
  static const String markAllAsRead = '/notifications/read-all';
  static const String registerDeviceToken = '/notifications/register-device';
  static const String unregisterDeviceToken =
      '/notifications/unregister-device';

  // ═══════════════════════════════════════════════════════════════
  //                         UPLOAD ENDPOINTS
  // ═══════════════════════════════════════════════════════════════
  static const String uploadImage = '/upload/image';
  static const String uploadMultipleImages = '/upload/images';
}
