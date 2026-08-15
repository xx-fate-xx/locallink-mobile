import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class ConfirmJobDealCompletionParams {
  final String dealId;
  final String? comment;

  const ConfirmJobDealCompletionParams({required this.dealId, this.comment});
}

class ConfirmJobDealCompletionUseCase
    extends UseCase<void, ConfirmJobDealCompletionParams> {
  final JobsRepository repository;

  ConfirmJobDealCompletionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ConfirmJobDealCompletionParams params) {
    return repository.confirmJobDealCompletion(
      params.dealId,
      comment: params.comment,
    );
  }
}
