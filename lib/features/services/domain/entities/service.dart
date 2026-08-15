import 'package:equatable/equatable.dart';

class ServiceScheduleEntry extends Equatable {
  final String day;
  final String from;
  final String to;
  final String? lunchFrom;
  final String? lunchTo;

  const ServiceScheduleEntry({
    required this.day,
    required this.from,
    required this.to,
    this.lunchFrom,
    this.lunchTo,
  });

  Map<String, dynamic> toJson() {
    return {
      'day': day,
      'from': from,
      'to': to,
      if (lunchFrom != null) 'lunchFrom': lunchFrom,
      if (lunchTo != null) 'lunchTo': lunchTo,
    };
  }

  factory ServiceScheduleEntry.fromJson(Map<String, dynamic> json) {
    return ServiceScheduleEntry(
      day: json['day'] as String? ?? '',
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      lunchFrom: json['lunchFrom'] as String?,
      lunchTo: json['lunchTo'] as String?,
    );
  }

  @override
  List<Object?> get props => [day, from, to, lunchFrom, lunchTo];
}

class Service extends Equatable {
  final String id;
  final String title;
  final String description;
  final double price;
  final bool isNegotiable;
  final String priceType; // 'fixed' | 'hourly' | 'daily' | 'per_visit' | 'monthly'
  final String currency;
  final String location;
  final String categoryId;
  final String? categoryName;
  final String? aiBadge;
  final String listingType;
  final double rating;
  final int reviewsCount;
  final String status;
  final String? ownerId;
  final String ownerName;
  final String? ownerAvatarUrl;
  final String? ownerPhone;
  final bool isMine;
  final DateTime? createdAt;
  final double? latitude;
  final double? longitude;
  final String locationType; // 'static' | 'live'
  final bool liveIsPaused;
  final DateTime? liveStartedAt;
  final String liveRequestStatus; // none | pending | approved | rejected
  final List<ServiceScheduleEntry> schedule;
  final List<String> images;
  final Map<String, String>? titleTranslations;
  final Map<String, String>? descriptionTranslations;
  final String? originalTitle;
  final String? originalDescription;
  final String? originalLanguage;
  final bool showOriginal;
  final String? translationStatus;
  final String contactPhoneMode;
  final String? customPhone;
  final String? resolvedPhoneNumber;

  const Service({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    this.isNegotiable = false,
    this.priceType = 'fixed',
    required this.currency,
    required this.location,
    required this.categoryId,
    this.categoryName,
    this.aiBadge,
    this.listingType = 'offer',
    required this.rating,
    required this.reviewsCount,
    required this.status,
    this.ownerId,
    required this.ownerName,
    required this.ownerAvatarUrl,
    this.ownerPhone,
    required this.isMine,
    this.createdAt,
    this.latitude,
    this.longitude,
    this.locationType = 'static',
    this.liveIsPaused = false,
    this.liveStartedAt,
    this.liveRequestStatus = 'none',
    this.schedule = const <ServiceScheduleEntry>[],
    this.images = const <String>[],
    this.titleTranslations,
    this.descriptionTranslations,
    this.originalTitle,
    this.originalDescription,
    this.originalLanguage,
    this.showOriginal = false,
    this.translationStatus,
    this.contactPhoneMode = 'registered',
    this.customPhone,
    this.resolvedPhoneNumber,
  });

  Service copyWith({
    String? id,
    String? title,
    String? description,
    double? price,
    bool? isNegotiable,
    String? priceType,
    String? currency,
    String? location,
    String? categoryId,
    String? categoryName,
    String? aiBadge,
    String? listingType,
    double? rating,
    int? reviewsCount,
    String? status,
    String? ownerId,
    String? ownerName,
    String? ownerAvatarUrl,
    String? ownerPhone,
    bool? isMine,
    DateTime? createdAt,
    double? latitude,
    double? longitude,
    String? locationType,
    bool? liveIsPaused,
    DateTime? liveStartedAt,
    String? liveRequestStatus,
    List<ServiceScheduleEntry>? schedule,
    List<String>? images,
    Map<String, String>? titleTranslations,
    Map<String, String>? descriptionTranslations,
    String? originalTitle,
    String? originalDescription,
    String? originalLanguage,
    bool? showOriginal,
    String? translationStatus,
    String? contactPhoneMode,
    String? customPhone,
    String? resolvedPhoneNumber,
  }) {
    return Service(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      isNegotiable: isNegotiable ?? this.isNegotiable,
      priceType: priceType ?? this.priceType,
      currency: currency ?? this.currency,
      location: location ?? this.location,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      aiBadge: aiBadge ?? this.aiBadge,
      listingType: listingType ?? this.listingType,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      status: status ?? this.status,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      ownerAvatarUrl: ownerAvatarUrl ?? this.ownerAvatarUrl,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      isMine: isMine ?? this.isMine,
      createdAt: createdAt ?? this.createdAt,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationType: locationType ?? this.locationType,
      liveIsPaused: liveIsPaused ?? this.liveIsPaused,
      liveStartedAt: liveStartedAt ?? this.liveStartedAt,
      liveRequestStatus: liveRequestStatus ?? this.liveRequestStatus,
      schedule: schedule ?? this.schedule,
      images: images ?? this.images,
      titleTranslations: titleTranslations ?? this.titleTranslations,
      descriptionTranslations: descriptionTranslations ?? this.descriptionTranslations,
      originalTitle: originalTitle ?? this.originalTitle,
      originalDescription: originalDescription ?? this.originalDescription,
      originalLanguage: originalLanguage ?? this.originalLanguage,
      showOriginal: showOriginal ?? this.showOriginal,
      translationStatus: translationStatus ?? this.translationStatus,
      contactPhoneMode: contactPhoneMode ?? this.contactPhoneMode,
      customPhone: customPhone ?? this.customPhone,
      resolvedPhoneNumber: resolvedPhoneNumber ?? this.resolvedPhoneNumber,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    price,
    isNegotiable,
    priceType,
    currency,
    location,
    categoryId,
    categoryName,
    aiBadge,
    listingType,
    rating,
    reviewsCount,
    status,
    ownerId,
    ownerName,
    ownerAvatarUrl,
    isMine,
    createdAt,
    latitude,
    longitude,
    locationType,
    liveIsPaused,
    liveStartedAt,
    liveRequestStatus,
    schedule,
    images,
    titleTranslations,
    descriptionTranslations,
    originalTitle,
    originalDescription,
    originalLanguage,
    showOriginal,
    translationStatus,
    contactPhoneMode,
    customPhone,
    resolvedPhoneNumber,
  ];
}
