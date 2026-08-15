/// App Constants
/// Общие константы приложения
class AppConstants {
  // Prevent instantiation
  AppConstants._();

  /// Название приложения
  static const String appName = 'LocalLink';

  /// Версия API
  static const String apiVersion = 'v1';

  /// Пагинация
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;

  /// Геолокация
  static const double defaultLatitude = 41.2995; // Ташкент по умолчанию
  static const double defaultLongitude = 69.2401;
  static const double nearbyRadiusInKm = 10.0; // Радиус поиска ближайших объектов

  /// Изображения
  static const int maxImageSize = 5 * 1024 * 1024; // 5 MB
  static const int imageQuality = 85; // Качество сжатия (0-100)
  static const int maxImagesPerPost = 5;
  static const List<String> allowedImageFormats = ['jpg', 'jpeg', 'png', 'webp'];

  /// Валидация
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 50;
  static const int minUsernameLength = 3;
  static const int maxUsernameLength = 30;
  static const int maxDescriptionLength = 1000;
  static const int maxTitleLength = 100;

  /// Цены
  static const String defaultCurrency = 'UZS';
  static const String currencySymbol = 'сум';

  /// Timeouts
  static const int searchDebounceMs = 500; // Задержка для поиска
  static const int autoLogoutMinutes = 30; // Автологаут при неактивности

  /// Auto refresh (polling)
  static const Duration jobsAutoRefreshActiveInterval = Duration(seconds: 5);
  static const Duration jobsAutoRefreshIdleInterval = Duration(seconds: 20);
  static const Duration mapAutoRefreshActiveInterval = Duration(seconds: 10);
  static const Duration mapAutoRefreshIdleInterval = Duration(seconds: 90);

  /// Cache
  static const Duration cacheDuration = Duration(hours: 1);
  static const Duration tokenRefreshThreshold = Duration(minutes: 5);

  /// Job Types (из твоих категорий)
  static const List<String> jobTypes = [
    'emergency',
    'daily',
    'short_term',
    'long_term',
  ];

  /// Listing Types (для Market)
  static const List<String> listingTypes = [
    'sell',
    'buy',
    'free',
  ];

  /// Message Types
  static const List<String> messageTypes = [
    'text',
    'image',
    'location',
  ];

  /// Marker Types (для карты)
  static const List<String> markerTypes = [
    'job',
    'product',
    'service',
  ];

  /// Languages
  static const List<String> supportedLanguages = [
    'en', // English
    'ru', // Русский
    'uz', // O'zbek
  ];
  static const String defaultLanguage = 'ru';

  /// Date Formats
  static const String dateFormat = 'dd.MM.yyyy';
  static const String timeFormat = 'HH:mm';
  static const String dateTimeFormat = 'dd.MM.yyyy HH:mm';

  /// Animation Durations
  static const Duration shortAnimationDuration = Duration(milliseconds: 200);
  static const Duration mediumAnimationDuration = Duration(milliseconds: 300);
  static const Duration longAnimationDuration = Duration(milliseconds: 500);

  /// Error Messages
  static const String genericErrorMessage = 'Что-то пошло не так. Попробуйте снова.';
  static const String noInternetMessage = 'Нет подключения к интернету';
  static const String timeoutMessage = 'Превышено время ожидания запроса';
  static const String unauthorizedMessage = 'Необходима авторизация';
  static const String forbiddenMessage = 'Доступ запрещен';
  static const String notFoundMessage = 'Данные не найдены';
  static const String serverErrorMessage = 'Ошибка сервера';
}
