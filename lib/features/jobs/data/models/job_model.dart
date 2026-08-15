import '../../domain/entities/job.dart';
import '../../domain/entities/job_image.dart';
import '../../domain/entities/job_type.dart';

class JobModel extends Job {
  const JobModel({
    required super.id,
    required super.title,
    super.shortDescription,
    required super.description,
    required super.price,
    super.isNegotiable,
    required super.currency,
    super.paymentType,
    required super.location,
    super.latitude,
    super.longitude,
    super.locationType,
    super.liveIsPaused,
    super.liveStartedAt,
    super.liveRequestStatus,
    required super.categoryId,
    super.categoryName,
    super.aiBadgeLabel,
    required super.jobType,
    super.workersNeeded,
    super.filledSlots,
    super.completedSlots,
    super.skills,
    super.images,
    required super.status,
    super.classificationNotice,
    super.ownerId,
    required super.ownerName,
    required super.ownerAvatarUrl,
    super.ownerPhone,
    required super.isMine,
    required super.createdAt,
    super.views,
    super.rating,
    super.reviewsCount,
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

  factory JobModel.fromJson(Map<String, dynamic> json) {
    return JobModel(
      id: json['id'] as String,
      title: json['title'] as String,
      shortDescription: json['shortDescription'] as String? ?? '',
      description: json['description'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      isNegotiable: json['isNegotiable'] as bool? ?? json['is_negotiable'] as bool? ?? false,
      currency: json['currency'] as String? ?? 'UZS',
      paymentType: json['paymentType'] as String? ?? 'fixed',
      location: json['location'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      locationType: json['locationType'] as String? ?? 'static',
      liveIsPaused: json['liveIsPaused'] as bool? ?? false,
      liveStartedAt: json['liveStartedAt'] != null
          ? DateTime.tryParse(json['liveStartedAt'] as String)
          : null,
      liveRequestStatus:
          (json['liveRequestStatus'] ?? json['live_request_status']) as String? ??
              'none',
        categoryId:
          (json['categoryId'] ?? json['category_id']) as String? ?? '',
        categoryName:
          (json['categoryName'] ?? json['category_name']) as String? ?? '',
      aiBadgeLabel: json['aiBadgeLabel'] as String? ?? '',
      jobType: JobTypeMapper.fromJson(json['jobType']),
      workersNeeded: json['workersNeeded'] as int? ?? 1,
      filledSlots: json['filledSlots'] as int? ?? 0,
      completedSlots: json['completedSlots'] as int? ?? 0,
      skills: ((json['skills'] as List<dynamic>?) ?? [])
          .map((item) => item.toString())
          .toList(),
      images: _parseImages(json['images']),
      status: json['status'] as String? ?? 'ACTIVE',
      classificationNotice: (json['classificationNotice'] ?? json['classification_notice']) as String?,
      ownerId: (json['ownerId'] ?? json['owner_id']) as String?,
        ownerName: (json['ownerName'] ?? json['owner_name']) as String? ?? '',
        ownerAvatarUrl:
          (json['ownerAvatarUrl'] ?? json['owner_avatar_url']) as String?,
        ownerPhone: (json['ownerPhone'] ?? json['owner_phone']) as String?,
        isMine: (json['isMine'] ?? json['is_mine']) as bool? ?? false,
      createdAt:
          DateTime.tryParse(
          (json['createdAt'] ?? json['created_at']) as String? ?? '',
          ) ??
          DateTime.now(),
      views: json['views'] as int? ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewsCount: (json['reviewsCount'] as int?) ?? (json['reviews_count'] as int?) ?? 0,
      titleTranslations: _parseTranslations(json['titleTranslations']),
      descriptionTranslations: _parseTranslations(json['descriptionTranslations']),
      originalTitle: json['originalTitle'] as String?,
      originalDescription: json['originalDescription'] as String?,
      originalLanguage: json['originalLanguage'] as String?,
      showOriginal: json['showOriginal'] as bool? ?? false,
      translationStatus: json['translationStatus'] as String?,
      contactPhoneMode: json['contactPhoneMode'] as String? ?? json['contact_phone_mode'] as String? ?? 'registered',
      customPhone: json['customPhone'] as String? ?? json['custom_phone'] as String?,
      resolvedPhoneNumber: json['resolvedPhoneNumber'] as String? ?? json['resolved_phone_number'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'shortDescription': shortDescription,
      'description': description,
      'price': price,
      'isNegotiable': isNegotiable,
      'currency': currency,
      'paymentType': paymentType,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'locationType': locationType,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'aiBadgeLabel': aiBadgeLabel,
      'jobType': JobTypeMapper.toJson(jobType),
      'workersNeeded': workersNeeded,
      'filledSlots': filledSlots,
      'completedSlots': completedSlots,
      'skills': skills,
      'images': images.map((img) => {'id': img.id, 'url': img.url, 'isPrimary': img.isPrimary}).toList(),
      'status': status,
      'classificationNotice': classificationNotice,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerAvatarUrl': ownerAvatarUrl,
      'ownerPhone': ownerPhone,
      'isMine': isMine,
      'createdAt': createdAt.toIso8601String(),
      'views': views,
      'rating': rating,
      'reviewsCount': reviewsCount,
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

  static List<JobImage> _parseImages(dynamic rawImages) {
    if (rawImages is! List) return const [];

    final result = <JobImage>[];
    var index = 0;
    for (final item in rawImages) {
      final id = _extractImageId(item) ?? 'img_$index';
      final url = _extractImageUrl(item);
      final isPrimary = _extractIsPrimary(item) ?? (index == 0);
      if (url != null && url.isNotEmpty) {
        result.add(JobImage(id: id, url: url, isPrimary: isPrimary));
      }
      index++;
    }

    return result;
  }

  static String? _extractImageId(dynamic item) {
    if (item is Map) {
      final map = item.map((key, value) => MapEntry(key.toString(), value));
      final id = map['id'];
      if (id != null) return id.toString();
    }
    return null;
  }

  static bool? _extractIsPrimary(dynamic item) {
    if (item is Map) {
      final map = item.map((key, value) => MapEntry(key.toString(), value));
      final v = map['isPrimary'] ?? map['is_primary'];
      if (v is bool) return v;
      if (v != null) return v.toString() == 'true';
    }
    return null;
  }

  static String? _extractImageUrl(dynamic item) {
    if (item == null) return null;

    if (item is String) {
      final trimmed = item.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    if (item is Map) {
      final map = item.map((key, value) => MapEntry(key.toString(), value));

      final direct =
          map['url'] ??
          map['imageUrl'] ??
          map['image_url'] ??
          map['path'] ??
          map['image'] ??
          map['src'];

      if (direct is String && direct.trim().isNotEmpty) {
        return direct.trim();
      }
    }

    final fallback = item.toString().trim();
    return fallback.isEmpty ? null : fallback;
  }

  static Map<String, String>? _parseTranslations(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    }
    return null;
  }
}
