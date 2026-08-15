import 'package:equatable/equatable.dart';

abstract class ProductDetailsEvent extends Equatable {
	const ProductDetailsEvent();

	@override
	List<Object?> get props => [];
}

class LoadProductDetails extends ProductDetailsEvent {
	final String id;

	const LoadProductDetails(this.id);

	@override
	List<Object?> get props => [id];
}
