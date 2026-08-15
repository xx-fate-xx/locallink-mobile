import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job.dart';
import '../repositories/jobs_repository.dart';

class PostJobUseCase extends UseCase<Job, PostJobParams> {
  final JobsRepository repository;

  PostJobUseCase(this.repository);

  @override
  Future<Either<Failure, Job>> call(PostJobParams params) {
    return repository.postJob(params.job);
  }
}

class PostJobParams {
  final Job job;

  const PostJobParams(this.job);
}
