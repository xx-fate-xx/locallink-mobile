import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_category.dart';
import '../repositories/jobs_repository.dart';

class GetJobCategoryTreeUseCase extends UseCase<List<JobCategory>, NoParams> {
  final JobsRepository repository;

  GetJobCategoryTreeUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobCategory>>> call(NoParams params) {
    return repository.getJobCategoryTree();
  }
}
