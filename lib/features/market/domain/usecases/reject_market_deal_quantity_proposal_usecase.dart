import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class RejectMarketDealQuantityProposalUseCase
    extends UseCase<void, String> {
  final MarketRepository repository;

  RejectMarketDealQuantityProposalUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String dealId) {
    return repository.rejectMarketDealQuantityProposal(dealId);
  }
}
