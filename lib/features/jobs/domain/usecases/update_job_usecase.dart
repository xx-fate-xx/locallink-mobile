import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../repositories/jobs_repository.dart';

class UpdateJobUseCase extends UseCase<Job, UpdateJobParams> {
  final JobsRepository repository;

  UpdateJobUseCase(this.repository);

  @override
  Future<Either<Failure, Job>> call(UpdateJobParams params) {
    return repository.updateJob(params.jobId, params.job);
  }
}

class UpdateJobParams {
  final String jobId;
  final Job job;

  const UpdateJobParams({
    required this.jobId,
    required this.job,
  });
}
