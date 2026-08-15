import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../entities/job_type.dart';
import '../repositories/jobs_repository.dart';

class SearchJobsUseCase extends UseCase<List<Job>, SearchJobsParams> {
  final JobsRepository repository;

  SearchJobsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Job>>> call(SearchJobsParams params) {
    return repository.searchJobs(
      query: params.query,
      categoryId: params.categoryId,
      jobType: params.jobType,
      onlyMine: params.onlyMine,
    );
  }
}

class SearchJobsParams {
  final String query;
  final String? categoryId;
  final JobType? jobType;
  final bool onlyMine;

  const SearchJobsParams({
    required this.query,
    this.categoryId,
    this.jobType,
    this.onlyMine = false,
  });
}
