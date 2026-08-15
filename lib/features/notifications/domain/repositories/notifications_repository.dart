import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import '../entities/notification.dart';

abstract class NotificationsRepository {
  /// Fetch the latest notifications for the current user.
  /// [unreadOnly] — when true, returns only unread notifications.
  Future<Either<Failure, List<AppNotification>>> getNotifications({
    bool unreadOnly = false,
    int limit = 50,
  });

  /// Mark a single notification as read.
  Future<Either<Failure, void>> markAsRead(String id);

  /// Mark all notifications as read.
  Future<Either<Failure, void>> markAllAsRead();

  /// Register an FCM device token on the backend.
  Future<Either<Failure, void>> registerDeviceToken(String token, {String? locale});

  /// Unregister an FCM device token (on logout / permission revoked).
  Future<Either<Failure, void>> unregisterDeviceToken(String token);

  /// Store the FCM token locally (cache for re-registration after re-login).
  Future<void> saveTokenLocally(String token);

  /// Retrieve the locally cached FCM token.
  Future<String?> getLocalToken();

  /// Remove the locally cached FCM token.
  Future<void> clearLocalToken();
}


