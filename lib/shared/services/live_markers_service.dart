import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/constants/api_constants.dart';

/// Live-position update received from WebSocket.
class LiveMarkerUpdate {
  final String type; // 'job' | 'market' | 'service'
  final int id;
  final double lat;
  final double lng;

  const LiveMarkerUpdate({
    required this.type,
    required this.id,
    required this.lat,
    required this.lng,
  });

  /// Unique key used to look up the marker on the map.
  String get key => '${type}_$id';
}

/// Live-tracking status change received from WebSocket.
class LiveTrackingStatusUpdate {
  final String type; // 'job' | 'market' | 'service'
  final int id;
  final String status; // 'paused' | 'resumed' | 'expired' | 'stopped'

  const LiveTrackingStatusUpdate({
    required this.type,
    required this.id,
    required this.status,
  });

  String get key => '${type}_$id';
}

/// Manages WebSocket subscriptions to live-location channels for all live
/// markers currently visible on the map.
///
/// Usage:
///   final svc = LiveMarkersService();
///   svc.updates.listen((update) { ... });
///   svc.subscribe(type: 'job', id: 42);
///   svc.unsubscribeAll();
///   svc.dispose();
class LiveMarkersService {
  LiveMarkersService();

  // Pusher protocol socket_id placeholder
  static const String _socketId = 'live-markers-client';

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _disposed = false;

  /// Active subscriptions: key → 'type_id'
  final Map<String, bool> _subscribed = {};

  final StreamController<LiveMarkerUpdate> _controller =
      StreamController<LiveMarkerUpdate>.broadcast();

  final StreamController<LiveTrackingStatusUpdate> _statusController =
      StreamController<LiveTrackingStatusUpdate>.broadcast();

  /// Stream of incoming live position updates.
  Stream<LiveMarkerUpdate> get updates => _controller.stream;

  /// Stream of incoming live tracking status changes (paused/resumed/expired/stopped).
  Stream<LiveTrackingStatusUpdate> get statusUpdates => _statusController.stream;

  bool get _connected => _channel != null;

  // ────────────────────────────────────────────────────
  //  Public API
  // ────────────────────────────────────────────────────

  /// Subscribe to live location updates for a specific marker.
  void subscribe({required String type, required int id}) {
    final key = '${type}_$id';
    if (_subscribed.containsKey(key)) return;
    _subscribed[key] = true;
    developer.log('🔌 LiveMarkersService: subscribe $key', name: 'live_tracking');

    _ensureConnected();
    if (_connected) {
      _sendSubscribe(type: type, id: id);
    }
    // Otherwise subscriptions are sent after connect in _onConnected().
  }

  /// Unsubscribe from a specific marker's updates.
  void unsubscribe({required String type, required int id}) {
    final key = '${type}_$id';
    if (!_subscribed.containsKey(key)) return;
    _subscribed.remove(key);
    if (_connected) {
      _sendUnsubscribe(type: type, id: id);
    }
  }

  /// Unsubscribe all channels and close the connection.
  void unsubscribeAll() {
    _subscribed.clear();
    _closeSocket();
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _closeSocket();
    _controller.close();
    _statusController.close();
  }

  // ────────────────────────────────────────────────────
  //  Connection management
  // ────────────────────────────────────────────────────

