import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class PostServiceUseCase extends UseCase<Service, PostServiceParams> {
  final ServicesRepository repository;

  PostServiceUseCase(this.repository);

  @override
  Future<Either<Failure, Service>> call(PostServiceParams params) {
    return repository.postService(params.service);
  }
}

class PostServiceParams {
  final Service service;

  const PostServiceParams(this.service);
}
