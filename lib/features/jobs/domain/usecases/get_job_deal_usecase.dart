import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/deal.dart';
import '../repositories/jobs_repository.dart';

class GetJobDealUseCase extends UseCase<Deal, String> {
  final JobsRepository repository;

  GetJobDealUseCase(this.repository);

  @override
  Future<Either<Failure, Deal>> call(String params) {
    return repository.getJobDeal(params);
  }
}
