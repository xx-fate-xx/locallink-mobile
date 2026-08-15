import '../../domain/entities/service.dart';

class ServiceModel extends Service {
  const ServiceModel({
    required super.id,
    required super.title,
    required super.description,
    required super.price,
    super.isNegotiable,
    super.priceType = 'fixed',
    required super.currency,
    required super.location,
    required super.categoryId,
    super.categoryName,
    super.aiBadge,
    super.listingType = 'offer',
    required super.rating,
    required super.reviewsCount,
    required super.status,
    super.ownerId,
    required super.ownerName,
    required super.ownerAvatarUrl,
    super.ownerPhone,
    required super.isMine,
    super.createdAt,
    super.latitude,
    super.longitude,
    super.locationType,
    super.liveIsPaused,
    super.liveStartedAt,
    super.liveRequestStatus,
    super.schedule,
    super.images,
    super.titleTranslations,
    super.descriptionTranslations,
    super.originalTitle,
    super.originalDescription,
    super.originalLanguage,
    super.showOriginal,
    super.translationStatus,
    super.contactPhoneMode,
    super.customPhone,
    super.resolvedPhoneNumber,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    final idValue = _firstPresent(json, const ['id']);
    final titleValue = _firstPresent(json, const ['title']);
    final descriptionValue = _firstPresent(json, const ['description']);
    final priceValue = _firstPresent(json, const ['price']);
    final priceTypeValue = _firstPresent(json, const ['priceType', 'price_type']);
    final currencyValue = _firstPresent(json, const ['currency']);
    final locationValue = _firstPresent(json, const ['location']);
    final categoryIdValue = _firstPresent(json, const [
      'categoryId',
      'category_id',
    ]);
    final categoryNameValue = _firstPresent(json, const [
      'categoryName',
      'category_name',
    ]);
    final aiBadgeValue = _firstPresent(json, const [
      'aiBadge',
      'ai_badge',
      'aiBadgeLabel',
      'badge',
    ]);
    final listingTypeValue = _firstPresent(json, const [
      'listingType',
      'listing_type',
    ]);
    final ratingValue = _firstPresent(json, const ['rating']);
    final reviewsCountValue = _firstPresent(json, const [
      'reviewsCount',
      'reviews_count',
    ]);
    final statusValue = _firstPresent(json, const ['status']);
    final ownerNameValue = _firstPresent(json, const [
      'ownerName',
      'owner_name',
    ]);
    final ownerIdValue = _firstPresent(json, const [
      'ownerId',
      'owner_id',
    ]);
    final ownerAvatarValue = _firstPresent(json, const [
      'ownerAvatarUrl',
      'owner_avatar_url',
    ]);
    final latitudeValue = _firstPresent(json, const ['latitude', 'lat']);
    final longitudeValue = _firstPresent(json, const [
      'longitude',
      'lon',
      'lng',
    ]);
    final scheduleValue = _firstPresent(json, const ['schedule']);
    final imagesValue = _firstPresent(json, const ['images']);
    final createdAtValue = _firstPresent(json, const [
      'createdAt',
      'created_at',
      'publishedAt',
      'published_at',
      'date',
      'timestamp',
    ]);

    return ServiceModel(
      id: idValue?.toString() ?? '',
      title: titleValue?.toString() ?? '',
      description: descriptionValue?.toString() ?? '',
      price: _toDouble(priceValue),
      isNegotiable: _toBool(_firstPresent(json, const ['isNegotiable', 'is_negotiable'])),
      priceType: priceTypeValue?.toString() ?? 'fixed',
      currency: currencyValue?.toString() ?? 'UZS',
      location: locationValue?.toString() ?? '',
      categoryId: categoryIdValue?.toString() ?? '',
      categoryName: categoryNameValue?.toString(),
      aiBadge: aiBadgeValue?.toString(),
      listingType: listingTypeValue?.toString() ?? 'offer',
      rating: _toDouble(ratingValue),
      reviewsCount: _toInt(reviewsCountValue),
      status: statusValue?.toString() ?? 'ACTIVE',
      ownerId: ownerIdValue?.toString(),
      ownerName: ownerNameValue?.toString() ?? '',
      ownerAvatarUrl: ownerAvatarValue?.toString(),
      ownerPhone: _firstPresent(json, const ['ownerPhone', 'owner_phone'])?.toString(),
      isMine: _toBool(
        _firstPresent(json, const ['isMine', 'is_mine', 'mine', 'own']),
      ),
      createdAt: _toNullableDateTime(createdAtValue),
      latitude: _toNullableDouble(latitudeValue),
      longitude: _toNullableDouble(longitudeValue),
      locationType: json['locationType'] as String? ?? 'static',
      liveIsPaused: json['liveIsPaused'] as bool? ?? false,
      liveStartedAt: json['liveStartedAt'] != null
          ? DateTime.tryParse(json['liveStartedAt'] as String)
          : null,
      liveRequestStatus:
          (json['liveRequestStatus'] ?? json['live_request_status']) as String? ??
              'none',
      schedule: (scheduleValue as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ServiceScheduleEntry.fromJson)
          .where(
            (item) =>
                item.day.trim().isNotEmpty &&
                item.from.trim().isNotEmpty &&
                item.to.trim().isNotEmpty,
          )
          .toList(growable: false),
      images: (imagesValue as List<dynamic>? ?? const <dynamic>[])
          .map((item) {
            if (item is String) return item;
            if (item is Map) return item['url']?.toString() ?? '';
            return '';
          })
          .where((item) => item.trim().isNotEmpty)
          .toList(growable: false),
      titleTranslations: _parseTranslations(json['titleTranslations']),
      descriptionTranslations: _parseTranslations(json['descriptionTranslations']),
      originalTitle: json['originalTitle'] as String?,
      originalDescription: json['originalDescription'] as String?,
      originalLanguage: json['originalLanguage'] as String?,
      showOriginal: _toBool(_firstPresent(json, const ['showOriginal'])),
      translationStatus: _firstPresent(json, const ['translationStatus', 'translation_status']),
      contactPhoneMode: _firstPresent(json, const ['contactPhoneMode', 'contact_phone_mode']) as String? ?? 'registered',
      customPhone: _firstPresent(json, const ['customPhone', 'custom_phone']) as String?,
      resolvedPhoneNumber: _firstPresent(json, const ['resolvedPhoneNumber', 'resolved_phone_number']) as String?,
    );
  }

  static dynamic _firstPresent(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      if (json.containsKey(key)) {
        return json[key];
      }
    }
    return null;
  }

