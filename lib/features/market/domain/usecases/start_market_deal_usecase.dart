import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class StartMarketDealUseCase extends UseCase<void, String> {
  final MarketRepository repository;

  StartMarketDealUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) {
    return repository.startMarketDeal(params);
  }
}
