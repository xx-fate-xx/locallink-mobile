import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show Color;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show VoidCallback, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:locallink/app/settings/app_settings_service.dart';
import 'package:locallink/core/utils/logger.dart';
import '../repositories/notifications_repository_impl.dart';

/// Manages Firebase Cloud Messaging: token acquisition, permission request,
/// local notification display, and token registration with the backend.
///
/// Call [initialize] once during app startup (after Firebase.initializeApp).
/// Call [registerToken] after the user logs in.
/// Call [unregisterToken] on logout.
class FcmService {
  final NotificationsRepositoryImpl _repository;
  final AppSettingsService _settings;

  FcmService(this._repository, this._settings);

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Called when the user taps a push notification (background or terminated).
  void Function(RemoteMessage message)? onNotificationTap;

  /// Called when the user taps a local (in-app) notification.
  void Function()? navigateToNotifications;

  /// Called when a new push arrives in the foreground (after showing OS notification).
  VoidCallback? onForegroundNotification;

  static const _androidChannel = AndroidNotificationChannel(
    'locallink_notifications',
    'LocalLink',
    description: 'LocalLink push notifications',
    importance: Importance.high,
  );

  // ──────────────────────────────────────────────────────────────

  /// Call once at startup (after Firebase.initializeApp).
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      // 1. Android local notification channel
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_androidChannel);

      // 3. Init local notifications
      const initAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initDarwin = DarwinInitializationSettings();
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: initAndroid,
          iOS: initDarwin,
        ),
        onDidReceiveNotificationResponse: (details) {
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final rawData = jsonDecode(payload) as Map<String, dynamic>;
              final data = rawData.map((k, v) => MapEntry(k, v.toString()));
              onNotificationTap?.call(RemoteMessage(data: data));
              return;
            } catch (_) {}
          }
          navigateToNotifications?.call();
        },
      );

      // 4. iOS foreground presentation options
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 5. Foreground message handler
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // 6. Handle tap when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        onNotificationTap?.call(message);
      });

      // 7. Handle tap when app was terminated
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        Future.delayed(const Duration(milliseconds: 500), () {
          onNotificationTap?.call(initialMessage);
        });
      }

      AppLogger.i('✅ FcmService initialized');
    } catch (e, stack) {
      AppLogger.e('❌ FcmService.initialize failed', e, stack);
    }
  }

  // ──────────────────────────────────────────────────────────────

  /// Request permission (iOS) and register the FCM token with the backend.
  /// Call after successful login.
  Future<void> registerToken() async {
    try {
      if (!kIsWeb && Platform.isAndroid) {
        await _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        AppLogger.w('FcmService: push permission denied');
        return;
      }

      final token = await _messaging.getToken();
      if (token == null) {
        AppLogger.w('FcmService: FCM token is null');
        return;
      }

      AppLogger.i('FcmService: registering token ${token.substring(0, 12)}…');
      await _repository.registerDeviceToken(token, locale: _settings.languageCode);

      // Listen for token refresh
      _messaging.onTokenRefresh.listen((newToken) async {
        AppLogger.i('FcmService: token refreshed');
        await _repository.registerDeviceToken(newToken, locale: _settings.languageCode);
      });
    } catch (e, stack) {
      AppLogger.e('❌ FcmService.registerToken failed', e, stack);
    }
  }

  // ──────────────────────────────────────────────────────────────

  /// Unregister the current FCM token from the backend. Call on logout.
  Future<void> unregisterToken() async {
    try {
      final token = await _repository.getLocalToken();
      if (token != null && token.isNotEmpty) {
        await _repository.unregisterDeviceToken(token);
      }
    } catch (e, stack) {
      AppLogger.e('❌ FcmService.unregisterToken failed', e, stack);
    }
  }

  // ──────────────────────────────────────────────────────────────

  void _onForegroundMessage(RemoteMessage message) {
    AppLogger.d('FCM foreground: ${message.messageId}');
    final notification = message.notification;
    if (notification == null) return;

    onForegroundNotification?.call();

    _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          icon: '@drawable/ic_notification',
          color: const Color(0xFF2E6DA4),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }
}
