import 'package:equatable/equatable.dart';
import 'job_image.dart';
import 'job_type.dart';

class Job extends Equatable {
  final String id;
  final String title;
  final String shortDescription;
  final String description;
  final double price;
  final bool isNegotiable;
  final String currency;
  final String paymentType;
  final String location;
  final double? latitude;
  final double? longitude;
  final String locationType; // 'static' | 'live'
  final bool liveIsPaused;
  final DateTime? liveStartedAt;
  final String liveRequestStatus; // none | pending | approved | rejected
  final String categoryId;
  final String categoryName;
  final String? _aiBadgeLabel;
  String get aiBadgeLabel => _aiBadgeLabel ?? '';
  final JobType jobType;
  final int workersNeeded;
  final int filledSlots;
  final int completedSlots;
  final List<String> skills;
  final List<JobImage> images;
  final String status;
  final String? classificationNotice;
  final String? ownerId;
  final String ownerName;
  final String? ownerAvatarUrl;
  final String? ownerPhone;
  final bool isMine;
  final DateTime createdAt;
  final int views;
  final double rating;
  final int reviewsCount;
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

  const Job({
    required this.id,
    required this.title,
    this.shortDescription = '',
    required this.description,
    required this.price,
    this.isNegotiable = false,
    required this.currency,
    this.paymentType = 'fixed',
    required this.location,
    this.latitude,
    this.longitude,
    this.locationType = 'static',
    this.liveIsPaused = false,
    this.liveStartedAt,
    this.liveRequestStatus = 'none',
    required this.categoryId,
    this.categoryName = '',
    String? aiBadgeLabel = '',
    required this.jobType,
    this.workersNeeded = 1,
    this.filledSlots = 0,
    this.completedSlots = 0,
    this.skills = const [],
    this.images = const [],
    required this.status,
    this.classificationNotice,
    this.ownerId,
    required this.ownerName,
    required this.ownerAvatarUrl,
    this.ownerPhone,
    required this.isMine,
    required this.createdAt,
    this.views = 0,
    this.rating = 0,
    this.reviewsCount = 0,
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
  }) : _aiBadgeLabel = aiBadgeLabel;

  Job copyWith({
    String? id,
    String? title,
    String? shortDescription,
    String? description,
    double? price,
    bool? isNegotiable,
    String? currency,
    String? paymentType,
    String? location,
    double? latitude,
    double? longitude,
    String? locationType,
    bool? liveIsPaused,
    DateTime? liveStartedAt,
    String? liveRequestStatus,
    String? categoryId,
    String? categoryName,
    String? aiBadgeLabel,
    JobType? jobType,
    int? workersNeeded,
    int? filledSlots,
    int? completedSlots,
    List<String>? skills,
    List<JobImage>? images,
    String? status,
    String? classificationNotice,
    String? ownerId,
    String? ownerName,
    String? ownerAvatarUrl,
    String? ownerPhone,
    bool? isMine,
    DateTime? createdAt,
    int? views,
    double? rating,
    int? reviewsCount,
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
    return Job(
      id: id ?? this.id,
      title: title ?? this.title,
      shortDescription: shortDescription ?? this.shortDescription,
      description: description ?? this.description,
      price: price ?? this.price,
      isNegotiable: isNegotiable ?? this.isNegotiable,
      currency: currency ?? this.currency,
      paymentType: paymentType ?? this.paymentType,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationType: locationType ?? this.locationType,
      liveIsPaused: liveIsPaused ?? this.liveIsPaused,
      liveStartedAt: liveStartedAt ?? this.liveStartedAt,
      liveRequestStatus: liveRequestStatus ?? this.liveRequestStatus,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      aiBadgeLabel: aiBadgeLabel ?? this.aiBadgeLabel,
      jobType: jobType ?? this.jobType,
      workersNeeded: workersNeeded ?? this.workersNeeded,
      filledSlots: filledSlots ?? this.filledSlots,
      completedSlots: completedSlots ?? this.completedSlots,
      skills: skills ?? this.skills,
      images: images ?? this.images,
      status: status ?? this.status,
      classificationNotice: classificationNotice ?? this.classificationNotice,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      ownerAvatarUrl: ownerAvatarUrl ?? this.ownerAvatarUrl,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      isMine: isMine ?? this.isMine,
      createdAt: createdAt ?? this.createdAt,
      views: views ?? this.views,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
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
    shortDescription,
    description,
    price,
    isNegotiable,
    currency,
    paymentType,
    location,
    latitude,
    longitude,
    locationType,
    liveIsPaused,
    liveStartedAt,
    liveRequestStatus,
    categoryId,
    categoryName,
    aiBadgeLabel,
    jobType,
    workersNeeded,
    filledSlots,
    completedSlots,
    skills,
    images,
    status,
    classificationNotice,
    ownerId,
    ownerName,
    ownerAvatarUrl,
    isMine,
    createdAt,
    views,
    rating,
    reviewsCount,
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
