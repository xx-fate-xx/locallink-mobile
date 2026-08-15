import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';

abstract class ChatRepository {
  /// Получить список всех диалогов текущего пользователя
  Future<Either<Failure, List<Conversation>>> getConversations();

  /// Получить список архивных диалогов
  Future<Either<Failure, List<Conversation>>> getArchivedConversations();

  /// Архивировать диалог
  Future<Either<Failure, void>> archiveConversation(String conversationId);

  /// Разархивировать диалог
  Future<Either<Failure, void>> unarchiveConversation(String conversationId);

  /// Запросить доступ к архивированному диалогу (от неархивирующей стороны)
  Future<Either<Failure, void>> requestAccessForArchivedConversation(
    String conversationId,
  );

  /// Получить сообщения определенного диалога
  Future<Either<Failure, List<Message>>> getMessages(
    String conversationId, {
    String? beforeId,
    String? afterId,
    int? limit,
  });

  /// Создать новый диалог
  Future<Either<Failure, Conversation>> createConversation(
    String participantId, {
    String? interactionId,
  });

  /// Получить или создать диалог с поддержкой
  Future<Either<Failure, Conversation>> getSupportConversation();

  /// Отправить сообщение
  Future<Either<Failure, Message>> sendMessage({
    required String conversationId,
    required String text,
    required String type,
    String? senderId,
  });

  Future<Either<Failure, Message>> sendMediaMessage({
    required String conversationId,
    required String filePath,
    String type,
    String text,
    int? durationSeconds,
    ProgressCallback? onSendProgress,
    String? senderId,
  });

  Future<void> retryPendingMessages(String conversationId);

  /// Отметить сообщение как прочитанное
  Future<Either<Failure, void>> markAsRead(String messageId);

  /// Отметить весь диалог как прочитанный
  Future<Either<Failure, void>> markConversationAsRead(String conversationId);

  /// Удалить диалог
  Future<Either<Failure, void>> deleteConversation(String conversationId);

  /// Заблокировать пользователя
  Future<Either<Failure, void>> blockUser(String userId);
}
