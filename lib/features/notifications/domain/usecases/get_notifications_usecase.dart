import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import '../entities/notification.dart';
import '../repositories/notifications_repository.dart';

class GetNotificationsParams {
  final bool unreadOnly;
  final int limit;

  const GetNotificationsParams({this.unreadOnly = false, this.limit = 50});
}

class GetNotificationsUseCase {
  final NotificationsRepository repository;

  const GetNotificationsUseCase(this.repository);

  Future<Either<Failure, List<AppNotification>>> call(
    GetNotificationsParams params,
  ) =>
      repository.getNotifications(
        unreadOnly: params.unreadOnly,
        limit: params.limit,
      );
}


