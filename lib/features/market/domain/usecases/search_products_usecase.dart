import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/listing_type.dart';
import '../entities/product.dart';
import '../repositories/market_repository.dart';

class SearchProductsUseCase
		extends UseCase<List<Product>, SearchProductsParams> {
	final MarketRepository repository;

	SearchProductsUseCase(this.repository);

	@override
	Future<Either<Failure, List<Product>>> call(SearchProductsParams params) {
		return repository.searchProducts(
			query: params.query,
			categoryId: params.categoryId,
			listingType: params.listingType,
			onlyMine: params.onlyMine,
		);
	}
}

class SearchProductsParams {
	final String query;
	final String? categoryId;
	final ListingType? listingType;
	final bool onlyMine;

	const SearchProductsParams({
		required this.query,
		this.categoryId,
		this.listingType,
		this.onlyMine = false,
	});
}
