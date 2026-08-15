import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/storage_keys.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/services/device_id_service.dart';

/// A single message in a guest support conversation.
class GuestMessage {
  final int id;
  final String content;
  final String type;
  final bool isMine;
  final DateTime sentAt;
  final DateTime? readAt;
  final String? mediaUrl;
  final String? fileName;
  final int? durationSeconds;

  const GuestMessage({
    required this.id,
    required this.content,
    required this.type,
    required this.isMine,
    required this.sentAt,
    this.readAt,
    this.mediaUrl,
    this.fileName,
    this.durationSeconds,
  });

  factory GuestMessage.fromJson(Map<String, dynamic> json) {
    final rawMediaUrl = json['media_url'] as String?;
    final rawFileName = json['file_name'] as String?;
    return GuestMessage(
      id: json['id'] as int,
      content: json['content'] as String? ?? '',
      type: json['type'] as String? ?? 'text',
      isMine: json['is_mine'] as bool? ?? false,
      sentAt: DateTime.tryParse(json['sent_at'] as String? ?? '') ?? DateTime.now(),
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'] as String)
          : null,
      mediaUrl: (rawMediaUrl != null && rawMediaUrl.isNotEmpty)
          ? rawMediaUrl
          : null,
      fileName: (rawFileName != null && rawFileName.isNotEmpty)
          ? rawFileName
          : null,
      durationSeconds: json['duration_seconds'] as int?,
    );
  }
}

/// Thrown when the stored guest token is rejected by the server (HTTP 401).
/// Callers should call [GuestSupportService.clearSession] and re-run [startOrResume].
class GuestSessionExpiredException implements Exception {
  const GuestSessionExpiredException();
}

/// Manages a guest (unauthenticated) support chat session.
///
/// Persists guest_token + conversation_id in SharedPreferences so the
/// conversation survives app restarts.  Uses [DeviceIdService] as the
/// stable device identifier.
class GuestSupportService {
  final DioClient _dioClient;
  final SharedPreferences _prefs;
  final DeviceIdService _deviceIdService;

  GuestSupportService(this._dioClient, this._prefs, this._deviceIdService);

  String? get _savedToken => _prefs.getString(StorageKeys.guestSupportToken);
  String? get _savedConversationId =>
      _prefs.getString(StorageKeys.guestSupportConversationId);

  bool get hasSession =>
      _savedToken != null && _savedConversationId != null;

  /// Returns the stored token, or null if no session exists.
  String? get token => _savedToken;

  /// Starts or resumes a guest support session.
  ///
  /// On success returns the list of existing messages; throws on network error.
  /// If the stored token is invalid (401), clears the stale session and
  /// creates a fresh one automatically.
  Future<({String token, String conversationId, List<GuestMessage> messages})>
      startOrResume() async {
    if (hasSession) {
      try {
        final msgs = await fetchMessages();
        return (
          token: _savedToken!,
          conversationId: _savedConversationId!,
          messages: msgs,
        );
      } on GuestSessionExpiredException {
        // Token is stale — clear it and fall through to create a new session.
        await clearSession();
      }
    }

    final deviceId = _deviceIdService.id;
    final response = await _dioClient.dio.post(
      ApiConstants.guestSupportStart,
      data: {'device_id': deviceId},
    );

    final data = response.data as Map<String, dynamic>;
    final guestToken = data['guest_token'] as String;
    final conversationId = data['conversation_id'].toString();
    final rawMessages = data['messages'] as List<dynamic>? ?? [];

    await _prefs.setString(StorageKeys.guestSupportToken, guestToken);
    await _prefs.setString(
      StorageKeys.guestSupportConversationId,
      conversationId,
    );

    final messages = rawMessages
        .whereType<Map<String, dynamic>>()
        .map(GuestMessage.fromJson)
        .toList();

    return (
      token: guestToken,
      conversationId: conversationId,
      messages: messages,
    );
  }

  /// Polls the backend for all messages in the guest conversation.
  ///
  /// Throws [GuestSessionExpiredException] on 401 so callers can clear
  /// the stale session and create a new one.
  Future<List<GuestMessage>> fetchMessages() async {
    final t = _savedToken;
    if (t == null) return [];
    try {
      final response = await _dioClient.dio.get(
        ApiConstants.guestSupportMessages,
        queryParameters: {'token': t},
      );
      final list = response.data as List<dynamic>? ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(GuestMessage.fromJson)
          .toList();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw GuestSessionExpiredException();
      }
      if (kDebugMode) debugPrint('GuestSupportService.fetchMessages error: $e');
      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('GuestSupportService.fetchMessages error: $e');
      return [];
    }
  }

  /// Sends a message as a guest.  Returns the created message or null on error.
  /// Throws [GuestSessionExpiredException] on 401.
  Future<GuestMessage?> sendMessage(String content) async {
    final t = _savedToken;
    if (t == null) return null;
    try {
      final response = await _dioClient.dio.post(
        ApiConstants.guestSupportSend,
        data: {'token': t, 'content': content},
      );
      final data = response.data as Map<String, dynamic>;
      return GuestMessage.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) throw GuestSessionExpiredException();
      if (kDebugMode) debugPrint('GuestSupportService.sendMessage error: $e');
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('GuestSupportService.sendMessage error: $e');
      return null;
    }
  }

  /// Sends a generic file (image, document, video) as a guest.
  Future<GuestMessage?> sendFile(String filePath) async {
    final t = _savedToken;
    if (t == null) return null;
    try {
      final fileName = filePath.split(RegExp(r'[\\/]')).last;
      final formData = FormData.fromMap({
        'token': t,
        'attachment': await MultipartFile.fromFile(
          filePath,
          filename: fileName,
        ),
      });
      final response = await _dioClient.dio.post(
        ApiConstants.guestSupportSend,
        data: formData,
      );
      final data = response.data as Map<String, dynamic>;
      return GuestMessage.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) throw GuestSessionExpiredException();
      if (kDebugMode) debugPrint('GuestSupportService.sendFile error: $e');
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('GuestSupportService.sendFile error: $e');
      return null;
    }
  }

  /// Sends a voice recording as a guest.
  ///
  /// [filePath] is the local path to the recorded audio file.
  /// [durationSeconds] is shown as a label in the conversation.
  Future<GuestMessage?> sendVoice(String filePath, int durationSeconds) async {
    final t = _savedToken;
    if (t == null) return null;
    try {
      final formData = FormData.fromMap({
        'token': t,
        'duration': durationSeconds,
        'voice': await MultipartFile.fromFile(
          filePath,
          filename: 'voice.m4a',
          contentType: DioMediaType('audio', 'mp4'),
        ),
      });
      final response = await _dioClient.dio.post(
        ApiConstants.guestSupportSend,
        data: formData,
      );
      final data = response.data as Map<String, dynamic>;
      return GuestMessage.fromJson(data);
    } catch (e) {
      if (kDebugMode) debugPrint('GuestSupportService.sendVoice error: $e');
      return null;
    }
  }

  /// Clears the local guest session (e.g. when the user registers/logs in).
  Future<void> clearSession() async {
    await _prefs.remove(StorageKeys.guestSupportToken);
    await _prefs.remove(StorageKeys.guestSupportConversationId);
  }
}
