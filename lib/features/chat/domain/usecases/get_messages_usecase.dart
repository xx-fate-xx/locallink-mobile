import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class GetMessagesUseCase extends UseCase<List<Message>, GetMessagesParams> {
  final ChatRepository repository;

  GetMessagesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Message>>> call(GetMessagesParams params) {
    return repository.getMessages(
      params.conversationId,
      beforeId: params.beforeId,
      afterId: params.afterId,
      limit: params.limit,
    );
  }
}

class GetMessagesParams {
  final String conversationId;
  final String? beforeId;
  final String? afterId;
  final int? limit;

  GetMessagesParams({
    required this.conversationId,
    this.beforeId,
    this.afterId,
    this.limit,
  });
}
