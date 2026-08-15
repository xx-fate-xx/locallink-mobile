import 'package:equatable/equatable.dart';

class Conversation extends Equatable {
  final String id;
  final String participantId;
  final String participantName;
  final String? participantAvatar;
  final String? sourceInteractionId;
  final String? lastMessage;
  final String chatAccessStatus;
  final String? chatAccessRequesterId;
  final DateTime? chatAccessRequestedAt;
  final DateTime? chatAccessReviewedAt;
  final bool canSendMessage;
  final bool canReviewChatAccess;
  final bool isArchived;
  /// True when the current user was the one who archived this conversation.
  /// False when archived by the other party or auto-archived by the system.
  /// Only meaningful when [isArchived] is true.
  final bool archivedByMe;
  final bool isFrozen;
  final bool isSupportChat;
  final DateTime lastMessageAt;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Conversation({
    required this.id,
    required this.participantId,
    required this.participantName,
    this.participantAvatar,
    this.sourceInteractionId,
    this.lastMessage,
    this.chatAccessStatus = 'open',
    this.chatAccessRequesterId,
    this.chatAccessRequestedAt,
    this.chatAccessReviewedAt,
    this.canSendMessage = true,
    this.canReviewChatAccess = false,
    this.isArchived = false,
    this.archivedByMe = false,
    this.isFrozen = false,
    this.isSupportChat = false,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
    id,
    participantId,
    participantName,
    participantAvatar,
    sourceInteractionId,
    lastMessage,
    chatAccessStatus,
    chatAccessRequesterId,
    chatAccessRequestedAt,
    chatAccessReviewedAt,
    canSendMessage,
    canReviewChatAccess,
    isArchived,
    archivedByMe,
    isFrozen,
    isSupportChat,
    lastMessageAt,
    unreadCount,
    createdAt,
    updatedAt,
  ];

  Conversation copyWith({
    String? id,
    String? participantId,
    String? participantName,
    String? participantAvatar,
    String? sourceInteractionId,
    String? lastMessage,
    String? chatAccessStatus,
    String? chatAccessRequesterId,
    DateTime? chatAccessRequestedAt,
    DateTime? chatAccessReviewedAt,
    bool? canSendMessage,
    bool? canReviewChatAccess,
    bool? isArchived,
    bool? archivedByMe,
    bool? isFrozen,
    bool? isSupportChat,
    DateTime? lastMessageAt,
    int? unreadCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Conversation(
      id: id ?? this.id,
      participantId: participantId ?? this.participantId,
      participantName: participantName ?? this.participantName,
      participantAvatar: participantAvatar ?? this.participantAvatar,
      sourceInteractionId: sourceInteractionId ?? this.sourceInteractionId,
      lastMessage: lastMessage ?? this.lastMessage,
        chatAccessStatus: chatAccessStatus ?? this.chatAccessStatus,
        chatAccessRequesterId: chatAccessRequesterId ?? this.chatAccessRequesterId,
        chatAccessRequestedAt:
          chatAccessRequestedAt ?? this.chatAccessRequestedAt,
        chatAccessReviewedAt: chatAccessReviewedAt ?? this.chatAccessReviewedAt,
        canSendMessage: canSendMessage ?? this.canSendMessage,
        canReviewChatAccess: canReviewChatAccess ?? this.canReviewChatAccess,
        isArchived: isArchived ?? this.isArchived,
        archivedByMe: archivedByMe ?? this.archivedByMe,
        isFrozen: isFrozen ?? this.isFrozen,
        isSupportChat: isSupportChat ?? this.isSupportChat,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
