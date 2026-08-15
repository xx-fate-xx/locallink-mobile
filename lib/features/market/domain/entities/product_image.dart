import 'package:equatable/equatable.dart';

class ProductImage extends Equatable {
	final String id;
	final String url;
	final bool isPrimary;

	const ProductImage({
		required this.id,
		required this.url,
		required this.isPrimary,
	});

	ProductImage copyWith({
		String? id,
		String? url,
		bool? isPrimary,
	}) {
		return ProductImage(
			id: id ?? this.id,
			url: url ?? this.url,
			isPrimary: isPrimary ?? this.isPrimary,
		);
	}

	@override
	List<Object?> get props => [id, url, isPrimary];
}

