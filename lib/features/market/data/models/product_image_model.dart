import '../../domain/entities/product_image.dart';

class ProductImageModel extends ProductImage {
	const ProductImageModel({
		required super.id,
		required super.url,
		required super.isPrimary,
	});

	factory ProductImageModel.fromJson(Map<String, dynamic> json) {
		return ProductImageModel(
			id: json['id'] as String,
			url: json['url'] as String,
			isPrimary: json['isPrimary'] as bool? ?? false,
		);
	}

	Map<String, dynamic> toJson() {
		return {
			'id': id,
			'url': url,
			'isPrimary': isPrimary,
		};
	}
}
