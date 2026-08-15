import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class ConfirmMarketDealQuantityProposalUseCase
    extends UseCase<void, String> {
  final MarketRepository repository;

  ConfirmMarketDealQuantityProposalUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String dealId) {
    return repository.confirmMarketDealQuantityProposal(dealId);
  }
}
