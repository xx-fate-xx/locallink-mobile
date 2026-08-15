import 'package:equatable/equatable.dart';
import 'listing_type.dart';
import 'product_image.dart';

class Product extends Equatable {
	final String id;
	final String title;
	final String description;
	final double price;
	final bool isNegotiable;
	final String currency;
	final String unit;
	final int? availableQuantity;
	final String location;
	final double? latitude;
	final double? longitude;
	final String locationType; // 'static' | 'live'
	final bool liveIsPaused;
	final DateTime? liveStartedAt;
	final String liveRequestStatus; // none | pending | approved | rejected
	final DateTime? createdAt;
	final double rating;
	final int reviewsCount;
	final String status;
	final String? ownerId;
	final String ownerName;
	final String? ownerAvatarUrl;
	final String? ownerPhone;
	final ListingType listingType;
	final String categoryId;
	final String? categoryName;
	final List<ProductImage> images;
	final bool isMine;
	final bool isRequest;
	final String? aiBadge;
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

	const Product({
		required this.id,
		required this.title,
		required this.description,
		required this.price,
		this.isNegotiable = false,
		required this.currency,
		required this.unit,
		this.availableQuantity,
		required this.location,
		this.latitude,
		this.longitude,
		this.locationType = 'static',
		this.liveIsPaused = false,
		this.liveStartedAt,
		this.liveRequestStatus = 'none',
		this.createdAt,
		required this.rating,
		required this.reviewsCount,
		required this.status,
		this.ownerId,
		required this.ownerName,
		required this.ownerAvatarUrl,
		this.ownerPhone,
		required this.listingType,
		required this.categoryId,
		this.categoryName,
		required this.images,
		required this.isMine,
		this.isRequest = false,
		this.aiBadge,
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

	Product copyWith({
		String? id,
		String? title,
		String? description,
		double? price,
		bool? isNegotiable,
		String? currency,
		String? unit,
		int? availableQuantity,
		String? location,
		double? latitude,
		double? longitude,
		String? locationType,
		bool? liveIsPaused,
		DateTime? liveStartedAt,
		String? liveRequestStatus,
		DateTime? createdAt,
		double? rating,
		int? reviewsCount,
		String? status,
		String? ownerId,
		String? ownerName,
		String? ownerAvatarUrl,
		String? ownerPhone,
		ListingType? listingType,
		String? categoryId,
		String? categoryName,
		List<ProductImage>? images,
		bool? isMine,
		bool? isRequest,
		String? aiBadge,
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
		return Product(
			id: id ?? this.id,
			title: title ?? this.title,
			description: description ?? this.description,
			price: price ?? this.price,
			isNegotiable: isNegotiable ?? this.isNegotiable,
			currency: currency ?? this.currency,
			unit: unit ?? this.unit,
			availableQuantity: availableQuantity ?? this.availableQuantity,
			location: location ?? this.location,
			latitude: latitude ?? this.latitude,
			longitude: longitude ?? this.longitude,
			locationType: locationType ?? this.locationType,
			liveIsPaused: liveIsPaused ?? this.liveIsPaused,
			liveStartedAt: liveStartedAt ?? this.liveStartedAt,
			liveRequestStatus: liveRequestStatus ?? this.liveRequestStatus,
			createdAt: createdAt ?? this.createdAt,
			rating: rating ?? this.rating,
			reviewsCount: reviewsCount ?? this.reviewsCount,
			status: status ?? this.status,
			ownerId: ownerId ?? this.ownerId,
			ownerName: ownerName ?? this.ownerName,
			ownerAvatarUrl: ownerAvatarUrl ?? this.ownerAvatarUrl,
			ownerPhone: ownerPhone ?? this.ownerPhone,
			listingType: listingType ?? this.listingType,
			categoryId: categoryId ?? this.categoryId,
			categoryName: categoryName ?? this.categoryName,
			images: images ?? this.images,
			isMine: isMine ?? this.isMine,
			isRequest: isRequest ?? this.isRequest,
			aiBadge: aiBadge ?? this.aiBadge,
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
		currency,
		unit,
		availableQuantity,
		location,
		latitude,
		longitude,
		locationType,
		liveIsPaused,
		liveStartedAt,
		liveRequestStatus,
		createdAt,
		rating,
		reviewsCount,
		status,
		ownerId,
		ownerName,
		ownerAvatarUrl,
		listingType,
		categoryId,
		categoryName,
		images,
		isMine,
		isRequest,
		aiBadge,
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
