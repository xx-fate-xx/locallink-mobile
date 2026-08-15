import '../../domain/entities/job_interaction.dart';

class JobInteractionModel extends JobInteraction {
  const JobInteractionModel({
    required super.id,
    required super.listingId,
    required super.userId,
    required super.authorName,
    required super.interactionType,
    required super.message,
    super.originalMessage,
    super.originalLanguage,
    required super.expectedPrice,
    super.latitude,
    super.longitude,
    required super.status,
    super.replyMessage,
    super.repliedAt,
    super.replies = const [],
    required super.isMine,
    required super.createdAt,
  });

  factory JobInteractionModel.fromJson(Map<String, dynamic> json) {
    final repliesList = (json['replies'] as List?)
        ?.map((reply) {
          final map = reply as Map<String, dynamic>? ?? const <String, dynamic>{};
          return JobInteractionReply(
            id: _firstNonEmptyString(map, const ['id', 'replyId', 'reply_id']),
            parentReplyId: (() {
              final value = _firstNonEmptyString(
                map,
                const ['parentReplyId', 'parent_reply_id', 'parentId', 'parent_id'],
              );
              return value.isEmpty ? null : value;
            })(),
            message: _firstNonEmptyString(
              map,
              const ['message', 'text', 'body', 'replyMessage', 'reply_message'],
            ),
            originalMessage: (() {
              final v = map['originalMessage'] as String?;
              return (v != null && v.trim().isNotEmpty) ? v : null;
            })(),
            originalLanguage: (() {
              final v = map['originalLanguage'] as String?;
              return (v != null && v.trim().isNotEmpty) ? v : null;
            })(),
            userId: _firstNonEmptyString(
              map,
              const ['userId', 'user_id', 'authorId', 'author_id'],
            ),
            authorName: (() {
              final value = _firstNonEmptyString(
                map,
                const ['authorName', 'author_name', 'userName', 'user_name', 'name'],
              );
              return value.isEmpty ? null : value;
            })(),
            createdAt:
                DateTime.tryParse(
                  _firstNonEmptyString(
                    map,
                    const ['createdAt', 'created_at', 'date', 'timestamp'],
                  ),
                ) ??
                DateTime.now(),
          );
        })
        .where((item) => item.message.trim().isNotEmpty)
        .toList() ?? [];

    final replyMessage = _firstNonEmptyString(
      json,
      const ['replyMessage', 'reply_message', 'lastReplyMessage', 'last_reply_message'],
    );

    final repliedAtRaw = _firstNonEmptyString(
      json,
      const ['repliedAt', 'replied_at', 'lastReplyAt', 'last_reply_at'],
    );

    return JobInteractionModel(
      id: _firstNonEmptyString(json, const ['id', 'interactionId', 'interaction_id']),
      listingId: _firstNonEmptyString(json, const ['listingId', 'listing_id']),
      userId: _firstNonEmptyString(json, const ['userId', 'user_id', 'authorId', 'author_id']),
      authorName: _firstNonEmptyString(
        json,
        const ['authorName', 'author_name', 'userName', 'user_name', 'name'],
      ),
      interactionType: _interactionTypeFromJson(
        _firstNonEmptyString(json, const ['interactionType', 'interaction_type']),
      ),
      message: _firstNonEmptyString(json, const ['message', 'text', 'body']),
      originalMessage: (() {
        final v = json['originalMessage'] as String?;
        return (v != null && v.trim().isNotEmpty) ? v : null;
      })(),
      originalLanguage: (() {
        final v = json['originalLanguage'] as String?;
        return (v != null && v.trim().isNotEmpty) ? v : null;
      })(),
      expectedPrice: _toDoubleOrNull(json['expectedPrice']),
      latitude: _toDoubleOrNull(json['latitude']),
      longitude: _toDoubleOrNull(json['longitude']),
      status: _firstNonEmptyString(json, const ['status', 'state']),
      replyMessage: replyMessage.isEmpty ? null : replyMessage,
      repliedAt: repliedAtRaw.isEmpty ? null : DateTime.tryParse(repliedAtRaw),
      replies: repliesList,
      isMine: json['isMine'] == true,
      createdAt:
          DateTime.tryParse(
            _firstNonEmptyString(json, const ['createdAt', 'created_at', 'date']),
          ) ??
          DateTime.now(),
    );
  }

  static JobInteractionType _interactionTypeFromJson(String value) {
    switch (value) {
      case 'proposal':
        return JobInteractionType.proposal;
      case 'comment':
        return JobInteractionType.comment;
      case 'response':
      default:
        return JobInteractionType.response;
    }
  }

  static double? _toDoubleOrNull(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static String _firstNonEmptyString(
    Map<String, dynamic> source,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = source[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text.toLowerCase() != 'null') {
        return text;
      }
    }
    return '';
  }
}