  static bool _toBool(dynamic value) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    final normalized = value?.toString().trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return false;
    }
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double? _toNullableDouble(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value.toString());
  }

  static DateTime? _toNullableDateTime(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return value;
    }

    if (value is num) {
      final raw = value.toInt();
      final milliseconds = raw > 9999999999 ? raw : raw * 1000;
      return DateTime.fromMillisecondsSinceEpoch(milliseconds);
    }

    final text = value.toString().trim();
    if (text.isEmpty) {
      return null;
    }

    final parsed = DateTime.tryParse(text);
    if (parsed != null) {
      return parsed;
    }

    final numeric = int.tryParse(text);
    if (numeric == null) {
      return null;
    }

    final milliseconds = numeric > 9999999999 ? numeric : numeric * 1000;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'price': price,
      'isNegotiable': isNegotiable,
      'priceType': priceType,
      'currency': currency,
      'location': location,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'aiBadge': aiBadge,
      'listingType': listingType,
      'rating': rating,
      'reviewsCount': reviewsCount,
      'status': status,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerAvatarUrl': ownerAvatarUrl,
      'isMine': isMine,
      'createdAt': createdAt?.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'locationType': locationType,
      'schedule': schedule.map((item) => item.toJson()).toList(growable: false),
      'images': images,
      'titleTranslations': titleTranslations,
      'descriptionTranslations': descriptionTranslations,
      'originalTitle': originalTitle,
      'originalDescription': originalDescription,
      'originalLanguage': originalLanguage,
      'showOriginal': showOriginal,
      'translationStatus': translationStatus,
      'contactPhoneMode': contactPhoneMode,
      'customPhone': customPhone,
      'resolvedPhoneNumber': resolvedPhoneNumber,
    };
  }

  static Map<String, String>? _parseTranslations(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    }
    return null;
  }
}
