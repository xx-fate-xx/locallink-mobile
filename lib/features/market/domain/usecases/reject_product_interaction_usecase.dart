import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class RejectProductInteractionParams {
  final String interactionId;
  final String? reason;

  const RejectProductInteractionParams({
    required this.interactionId,
    this.reason,
  });
}

class RejectProductInteractionUseCase
    extends UseCase<void, RejectProductInteractionParams> {
  final MarketRepository repository;

  RejectProductInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(RejectProductInteractionParams params) {
    return repository.rejectProductInteraction(
      params.interactionId,
      reason: params.reason,
    );
  }
}
