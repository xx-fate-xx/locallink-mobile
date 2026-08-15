import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class ArchiveConversationParams extends Equatable {
  final String conversationId;

  const ArchiveConversationParams({required this.conversationId});

  @override
  List<Object?> get props => [conversationId];
}

class ArchiveConversationUseCase extends UseCase<void, ArchiveConversationParams> {
  final ChatRepository repository;

  ArchiveConversationUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(ArchiveConversationParams params) {
    return repository.archiveConversation(params.conversationId);
  }
}
