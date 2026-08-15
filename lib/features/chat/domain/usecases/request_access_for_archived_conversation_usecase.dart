import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class RequestAccessForArchivedConversationParams extends Equatable {
  final String conversationId;

  const RequestAccessForArchivedConversationParams({
    required this.conversationId,
  });

  @override
  List<Object?> get props => [conversationId];
}

class RequestAccessForArchivedConversationUseCase
    extends UseCase<void, RequestAccessForArchivedConversationParams> {
  final ChatRepository repository;

  RequestAccessForArchivedConversationUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(
    RequestAccessForArchivedConversationParams params,
  ) {
    return repository.requestAccessForArchivedConversation(
      params.conversationId,
    );
  }
}
