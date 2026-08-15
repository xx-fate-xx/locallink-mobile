import 'package:hive_flutter/hive_flutter.dart';

import '../models/conversation_model.dart';
import '../models/message_model.dart';

abstract class ChatLocalDataSource {
  Future<List<ConversationModel>> getCachedConversations();
  Future<List<MessageModel>> getCachedMessages(String conversationId);
  Future<void> cacheConversations(List<ConversationModel> conversations);
  Future<void> cacheMessages(String conversationId, List<MessageModel> messages);
  Future<void> cacheMessage(MessageModel message);
  Future<void> clearCache();
}

class ChatLocalDataSourceImpl implements ChatLocalDataSource {
  static const String _conversationsBoxName = 'chat_conversations';
  static const String _messagesBoxName = 'chat_messages';
  static const String _conversationsKey = 'all';
  static const String _conversationKeyPrefix = 'conversation_';

  Future<void>? _initFuture;

  ChatLocalDataSourceImpl();

  Future<void> _ensureInitialized() {
    final existing = _initFuture;
    if (existing != null) {
      return existing;
    }

    final future = _init();
    _initFuture = future;
    return future;
  }

  Future<void> _init() async {
    if (!Hive.isBoxOpen(_conversationsBoxName)) {
      await Hive.openBox(_conversationsBoxName);
    }
    if (!Hive.isBoxOpen(_messagesBoxName)) {
      await Hive.openBox(_messagesBoxName);
    }
  }

  Box get _conversationsBox => Hive.box(_conversationsBoxName);

  Box get _messagesBox => Hive.box(_messagesBoxName);

  String _messagesKey(String conversationId) =>
      '$_conversationKeyPrefix$conversationId';

  List<Map<String, dynamic>> _normalizeJsonList(dynamic raw) {
    if (raw is! List) {
      return const <Map<String, dynamic>>[];
    }

    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  @override
  Future<List<ConversationModel>> getCachedConversations() async {
    await _ensureInitialized();
    final raw = _conversationsBox.get(_conversationsKey);
    final jsonList = _normalizeJsonList(raw);
    return jsonList.map(ConversationModel.fromJson).toList(growable: false);
  }

  @override
  Future<List<MessageModel>> getCachedMessages(String conversationId) async {
    await _ensureInitialized();
    final raw = _messagesBox.get(_messagesKey(conversationId));
    final jsonList = _normalizeJsonList(raw);
    return jsonList.map(MessageModel.fromJson).toList(growable: false);
  }

  @override
  Future<void> cacheConversations(List<ConversationModel> conversations) async {
    await _ensureInitialized();
    final jsonList = conversations.map((item) => item.toJson()).toList();
    await _conversationsBox.put(_conversationsKey, jsonList);
  }

  @override
  Future<void> cacheMessages(String conversationId, List<MessageModel> messages) async {
    await _ensureInitialized();
    final jsonList = messages.map((item) => item.toJson()).toList();
    await _messagesBox.put(_messagesKey(conversationId), jsonList);
  }

  @override
  Future<void> cacheMessage(MessageModel message) async {
    await _ensureInitialized();
    final key = _messagesKey(message.conversationId);
    final raw = _messagesBox.get(key);
    final current = _normalizeJsonList(raw)
        .map(MessageModel.fromJson)
        .where((item) => item.id != message.id)
        .toList(growable: true);

    current.insert(0, message);
    await _messagesBox.put(
      key,
      current.map((item) => item.toJson()).toList(growable: false),
    );
  }

  @override
  Future<void> clearCache() async {
    await _ensureInitialized();
    await _conversationsBox.clear();
    await _messagesBox.clear();
  }
}
