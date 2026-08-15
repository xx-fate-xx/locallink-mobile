import 'package:dio/dio.dart';
import 'dart:convert';
import 'package:http_parser/http_parser.dart';
import 'package:locallink/core/utils/logger.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

abstract class ChatRemoteDataSource {
  Future<List<ConversationModel>> getConversations();
  Future<List<MessageModel>> getMessages(
    String conversationId, {
    String? beforeId,
    String? afterId,
    int? limit,
  });
  Future<ConversationModel> createConversation(
    String participantId, {
    String? interactionId,
  });
  Future<ConversationModel> getSupportConversation();
  Future<MessageModel> sendMessage({
    required String conversationId,
    required String text,
    required String type,
  });
  Future<MessageModel> sendMediaMessage({
    required String conversationId,
    required String filePath,
    String type,
    String text,
    int? durationSeconds,
    ProgressCallback? onSendProgress,
  });
  Future<void> markAsRead(String messageId);
  Future<void> markConversationAsRead(String conversationId);
  Future<void> deleteConversation(String conversationId);
  Future<List<ConversationModel>> getArchivedConversations();
  Future<void> archiveConversation(String conversationId);
  Future<void> unarchiveConversation(String conversationId);
  Future<void> requestAccessForArchivedConversation(String conversationId);
  Future<void> blockUser(String userId);
}

class ChatRemoteDataSourceImpl implements ChatRemoteDataSource {
  final DioClient dioClient;

  ChatRemoteDataSourceImpl(this.dioClient);

  @override
  Future<List<ConversationModel>> getConversations() async {
    try {
      final response = await dioClient.dio.get(
        ApiConstants.conversations,
        options: DioClient.withRequestSource(source: 'chat.conversations.list'),
      );
      final data = response.data as List<dynamic>? ?? const [];
      return data
          .map(
            (item) =>
                ConversationModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        // Anonymous users can trigger chat polling before auth is ready.
        return const <ConversationModel>[];
      }

      final isTransportFailure =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout;
      if (isTransportFailure) {
        return const <ConversationModel>[];
      }

      rethrow;
    }
  }

