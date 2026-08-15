import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class ReplyToInteractionUseCase extends UseCase<void, ReplyToInteractionParams> {
  final JobsRepository repository;

  ReplyToInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ReplyToInteractionParams params) {
    return repository.replyToInteraction(
      params.interactionId,
      params.message,
      parentReplyId: params.parentReplyId,
    );
  }
}

class ReplyToInteractionParams {
  final String interactionId;
  final String message;
  final String? parentReplyId;

  const ReplyToInteractionParams({
    required this.interactionId,
    required this.message,
    this.parentReplyId,
  });
}
