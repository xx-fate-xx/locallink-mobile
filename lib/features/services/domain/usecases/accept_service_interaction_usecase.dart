import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class AcceptServiceInteractionUseCase extends UseCase<String?, String> {
  final ServicesRepository repository;

  AcceptServiceInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(String params) {
    return repository.acceptServiceInteraction(params);
  }
}
