import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class ConfirmServiceDealCompletionUseCase extends UseCase<void, String> {
  final ServicesRepository repository;

  ConfirmServiceDealCompletionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) {
    return repository.confirmServiceDealCompletion(params);
  }
}
