import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/listing_type.dart';
import '../entities/product.dart';
import '../repositories/market_repository.dart';

class GetProductsUseCase extends UseCase<List<Product>, GetProductsParams> {
	final MarketRepository repository;

	GetProductsUseCase(this.repository);

	@override
	Future<Either<Failure, List<Product>>> call(GetProductsParams params) {
		return repository.getProducts(
			categoryId: params.categoryId,
			listingType: params.listingType,
			priceFrom: params.priceFrom,
			priceTo: params.priceTo,
			onlyMine: params.onlyMine,
			offset: params.offset,
			sortBy: params.sortBy,
		);
	}
}

class GetProductsParams {
	final String? categoryId;
	final ListingType? listingType;
	final double? priceFrom;
	final double? priceTo;
	final bool onlyMine;
	final int offset;
	final String? sortBy;

	const GetProductsParams({
		this.categoryId,
		this.listingType,
		this.priceFrom,
		this.priceTo,
		this.onlyMine = false,
		this.offset = 0,
		this.sortBy,
	});
}
