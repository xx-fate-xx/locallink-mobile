import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class ApplyForServiceParams {
  final String serviceId;
  final String interactionType;
  final String? message;
  final double? expectedPrice;
  final double? latitude;
  final double? longitude;

  const ApplyForServiceParams({
    required this.serviceId,
    required this.interactionType,
    this.message,
    this.expectedPrice,
    this.latitude,
    this.longitude,
  });
}

class ApplyForServiceUseCase extends UseCase<String?, ApplyForServiceParams> {
  final ServicesRepository repository;

  ApplyForServiceUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(ApplyForServiceParams params) {
    return repository.applyForService(
      serviceId: params.serviceId,
      interactionType: params.interactionType,
      message: params.message,
      expectedPrice: params.expectedPrice,
      latitude: params.latitude,
      longitude: params.longitude,
    );
  }
}
