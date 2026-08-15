import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/category.dart';
import '../repositories/market_repository.dart';

class GetMarketCategoryTreeUseCase extends UseCase<List<Category>, NoParams> {
  final MarketRepository repository;

  GetMarketCategoryTreeUseCase(this.repository);

  @override
  Future<Either<Failure, List<Category>>> call(NoParams params) {
    return repository.getMarketCategoryTree();
  }
}
