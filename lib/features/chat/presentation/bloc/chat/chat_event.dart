import 'package:equatable/equatable.dart';

abstract class ChatEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class LoadMessages extends ChatEvent {
  final String conversationId;
  final bool silent;
  final String? currentUserId;
  final String? afterId;
  final bool forceRefresh;

  LoadMessages(
    this.conversationId, {
    this.silent = false,
    this.currentUserId,
    this.afterId,
    this.forceRefresh = false,
  });

  @override
  List<Object?> get props => [
    conversationId,
    silent,
    currentUserId,
    afterId,
    forceRefresh,
  ];
}

class SendMessageEvent extends ChatEvent {
  final String conversationId;
  final String text;
  final String type;
  final String? senderId;
  SendMessageEvent({
    required this.conversationId,
    required this.text,
    this.type = 'text',
    this.senderId,
  });

  @override
  List<Object?> get props => [conversationId, text, type, senderId];
}

class LoadOlderMessages extends ChatEvent {
  final String conversationId;

  LoadOlderMessages(this.conversationId);

  @override
  List<Object?> get props => [conversationId];
}

class ApplyReadReceiptEvent extends ChatEvent {
  final String conversationId;
  final String readUptoId;
  final String currentUserId;

  ApplyReadReceiptEvent({
    required this.conversationId,
    required this.readUptoId,
    required this.currentUserId,
  });

  @override
  List<Object?> get props => [conversationId, readUptoId, currentUserId];
}
