import 'package:equatable/equatable.dart';
import 'location.dart';

/// Тип маркера на карте
enum MarkerType {
  job('job', 'Работа', '💼'),
  note('note', 'Заметки', '📝'),
  request('request', 'Запросы', '🙋'),
  poputi('poputi', 'Попутчики', '🚗'),
  events('events', 'События', '🎉'),
  service('service', 'Услуги', '🔧'),
  product('product', 'Товары', '🛒');

  final String value;
  final String label;
  final String emoji;

  const MarkerType(this.value, this.label, this.emoji);

  static MarkerType fromString(String value) {
    return MarkerType.values.firstWhere(
      (e) => e.value == value || (value == 'market' && e == MarkerType.product),
      orElse: () => MarkerType.job,
    );
  }

  /// The type string expected by backend API routes (e.g. PATCH /listings/{type}/...).
  /// Products use 'market' on the backend while internally typed as 'product'.
  String get backendType => this == MarkerType.product ? 'market' : value;
}

/// Entity маркера на карте
class MapMarker extends Equatable {
  final int id;
  final MarkerType type;
  final String title;
  final String description;
  final Location location;
  final double? price;
  final String? category;
  final String? imageUrl;
  /// All image URLs for this marker (may contain more than the primary imageUrl).
  final List<String> imageUrls;
  final String? authorName;
  final String? authorAvatar;
  final int? authorId;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool isActive;
  final Map<String, String>? titleTranslations;
  final Map<String, String>? descriptionTranslations;
  final String? originalTitle;
  final String? originalDescription;
  final String? originalLanguage;
  final bool showOriginal;
  /// For market products: 'sell' | 'buy' | 'free'. Null for other types.
  final String? listingType;
  /// 'static' | 'live'
  final String locationType;
  /// Whether this live listing is temporarily paused due to inactivity.
  final bool liveIsPaused;
  /// Whether this listing belongs to the current user.
  final bool isMine;

  const MapMarker({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.location,
    this.price,
    this.category,
    this.imageUrl,
    this.imageUrls = const [],
    this.authorName,
    this.authorAvatar,
    this.authorId,
    this.createdAt,
    this.expiresAt,
    this.isActive = true,
    this.titleTranslations,
    this.descriptionTranslations,
    this.originalTitle,
    this.originalDescription,
    this.originalLanguage,
    this.showOriginal = false,
    this.listingType,
    this.locationType = 'static',
    this.liveIsPaused = false,
    this.isMine = false,
  });

  /// Широта (shortcut)
  double get latitude => location.latitude;

  /// Долгота (shortcut)
  double get longitude => location.longitude;

  /// Форматированная цена
  String get formattedPrice {
    if (price == null || price == 0) return 'Бесплатно';

    // Форматируем с разделителями тысяч
    final priceStr = price!.toStringAsFixed(0);
    final buffer = StringBuffer();
    int count = 0;

    for (int i = priceStr.length - 1; i >= 0; i--) {
      buffer.write(priceStr[i]);
      count++;
      if (count == 3 && i > 0) {
        buffer.write(' ');
        count = 0;
      }
    }

    return '${buffer.toString().split('').reversed.join()} сум';
  }

  /// Расстояние до точки
  double distanceTo(Location other) => location.distanceTo(other);

  /// Истёк ли срок
  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  /// Key used to look up the pin asset.
  /// For market products this differentiates sell/buy/free pins.
  String get pinAssetKey {
    if (type == MarkerType.product) {
      switch (listingType) {
        case 'buy':
          return 'product_buy';
        case 'free':
          return 'product_free';
        default:
          return 'product';
      }
    }
    return type.value;
  }

  /// Копия с изменениями
  MapMarker copyWith({
    int? id,
    MarkerType? type,
    String? title,
    String? description,
    Location? location,
    double? price,
    String? category,
    String? imageUrl,
    List<String>? imageUrls,
    String? authorName,
    String? authorAvatar,
    int? authorId,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? isActive,
    Map<String, String>? titleTranslations,
    Map<String, String>? descriptionTranslations,
    String? originalTitle,
    String? originalDescription,
    String? originalLanguage,
    bool? showOriginal,
    String? listingType,
    String? locationType,
    bool? liveIsPaused,
    bool? isMine,
  }) {
    return MapMarker(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      price: price ?? this.price,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      authorId: authorId ?? this.authorId,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isActive: isActive ?? this.isActive,
      titleTranslations: titleTranslations ?? this.titleTranslations,
      descriptionTranslations: descriptionTranslations ?? this.descriptionTranslations,
      originalTitle: originalTitle ?? this.originalTitle,
      originalDescription: originalDescription ?? this.originalDescription,
      originalLanguage: originalLanguage ?? this.originalLanguage,
      showOriginal: showOriginal ?? this.showOriginal,
      listingType: listingType ?? this.listingType,
      locationType: locationType ?? this.locationType,
      liveIsPaused: liveIsPaused ?? this.liveIsPaused,
      isMine: isMine ?? this.isMine,
    );
  }

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    description,
    location,
    price,
    category,
    imageUrl,
    imageUrls,
    authorName,
    authorAvatar,
    authorId,
    createdAt,
    expiresAt,
    isActive,
    titleTranslations,
    descriptionTranslations,
    originalTitle,
    originalDescription,
    originalLanguage,
    showOriginal,
    listingType,
    locationType,
    liveIsPaused,
    isMine,
  ];
}
