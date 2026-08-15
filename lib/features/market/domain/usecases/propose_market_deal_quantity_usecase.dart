import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class ProposeMarketDealQuantityParams {
  final String dealId;
  final int quantity;

  const ProposeMarketDealQuantityParams({
    required this.dealId,
    required this.quantity,
  });
}

class ProposeMarketDealQuantityUseCase
    extends UseCase<void, ProposeMarketDealQuantityParams> {
  final MarketRepository repository;

  ProposeMarketDealQuantityUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ProposeMarketDealQuantityParams params) {
    return repository.proposeMarketDealQuantity(
      params.dealId,
      quantity: params.quantity,
    );
  }
}
