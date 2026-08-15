import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_category.dart';
import '../repositories/jobs_repository.dart';

class GetJobCategoryChildrenParams {
  final String? parentId;
  const GetJobCategoryChildrenParams({this.parentId});
}

class GetJobCategoryChildrenUseCase
    extends UseCase<List<JobCategory>, GetJobCategoryChildrenParams> {
  final JobsRepository repository;

  GetJobCategoryChildrenUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobCategory>>> call(
    GetJobCategoryChildrenParams params,
  ) {
    return repository.getJobCategoryChildren(parentId: params.parentId);
  }
}
