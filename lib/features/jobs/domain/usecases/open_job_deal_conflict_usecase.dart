import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class OpenJobDealConflictParams {
  final String dealId;
  final String reason;

  const OpenJobDealConflictParams({required this.dealId, required this.reason});
}

class OpenJobDealConflictUseCase
    extends UseCase<void, OpenJobDealConflictParams> {
  final JobsRepository repository;

  OpenJobDealConflictUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(OpenJobDealConflictParams params) {
    return repository.openJobDealConflict(params.dealId, reason: params.reason);
  }
}
