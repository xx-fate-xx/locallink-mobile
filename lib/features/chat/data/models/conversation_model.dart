import '../../domain/entities/conversation.dart';

class ConversationModel extends Conversation {
  const ConversationModel({
    required String id,
    required String participantId,
    required String participantName,
    String? participantAvatar,
    String? sourceInteractionId,
    String? lastMessage,
    String chatAccessStatus = 'open',
    String? chatAccessRequesterId,
    DateTime? chatAccessRequestedAt,
    DateTime? chatAccessReviewedAt,
    bool canSendMessage = true,
    bool canReviewChatAccess = false,
    bool isArchived = false,
    bool archivedByMe = false,
    bool isFrozen = false,
    bool isSupportChat = false,
    required DateTime lastMessageAt,
    required int unreadCount,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : super(
         id: id,
         participantId: participantId,
         participantName: participantName,
         participantAvatar: participantAvatar,
         sourceInteractionId: sourceInteractionId,
         lastMessage: lastMessage,
         chatAccessStatus: chatAccessStatus,
         chatAccessRequesterId: chatAccessRequesterId,
         chatAccessRequestedAt: chatAccessRequestedAt,
         chatAccessReviewedAt: chatAccessReviewedAt,
         canSendMessage: canSendMessage,
         canReviewChatAccess: canReviewChatAccess,
         isArchived: isArchived,
         archivedByMe: archivedByMe,
         isFrozen: isFrozen,
         isSupportChat: isSupportChat,
         lastMessageAt: lastMessageAt,
         unreadCount: unreadCount,
         createdAt: createdAt,
         updatedAt: updatedAt,
       );

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final lastMessageAtRaw = json['last_message_at']?.toString() ?? '';
    final createdAtRaw = json['created_at']?.toString() ?? '';
    final updatedAtRaw = json['updated_at']?.toString() ?? '';
    final chatAccessRequestedAtRaw =
      json['chat_access_requested_at']?.toString() ?? '';
    final chatAccessReviewedAtRaw =
      json['chat_access_reviewed_at']?.toString() ?? '';

    return ConversationModel(
      id: json['id']?.toString() ?? '',
      participantId: json['participant_id']?.toString() ?? '',
      participantName: json['participant_name']?.toString() ?? '',
      participantAvatar: json['participant_avatar']?.toString(),
      sourceInteractionId: json['source_interaction_id']?.toString(),
      lastMessage: json['last_message']?.toString(),
        chatAccessStatus: (json['chat_access_status']?.toString() ?? 'open')
          .toLowerCase(),
        chatAccessRequesterId: json['chat_access_requester_id']?.toString(),
        chatAccessRequestedAt: DateTime.tryParse(chatAccessRequestedAtRaw),
        chatAccessReviewedAt: DateTime.tryParse(chatAccessReviewedAtRaw),
        canSendMessage: json['can_send_message'] == true,
        canReviewChatAccess: json['can_review_chat_access'] == true,
        isArchived: json['is_archived'] == true,
        archivedByMe: json['archived_by_me'] == true,
        isFrozen: json['is_frozen'] == true,
        isSupportChat: json['is_support_chat'] == true,
      lastMessageAt: DateTime.tryParse(lastMessageAtRaw) ?? now,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(createdAtRaw) ?? now,
      updatedAt: DateTime.tryParse(updatedAtRaw) ?? now,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'participant_id': participantId,
    'participant_name': participantName,
    'participant_avatar': participantAvatar,
    'source_interaction_id': sourceInteractionId,
    'last_message': lastMessage,
    'chat_access_status': chatAccessStatus,
    'chat_access_requester_id': chatAccessRequesterId,
    'chat_access_requested_at': chatAccessRequestedAt?.toIso8601String(),
    'chat_access_reviewed_at': chatAccessReviewedAt?.toIso8601String(),
    'can_send_message': canSendMessage,
    'can_review_chat_access': canReviewChatAccess,
    'is_archived': isArchived,
    'archived_by_me': archivedByMe,
    'is_frozen': isFrozen,
    'last_message_at': lastMessageAt.toIso8601String(),
    'unread_count': unreadCount,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  ConversationModel copyWith({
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
    return ConversationModel(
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
