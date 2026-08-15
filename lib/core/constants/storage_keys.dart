/// Storage Keys
/// Ключи для SharedPreferences и других локальных хранилищ
class StorageKeys {
  // Prevent instantiation
  StorageKeys._();

  // ═══════════════════════════════════════════════════════════════
  //                        AUTH & USER DATA
  // ═══════════════════════════════════════════════════════════════
  
  /// JWT Access Token
  static const String accessToken = 'access_token';
  
  /// JWT Refresh Token
  static const String refreshToken = 'refresh_token';
  
  /// ID текущего пользователя
  static const String userId = 'user_id';
  
  /// Данные пользователя (JSON)
  static const String userData = 'user_data';
  
  /// Флаг "Запомнить меня"
  static const String rememberMe = 'remember_me';
  
  /// Email последнего залогиненного пользователя
  static const String lastEmail = 'last_email';

  // ═══════════════════════════════════════════════════════════════
  //                          APP SETTINGS
  // ═══════════════════════════════════════════════════════════════
  
  /// Текущий язык приложения
  static const String languageCode = 'language_code';
  
  /// Тема приложения (light/dark/system)
  static const String themeMode = 'theme_mode';
  
  /// Флаг первого запуска приложения
  static const String isFirstLaunch = 'is_first_launch';
  
  /// Флаг завершения онбординга
  static const String onboardingCompleted = 'onboarding_completed';

  // ═══════════════════════════════════════════════════════════════
  //                        NOTIFICATIONS
  // ═══════════════════════════════════════════════════════════════
  
  /// Firebase Device Token
  static const String deviceToken = 'device_token';
  
  /// Включены ли push-уведомления
  static const String pushNotificationsEnabled = 'push_notifications_enabled';
  
  /// Включены ли уведомления о сообщениях
  static const String chatNotificationsEnabled = 'chat_notifications_enabled';

  // ═══════════════════════════════════════════════════════════════
  //                          LOCATION
  // ═══════════════════════════════════════════════════════════════
  
  /// Последняя известная широта
  static const String lastLatitude = 'last_latitude';
  
  /// Последняя известная долгота
  static const String lastLongitude = 'last_longitude';
  
  /// Разрешение на использование геолокации
  static const String locationPermissionGranted = 'location_permission_granted';

  // ═══════════════════════════════════════════════════════════════
  //                           CACHE
  // ═══════════════════════════════════════════════════════════════
  
  /// Timestamp последнего обновления категорий Jobs
  static const String jobsCategoriesCache = 'jobs_categories_cache';
  static const String jobsCategoriesCacheTimestamp = 'jobs_categories_cache_timestamp';
  
  /// Timestamp последнего обновления категорий Market
  static const String marketCategoriesCache = 'market_categories_cache';
  static const String marketCategoriesCacheTimestamp = 'market_categories_cache_timestamp';
  
  /// Timestamp последнего обновления категорий Services
  static const String servicesCategoriesCache = 'services_categories_cache';
  static const String servicesCategoriesCacheTimestamp = 'services_categories_cache_timestamp';

  // ═══════════════════════════════════════════════════════════════
  //                        SEARCH HISTORY
  // ═══════════════════════════════════════════════════════════════
  
  /// История поиска Jobs
  static const String jobsSearchHistory = 'jobs_search_history';
  
  /// История поиска Market
  static const String marketSearchHistory = 'market_search_history';
  
  /// История поиска Services
  static const String servicesSearchHistory = 'services_search_history';

  // ═══════════════════════════════════════════════════════════════
  //                          FAVORITES
  // ═══════════════════════════════════════════════════════════════
  
  /// Избранные вакансии (список ID)
  static const String favoriteJobs = 'favorite_jobs';
  
  /// Избранные товары (список ID)
  static const String favoriteProducts = 'favorite_products';
  
  /// Избранные услуги (список ID)
  static const String favoriteServices = 'favorite_services';

  // ═══════════════════════════════════════════════════════════════
  //                          FILTERS
  // ═══════════════════════════════════════════════════════════════
  
  /// Сохраненные фильтры для Jobs
  static const String jobsFilters = 'jobs_filters';
  
  /// Сохраненные фильтры для Market
  static const String marketFilters = 'market_filters';
  
  /// Сохраненные фильтры для Services
  static const String servicesFilters = 'services_filters';

  // ═══════════════════════════════════════════════════════════════
  //                        HIVE BOX NAMES
  // ═══════════════════════════════════════════════════════════════
  
  /// Hive box для чатов
  static const String chatBox = 'chat_box';
  
  /// Hive box для сообщений
  static const String messagesBox = 'messages_box';
  
  /// Hive box для пользователей
  static const String usersBox = 'users_box';

  // ═══════════════════════════════════════════════════════════════
  //                    GUEST SUPPORT
  // ═══════════════════════════════════════════════════════════════

  /// Постоянный UUID устройства (генерируется один раз)
  static const String deviceId = 'device_id';

  /// Токен гостевой сессии поддержки
  static const String guestSupportToken = 'guest_support_token';

  /// ID разговора гостя с поддержкой
  static const String guestSupportConversationId = 'guest_support_conversation_id';
}