  void _ensureConnected() {
    if (_connected || _disposed) return;
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    final scheme = ApiConstants.websocketUseTls ? 'wss' : 'ws';
    final host = ApiConstants.websocketHost;
    final port = ApiConstants.websocketPort;
    final appKey = ApiConstants.websocketAppKey;

    final uri = Uri.parse(
      '$scheme://$host:$port/app/$appKey'
      '?protocol=7&client=flutter&version=1.0&flash=false',
    );
    // ignore: avoid_print
    debugPrint('🔌 LiveMarkersService: _connect() uri=$uri subscribed=${_subscribed.keys.toList()}');
    try {
      _channel = WebSocketChannel.connect(uri);
      developer.log('🔌 LiveMarkersService: connecting to $uri', name: 'live_tracking');
      _channelSub = _channel!.stream.listen(
        _onRawMessage,
        onError: (e) {
          developer.log('🔌 LiveMarkersService: WS error $e', name: 'live_tracking');
          _scheduleReconnect();
        },
        onDone: () {
          developer.log('🔌 LiveMarkersService: WS closed, reconnecting', name: 'live_tracking');
          _scheduleReconnect();
        },
      );
      // Ping every 30s to keep connection alive
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _send({'event': 'pusher:ping', 'data': '{}'});
      });
    } catch (e) {
      developer.log('🔌 LiveMarkersService: connect exception $e', name: 'live_tracking');
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _closeSocket(reconnecting: true);
    if (_disposed || _subscribed.isEmpty) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_disposed && _subscribed.isNotEmpty) {
        _connect();
      }
    });
  }

  void _closeSocket({bool reconnecting = false}) {
    _pingTimer?.cancel();
    _pingTimer = null;
    _channelSub?.cancel();
    _channelSub = null;
    _channel?.sink.close();
    _channel = null;
    if (!reconnecting) {
      _reconnectTimer?.cancel();
    }
  }

  // ────────────────────────────────────────────────────
  //  Pusher protocol
  // ────────────────────────────────────────────────────

  void _onRawMessage(dynamic raw) {
    try {
      final msg = json.decode(raw as String) as Map<String, dynamic>;
      final event = msg['event'] as String?;

      if (event == 'pusher:connection_established') {
        // ignore: avoid_print
        debugPrint('🔌 LiveMarkersService: pusher:connection_established received');
        _onConnected();
        return;
      }
      if (event == 'pusher:pong') return;

      // Log all other events for debugging
      // ignore: avoid_print
      debugPrint('🔌 LiveMarkersService: raw event=$event msg=$msg');

      // location.updated from LiveLocationUpdated broadcast
      if (event == 'location.updated') {
        // ignore: avoid_print
        debugPrint('📍 LiveMarkersService: location.updated raw=$msg');
        final dataRaw = msg['data'];
        final data = dataRaw is String
            ? json.decode(dataRaw) as Map<String, dynamic>
            : dataRaw as Map<String, dynamic>;

        final type = data['type'] as String?;
        final id = data['id'];
        final lat = data['lat'];
        final lng = data['lng'];

        if (type != null && id != null && lat != null && lng != null) {
          developer.log('📍 LiveMarkersService: update $type/$id → ($lat,$lng)', name: 'live_tracking');
          final update = LiveMarkerUpdate(
            type: type,
            id: id is int ? id : int.tryParse(id.toString()) ?? 0,
            lat: (lat as num).toDouble(),
            lng: (lng as num).toDouble(),
          );
          if (!_controller.isClosed) {
            _controller.add(update);
          }
        }
      }

      // tracking.status from LiveTrackingStatusChanged broadcast
      if (event == 'tracking.status') {
        final dataRaw = msg['data'];
        final data = dataRaw is String
            ? json.decode(dataRaw) as Map<String, dynamic>
            : dataRaw as Map<String, dynamic>;
        final type = data['type'] as String?;
        final id = data['id'];
        final status = data['status'] as String?;
        if (type != null && id != null && status != null && !_statusController.isClosed) {
          _statusController.add(LiveTrackingStatusUpdate(
            type: type,
            id: id is int ? id : int.tryParse(id.toString()) ?? 0,
            status: status,
          ));
        }
      }
    } catch (_) {
      // Silently swallow malformed messages
    }
  }

  void _onConnected() {
    developer.log('🔌 LiveMarkersService: connected, resubscribing ${_subscribed.keys.toList()}', name: 'live_tracking');
    for (final key in _subscribed.keys) {
      final parts = key.split('_');
      if (parts.length >= 2) {
        final type = parts[0];
        final id = int.tryParse(parts.sublist(1).join('_'));
        if (id != null) {
          _sendSubscribe(type: type, id: id);
        }
      }
    }
  }

  void _sendSubscribe({required String type, required int id}) {
    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': 'live-location.$type.$id',
        'auth': '',
        'channel_data': '',
      },
    });
  }

  void _sendUnsubscribe({required String type, required int id}) {
    _send({
      'event': 'pusher:unsubscribe',
      'data': {'channel': 'live-location.$type.$id'},
    });
  }

  void _send(Map<String, dynamic> payload) {
    try {
      _channel?.sink.add(json.encode(payload));
    } catch (_) {}
  }
}
