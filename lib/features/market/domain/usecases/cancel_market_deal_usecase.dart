import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class CancelMarketDealParams {
  final String dealId;
  final String reason;

  const CancelMarketDealParams({required this.dealId, required this.reason});
}

class CancelMarketDealUseCase extends UseCase<void, CancelMarketDealParams> {
  final MarketRepository repository;

  CancelMarketDealUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(CancelMarketDealParams params) {
    return repository.cancelMarketDeal(params.dealId, reason: params.reason);
  }
}