  @override
  Future<List<MessageModel>> getMessages(
    String conversationId, {
    String? beforeId,
    String? afterId,
    int? limit,
  }) async {
    final path = ApiConstants.messages.replaceFirst('{id}', conversationId);

    Future<List<MessageModel>> requestMessages() async {
      final response = await dioClient.dio.get(
        path,
        queryParameters: {
          if (beforeId != null && beforeId.isNotEmpty) 'before_id': beforeId,
          if (afterId != null && afterId.isNotEmpty) 'after_id': afterId,
          if (limit != null && limit > 0) 'limit': limit,
        },
        options: DioClient.withRequestSource(
          options: Options(responseType: ResponseType.plain),
          source: 'chat.messages.list',
        ),
      );

      final dynamic body = response.data;
      final List<dynamic> data;
      if (body is List<dynamic>) {
        data = body;
      } else if (body is String) {
        final decoded = jsonDecode(body);
        if (decoded is! List<dynamic>) {
          throw const FormatException('Decoded payload is not a list');
        }
        data = decoded;
      } else {
        throw const FormatException('Unexpected messages response format');
      }

      return data
          .map((item) => MessageModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    try {
      return await requestMessages();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        return const <MessageModel>[];
      }

      final rootError = error.error;
      final isMalformedJson =
          rootError is FormatException ||
          (rootError?.toString().contains('Unexpected end of input') ?? false) ||
          (error.message?.contains('Unexpected end of input') ?? false);

      if (!isMalformedJson) {
        rethrow;
      }

      AppLogger.w(
        '💬 getMessages malformed JSON, retrying once: conv=$conversationId',
      );

      await Future<void>.delayed(const Duration(milliseconds: 220));
      return requestMessages();
    }
  }


  @override
  Future<ConversationModel> createConversation(
    String participantId, {
    String? interactionId,
  }) async {
    final payload = <String, dynamic>{
      'participant_id': int.tryParse(participantId) ?? participantId,
      if (interactionId != null && interactionId.isNotEmpty)
        'interaction_id': int.tryParse(interactionId) ?? interactionId,
    };

    final response = await dioClient.dio.post(
      ApiConstants.conversations,
      data: payload,
    );

    return ConversationModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<ConversationModel> getSupportConversation() async {
    final response = await dioClient.dio.get(
      ApiConstants.supportConversation,
      options: DioClient.withRequestSource(source: 'chat.support.conversation'),
    );
    return ConversationModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<MessageModel> sendMessage({
    required String conversationId,
    required String text,
    required String type,
  }) async {
    final response = await dioClient.dio.post(
      ApiConstants.sendMessage.replaceFirst('{id}', conversationId),
      data: {'text': text, 'type': type},
    );

    return MessageModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<MessageModel> sendMediaMessage({
    required String conversationId,
    required String filePath,
    String type = 'file',
    String text = '',
    int? durationSeconds,
    ProgressCallback? onSendProgress,
  }) async {
    final multipartFile = await MultipartFile.fromFile(
      filePath,
      filename: filePath.split(RegExp(r'[\\/]')).last,
      contentType: _resolveMediaType(filePath, type),
    );

    final formData = FormData.fromMap({
      'text': text,
      'type': type,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      'attachment': multipartFile,
    });

    final response = await dioClient.dio.post(
      ApiConstants.sendMessage.replaceFirst('{id}', conversationId),
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
      onSendProgress: onSendProgress,
    );

    return MessageModel.fromJson(response.data as Map<String, dynamic>);
  }

  MediaType _resolveMediaType(String filePath, String declaredType) {
    final lower = filePath.toLowerCase();
    if (declaredType == 'audio' || lower.endsWith('.m4a')) {
      return MediaType('audio', 'mp4');
    }
    if (lower.endsWith('.aac')) {
      return MediaType('audio', 'aac');
    }
    if (lower.endsWith('.mp3')) {
      return MediaType('audio', 'mpeg');
    }
    if (lower.endsWith('.wav')) {
      return MediaType('audio', 'wav');
    }

    if (declaredType == 'image') {
      return MediaType('image', 'jpeg');
    }
    if (declaredType == 'video') {
      return MediaType('video', 'mp4');
    }

    return MediaType('application', 'octet-stream');
  }

  @override
  Future<void> markAsRead(String messageId) async {
    return;
  }

  @override
  Future<void> markConversationAsRead(String conversationId) async {
    await dioClient.dio.post(
      ApiConstants.markAsRead.replaceFirst('{id}', conversationId),
    );
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    await dioClient.dio.delete(
      ApiConstants.conversationDetails.replaceFirst('{id}', conversationId),
    );
  }

  @override
  Future<List<ConversationModel>> getArchivedConversations() async {
    try {
      final response = await dioClient.dio.get(
        ApiConstants.archivedConversations,
        options: DioClient.withRequestSource(source: 'chat.conversations.archived'),
      );
      final data = response.data as List<dynamic>? ?? const [];
      return data
          .map((item) => ConversationModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        return const <ConversationModel>[];
      }
      rethrow;
    }
  }

  @override
  Future<void> archiveConversation(String conversationId) async {
    await dioClient.dio.post(
      ApiConstants.archiveConversation.replaceFirst('{id}', conversationId),
    );
  }

  @override
  Future<void> unarchiveConversation(String conversationId) async {
    await dioClient.dio.post(
      ApiConstants.unarchiveConversation.replaceFirst('{id}', conversationId),
    );
  }

  @override
  Future<void> requestAccessForArchivedConversation(
    String conversationId,
  ) async {
    await dioClient.dio.post(
      ApiConstants.requestAccessForArchivedConversation
          .replaceFirst('{id}', conversationId),
    );
  }

  @override
  Future<void> blockUser(String userId) async {
    await dioClient.dio.post(
      ApiConstants.blockUser.replaceFirst('{id}', userId),
    );
  }
}
