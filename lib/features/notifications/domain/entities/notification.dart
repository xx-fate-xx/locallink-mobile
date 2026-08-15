import 'package:equatable/equatable.dart';

/// In-app notification entity.
///
/// Named [AppNotification] to avoid collision with Flutter's [Notification].
class AppNotification extends Equatable {
  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime? readAt;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.data,
    required this.isRead,
    this.readAt,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, type, title, body, data, isRead, readAt, createdAt];
}

