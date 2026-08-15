import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class CreateConversationUseCase
    extends UseCase<Conversation, CreateConversationParams> {
  final ChatRepository repository;

  CreateConversationUseCase(this.repository);

  @override
  Future<Either<Failure, Conversation>> call(CreateConversationParams params) {
    return repository.createConversation(
      params.participantId,
      interactionId: params.interactionId,
    );
  }
}

class CreateConversationParams {
  final String participantId;
  final String? interactionId;

  CreateConversationParams({required this.participantId, this.interactionId});
}
