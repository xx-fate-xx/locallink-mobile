import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class ReplyToServiceInteractionParams {
  final String interactionId;
  final String message;
  final String? parentReplyId;

  const ReplyToServiceInteractionParams({
    required this.interactionId,
    required this.message,
    this.parentReplyId,
  });
}

class ReplyToServiceInteractionUseCase
    extends UseCase<void, ReplyToServiceInteractionParams> {
  final ServicesRepository repository;

  ReplyToServiceInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ReplyToServiceInteractionParams params) {
    return repository.replyToServiceInteraction(
      interactionId: params.interactionId,
      message: params.message,
      parentReplyId: params.parentReplyId,
    );
  }
}
