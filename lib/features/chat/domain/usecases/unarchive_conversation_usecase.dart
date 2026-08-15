import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class UnarchiveConversationParams extends Equatable {
  final String conversationId;

  const UnarchiveConversationParams({required this.conversationId});

  @override
  List<Object?> get props => [conversationId];
}

class UnarchiveConversationUseCase
    extends UseCase<void, UnarchiveConversationParams> {
  final ChatRepository repository;

  UnarchiveConversationUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(UnarchiveConversationParams params) {
    return repository.unarchiveConversation(params.conversationId);
  }
}
