import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class OpenMarketDealConflictParams {
  final String dealId;
  final String reason;

  const OpenMarketDealConflictParams({required this.dealId, required this.reason});
}

class OpenMarketDealConflictUseCase
    extends UseCase<void, OpenMarketDealConflictParams> {
  final MarketRepository repository;

  OpenMarketDealConflictUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(OpenMarketDealConflictParams params) {
    return repository.openMarketDealConflict(params.dealId, reason: params.reason);
  }
}
