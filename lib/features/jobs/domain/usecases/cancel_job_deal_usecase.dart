import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class CancelJobDealParams {
  final String dealId;
  final String reason;

  const CancelJobDealParams({required this.dealId, required this.reason});
}

class CancelJobDealUseCase extends UseCase<void, CancelJobDealParams> {
  final JobsRepository repository;

  CancelJobDealUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(CancelJobDealParams params) {
    return repository.cancelJobDeal(params.dealId, reason: params.reason);
  }
}
