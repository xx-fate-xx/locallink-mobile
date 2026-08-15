import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'dart:convert';

class ChatNavigationGuard {
  ChatNavigationGuard._();

  static String? _lastConversationId;
  static DateTime? _lastNavigationAt;
  static const Duration _cooldown = Duration(milliseconds: 700);

  static Future<bool> pushChat(
    BuildContext context, {
    required String conversationId,
    required String title,
    Map<String, dynamic>? initialListingAttachment,
    bool isArchived = false,
    bool archivedByMe = false,
    bool isSupportChat = false,
  }) async {
    final encodedTitle = Uri.encodeComponent(title);
    final attachmentRaw = initialListingAttachment == null
        ? null
        : jsonEncode(initialListingAttachment);
    final encodedAttachment = attachmentRaw == null
        ? null
        : Uri.encodeQueryComponent(attachmentRaw);

    final params = StringBuffer('/chat/$conversationId?title=$encodedTitle');
    if (encodedAttachment != null) {
      params.write('&listing_attachment=$encodedAttachment');
    }
    if (isArchived) {
      params.write('&is_archived=true');
    }
    if (archivedByMe) {
      params.write('&archived_by_me=true');
    }
    if (isSupportChat) {
      params.write('&is_support_chat=true');
    }
    final target = params.toString();
    final targetPath = '/chat/$conversationId';
    final currentPath = GoRouterState.of(context).uri.path;

    if (currentPath == targetPath) {
      return false;
    }

    final now = DateTime.now();
    final lastConversationId = _lastConversationId;
    final lastNavigationAt = _lastNavigationAt;
    if (lastConversationId == conversationId &&
        lastNavigationAt != null &&
        now.difference(lastNavigationAt) < _cooldown) {
      return false;
    }

    _lastConversationId = conversationId;
    _lastNavigationAt = now;
    context.push(target);
    return true;
  }
}
