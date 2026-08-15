import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:locallink/core/errors/failures.dart';
import '../../domain/entities/notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_local_datasource.dart';
import '../datasources/notifications_remote_datasource.dart';
import '../models/notification_model.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  final NotificationsRemoteDataSource remote;
  final NotificationsLocalDataSource local;

  const NotificationsRepositoryImpl({
    required this.remote,
    required this.local,
  });

  @override
  Future<Either<Failure, List<AppNotification>>> getNotifications({
    bool unreadOnly = false,
    int limit = 50,
  }) async {
    try {
      final response = await remote.getNotifications(
        unreadOnly: unreadOnly,
        limit: limit,
      );
      final data = response['data'] as List<dynamic>? ?? [];
      final items = data
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
      return Right(items);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Network error'));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markAsRead(String id) async {
    try {
      await remote.markAsRead(id);
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Network error'));
    }
  }

  @override
  Future<Either<Failure, void>> markAllAsRead() async {
    try {
      await remote.markAllAsRead();
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Network error'));
    }
  }

  @override
  Future<Either<Failure, void>> registerDeviceToken(String token, {String? locale}) async {
    try {
      await remote.registerDeviceToken(token, locale: locale);
      await local.saveToken(token);
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Network error'));
    }
  }

  @override
  Future<Either<Failure, void>> unregisterDeviceToken(String token) async {
    try {
      await remote.unregisterDeviceToken(token);
      await local.clearToken();
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Network error'));
    }
  }

  @override
  Future<void> saveTokenLocally(String token) => local.saveToken(token);

  @override
  Future<String?> getLocalToken() => local.getToken();

  @override
  Future<void> clearLocalToken() => local.clearToken();
}

