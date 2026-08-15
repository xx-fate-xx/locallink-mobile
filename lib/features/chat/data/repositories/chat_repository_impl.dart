import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../datasources/chat_local_datasource.dart';
import '../datasources/chat_remote_datasource.dart';
import '../models/message_model.dart';
import 'package:locallink/core/errors/failures.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/entities/message.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDataSource remote;
  final ChatLocalDataSource local;
  final Map<String, List<Message>> _lastMessagesSnapshotByConversation = {};
  final Map<String, bool> _retryInFlightByConversation = {};

  Future<Either<Failure, List<Conversation>>>? _conversationsInFlight;

  void _invalidateConversationsSnapshot() {
    // Conversation cache is invalidated on mutation events.
  }

  ChatRepositoryImpl({required this.remote, required this.local});

  @override
  Future<Either<Failure, List<Conversation>>> getConversations() async {
    final inFlight = _conversationsInFlight;
    if (inFlight != null) {
      return inFlight;
    }

    final request = _loadConversations();
    _conversationsInFlight = request;

    try {
      return await request;
    } finally {
      _conversationsInFlight = null;
    }
  }

  Future<Either<Failure, List<Conversation>>> _loadConversations() async {
    try {
      final remoteList = await remote.getConversations();
      await local.cacheConversations(remoteList);

      final conversations = List<Conversation>.from(remoteList);
      return Right(conversations);
    } catch (e) {
      try {
        final cache = await local.getCachedConversations();
        final conversations = List<Conversation>.from(cache);
        return Right(conversations);
      } catch (c) {
        return Left(ServerFailure(e.toString()));
      }
    }
  }

  @override
  Future<Either<Failure, List<Message>>> getMessages(
    String conversationId, {
    String? beforeId,
    String? afterId,
    int? limit,
  }) async {
    final isBaseWindow =
        (beforeId == null || beforeId.isEmpty) &&
        (afterId == null || afterId.isEmpty);

    if (isBaseWindow) {
      await retryPendingMessages(conversationId);
    }

    try {
      final remoteList = await remote.getMessages(
        conversationId,
        beforeId: beforeId,
        afterId: afterId,
        limit: limit,
      );
      if (isBaseWindow) {
        final cachedMessages = await local.getCachedMessages(conversationId);
        final pending = cachedMessages
            .where((message) => message.status == MessageStatus.pending)
            .cast<Message>()
            .toList(growable: false);

        final merged = _mergeRemoteAndPending(remoteList.cast<Message>(), pending);
        final mergedModels = merged.map(_toModel).toList(growable: false);
        await local.cacheMessages(conversationId, mergedModels);
        _lastMessagesSnapshotByConversation[conversationId] =
            List<Message>.unmodifiable(merged);
        return Right(merged);
      }

      final messages = remoteList.cast<Message>();
      return Right(messages);
    } catch (e) {
      try {
        final lastSnapshot =
            _lastMessagesSnapshotByConversation[conversationId];
        if (lastSnapshot != null) {
          return Right(List<Message>.from(lastSnapshot));
        }
        final cache = await local.getCachedMessages(conversationId);
        return Right(cache.cast<Message>());
      } catch (c) {
        return Left(ServerFailure(e.toString()));
      }
    }
  }

  @override
  Future<Either<Failure, Conversation>> createConversation(
    String participantId, {
    String? interactionId,
  }) async {
    try {
      final conv = await remote.createConversation(
        participantId,
        interactionId: interactionId,
      );
      _invalidateConversationsSnapshot();
      return Right(conv);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Conversation>> getSupportConversation() async {
    try {
      final conv = await remote.getSupportConversation();
      return Right(conv);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Message>> sendMessage({
    required String conversationId,
    required String text,
    required String type,
    String? senderId,
  }) async {
    try {
      final msg = await remote.sendMessage(
        conversationId: conversationId,
        text: text,
        type: type,
      );
      await local.cacheMessage(msg);
      _replaceOrInsertInSnapshot(conversationId, msg);
      _invalidateConversationsSnapshot();
      return Right(msg);
    } catch (e) {
      final pending = _buildPendingTextMessage(
        conversationId: conversationId,
        text: text,
        type: type,
        senderId: senderId,
      );
      await local.cacheMessage(pending);
      _replaceOrInsertInSnapshot(conversationId, pending);
      return Right(pending);
    }
  }

  @override
  Future<Either<Failure, Message>> sendMediaMessage({
    required String conversationId,
    required String filePath,
    String type = 'file',
    String text = '',
    int? durationSeconds,
    ProgressCallback? onSendProgress,
    String? senderId,
  }) async {
    try {
      final msg = await remote.sendMediaMessage(
        conversationId: conversationId,
        filePath: filePath,
        type: type,
        text: text,
        durationSeconds: durationSeconds,
        onSendProgress: onSendProgress,
      );
      await local.cacheMessage(msg);
      _replaceOrInsertInSnapshot(conversationId, msg);
      _invalidateConversationsSnapshot();
      return Right(msg);
    } catch (e) {
      // For non-transport errors (validation, permission, server error), surface the
      // failure to the caller immediately so the user sees why it failed.
      // Only transport errors (no network) warrant a pending message that will retry.
      final isTransportFailure =
          e is DioException &&
          (e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout);

      if (!isTransportFailure) {
        final message = _apiErrorMessage(e) ?? 'Upload failed';
        return Left(ServerFailure(message));
      }

      final pending = _buildPendingMediaMessage(
        conversationId: conversationId,
        filePath: filePath,
        type: type,
        text: text,
        durationSeconds: durationSeconds,
        senderId: senderId,
      );
      await local.cacheMessage(pending);
      _replaceOrInsertInSnapshot(conversationId, pending);
      return Right(pending);
    }
  }

  @override
  Future<void> retryPendingMessages(String conversationId) async {
    if (_retryInFlightByConversation[conversationId] == true) {
      return;
    }

    _retryInFlightByConversation[conversationId] = true;
    try {
      final cached = await local.getCachedMessages(conversationId);
      final pending = cached
          .where((message) => message.status == MessageStatus.pending)
          .toList(growable: false)
        ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

      if (pending.isEmpty) {
        return;
      }

      final mutable = List<MessageModel>.from(cached);

      for (final item in pending) {
        final index = mutable.indexWhere((message) => message.id == item.id);
        if (index < 0) {
          continue;
        }

        try {
          late final MessageModel sent;
          final typeName = item.type.name;
          if (item.type == MessageType.text || item.type == MessageType.system) {
            sent = await remote.sendMessage(
              conversationId: conversationId,
              text: item.text,
              type: typeName,
            );
          } else {
            final mediaPath = (item.mediaUrl ?? '').trim();
            if (mediaPath.isEmpty) {
              continue;
            }

            sent = await remote.sendMediaMessage(
              conversationId: conversationId,
              filePath: mediaPath,
              type: typeName,
              text: item.text,
              durationSeconds: item.durationSeconds,
            );
          }

          mutable[index] = sent;
        } catch (error) {
          final isTransportFailure =
              error is DioException &&
              (error.type == DioExceptionType.connectionError ||
                  error.type == DioExceptionType.connectionTimeout ||
                  error.type == DioExceptionType.receiveTimeout ||
                  error.type == DioExceptionType.sendTimeout);
          if (isTransportFailure) {
            break;
          }

          // 4xx responses are permanent client errors — remove the pending
          // message from the queue so it is never retried again.
          final isClientError =
              error is DioException &&
              error.type == DioExceptionType.badResponse &&
              (error.response?.statusCode ?? 0) >= 400 &&
              (error.response?.statusCode ?? 0) < 500;
          if (isClientError) {
            mutable.removeAt(index);
            debugPrint('Pending message discarded (${error.response?.statusCode}): $error');
            continue;
          }

          debugPrint('Pending message retry failed: $error');
        }
      }

      await local.cacheMessages(conversationId, mutable);
      _lastMessagesSnapshotByConversation[conversationId] =
          List<Message>.unmodifiable(mutable.cast<Message>());
    } finally {
      _retryInFlightByConversation[conversationId] = false;
    }
  }

  List<Message> _mergeRemoteAndPending(
    List<Message> remoteMessages,
    List<Message> pendingMessages,
  ) {
    if (pendingMessages.isEmpty) {
      return List<Message>.from(remoteMessages);
    }

    final merged = <Message>[...remoteMessages];
    final existingIds = remoteMessages.map((message) => message.id).toSet();
    for (final pending in pendingMessages) {
      if (existingIds.contains(pending.id)) {
        continue;
      }
      merged.add(pending);
    }

    merged.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return merged;
  }

  MessageModel _buildPendingTextMessage({
    required String conversationId,
    required String text,
    required String type,
    required String? senderId,
  }) {
    return MessageModel(
      id: _buildPendingMessageId(),
      conversationId: conversationId,
      senderId: (senderId ?? '').trim().isEmpty ? '0' : senderId!.trim(),
      text: text,
      type: _resolveMessageType(type),
      status: MessageStatus.pending,
      sentAt: DateTime.now(),
    );
  }

  MessageModel _buildPendingMediaMessage({
    required String conversationId,
    required String filePath,
    required String type,
    required String text,
    required int? durationSeconds,
    required String? senderId,
  }) {
    final normalizedPath = filePath.trim();
    final fileName = normalizedPath.isEmpty
        ? null
        : normalizedPath.split(RegExp(r'[\\/]')).last;

    return MessageModel(
      id: _buildPendingMessageId(),
      conversationId: conversationId,
      senderId: (senderId ?? '').trim().isEmpty ? '0' : senderId!.trim(),
      text: text,
      type: _resolveMessageType(type),
      status: MessageStatus.pending,
      sentAt: DateTime.now(),
      mediaUrl: normalizedPath,
      fileName: fileName,
      durationSeconds: durationSeconds,
    );
  }

  MessageType _resolveMessageType(String value) {
    switch (value.trim().toLowerCase()) {
      case 'image':
        return MessageType.image;
      case 'file':
        return MessageType.file;
      case 'video':
        return MessageType.video;
      case 'audio':
        return MessageType.audio;
      case 'system':
        return MessageType.system;
      default:
        return MessageType.text;
    }
  }

  String _buildPendingMessageId() {
    return 'pending_${DateTime.now().microsecondsSinceEpoch}';
  }

  MessageModel _toModel(Message message) {
    if (message is MessageModel) {
      return message;
    }

    return MessageModel(
      id: message.id,
      conversationId: message.conversationId,
      senderId: message.senderId,
      text: message.text,
      type: message.type,
      status: message.status,
      sentAt: message.sentAt,
      readAt: message.readAt,
      isEdited: message.isEdited,
      mediaUrl: message.mediaUrl,
      fileName: message.fileName,
      mimeType: message.mimeType,
      fileSizeBytes: message.fileSizeBytes,
      durationSeconds: message.durationSeconds,
    );
  }

  void _replaceOrInsertInSnapshot(String conversationId, Message message) {
    final current = _lastMessagesSnapshotByConversation[conversationId];
    if (current == null) {
      _lastMessagesSnapshotByConversation[conversationId] =
          List<Message>.unmodifiable([message]);
      return;
    }

    final mutable = List<Message>.from(current)
      ..removeWhere((item) => item.id == message.id)
      ..insert(0, message);

    _lastMessagesSnapshotByConversation[conversationId] =
        List<Message>.unmodifiable(mutable);
  }

  @override
  Future<Either<Failure, void>> markAsRead(String messageId) async {
    try {
      await remote.markAsRead(messageId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markConversationAsRead(
    String conversationId,
  ) async {
    try {
      await remote.markConversationAsRead(conversationId);
      _invalidateConversationsSnapshot();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteConversation(
    String conversationId,
  ) async {
    try {
      await remote.deleteConversation(conversationId);
      _invalidateConversationsSnapshot();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Conversation>>> getArchivedConversations() async {
    try {
      final remoteList = await remote.getArchivedConversations();
      return Right(List<Conversation>.from(remoteList));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> archiveConversation(
    String conversationId,
  ) async {
    try {
      await remote.archiveConversation(conversationId);
      _invalidateConversationsSnapshot();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> unarchiveConversation(
    String conversationId,
  ) async {
    try {
      await remote.unarchiveConversation(conversationId);
      _invalidateConversationsSnapshot();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> requestAccessForArchivedConversation(
    String conversationId,
  ) async {
    try {
      await remote.requestAccessForArchivedConversation(conversationId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> blockUser(String userId) async {
    try {
      await remote.blockUser(userId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  String? _apiErrorMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final msg = data['message'];
        if (msg is String && msg.isNotEmpty) return msg;
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          if (first is String) return first;
        }
      }
      return e.message;
    }
    return e.toString();
  }
}
