import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class StartJobDealUseCase extends UseCase<void, String> {
  final JobsRepository repository;

  StartJobDealUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) {
    return repository.startJobDeal(params);
  }
}
