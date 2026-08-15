import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/presentation/bloc/conversations/conversations_bloc.dart';
import 'package:locallink/features/chat/presentation/bloc/conversations/conversations_event.dart';
import 'package:locallink/features/chat/presentation/navigation/chat_navigation_guard.dart';

class ConversationItem extends StatefulWidget {
  final Conversation conversation;
  final bool isArchived;

  const ConversationItem({
    Key? key,
    required this.conversation,
    this.isArchived = false,
  }) : super(key: key);

  @override
  State<ConversationItem> createState() => _ConversationItemState();
}

class _ConversationItemState extends State<ConversationItem> {
  bool _isNavigating = false;

  String _previewText(String? raw) {
    final text = (raw ?? '').replaceAll('\r\n', '\n').trim();
    if (!text.startsWith('↪ ')) {
      return text;
    }

    final lines = text.split('\n');
    final header = lines.first.replaceFirst('↪ ', '').trim();
    final body = lines.skip(1).join(' ').trim();
    if (body.isNotEmpty) {
      return body;
    }

    try {
      final decoded = jsonDecode(header);
      if (decoded is Map<String, dynamic>) {
        final author = decoded['a']?.toString().trim() ?? '';
        final quote = decoded['q']?.toString().trim() ?? '';
        if (author.isNotEmpty && quote.isNotEmpty) {
          return '↪ $author: $quote';
        }
        if (quote.isNotEmpty) {
          return quote;
        }
      }
    } catch (_) {}

    final colonIndex = header.indexOf(':');
    if (colonIndex > 0 && colonIndex < header.length - 1) {
      return header.substring(colonIndex + 1).trim();
    }

    return header;
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = widget.conversation.unreadCount > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            if (_isNavigating) return;
            setState(() => _isNavigating = true);
            try {
              final didNavigate = await ChatNavigationGuard.pushChat(
                context,
                conversationId: widget.conversation.id,
                title: widget.conversation.participantName,
                isArchived: widget.isArchived,
                archivedByMe: widget.conversation.archivedByMe,
              );
              if (!context.mounted || !didNavigate) {
                return;
              }
              context.read<ConversationsBloc>().add(LoadConversations());
            } finally {
              if (mounted) {
                setState(() => _isNavigating = false);
              }
            }
          },
          child: Ink(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              gradient: hasUnread
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFFFFF), Color(0xFFF2F7FD)],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFD)],
                    ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasUnread
                    ? const Color(0xFFC4D7EB)
                    : const Color(0xFFDCE5EE),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFFE3EDF7),
                  backgroundImage: widget.conversation.participantAvatar != null
                      ? CachedNetworkImageProvider(ApiConstants.resolveMediaUrl(widget.conversation.participantAvatar!))
                      : null,
                  child: widget.conversation.participantAvatar == null
                      ? Text(
                          widget.conversation.participantName.isNotEmpty
                              ? widget.conversation.participantName.characters.first
                              : '?',
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13.5,
                            color: const Color(0xFF2E6DA4),
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.conversation.participantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 12.75,
                          color: const Color(0xFF1E3552),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _previewText(widget.conversation.lastMessage),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdaptiveFonts.imFellDwPicaLike(
                          fontSize: 15,
                          color: const Color(0xFF60778F),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(widget.conversation.lastMessageAt),
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 13,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (hasUnread)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        constraints: const BoxConstraints(minWidth: 22),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E6DA4),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${widget.conversation.unreadCount}',
                          textAlign: TextAlign.center,
                          style: AdaptiveFonts.spaceMonoLike(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

