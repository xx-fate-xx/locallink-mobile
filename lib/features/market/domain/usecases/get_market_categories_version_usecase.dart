import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class GetMarketCategoriesVersionUseCase extends UseCase<String, NoParams> {
  final MarketRepository repository;

  GetMarketCategoriesVersionUseCase(this.repository);

  @override
  Future<Either<Failure, String>> call(NoParams params) {
    return repository.getMarketCategoriesVersion();
  }
}
