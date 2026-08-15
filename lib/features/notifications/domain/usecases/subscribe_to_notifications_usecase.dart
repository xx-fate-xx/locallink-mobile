import 'package:dartz/dartz.dart';
import 'package:locallink/core/errors/failures.dart';
import '../repositories/notifications_repository.dart';

/// Registers the FCM device token with the backend.
class RegisterDeviceTokenUseCase {
  final NotificationsRepository repository;

  const RegisterDeviceTokenUseCase(this.repository);

  Future<Either<Failure, void>> call(String token) =>
      repository.registerDeviceToken(token);
}

/// Unregisters the FCM device token from the backend.
class UnregisterDeviceTokenUseCase {
  final NotificationsRepository repository;

  const UnregisterDeviceTokenUseCase(this.repository);

  Future<Either<Failure, void>> call(String token) =>
      repository.unregisterDeviceToken(token);
}


