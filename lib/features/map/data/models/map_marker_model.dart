import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import 'location_model.dart';

/// Data Model для MapMarker (для JSON сериализации)
class MapMarkerModel extends MapMarker {
  const MapMarkerModel({
    required super.id,
    required super.type,
    required super.title,
    required super.description,
    required super.location,
    super.price,
    super.category,
    super.imageUrl,
    super.imageUrls = const [],
    super.authorName,
    super.authorAvatar,
    super.authorId,
    super.createdAt,
    super.expiresAt,
    super.isActive,
    super.titleTranslations,
    super.descriptionTranslations,
    super.originalTitle,
    super.originalDescription,
    super.originalLanguage,
    super.showOriginal,
    super.listingType,
    super.locationType,
    super.liveIsPaused,
    super.isMine,
  });

  /// Создать из JSON
  factory MapMarkerModel.fromJson(Map<String, dynamic> json) {
    return MapMarkerModel(
      id: json['id'] as int,
      type: MarkerType.fromString(json['type'] as String),
      title: json['title'] as String,
      description: json['description'] as String,
      location: Location(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      ),
      price: json['price'] != null ? (json['price'] as num).toDouble() : null,
      category: json['category'] as String?,
      imageUrl: json['image_url'] as String?,
      imageUrls: (json['image_urls'] as List<dynamic>? ?? [])
          .whereType<String>()
          .toList(growable: false),
      authorName: json['author_name'] as String?,
      authorAvatar: json['author_avatar'] as String?,
      authorId: json['author_id'] is int
          ? json['author_id'] as int
          : int.tryParse((json['author_id'] ?? '').toString()),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'] as String)
          : null,
      isActive: json['is_active'] as bool? ?? true,
      titleTranslations: _parseTranslations(json['titleTranslations']),
      descriptionTranslations: _parseTranslations(json['descriptionTranslations']),
      originalTitle: json['originalTitle'] as String?,
      originalDescription: json['originalDescription'] as String?,
      originalLanguage: json['originalLanguage'] as String?,
      showOriginal: json['showOriginal'] as bool? ?? false,
      listingType: json['listing_type'] as String?,
      locationType: json['location_type'] as String? ?? 'static',
      liveIsPaused: json['live_is_paused'] as bool? ?? false,
      isMine: json['isMine'] as bool? ?? false,
    );
  }

  /// Создать из Entity
  factory MapMarkerModel.fromEntity(MapMarker entity) {
    return MapMarkerModel(
      id: entity.id,
      type: entity.type,
      title: entity.title,
      description: entity.description,
      location: entity.location,
      price: entity.price,
      category: entity.category,
      imageUrl: entity.imageUrl,
      imageUrls: entity.imageUrls,
      authorName: entity.authorName,
      authorAvatar: entity.authorAvatar,
      authorId: entity.authorId,
      createdAt: entity.createdAt,
      expiresAt: entity.expiresAt,
      isActive: entity.isActive,
      titleTranslations: entity.titleTranslations,
      descriptionTranslations: entity.descriptionTranslations,
      originalTitle: entity.originalTitle,
      originalDescription: entity.originalDescription,
      originalLanguage: entity.originalLanguage,
      showOriginal: entity.showOriginal,
      listingType: entity.listingType,
      locationType: entity.locationType,
      liveIsPaused: entity.liveIsPaused,
      isMine: entity.isMine,
    );
  }

  /// Преобразовать в JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.value,
      'title': title,
      'description': description,
      'latitude': location.latitude,
      'longitude': location.longitude,
      if (price != null) 'price': price,
      if (category != null) 'category': category,
      if (imageUrl != null) 'image_url': imageUrl,
      if (imageUrls.isNotEmpty) 'image_urls': imageUrls,
      if (authorName != null) 'author_name': authorName,
      if (authorAvatar != null) 'author_avatar': authorAvatar,
      if (authorId != null) 'author_id': authorId,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (expiresAt != null) 'expires_at': expiresAt!.toIso8601String(),
      'is_active': isActive,
      'showOriginal': showOriginal,
      if (originalTitle != null) 'originalTitle': originalTitle,
      if (originalDescription != null) 'originalDescription': originalDescription,
      if (originalLanguage != null) 'originalLanguage': originalLanguage,
      if (titleTranslations != null) 'titleTranslations': titleTranslations,
      if (descriptionTranslations != null) 'descriptionTranslations': descriptionTranslations,
      if (listingType != null) 'listing_type': listingType,
      'location_type': locationType,
      'isMine': isMine,
    };
  }

  /// Преобразовать в Entity
  MapMarker toEntity() {
    return MapMarker(
      id: id,
      type: type,
      title: title,
      description: description,
      location: location,
      price: price,
      category: category,
      imageUrl: imageUrl,
      imageUrls: imageUrls,
      authorName: authorName,
      authorAvatar: authorAvatar,
      authorId: authorId,
      createdAt: createdAt,
      expiresAt: expiresAt,
      isActive: isActive,
      titleTranslations: titleTranslations,
      descriptionTranslations: descriptionTranslations,
      originalTitle: originalTitle,
      originalDescription: originalDescription,
      originalLanguage: originalLanguage,
      showOriginal: showOriginal,
      listingType: listingType,
      locationType: locationType,
      isMine: isMine,
    );
  }

  static Map<String, String>? _parseTranslations(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    }
    return null;
  }
}
