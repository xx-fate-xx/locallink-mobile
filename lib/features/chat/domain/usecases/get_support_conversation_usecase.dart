import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class GetSupportConversationUseCase extends UseCase<Conversation, NoParams> {
  final ChatRepository repository;

  GetSupportConversationUseCase(this.repository);

  @override
  Future<Either<Failure, Conversation>> call(NoParams params) {
    return repository.getSupportConversation();
  }
}
