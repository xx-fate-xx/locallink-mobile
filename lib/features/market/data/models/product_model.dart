import '../../domain/entities/product.dart';
import 'listing_type_model.dart';
import 'product_image_model.dart';

class ProductModel extends Product {
	const ProductModel({
		required super.id,
		required super.title,
		required super.description,
		required super.price,
		super.isNegotiable,
		required super.currency,
		required super.unit,
		super.availableQuantity,
		required super.location,
		super.latitude,
		super.longitude,
		super.locationType,
		super.liveIsPaused,
		super.liveStartedAt,
		super.liveRequestStatus,
		super.createdAt,
		required super.rating,
		required super.reviewsCount,
		required super.status,
		super.ownerId,
		required super.ownerName,
		required super.ownerAvatarUrl,
		super.ownerPhone,
		required super.listingType,
		required super.categoryId,
		super.categoryName,
		required super.images,
		required super.isMine,
		super.isRequest,
		super.aiBadge,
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

	factory ProductModel.fromJson(Map<String, dynamic> json) {
		final imagesJson = json['images'] as List<dynamic>? ?? [];
		return ProductModel(
			id: json['id'] as String,
			title: json['title'] as String,
			description: json['description'] as String? ?? '',
			price: (json['price'] as num?)?.toDouble() ?? 0,
			isNegotiable: json['isNegotiable'] as bool? ?? json['is_negotiable'] as bool? ?? false,
			currency: json['currency'] as String? ?? 'UZS',
			unit: json['unit'] as String? ?? 'item',
			availableQuantity:
					(json['availableQuantity'] ?? json['available_quantity']) as int?,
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
			createdAt: DateTime.tryParse(
				(json['createdAt'] ?? json['created_at'] ?? '').toString(),
			),
			rating: (json['rating'] as num?)?.toDouble() ?? 0,
			reviewsCount:
					(json['reviewsCount'] as int?) ?? (json['reviews_count'] as int?) ?? 0,
			status: json['status'] as String? ?? 'ACTIVE',
			ownerId: (json['ownerId'] ?? json['owner_id']) as String?,
			ownerName:
					(json['ownerName'] ?? json['owner_name']) as String? ?? 'Unknown',
			ownerAvatarUrl:
					(json['ownerAvatarUrl'] ?? json['owner_avatar_url']) as String?,
			ownerPhone: (json['ownerPhone'] ?? json['owner_phone']) as String?,
			listingType: ListingTypeModel.fromJson(json['listingType']),
			categoryId: (json['categoryId'] ?? json['category_id']) as String? ?? '',
			categoryName: (json['categoryName'] ?? json['category_name']) as String?,
			images: imagesJson
					.map((image) =>
							ProductImageModel.fromJson(image as Map<String, dynamic>))
					.toList(),
			isMine: json['isMine'] as bool? ?? false,
			isRequest: (json['isRequest'] ?? json['is_request']) as bool? ?? false,
			aiBadge:
					(json['aiBadge'] ?? json['ai_badge'] ?? json['badge']) as String?,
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
			'description': description,
			'price': price,
			'isNegotiable': isNegotiable,
			'currency': currency,
			'unit': unit,
			'availableQuantity': availableQuantity,
			'location': location,
			'latitude': latitude,
			'longitude': longitude,
			'locationType': locationType,
			'createdAt': createdAt?.toIso8601String(),
			'rating': rating,
			'reviewsCount': reviewsCount,
			'status': status,
			'ownerId': ownerId,
			'ownerName': ownerName,
			'ownerAvatarUrl': ownerAvatarUrl,
			'ownerPhone': ownerPhone,
			'listingType': ListingTypeModel.toJson(listingType),
			'categoryId': categoryId,
			'categoryName': categoryName,
			'images': images
					.map((image) => ProductImageModel(
								id: image.id,
								url: image.url,
								isPrimary: image.isPrimary,
							).toJson())
					.toList(),
			'isMine': isMine,
				'isRequest': isRequest,
				'aiBadge': aiBadge,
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
