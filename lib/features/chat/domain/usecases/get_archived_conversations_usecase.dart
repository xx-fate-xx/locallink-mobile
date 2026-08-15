import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class GetArchivedConversationsUseCase
    extends UseCase<List<Conversation>, NoParams> {
  final ChatRepository repository;

  GetArchivedConversationsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Conversation>>> call(NoParams params) {
    return repository.getArchivedConversations();
  }
}
