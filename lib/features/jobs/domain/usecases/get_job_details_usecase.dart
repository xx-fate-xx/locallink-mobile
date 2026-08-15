import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../repositories/jobs_repository.dart';

class GetJobDetailsUseCase extends UseCase<Job, String> {
  final JobsRepository repository;

  GetJobDetailsUseCase(this.repository);

  @override
  Future<Either<Failure, Job>> call(String params) {
    return repository.getJobDetails(params);
  }
}
