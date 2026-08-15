/// Константы названий роутов приложения
class RouteNames {
  RouteNames._();

  // ═══════════════════════════════════════════════════════════════
  //                          AUTH ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String authWelcome = '/auth';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String verifyEmail = '/verify-email';
  static const String phoneLogin = '/phone-login';
  static const String otpVerify = '/otp-verify';
  static const String phoneRegister = '/phone-register';

  // ═══════════════════════════════════════════════════════════════
  //                          MAIN ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String main = '/';

  // ═══════════════════════════════════════════════════════════════
  //                          JOBS ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String jobs = '/jobs';
  static const String jobDetails = '/jobs/:id(\\d+)';
  static const String postJob = '/jobs/post';
  static const String myJobs = '/jobs/my';
  static const String editJob = '/jobs/:id/edit';

  // ═══════════════════════════════════════════════════════════════
  //                         MARKET ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String market = '/market';
  static const String productDetails = '/market/products/:id';
  static const String postProduct = '/market/post';
  static const String myProducts = '/market/my';
  static const String editProduct = '/market/products/:id/edit';
  static const String favorites = '/market/favorites';

  // ═══════════════════════════════════════════════════════════════
  //                        SERVICES ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String services = '/services';
  static const String serviceDetails = '/services/:id';
  static const String postService = '/services/post';
  static const String myServices = '/services/my';
  static const String editService = '/services/:id/edit';

  // ═══════════════════════════════════════════════════════════════
  //                          MAP ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String map = '/map';
  static const String markerDetails = '/map/markers/:id';
  static const String postNote = '/map/post-note';
  static const String postRequest = '/map/post-request';
  static const String postEvent = '/map/post-event';

  // ═══════════════════════════════════════════════════════════════
  //                          CHAT ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String conversations = '/chat';
  static const String chat = '/chat/:id';
  static const String guestSupportChat = '/chat/guest-support';
  static const String supportProfile   = '/chat/support-profile';

  // ═══════════════════════════════════════════════════════════════
  //                        PROFILE ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String profile = '/profile';
  static const String profileLogin = '/profile/login';
  static const String profileRegister = '/profile/register';
  static const String profileForgotPassword = '/profile/forgot-password';
  static const String editProfile = '/profile/edit';
  static const String settings = '/profile/settings';
  static const String changePassword = '/profile/change-password';
  static const String myActivity = '/profile/activity';
  static const String userProfile = '/profile/:id';
  static const String profileCategoryReviews = '/profile/reviews/:category';

  // ═══════════════════════════════════════════════════════════════
  //                      NOTIFICATIONS ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String notifications = '/notifications';

  // ═══════════════════════════════════════════════════════════════
  //                         OTHER ROUTES
  // ═══════════════════════════════════════════════════════════════
  static const String search = '/search';
  static const String categories = '/categories';
  static const String about = '/about';
  static const String termsOfService = '/terms';
  static const String privacyPolicy = '/privacy';
  static const String help = '/help';

  // ═══════════════════════════════════════════════════════════════
  //                      HELPER METHODS
  // ═══════════════════════════════════════════════════════════════

  /// Получить путь к деталям вакансии
  static String getJobDetailsPath(int jobId) => '/jobs/$jobId';

  /// Получить путь к редактированию вакансии
  static String getEditJobPath(int jobId) => '/jobs/$jobId/edit';

  /// Получить путь к деталям товара
  static String getProductDetailsPath(int productId) => '/market/products/$productId';

  /// Получить путь к редактированию товара
  static String getEditProductPath(int productId) => '/market/products/$productId/edit';

  /// Получить путь к деталям услуги
  static String getServiceDetailsPath(int serviceId) => '/services/$serviceId';

  /// Получить путь к редактированию услуги
  static String getEditServicePath(int serviceId) => '/services/$serviceId/edit';

  /// Получить путь к чату с пользователем
  static String getChatPath(int conversationId) => '/chat/$conversationId';

  /// Получить путь к профилю пользователя
  static String getUserProfilePath(int userId) => '/profile/$userId';

  /// Получить путь к списку отзывов по категории профиля
  static String getProfileCategoryReviewsPath(String category) => '/profile/reviews/$category';

  /// Получить путь к маркеру на карте
  static String getMarkerDetailsPath(int markerId) => '/map/markers/$markerId';
}
