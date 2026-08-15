import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../entities/job_type.dart';
import '../repositories/jobs_repository.dart';

class GetJobsUseCase extends UseCase<List<Job>, GetJobsParams> {
  final JobsRepository repository;

  GetJobsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Job>>> call(GetJobsParams params) {
    return repository.getJobs(
      categoryId: params.categoryId,
      jobType: params.jobType,
      priceFrom: params.priceFrom,
      priceTo: params.priceTo,
      onlyMine: params.onlyMine,
      offset: params.offset,
      sortBy: params.sortBy,
    );
  }
}

class GetJobsParams {
  final String? categoryId;
  final JobType? jobType;
  final double? priceFrom;
  final double? priceTo;
  final bool onlyMine;
  final int offset;
  final String? sortBy;

  const GetJobsParams({this.categoryId, this.jobType, this.priceFrom, this.priceTo, this.onlyMine = false, this.offset = 0, this.sortBy});
}
