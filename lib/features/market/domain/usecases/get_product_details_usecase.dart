import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/product.dart';
import '../repositories/market_repository.dart';

class GetProductDetailsUseCase
		extends UseCase<Product, GetProductDetailsParams> {
	final MarketRepository repository;

	GetProductDetailsUseCase(this.repository);

	@override
	Future<Either<Failure, Product>> call(GetProductDetailsParams params) {
		return repository.getProductDetails(params.id);
	}
}

class GetProductDetailsParams {
	final String id;

	const GetProductDetailsParams(this.id);
}
