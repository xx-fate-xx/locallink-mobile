import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dartz/dartz.dart';

import 'package:locallink/features/chat/domain/usecases/get_messages_usecase.dart';
import 'package:locallink/features/chat/domain/usecases/mark_conversation_as_read_usecase.dart';
import 'package:locallink/features/chat/domain/usecases/retry_pending_messages_usecase.dart';
import 'package:locallink/features/chat/domain/usecases/send_message_usecase.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/utils/logger.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final GetMessagesUseCase getMessagesUseCase;
  final SendMessageUseCase sendMessageUseCase;
  final MarkConversationAsReadUseCase markConversationAsReadUseCase;
  final RetryPendingMessagesUseCase retryPendingMessagesUseCase;
  static final Map<String, String?> _globalLastKnownNewestMessageByConversation =
      {};
  Map<String, String?> get _lastKnownNewestMessageByConversation =>
      _globalLastKnownNewestMessageByConversation;

  /// Clears global per-conversation cursors on logout so a fresh login
  /// doesn't incorrectly reject new messages as "regressive snapshots".
  static void clearGlobalState() {
    _globalLastKnownNewestMessageByConversation.clear();
  }
  final Map<String, bool> _loadInFlightByConversation = {};
  final Map<String, bool> _queuedLoadByConversation = {};
  final Map<String, String?> _queuedLoadUserIdByConversation = {};
  final Map<String, String?> _queuedLoadAfterIdByConversation = {};
  final Map<String, bool> _queuedLoadForceRefreshByConversation = {};
  final Map<String, bool> _loadOlderInFlightByConversation = {};
  final Map<String, bool> _markReadInFlightByConversation = {};
  final Map<String, String?> _lastMarkedReadMessageByConversation = {};
  final Map<String, DateTime> _lastLoadAtByConversation = {};
  final Map<String, DateTime> _regressiveCooldownUntilByConversation = {};

  static const Duration _silentLoadDebounce = Duration(milliseconds: 1200);
  static const int _messagesPageSize = 40;
  static const Duration _regressiveCooldown = Duration(seconds: 8);

  ChatBloc({
    required this.getMessagesUseCase,
    required this.sendMessageUseCase,
    required this.markConversationAsReadUseCase,
    required this.retryPendingMessagesUseCase,
  }) : super(ChatInitial()) {
    on<LoadMessages>(_onLoad);
    on<SendMessageEvent>(_onSend);
    on<LoadOlderMessages>(_onLoadOlder);
    on<ApplyReadReceiptEvent>(_onApplyReadReceipt);
  }

  Future<void> _onLoad(LoadMessages event, Emitter<ChatState> emit) async {
    final conversationId = event.conversationId;
    final now = DateTime.now();
    final loadStopwatch = Stopwatch()..start();
    final hasAfterId = event.afterId != null && event.afterId!.isNotEmpty;

    if (_loadInFlightByConversation[conversationId] == true) {
      _queuedLoadByConversation[conversationId] = true;
      _queuedLoadUserIdByConversation[conversationId] = event.currentUserId;
      _queuedLoadAfterIdByConversation[conversationId] = _mergeQueuedAfterId(
        _queuedLoadAfterIdByConversation[conversationId],
        event.afterId,
      );
      _queuedLoadForceRefreshByConversation[conversationId] =
          (_queuedLoadForceRefreshByConversation[conversationId] ?? false) ||
          event.forceRefresh;
      return;
    }

    final lastLoadAt = _lastLoadAtByConversation[conversationId];
    final regressiveCooldownUntil =
        _regressiveCooldownUntilByConversation[conversationId];
    if (!event.forceRefresh &&
        event.silent &&
        !hasAfterId &&
        lastLoadAt != null &&
        now.difference(lastLoadAt) < _silentLoadDebounce) {
      return;
    }

    if (!event.forceRefresh &&
        event.silent &&
        !hasAfterId &&
        regressiveCooldownUntil != null &&
        now.isBefore(regressiveCooldownUntil)) {
      return;
    }

    _loadInFlightByConversation[conversationId] = true;
    _lastLoadAtByConversation[conversationId] = now;

    // Capture the state before potentially emitting ChatLoading so we can
    // restore it if the response turns out to be a regressive (stale) snapshot.
    final stateBeforeLoad = state;

    try {
      if (!hasAfterId) {
        await retryPendingMessagesUseCase.forConversation(conversationId);
      }

      if (!event.silent || state is! ChatLoaded) {
        emit(ChatLoading());
      }
      final Either<Failure, List<Message>> res = await getMessagesUseCase(
        GetMessagesParams(
          conversationId: conversationId,
          afterId: event.afterId,
          limit: _messagesPageSize,
        ),
      );

      if (emit.isDone) return;

      if (res.isLeft()) {
        if (event.silent && state is ChatLoaded) {
          AppLogger.w('💬 loadMessages silent failed conv=$conversationId');
          return;
        }
        emit(ChatError(res.fold((f) => f.message, (_) => 'error_unknown')));
        return;
      }

      final messages = res.fold<List<Message>>((_) => const [], (data) => data);
      final newestMessage = _latestMessage(messages);
      final newestMessageId = newestMessage?.id;
      final previousNewestId =
          _lastKnownNewestMessageByConversation[conversationId];

      final currentLoadedState = state is ChatLoaded ? state as ChatLoaded : null;
      final currentNewest = currentLoadedState == null
          ? null
          : _latestMessage(currentLoadedState.messages);

      final hasPreviousNewest =
          previousNewestId != null && previousNewestId.isNotEmpty;
      final containsPreviousNewest =
          hasPreviousNewest &&
          messages.any((message) => message.id == previousNewestId);
      final isOlderThanPreviousId = _isOlderMessageId(
        newestMessageId,
        previousNewestId,
      );
      final isRegressiveSnapshot =
          isOlderThanPreviousId ||
          ((currentNewest != null &&
                  newestMessage != null &&
                  newestMessage.sentAt.isBefore(currentNewest.sentAt)) &&
              !containsPreviousNewest);

      if (isRegressiveSnapshot) {
        _regressiveCooldownUntilByConversation[conversationId] =
            DateTime.now().add(_regressiveCooldown);
        if (AppLogger.isChatVerboseEnabled) {
          AppLogger.d(
            '💬 stale snapshot ignored conv=$conversationId newest=$newestMessageId prev=$previousNewestId size=${messages.length}',
          );
        }
        // If we emitted ChatLoading before this check, restore the previous
        // loaded state so the UI doesn't hang on a spinner for 8 seconds.
        if (!emit.isDone && state is ChatLoading && stateBeforeLoad is ChatLoaded) {
          emit(stateBeforeLoad);
        }
        return;
      }

      final previousLoaded = state is ChatLoaded ? state as ChatLoaded : null;
      final mergedMessages =
          event.silent && previousLoaded != null
          ? _mergeMessages(messages, previousLoaded.messages)
          : List<Message>.from(messages);

      emit(
        ChatLoaded(
          mergedMessages,
          hasMore: event.afterId != null
              ? (previousLoaded?.hasMore ?? true)
              : messages.length >= _messagesPageSize,
          isLoadingOlder: false,
        ),
      );

      if (emit.isDone) return;

      _lastKnownNewestMessageByConversation[conversationId] = newestMessageId;

      final hasNewMessages =
          newestMessageId != null && newestMessageId != previousNewestId;

      final shouldMarkAsRead =
          hasNewMessages &&
          newestMessage?.status != MessageStatus.read &&
          event.currentUserId != null &&
          newestMessage != null &&
          newestMessage.senderId != event.currentUserId &&
          _markReadInFlightByConversation[conversationId] != true &&
          _lastMarkedReadMessageByConversation[conversationId] != newestMessageId;

      if (hasNewMessages) {
        if (AppLogger.isChatVerboseEnabled) {
          AppLogger.d(
            '💬 loadMessages conv=$conversationId newest=$newestMessageId prev=$previousNewestId sender=${newestMessage?.senderId} me=${event.currentUserId} shouldMarkRead=$shouldMarkAsRead in ${loadStopwatch.elapsedMilliseconds}ms',
          );
        }
      }

      if (shouldMarkAsRead) {
        final markReadStopwatch = Stopwatch()..start();
        if (AppLogger.isChatVerboseEnabled) {
          AppLogger.d('💬 markRead start conv=$conversationId msg=$newestMessageId');
        }
        _markReadInFlightByConversation[conversationId] = true;
        try {
          await markConversationAsReadUseCase(
            MarkConversationAsReadParams(conversationId: conversationId),
          );
          _lastMarkedReadMessageByConversation[conversationId] = newestMessageId;
          if (AppLogger.isChatVerboseEnabled) {
            AppLogger.d(
              '💬 markRead done conv=$conversationId msg=$newestMessageId in ${markReadStopwatch.elapsedMilliseconds}ms',
            );
          }
        } catch (_) {
          if (AppLogger.isChatVerboseEnabled) {
            AppLogger.d('💬 markRead failed conv=$conversationId msg=$newestMessageId');
          }
        } finally {
          _markReadInFlightByConversation[conversationId] = false;
        }
      }
    } finally {
      _loadInFlightByConversation[conversationId] = false;

      final hasQueued = _queuedLoadByConversation[conversationId] == true;
      if (hasQueued && !isClosed) {
        _queuedLoadByConversation[conversationId] = false;
        final queuedUserId = _queuedLoadUserIdByConversation[conversationId];
        final queuedAfterId = _queuedLoadAfterIdByConversation[conversationId];
        final queuedForceRefresh =
            _queuedLoadForceRefreshByConversation[conversationId] ?? false;
        _queuedLoadAfterIdByConversation.remove(conversationId);
        _queuedLoadForceRefreshByConversation.remove(conversationId);
        add(
          LoadMessages(
            conversationId,
            silent: true,
            currentUserId: queuedUserId,
            afterId: queuedAfterId,
            forceRefresh: queuedForceRefresh,
          ),
        );
      }
    }
  }

  Future<void> _onSend(SendMessageEvent event, Emitter<ChatState> emit) async {
    final conversationId = event.conversationId;
    final pendingMessageId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    final pendingMessage = Message(
      id: pendingMessageId,
      conversationId: conversationId,
      senderId: (event.senderId ?? '').trim().isEmpty
          ? '0'
          : event.senderId!.trim(),
      text: event.text,
      type: _resolveMessageType(event.type),
      status: MessageStatus.pending,
      sentAt: DateTime.now(),
    );

    final previousState = state;
    if (previousState is ChatLoaded) {
      final currentMessages = List<Message>.from(previousState.messages)
        ..insert(0, pendingMessage);
      emit(
        ChatLoaded(
          currentMessages,
          hasMore: previousState.hasMore,
          isLoadingOlder: previousState.isLoadingOlder,
        ),
      );
    }

    _loadInFlightByConversation[conversationId] = true;
    try {
      final Either<Failure, Message> res = await sendMessageUseCase(
        SendMessageParams(
          conversationId: conversationId,
          text: event.text,
          type: event.type,
          senderId: event.senderId,
        ),
      );

      if (emit.isDone) return;

      if (res.isLeft()) {
        if (state is ChatLoaded) {
          final loadedState = state as ChatLoaded;
          final updatedMessages = loadedState.messages.map((m) {
            if (m.id == pendingMessageId) {
              return m.copyWith(status: MessageStatus.failed);
            }
            return m;
          }).toList();
          emit(ChatLoaded(
            updatedMessages,
            hasMore: loadedState.hasMore,
            isLoadingOlder: loadedState.isLoadingOlder,
          ));
        } else if (previousState is ChatLoaded) {
          emit(previousState);
        }
        return;
      }

      final sentMessage = res.fold<Message?>(
        (_) => null,
        (message) => message,
      );

      if (sentMessage == null) {
        return;
      }

      if (state is ChatLoaded) {
        final loadedState = state as ChatLoaded;
        final currentMessages = List<Message>.from(loadedState.messages)
          ..removeWhere((message) => message.id == pendingMessageId)
          ..removeWhere((message) => message.id == sentMessage.id)
          ..insert(0, sentMessage);
        emit(
          ChatLoaded(
            currentMessages,
            hasMore: loadedState.hasMore,
            isLoadingOlder: loadedState.isLoadingOlder,
          ),
        );
      } else {
        final Either<Failure, List<Message>> res2 = await getMessagesUseCase(
          GetMessagesParams(
            conversationId: conversationId,
            limit: _messagesPageSize,
          ),
        );

        if (emit.isDone) return;

        if (res2.isLeft()) {
          emit(ChatError(res2.fold((f) => f.message, (_) => 'error_unknown')));
          return;
        }

        final messages = res2.fold<List<Message>>((_) => const [], (data) => data);
        emit(
          ChatLoaded(
            List.from(messages),
            hasMore: messages.length >= _messagesPageSize,
            isLoadingOlder: false,
          ),
        );
      }

      _lastKnownNewestMessageByConversation[conversationId] = sentMessage.id;
      _lastLoadAtByConversation[conversationId] = DateTime.now();
    } finally {
      _loadInFlightByConversation[conversationId] = false;
    }
  }

  Future<void> _onLoadOlder(
    LoadOlderMessages event,
    Emitter<ChatState> emit,
  ) async {
    final conversationId = event.conversationId;
    final currentState = state is ChatLoaded ? state as ChatLoaded : null;
    if (currentState == null || !currentState.hasMore) {
      return;
    }

    if (_loadOlderInFlightByConversation[conversationId] == true) {
      return;
    }

    final oldestMessage = _oldestMessage(currentState.messages);
    final beforeId = oldestMessage?.id;
    if (beforeId == null || beforeId.isEmpty) {
      return;
    }

    _loadOlderInFlightByConversation[conversationId] = true;
    emit(
      ChatLoaded(
        currentState.messages,
        hasMore: currentState.hasMore,
        isLoadingOlder: true,
      ),
    );

    try {
      final res = await getMessagesUseCase(
        GetMessagesParams(
          conversationId: conversationId,
          beforeId: beforeId,
          limit: _messagesPageSize,
        ),
      );

      if (emit.isDone) return;

      if (res.isLeft()) {
        emit(
          ChatLoaded(
            currentState.messages,
            hasMore: currentState.hasMore,
            isLoadingOlder: false,
          ),
        );
        return;
      }

      final olderMessages = res.fold<List<Message>>((_) => const [], (data) => data);
      final merged = _mergeMessages(currentState.messages, olderMessages);

      emit(
        ChatLoaded(
          merged,
          hasMore: olderMessages.length >= _messagesPageSize,
          isLoadingOlder: false,
        ),
      );
    } finally {
      _loadOlderInFlightByConversation[conversationId] = false;
    }
  }

  void _onApplyReadReceipt(
    ApplyReadReceiptEvent event,
    Emitter<ChatState> emit,
  ) {
    final currentState = state is ChatLoaded ? state as ChatLoaded : null;
    if (currentState == null) {
      return;
    }

    final readUptoNumeric = int.tryParse(event.readUptoId);
    if (readUptoNumeric == null) {
      return;
    }

    var changed = false;
    final updated = currentState.messages.map((message) {
      if (message.senderId != event.currentUserId) {
        return message;
      }

      final messageId = int.tryParse(message.id);
      if (messageId == null || messageId > readUptoNumeric) {
        return message;
      }

      if (message.status == MessageStatus.read && message.readAt != null) {
        return message;
      }

      changed = true;
      return message.copyWith(status: MessageStatus.read, readAt: DateTime.now());
    }).toList(growable: false);

    if (!changed) {
      return;
    }

    emit(
      ChatLoaded(
        updated,
        hasMore: currentState.hasMore,
        isLoadingOlder: currentState.isLoadingOlder,
      ),
    );
  }

  Message? _latestMessage(List<Message> messages) {
    if (messages.isEmpty) return null;
    Message latest = messages.first;
    for (final message in messages.skip(1)) {
      if (_isMessageNewer(message, latest)) {
        latest = message;
      }
    }
    return latest;
  }

  Message? _oldestMessage(List<Message> messages) {
    if (messages.isEmpty) return null;
    Message oldest = messages.first;
    for (final message in messages.skip(1)) {
      if (_isMessageOlder(message, oldest)) {
        oldest = message;
      }
    }
    return oldest;
  }

  bool _isMessageNewer(Message candidate, Message baseline) {
    final candidateId = int.tryParse(candidate.id);
    final baselineId = int.tryParse(baseline.id);

    if (candidateId != null && baselineId != null && candidateId != baselineId) {
      return candidateId > baselineId;
    }

    return candidate.sentAt.isAfter(baseline.sentAt);
  }

  bool _isMessageOlder(Message candidate, Message baseline) {
    final candidateId = int.tryParse(candidate.id);
    final baselineId = int.tryParse(baseline.id);

    if (candidateId != null && baselineId != null && candidateId != baselineId) {
      return candidateId < baselineId;
    }

    return candidate.sentAt.isBefore(baseline.sentAt);
  }

  List<Message> _mergeMessages(List<Message> primary, List<Message> secondary) {
    final byId = <String, Message>{};
    for (final message in primary) {
      byId[message.id] = message;
    }
    for (final message in secondary) {
      byId.putIfAbsent(message.id, () => message);
    }

    final merged = byId.values.toList();
    merged.sort((a, b) {
      final aId = int.tryParse(a.id);
      final bId = int.tryParse(b.id);
      if (aId != null && bId != null && aId != bId) {
        return bId.compareTo(aId);
      }
      return b.sentAt.compareTo(a.sentAt);
    });
    return merged;
  }

  bool _isOlderMessageId(String? candidateId, String? baselineId) {
    if (candidateId == null || baselineId == null) {
      return false;
    }

    final candidateNumeric = int.tryParse(candidateId);
    final baselineNumeric = int.tryParse(baselineId);
    if (candidateNumeric == null || baselineNumeric == null) {
      return false;
    }

    return candidateNumeric < baselineNumeric;
  }

  String? _mergeQueuedAfterId(String? existing, String? incoming) {
    final hasExisting = existing != null && existing.isNotEmpty;
    final hasIncoming = incoming != null && incoming.isNotEmpty;

    // When only one side is set, preserve it rather than discarding both.
    if (!hasExisting && !hasIncoming) return null;
    if (!hasExisting) return incoming;
    if (!hasIncoming) return existing;

    final existingNumeric = int.tryParse(existing);
    final incomingNumeric = int.tryParse(incoming);
    if (existingNumeric == null || incomingNumeric == null) {
      return null;
    }

    // Take the larger (newer) afterId so we fetch from the most recent known
    // point and avoid re-downloading already-displayed messages.
    return (existingNumeric > incomingNumeric ? existingNumeric : incomingNumeric)
        .toString();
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
}
