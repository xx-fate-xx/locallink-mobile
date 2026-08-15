import 'package:equatable/equatable.dart';

enum JobInteractionType { response, proposal, comment }

class JobInteractionReply extends Equatable {
  final String id;
  final String? parentReplyId;
  final String message;
  final String? originalMessage;
  final String? originalLanguage;
  final String userId;
  final String? authorName;
  final DateTime createdAt;

  const JobInteractionReply({
    required this.id,
    this.parentReplyId,
    required this.message,
    this.originalMessage,
    this.originalLanguage,
    required this.userId,
    this.authorName,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
    id,
    parentReplyId,
    message,
    originalMessage,
    originalLanguage,
    userId,
    authorName,
    createdAt,
  ];
}

class JobInteraction extends Equatable {
  final String id;
  final String listingId;
  final String userId;
  final String authorName;
  final JobInteractionType interactionType;
  final String message;
  final String? originalMessage;
  final String? originalLanguage;
  final double? expectedPrice;
  final double? latitude;
  final double? longitude;
  final String status;
  final String? replyMessage;
  final DateTime? repliedAt;
  final List<JobInteractionReply> replies;
  final bool isMine;
  final DateTime createdAt;

  const JobInteraction({
    required this.id,
    required this.listingId,
    required this.userId,
    required this.authorName,
    required this.interactionType,
    required this.message,
    this.originalMessage,
    this.originalLanguage,
    required this.expectedPrice,
    this.latitude,
    this.longitude,
    required this.status,
    this.replyMessage,
    this.repliedAt,
    this.replies = const [],
    required this.isMine,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
    id,
    listingId,
    userId,
    authorName,
    interactionType,
    message,
    originalMessage,
    originalLanguage,
    expectedPrice,
    latitude,
    longitude,
    status,
    replyMessage,
    repliedAt,
    replies,
    isMine,
    createdAt,
  ];
}
