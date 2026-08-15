import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';

class SendMessageUseCase extends UseCase<Message, SendMessageParams> {
  final ChatRepository repository;

  SendMessageUseCase(this.repository);

  @override
  Future<Either<Failure, Message>> call(SendMessageParams params) {
    return repository.sendMessage(
      conversationId: params.conversationId,
      text: params.text,
      type: params.type,
      senderId: params.senderId,
    );
  }
}

class SendMessageParams {
  final String conversationId;
  final String text;
  final String type;
  final String? senderId;

  SendMessageParams({
    required this.conversationId,
    required this.text,
    this.type = 'text',
    this.senderId,
  });
}
