import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class ConfirmContractorUseCase extends UseCase<String?, ConfirmContractorParams> {
  final JobsRepository repository;

  ConfirmContractorUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(ConfirmContractorParams params) {
    return repository.confirmInteraction(params.interactionId);
  }
}

class ConfirmContractorParams {
  final String interactionId;

  const ConfirmContractorParams({required this.interactionId});
}
