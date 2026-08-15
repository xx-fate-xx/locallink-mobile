import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class GetServiceInteractionsUseCase
    extends UseCase<List<Map<String, dynamic>>, String> {
  final ServicesRepository repository;

  GetServiceInteractionsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> call(String params) {
    return repository.getServiceInteractions(params);
  }
}
