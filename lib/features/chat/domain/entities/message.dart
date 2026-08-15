import 'package:equatable/equatable.dart';

enum MessageStatus { pending, sent, delivered, read, failed }

enum MessageType { text, image, file, video, audio, system }

class Message extends Equatable {
  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final MessageType type;
  final MessageStatus status;
  final DateTime sentAt;
  final DateTime? readAt;
  final bool isEdited;
  final String? mediaUrl;
  final String? fileName;
  final String? mimeType;
  final int? fileSizeBytes;
  final int? durationSeconds;

  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.type,
    required this.status,
    required this.sentAt,
    this.readAt,
    this.isEdited = false,
    this.mediaUrl,
    this.fileName,
    this.mimeType,
    this.fileSizeBytes,
    this.durationSeconds,
  });

  @override
  List<Object?> get props => [
    id,
    conversationId,
    senderId,
    text,
    type,
    status,
    sentAt,
    readAt,
    isEdited,
    mediaUrl,
    fileName,
    mimeType,
    fileSizeBytes,
    durationSeconds,
  ];

  Message copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? text,
    MessageType? type,
    MessageStatus? status,
    DateTime? sentAt,
    DateTime? readAt,
    bool? isEdited,
    String? mediaUrl,
    String? fileName,
    String? mimeType,
    int? fileSizeBytes,
    int? durationSeconds,
  }) {
    return Message(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      text: text ?? this.text,
      type: type ?? this.type,
      status: status ?? this.status,
      sentAt: sentAt ?? this.sentAt,
      readAt: readAt ?? this.readAt,
      isEdited: isEdited ?? this.isEdited,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }
}
