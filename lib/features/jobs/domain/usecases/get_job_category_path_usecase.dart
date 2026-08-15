import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_category.dart';
import '../repositories/jobs_repository.dart';

class GetJobCategoryPathUseCase extends UseCase<List<JobCategory>, String> {
  final JobsRepository repository;

  GetJobCategoryPathUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobCategory>>> call(String params) {
    return repository.getJobCategoryPath(params);
  }
}
