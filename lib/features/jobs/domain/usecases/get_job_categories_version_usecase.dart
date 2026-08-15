import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class GetJobCategoriesVersionUseCase extends UseCase<String, NoParams> {
  final JobsRepository repository;

  GetJobCategoriesVersionUseCase(this.repository);

  @override
  Future<Either<Failure, String>> call(NoParams params) {
    return repository.getJobCategoriesVersion();
  }
}
