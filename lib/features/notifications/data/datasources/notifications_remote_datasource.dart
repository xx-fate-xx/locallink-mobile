import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';
import '../models/notification_model.dart';

abstract class NotificationsRemoteDataSource {
  Future<Map<String, dynamic>> getNotifications({
    bool unreadOnly = false,
    int limit = 50,
  });

  Future<void> markAsRead(String id);
  Future<void> markAllAsRead();
  Future<void> registerDeviceToken(String token, {String? locale});
  Future<void> unregisterDeviceToken(String token);
}

class NotificationsRemoteDataSourceImpl implements NotificationsRemoteDataSource {
  final DioClient dioClient;

  const NotificationsRemoteDataSourceImpl(this.dioClient);

  @override
  Future<Map<String, dynamic>> getNotifications({
    bool unreadOnly = false,
    int limit = 50,
  }) async {
    final response = await dioClient.dio.get(
      ApiConstants.notifications,
      queryParameters: {
        if (unreadOnly) 'unread_only': '1',
        'limit': limit,
      },
      options: DioClient.withRequestSource(source: 'notifications.list'),
    );
    return response.data as Map<String, dynamic>;
  }

  @override
  Future<void> markAsRead(String id) async {
    final path = ApiConstants.markNotificationAsRead.replaceFirst('{id}', id);
    await dioClient.dio.post(
      path,
      options: DioClient.withRequestSource(source: 'notifications.mark_read'),
    );
  }

  @override
  Future<void> markAllAsRead() async {
    await dioClient.dio.post(
      ApiConstants.markAllAsRead,
      options: DioClient.withRequestSource(source: 'notifications.mark_all_read'),
    );
  }

  @override
  Future<void> registerDeviceToken(String token, {String? locale}) async {
    await dioClient.dio.post(
      ApiConstants.registerDeviceToken,
      data: {
        'fcm_token': token,
        if (locale != null) 'locale': locale,
      },
      options: DioClient.withRequestSource(source: 'notifications.register_device'),
    );
  }

  @override
  Future<void> unregisterDeviceToken(String token) async {
    await dioClient.dio.post(
      ApiConstants.unregisterDeviceToken,
      data: {'fcm_token': token},
      options: DioClient.withRequestSource(source: 'notifications.unregister_device'),
    );
  }
}

