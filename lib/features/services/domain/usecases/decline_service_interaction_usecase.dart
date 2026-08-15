import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class DeclineServiceInteractionParams {
  final String interactionId;
  final String? reason;

  const DeclineServiceInteractionParams({
    required this.interactionId,
    this.reason,
  });
}

class DeclineServiceInteractionUseCase
    extends UseCase<void, DeclineServiceInteractionParams> {
  final ServicesRepository repository;

  DeclineServiceInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(DeclineServiceInteractionParams params) {
    return repository.declineServiceInteraction(
      params.interactionId,
      reason: params.reason,
    );
  }
}
