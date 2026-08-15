import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class ReplyToProductInteractionParams {
  final String interactionId;
  final String message;
  final String? parentReplyId;

  const ReplyToProductInteractionParams({
    required this.interactionId,
    required this.message,
    this.parentReplyId,
  });
}

class ReplyToProductInteractionUseCase
    extends UseCase<void, ReplyToProductInteractionParams> {
  final MarketRepository repository;

  ReplyToProductInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ReplyToProductInteractionParams params) {
    return repository.replyToProductInteraction(
      interactionId: params.interactionId,
      message: params.message,
      parentReplyId: params.parentReplyId,
    );
  }
}
