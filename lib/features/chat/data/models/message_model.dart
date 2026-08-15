import 'package:locallink/core/network/dio_client.dart';

import '../../domain/entities/message.dart';

class MessageModel extends Message {
  const MessageModel({
    required String id,
    required String conversationId,
    required String senderId,
    required String text,
    required MessageType type,
    required MessageStatus status,
    required DateTime sentAt,
    DateTime? readAt,
    bool isEdited = false,
    String? mediaUrl,
    String? fileName,
    String? mimeType,
    int? fileSizeBytes,
    int? durationSeconds,
  }) : super(
         id: id,
         conversationId: conversationId,
         senderId: senderId,
         text: text,
         type: type,
         status: status,
         sentAt: sentAt,
         readAt: readAt,
         isEdited: isEdited,
         mediaUrl: mediaUrl,
         fileName: fileName,
         mimeType: mimeType,
         fileSizeBytes: fileSizeBytes,
         durationSeconds: durationSeconds,
       );

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final sentAtRaw = json['sent_at']?.toString() ?? '';
    final readAtRaw = json['read_at']?.toString();
    final editedAtRaw = json['edited_at']?.toString();
    final isEditedRaw = json['is_edited'];
    final isEdited =
        isEditedRaw == true ||
        isEditedRaw?.toString().toLowerCase() == 'true' ||
        (editedAtRaw != null && editedAtRaw.isNotEmpty);

    return MessageModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversation_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      type: _messageTypeFromString(json['type']?.toString() ?? 'text'),
      status: _messageStatusFromString(json['status']?.toString() ?? 'sent'),
      sentAt: DateTime.tryParse(sentAtRaw) ?? now,
      readAt: readAtRaw == null ? null : DateTime.tryParse(readAtRaw),
      isEdited: isEdited,
      mediaUrl: _normalizeMediaUrl(json['media_url']),
      fileName: json['file_name']?.toString(),
      mimeType: json['mime_type']?.toString(),
      fileSizeBytes: _toInt(json['file_size_bytes']),
      durationSeconds: _toInt(json['duration_seconds']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'conversation_id': conversationId,
    'sender_id': senderId,
    'text': text,
    'type': type.name,
    'status': status.name,
    'sent_at': sentAt.toIso8601String(),
    'read_at': readAt?.toIso8601String(),
    'is_edited': isEdited,
    'media_url': mediaUrl,
    'file_name': fileName,
    'mime_type': mimeType,
    'file_size_bytes': fileSizeBytes,
    'duration_seconds': durationSeconds,
  };

  MessageModel copyWith({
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
    return MessageModel(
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

  static int? _toInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse('${value ?? ''}');
  }

  static String? _normalizeMediaUrl(dynamic rawValue) {
    final value = rawValue?.toString().trim() ?? '';
    if (value.isEmpty) {
      return null;
    }

    final parsed = Uri.tryParse(value);
    if (parsed == null) {
      return value;
    }

    if (!parsed.hasScheme) {
      final normalizedPath = value.startsWith('/') ? value : '/$value';
      return '${DioClient.currentBaseOrigin}$normalizedPath';
    }

    final host = parsed.host.toLowerCase();
    if (host != '127.0.0.1' && host != 'localhost' && host != '10.0.2.2') {
      return value;
    }

    final origin = Uri.parse(DioClient.currentBaseOrigin);
    return parsed
        .replace(
          scheme: origin.scheme,
          host: origin.host,
          port: origin.hasPort ? origin.port : null,
        )
        .toString();
  }

  static MessageType _messageTypeFromString(String value) {
    switch (value) {
      case 'text':
        return MessageType.text;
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

  static MessageStatus _messageStatusFromString(String value) {
    switch (value) {
      case 'pending':
        return MessageStatus.pending;
      case 'sent':
        return MessageStatus.sent;
      case 'delivered':
        return MessageStatus.delivered;
      case 'read':
        return MessageStatus.read;
      default:
        return MessageStatus.sent;
    }
  }
}
