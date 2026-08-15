import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_category.dart';
import '../repositories/jobs_repository.dart';

class GetJobLeafCategoriesUseCase extends UseCase<List<JobCategory>, String> {
  final JobsRepository repository;

  GetJobLeafCategoriesUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobCategory>>> call(String params) {
    return repository.getJobLeafCategories(params);
  }
}
