import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ChatRealtimeEvent {
  final String type;
  final String? conversationId;
  final String? messageId;
  final String? readUptoId;
  final int? unreadTotal;
  final String? userId;
  final bool? isTyping;
  final String? noticeMessage;
  final String? jobId;
  final String? jobTitle;
  final String? interactionId;
  final String? accessStatus;
  final DateTime receivedAt;

  const ChatRealtimeEvent({
    required this.type,
    required this.conversationId,
    required this.messageId,
    required this.readUptoId,
    required this.unreadTotal,
    required this.userId,
    required this.isTyping,
    required this.noticeMessage,
    required this.jobId,
    required this.jobTitle,
    required this.interactionId,
    required this.accessStatus,
    required this.receivedAt,
  });

  factory ChatRealtimeEvent.fromJson(Map<String, dynamic> json) {
    return ChatRealtimeEvent(
      type: (json['type'] ?? 'chat.updated').toString(),
      conversationId: json['conversation_id']?.toString(),
      messageId: json['message_id']?.toString(),
      readUptoId: json['read_upto_id']?.toString(),
      unreadTotal: json['unread_total'] is int
          ? json['unread_total'] as int
          : int.tryParse('${json['unread_total']}'),
      userId: json['user_id']?.toString(),
      isTyping: json['is_typing'] is bool
          ? json['is_typing'] as bool
          : (json['is_typing']?.toString().toLowerCase() == 'true'),
      noticeMessage: json['message']?.toString(),
      jobId: json['job_id']?.toString(),
      jobTitle: json['job_title']?.toString(),
      interactionId: json['interaction_id']?.toString(),
      accessStatus: json['access_status']?.toString(),
      receivedAt: DateTime.now(),
    );
  }
}

class ChatRealtimeService {
  final DioClient _dioClient;

  ChatRealtimeService(this._dioClient);

  late final StreamController<ChatRealtimeEvent> _controller =
      StreamController<ChatRealtimeEvent>.broadcast(
        onListen: _onListen,
        onCancel: _onCancel,
      );

  Stream<ChatRealtimeEvent> get events => _controller.stream;

  int _listeners = 0;
  int _connectToken = 0;
  bool _isConnecting = false;
  Timer? _reconnectTimer;
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _socketSubscription;
  String? _currentUserId;
  String? _lastEventFingerprint;
  DateTime? _lastEventAt;
  int _reconnectAttempt = 0;

  static const Duration _duplicateEventWindow = Duration(milliseconds: 1200);
  static const Duration _socketConnectTimeout = Duration(seconds: 6);

  void setCurrentUserId(String? userId) {
    final normalized = userId?.trim();
    _currentUserId = (normalized == null || normalized.isEmpty)
        ? null
        : normalized;
  }

  void _onListen() {
    _listeners++;
    _ensureConnected();
  }

  void _onCancel() {
    _listeners = (_listeners - 1).clamp(0, 1 << 20);
    if (_listeners == 0) {
      _disconnect();
    }
  }

  void _ensureConnected() {
    if (_isConnecting || _listeners == 0) {
      return;
    }

    _connect(++_connectToken);
  }

  Future<void> _connect(int token) async {
    _isConnecting = true;

    try {
      final authHeader = _dioClient.dio.options.headers['Authorization'];
      if (authHeader is! String || authHeader.isEmpty) {
        return;
      }

      final userId = await _resolveCurrentUserId();
      if (userId == null || _listeners == 0 || token != _connectToken) {
        return;
      }

      _currentUserId = userId;
      _disconnectClientOnly();

      final uri = Uri(
        scheme: ApiConstants.websocketUseTls ? 'wss' : 'ws',
        host: ApiConstants.websocketHost,
        port: ApiConstants.websocketPort,
        path: '/app/${ApiConstants.websocketAppKey}',
        queryParameters: const {
          'protocol': '7',
          'client': 'flutter',
          'version': '1.0',
          'flash': 'false',
        },
      );

      final socket = WebSocketChannel.connect(uri);
      _socket = socket;

      _socketSubscription = socket.stream.listen(
        _onSocketMessage,
        onError: (_) {
          _disconnectClientOnly();
          _scheduleReconnect();
        },
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );

      await socket.ready.timeout(_socketConnectTimeout);
      _reconnectAttempt = 0;
    } catch (_) {
      _disconnectClientOnly();
      _scheduleReconnect();
    } finally {
      _isConnecting = false;
    }
  }

