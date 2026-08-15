import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';

abstract class ProductDetailsState extends Equatable {
	const ProductDetailsState();

	@override
	List<Object?> get props => [];
}

class ProductDetailsInitial extends ProductDetailsState {
	const ProductDetailsInitial();
}

class ProductDetailsLoading extends ProductDetailsState {
	const ProductDetailsLoading();
}

class ProductDetailsLoaded extends ProductDetailsState {
	final Product product;

	const ProductDetailsLoaded(this.product);

	@override
	List<Object?> get props => [product];
}

class ProductDetailsError extends ProductDetailsState {
	final String message;

	const ProductDetailsError(this.message);

	@override
	List<Object?> get props => [message];
}
