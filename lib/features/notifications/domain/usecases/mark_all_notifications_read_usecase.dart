import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import '../repositories/notifications_repository.dart';

/// Marks all notifications as read (bulk "clear unread" action).
class MarkAllNotificationsReadUseCase {
  final NotificationsRepository repository;

  const MarkAllNotificationsReadUseCase(this.repository);

  Future<Either<Failure, void>> call() => repository.markAllAsRead();
}