  Future<String?> _resolveCurrentUserId() async {
    if (_currentUserId != null && _currentUserId!.isNotEmpty) {
      return _currentUserId;
    }
    // Avoid duplicate startup /auth/me calls from chat realtime bootstrap.
    // Current user id is set from app auth bootstrap and auth state listener.
    return null;
  }

  Future<void> _onSocketMessage(dynamic raw) async {
    if (raw == null) {
      return;
    }

    Map<String, dynamic>? envelope;
    try {
      envelope = jsonDecode(raw.toString()) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final event = envelope['event']?.toString();
    if (event == null) {
      return;
    }

    final dynamic envelopeData = envelope['data'];

    if (event == 'pusher:connection_established') {
      try {
        await _handleConnectionEstablished(envelopeData);
      } catch (_) {
        // Keep socket listener resilient; reconnect flow is handled separately.
      }
      return;
    }

    if (event == 'chat.updated') {
      final payload = _decodeDynamicJson(envelopeData);
      if (payload is! Map<String, dynamic>) {
        return;
      }

      if (!payload.containsKey('type')) {
        payload['type'] = 'chat.updated';
      }

      final now = DateTime.now();
      final fingerprint = [
        payload['type']?.toString() ?? 'chat.updated',
        payload['conversation_id']?.toString() ?? '',
        payload['message_id']?.toString() ?? '',
        payload['read_upto_id']?.toString() ?? '',
        payload['unread_total']?.toString() ?? '',
        payload['user_id']?.toString() ?? '',
        payload['is_typing']?.toString() ?? '',
      ].join('|');
      final lastFingerprint = _lastEventFingerprint;
      final lastAt = _lastEventAt;
      if (lastFingerprint == fingerprint &&
          lastAt != null &&
          now.difference(lastAt) < _duplicateEventWindow) {
        return;
      }

      _lastEventFingerprint = fingerprint;
      _lastEventAt = now;

      if (_controller.isClosed) {
        return;
      }

      try {
        _controller.add(ChatRealtimeEvent.fromJson(payload));
      } catch (_) {
        // Keep realtime channel non-fatal for UI.
      }
      return;
    }
  }

  Future<void> _handleConnectionEstablished(dynamic data) async {
    final payload = _decodeDynamicJson(data);
    if (payload is! Map<String, dynamic>) {
      return;
    }

    final socketId = payload['socket_id']?.toString();
    final userId = _currentUserId;

    if (socketId == null ||
        socketId.isEmpty ||
        userId == null ||
        userId.isEmpty) {
      return;
    }

    final channelName = 'private-users.$userId';

    dynamic authResponse;
    try {
      final response = await _dioClient.dio.post(
        ApiConstants.broadcastAuthEndpoint,
        data: {'channel_name': channelName, 'socket_id': socketId},
      );
      authResponse = response.data;
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 401 || statusCode == 403) {
        // Do NOT clear _currentUserId here — the access token may be refreshed
        // by AuthRefreshInterceptor momentarily, and we need the userId to
        // resubscribe on reconnect. Schedule a reconnect so the channel
        // re-authenticates once a fresh token is available.
        _disconnectClientOnly();
        _scheduleReconnect();
        return;
      }
      rethrow;
    }

    if (authResponse is! Map<String, dynamic>) {
      return;
    }

    final auth = authResponse['auth']?.toString();
    if (auth == null || auth.isEmpty) {
      return;
    }

    final subscribePayload = <String, dynamic>{
      'event': 'pusher:subscribe',
      'data': {
        'channel': channelName,
        'auth': auth,
        if (authResponse['channel_data'] != null)
          'channel_data': authResponse['channel_data'],
      },
    };

    _socket?.sink.add(jsonEncode(subscribePayload));
  }

  dynamic _decodeDynamicJson(dynamic value) {
    if (value is String) {
      try {
        return jsonDecode(value);
      } catch (_) {
        return null;
      }
    }
    return value;
  }

  void _scheduleReconnect() {
    if (_listeners == 0) {
      return;
    }

    _reconnectAttempt++;
    final delaySeconds = _reconnectAttempt <= 3
        ? 2
        : (_reconnectAttempt <= 8 ? 5 : 10);

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), _ensureConnected);
  }

  void _disconnectClientOnly() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    _socketSubscription?.cancel();
    _socketSubscription = null;
    _socket?.sink.close();
    _socket = null;
  }

  void _disconnect() {
    _connectToken++;
    _isConnecting = false;
    _disconnectClientOnly();
  }

  Future<void> dispose() async {
    _listeners = 0;
    _disconnect();
    await _controller.close();
  }
}
