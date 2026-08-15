import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';

abstract class MarketPostState extends Equatable {
	const MarketPostState();

	@override
	List<Object?> get props => [];
}

class MarketPostInitial extends MarketPostState {
	const MarketPostInitial();
}

class MarketPostLoading extends MarketPostState {
	const MarketPostLoading();
}

class MarketPostSuccess extends MarketPostState {
	final Product product;

	const MarketPostSuccess(this.product);

	@override
	List<Object?> get props => [product];
}

class MarketPostError extends MarketPostState {
	final String message;

	const MarketPostError(this.message);

	@override
	List<Object?> get props => [message];
}
