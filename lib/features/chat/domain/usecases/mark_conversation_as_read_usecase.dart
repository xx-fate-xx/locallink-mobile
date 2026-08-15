import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class MarkConversationAsReadUseCase
    extends UseCase<void, MarkConversationAsReadParams> {
  final ChatRepository repository;

  MarkConversationAsReadUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(MarkConversationAsReadParams params) {
    return repository.markConversationAsRead(params.conversationId);
  }
}

class MarkConversationAsReadParams {
  final String conversationId;

  MarkConversationAsReadParams({required this.conversationId});
}