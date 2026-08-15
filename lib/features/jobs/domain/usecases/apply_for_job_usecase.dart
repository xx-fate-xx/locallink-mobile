import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class ApplyForJobUseCase extends UseCase<String?, ApplyForJobParams> {
  final JobsRepository repository;

  ApplyForJobUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(ApplyForJobParams params) {
    return repository.applyForJob(
      jobId: params.jobId,
      message: params.message,
      expectedPrice: params.expectedPrice,
      interactionType: params.interactionType,
      latitude: params.latitude,
      longitude: params.longitude,
    );
  }
}

class ApplyForJobParams {
  final String jobId;
  final String? message;
  final double? expectedPrice;
  final String? interactionType;
  final double? latitude;
  final double? longitude;

  const ApplyForJobParams({
    required this.jobId,
    this.message,
    this.expectedPrice,
    this.interactionType,
    this.latitude,
    this.longitude,
  });
}
