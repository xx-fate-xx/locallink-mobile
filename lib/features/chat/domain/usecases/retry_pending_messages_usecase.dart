import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class RetryPendingMessagesUseCase extends UseCase<void, NoParams> {
  final ChatRepository repository;

  RetryPendingMessagesUseCase(this.repository);

  Future<void> forConversation(String conversationId) {
    return repository.retryPendingMessages(conversationId);
  }

  @override
  Future<Either<Failure, void>> call(NoParams params) async {
    return const Right(null);
  }
}
