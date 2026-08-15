import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import '../repositories/notifications_repository.dart';

class MarkNotificationAsReadUseCase {
  final NotificationsRepository repository;

  const MarkNotificationAsReadUseCase(this.repository);

  Future<Either<Failure, void>> call(String id) => repository.markAsRead(id);
}


