import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/product.dart';
import '../repositories/market_repository.dart';

class GetSimilarProductsUseCase extends UseCase<List<Product>, String> {
  final MarketRepository repository;

  GetSimilarProductsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Product>>> call(String params) {
    return repository.getSimilarProducts(params);
  }
}
