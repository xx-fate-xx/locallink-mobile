import 'package:dio/dio.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';

class ChatPresenceSnapshot {
  final bool isOnline;
  final DateTime? lastSeenAt;
  final bool isTyping;

  const ChatPresenceSnapshot({
    required this.isOnline,
    required this.lastSeenAt,
    required this.isTyping,
  });

  factory ChatPresenceSnapshot.fromJson(Map<String, dynamic> json) {
    return ChatPresenceSnapshot(
      isOnline: json['is_online'] == true,
      lastSeenAt: DateTime.tryParse(json['last_seen_at']?.toString() ?? ''),
      isTyping: json['is_typing'] == true,
    );
  }
}

class ChatPresenceService {
  final DioClient _dioClient;
  Future<void>? _setOnlineInFlight;
  bool? _lastRequestedOnline;
  bool? _pendingDesiredOnline;
  DateTime? _lastSetOnlineAt;
  DateTime? _setOnlineCooldownUntil;

  static const Duration _duplicateOnlineStatusWindow = Duration(seconds: 8);
  static const Duration _transportFailureCooldown = Duration(seconds: 10);

  ChatPresenceService(this._dioClient);

  Future<ChatPresenceSnapshot> fetchPresence(String conversationId) async {
    final path = ApiConstants.chatPresence.replaceFirst('{id}', conversationId);
    final response = await _dioClient.dio.get(
      path,
      options: DioClient.withRequestSource(
        source: 'chat.presence.fetch',
      ),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      return const ChatPresenceSnapshot(
        isOnline: false,
        lastSeenAt: null,
        isTyping: false,
      );
    }

    return ChatPresenceSnapshot.fromJson(data);
  }

  Future<void> setTyping({
    required String conversationId,
    required bool isTyping,
  }) async {
    final path = ApiConstants.chatTyping.replaceFirst('{id}', conversationId);
    await _dioClient.dio.post(
      path,
      data: {'is_typing': isTyping},
      options: DioClient.withRequestSource(
        source: 'chat.presence.typing',
      ),
    );
  }

  Future<void> setOnlineStatus({required bool isOnline}) async {
    final now = DateTime.now();

    if (_setOnlineCooldownUntil != null && now.isBefore(_setOnlineCooldownUntil!)) {
      return;
    }

    if (_setOnlineInFlight != null) {
      // A request is already in flight. Track the most recently desired status
      // so it can be sent immediately after the current request completes.
      // This prevents the opposite status (e.g. "offline") from being silently
      // dropped when an in-flight "online" request is running.
      _pendingDesiredOnline = isOnline;
      return;
    }

    if (_lastRequestedOnline == isOnline &&
        _lastSetOnlineAt != null &&
        now.difference(_lastSetOnlineAt!) < _duplicateOnlineStatusWindow) {
      return;
    }

    final request = _sendOnlineStatus(isOnline);
    _setOnlineInFlight = request;

    try {
      await request;
    } finally {
      _setOnlineInFlight = null;
      // If a different status was requested while we were in flight, send it now.
      final pending = _pendingDesiredOnline;
      _pendingDesiredOnline = null;
      if (pending != null && pending != _lastRequestedOnline) {
        setOnlineStatus(isOnline: pending);
      }
    }
  }

  Future<void> _sendOnlineStatus(bool isOnline) async {
    try {
      await _dioClient.dio.post(
        ApiConstants.chatOnlinePresence,
        data: {'is_online': isOnline},
        options: DioClient.withRequestSource(
          source: 'chat.presence.self',
        ),
      );

      _lastRequestedOnline = isOnline;
      _lastSetOnlineAt = DateTime.now();
      _setOnlineCooldownUntil = null;
    } on DioException catch (error) {
      if (_isTransportFailure(error)) {
        _setOnlineCooldownUntil = DateTime.now().add(_transportFailureCooldown);
      }
      rethrow;
    }
  }

  bool _isTransportFailure(DioException error) {
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return true;
    }

    final message = (error.message ?? '').toLowerCase();
    final raw = (error.error?.toString() ?? '').toLowerCase();

    return message.contains('connection refused') ||
        message.contains('failed host lookup') ||
        raw.contains('connection refused') ||
        raw.contains('failed host lookup') ||
        raw.contains('socketexception');
  }
}
