import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class RejectContractorUseCase extends UseCase<void, RejectContractorParams> {
  final JobsRepository repository;

  RejectContractorUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(RejectContractorParams params) {
    return repository.rejectInteraction(params.interactionId);
  }
}

class RejectContractorParams {
  final String interactionId;

  const RejectContractorParams({required this.interactionId});
}
