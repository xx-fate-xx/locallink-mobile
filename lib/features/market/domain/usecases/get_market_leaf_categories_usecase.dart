import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/category.dart';
import '../repositories/market_repository.dart';

class GetMarketLeafCategoriesUseCase extends UseCase<List<Category>, String> {
  final MarketRepository repository;

  GetMarketLeafCategoriesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Category>>> call(String params) {
    return repository.getMarketLeafCategories(params);
  }
}
