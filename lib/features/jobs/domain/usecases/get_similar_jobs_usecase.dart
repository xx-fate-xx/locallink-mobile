import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../repositories/jobs_repository.dart';

class GetSimilarJobsUseCase extends UseCase<List<Job>, String> {
  final JobsRepository repository;

  GetSimilarJobsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Job>>> call(String params) {
    return repository.getSimilarJobs(params);
  }
}
