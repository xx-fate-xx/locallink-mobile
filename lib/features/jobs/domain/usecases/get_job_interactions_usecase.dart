import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_interaction.dart';
import '../repositories/jobs_repository.dart';

class GetJobInteractionsUseCase extends UseCase<List<JobInteraction>, String> {
  final JobsRepository repository;

  GetJobInteractionsUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobInteraction>>> call(String params) {
    return repository.getJobInteractions(params);
  }
}
