import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:locallink/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:locallink/features/chat/domain/repositories/chat_repository.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';
import 'package:locallink/features/chat/presentation/services/chat_detail_presence.dart';
import 'package:locallink/features/chat/presentation/services/chat_presence_service.dart';
import 'package:locallink/features/chat/presentation/services/chat_realtime_service.dart';
import 'package:locallink/features/chat/presentation/services/chat_unread_sync_bus.dart';
import 'package:locallink/features/jobs/domain/usecases/get_job_deal_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/start_job_deal_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/confirm_job_deal_completion_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/cancel_job_deal_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/open_job_deal_conflict_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/get_job_deal_reviews_usecase.dart';
import 'package:locallink/features/market/domain/usecases/get_market_deal_reviews_usecase.dart';
import 'package:locallink/features/services/domain/usecases/get_service_deal_reviews_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/create_job_deal_review_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/get_job_interactions_usecase.dart';
import 'package:locallink/features/jobs/domain/entities/job_interaction.dart';
import 'package:locallink/features/jobs/domain/usecases/confirm_contractor_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/reject_contractor_usecase.dart';
import 'package:locallink/features/market/domain/usecases/get_product_interactions_usecase.dart';
import 'package:locallink/features/market/domain/usecases/confirm_product_interaction_usecase.dart';
import 'package:locallink/features/market/domain/usecases/reject_product_interaction_usecase.dart';
import 'package:locallink/features/market/domain/usecases/create_market_deal_review_usecase.dart';
import 'package:locallink/features/market/domain/usecases/start_market_deal_usecase.dart';
import 'package:locallink/features/market/domain/usecases/confirm_market_deal_completion_usecase.dart';
import 'package:locallink/features/market/domain/usecases/cancel_market_deal_usecase.dart';
import 'package:locallink/features/market/domain/usecases/open_market_deal_conflict_usecase.dart';
import 'package:locallink/features/services/domain/usecases/get_service_interactions_usecase.dart';
import 'package:locallink/features/services/domain/usecases/accept_service_interaction_usecase.dart';
import 'package:locallink/features/services/domain/usecases/decline_service_interaction_usecase.dart';
import 'package:locallink/features/services/domain/usecases/create_service_deal_review_usecase.dart';
import 'package:locallink/features/services/domain/usecases/start_service_deal_usecase.dart';
import 'package:locallink/features/services/domain/usecases/confirm_service_deal_completion_usecase.dart';
import 'package:locallink/features/services/domain/usecases/cancel_service_deal_usecase.dart';
import 'package:locallink/features/services/domain/usecases/open_service_deal_conflict_usecase.dart';
import 'package:locallink/features/profile/data/local/deal_history_store.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../bloc/chat/chat_bloc.dart';
import '../bloc/chat/chat_event.dart';
import '../bloc/chat/chat_state.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_input.dart';
import 'package:locallink/features/chat/domain/usecases/request_access_for_archived_conversation_usecase.dart';

class ChatPage extends StatelessWidget {
  final String conversationId;
  final String title;
  final String? initialListingAttachmentRaw;
  final bool isArchived;
  final bool archivedByMe;
  final bool isSupportChat;

  const ChatPage({
    Key? key,
    required this.conversationId,
    required this.title,
    this.initialListingAttachmentRaw,
    this.isArchived = false,
    this.archivedByMe = false,
    this.isSupportChat = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is AuthAuthenticated
        ? authState.user.id.toString()
        : null;

    return BlocProvider<ChatBloc>(
      create: (_) =>
          getIt<ChatBloc>()
            ..add(LoadMessages(conversationId, currentUserId: currentUserId)),
      child: _ChatView(
        conversationId: conversationId,
        title: title,
        initialListingAttachmentRaw: initialListingAttachmentRaw,
        isArchived: isArchived,
        archivedByMe: archivedByMe,
        isSupportChat: isSupportChat,
      ),
    );
  }
}

class _ChatView extends StatefulWidget {
  final String conversationId;
  final String title;
  final String? initialListingAttachmentRaw;
  final bool isArchived;
  final bool archivedByMe;
  final bool isSupportChat;

  const _ChatView({
    required this.conversationId,
    required this.title,
    required this.initialListingAttachmentRaw,
    this.isArchived = false,
    this.archivedByMe = false,
    this.isSupportChat = false,
  });

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  static const double _backSwipeVelocityThreshold = 320;

  static String? _activeConversationId;
  final ChatPresenceService _chatPresenceService = getIt<ChatPresenceService>();

  Timer? _pollTimer;
  Timer? _presencePollTimer;
  StreamSubscription<ChatRealtimeEvent>? _realtimeSubscription;
  Message? _replyTo;
  final ScrollController _scrollController = ScrollController();
  String? _lastNewestMessageId;
  int _lastMessageCount = 0;
  bool _showJumpToBottom = false;
  int _pendingNewMessages = 0;
  int _stablePollTicks = 0;
  Duration _pollInterval = const Duration(seconds: 8);
  DateTime? _lastRealtimeEventAt;
  DateTime? _lastMessagesLoadAt;
  DateTime? _suppressRealtimeRefreshUntil;
  Timer? _deferredRefreshTimer;
  String? _lastRealtimeRefreshMessageId;
  DateTime? _lastReadReceiptRefreshAt;
  bool _retriedEmptyInitialLoad = false;
  bool _hasPendingOutgoingReadReceipts = false;
  bool _preserveOlderLoadOffset = false;
  double? _olderLoadAnchorPixels;
  double? _olderLoadAnchorMaxExtent;
  bool _olderLoadTriggeredAtTop = false;
  bool _isScrollingUp = false;
  bool _presenceRequestInFlight = false;
  bool _peerIsOnline = false;
  DateTime? _peerLastSeenAt;
  bool _peerIsTyping = false;
  bool _selfTypingSent = false;
  DateTime? _lastTypingPingAt;
  Timer? _typingStopDebounceTimer;
  Timer? _peerTypingFallbackTimer;
  DateTime? _lastJobNavigationAt;
  int? _lastNavigatedJobId;
  bool _isBackSwipeCandidate = false;
  bool _isDealActionLoading = false;
  // Per-deal review state keyed by '${dealId}:${source}' to support
  // multiple simultaneous deals with independent review composers.
  final Map<String, int> _reviewRatingByDeal = <String, int>{};
  final Map<String, TextEditingController> _reviewControllerByDeal =
      <String, TextEditingController>{};
  final Set<String> _reviewSubmittingByDeal = <String>{};
  final DealHistoryStore _dealHistoryStore = DealHistoryStore();
  final Map<String, bool> _hasReviewByDealId = <String, bool>{};
  final Set<String> _reviewLookupInFlight = <String>{};
  final Map<int, _PendingDealReview> _pendingReviewsByDealId =
      <int, _PendingDealReview>{};
  final Set<int> _pendingReviewPublishInFlight = <int>{};
  // Tracks deals for which review_prompt should be sent once the backend
  // confirmation message arrives (deferred to ensure correct ordering).
  final Set<String> _reviewPromptPendingByDeal = <String>{};

  /// Returns or lazily creates the [TextEditingController] for a deal key.
  TextEditingController _reviewControllerFor(String dealKey) {
    return _reviewControllerByDeal.putIfAbsent(
      dealKey, () => TextEditingController());
  }
  bool _canSendMessages = true;
  bool _canReviewChatAccess = false;
  bool _isReviewingChatAccess = false;
  bool _isDecidingInteractionInMessage = false;
  bool _isReviewingTermsProposal = false;
  final Set<String> _locallyResolvedInteractionIds = <String>{};
  String? _chatAccessStatus;
  String? _chatAccessHint;
  String? _sourceInteractionId;
  String? _participantId;
  _ListingAttachmentDraft? _draftListingAttachment;
  bool _isComposerUploading = false;
  double? _composerUploadProgress;
  String? _composerUploadLabel;

  // Archived-chat state — overrides widget.isArchived after user action
  bool _isUnarchived = false;
  bool _isRequestingAccess = false;
  bool _accessRequested = false;

  static const Duration _messagesRefreshDebounce = Duration(milliseconds: 350);
  static const Duration _pollSuspendAfterRealtime = Duration(seconds: 15);
  static const Duration _pendingReadPollInterval = Duration(seconds: 5);
  static const Duration _pendingReadWindow = Duration(minutes: 2);
  static const Duration _presencePollInterval = Duration(seconds: 3);
  static const Duration _jobNavigationDebounce = Duration(milliseconds: 700);

  _ListingAttachmentDraft? _parseListingAttachmentDraft(String? raw) {
    final source = raw?.trim();
    if (source == null || source.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return _ListingAttachmentDraft.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  void _openJobFromMessage(int jobId) {
    if (!mounted) {
      return;
    }

    final now = DateTime.now();
    final lastAt = _lastJobNavigationAt;
    if (_lastNavigatedJobId == jobId &&
        lastAt != null &&
        now.difference(lastAt) < _jobNavigationDebounce) {
      return;
    }

    final targetPath = RouteNames.getJobDetailsPath(jobId);
    try {
      final currentPath = GoRouterState.of(context).uri.path;
      if (currentPath == targetPath) {
        return;
      }
    } catch (_) {}

    _lastNavigatedJobId = jobId;
    _lastJobNavigationAt = now;
    context.go(targetPath);
  }

  void _openListingFromAttachment(String source, String listingId) {
    final parsedId = int.tryParse(listingId);
    if (parsedId == null || parsedId <= 0) {
      return;
    }

    final normalized = source.trim().toLowerCase();
    switch (normalized) {
      case 'job':
        context.go(RouteNames.getJobDetailsPath(parsedId));
        return;
      case 'product':
        context.go(RouteNames.getProductDetailsPath(parsedId));
        return;
      case 'service':
        context.go(RouteNames.getServiceDetailsPath(parsedId));
        return;
      default:
        return;
    }
  }

  String _detectAttachmentMessageType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.bmp') ||
        lower.endsWith('.heic')) {
      return 'image';
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm')) {
      return 'video';
    }
    if (lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.ogg') ||
        lower.endsWith('.opus')) {
      return 'audio';
    }
    return 'file';
  }

  Future<void> _sendComposerPayload(
    String text,
    List<ChatComposerAttachmentDraft> attachments,
    String? currentUserId,
  ) async {
    if (!_canSendMessages) {
      return;
    }

    _onTypingChanged(false);
    _suppressRealtimeRefreshUntil = DateTime.now().add(
      const Duration(milliseconds: 700),
    );

    final replyAuthorName = _replyTo == null
        ? null
        : ((_replyTo!.senderId == currentUserId) ? AppLocalizations.of(context)!.commonYou : widget.title);
    final quotedText = _replyTo == null
        ? null
        : _normalizeReplyText(_replyTo!.text);
    final replyPrefix = _replyTo == null
        ? ''
        : '↪ ${jsonEncode({'a': replyAuthorName, 'q': quotedText})}\n';
    final listingPrefix = _draftListingAttachment == null
        ? ''
        : '[[listing_card]]${jsonEncode(_draftListingAttachment!.toJson())}\n';

    final normalizedText = text.trim();
    if (normalizedText.isNotEmpty) {
      context.read<ChatBloc>().add(
        SendMessageEvent(
          conversationId: widget.conversationId,
          text: '$listingPrefix$replyPrefix$normalizedText',
          type: 'text',
          senderId: currentUserId,
        ),
      );
    }

    if (attachments.isNotEmpty) {
      final repository = getIt<ChatRepository>();
      if (mounted) {
        setState(() {
          _isComposerUploading = true;
          _composerUploadProgress = 0;
          _composerUploadLabel = AppLocalizations.of(context)!.chatUploadingAttachments;
        });
      }

      for (var i = 0; i < attachments.length; i++) {
        final attachment = attachments[i];
        final type = _detectAttachmentMessageType(attachment.fileName);
        final progressBase = i / attachments.length;
        final progressWeight = 1 / attachments.length;

        final sendResult = await repository.sendMediaMessage(
          conversationId: widget.conversationId,
          filePath: attachment.filePath,
          type: type,
          text: '',
          senderId: currentUserId,
          onSendProgress: (sent, total) {
            if (!mounted) {
              return;
            }
            final localProgress = total <= 0 ? 0.0 : (sent / total);
            final combinedProgress =
                progressBase + (localProgress.clamp(0.0, 1.0) * progressWeight);
            setState(() {
              _composerUploadProgress = combinedProgress.clamp(0.0, 1.0);
              _composerUploadLabel =
                  AppLocalizations.of(context)!.chatUploadProgress(i + 1, attachments.length, attachment.fileName);
            });
          },
        );

        if (sendResult.isLeft()) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  sendResult.fold((f) => f.message, (_) => AppLocalizations.of(context)!.chatUploadFailed),
                ),
              ),
            );
          }
          break;
        }

        // Pre-populate the image cache so CachedNetworkImage displays the
        // image immediately from local disk instead of re-downloading it.
        sendResult.fold((_) {}, (msg) {
          final url = msg.mediaUrl;
          if (msg.type == MessageType.image && url != null && url.isNotEmpty) {
            File(attachment.filePath).readAsBytes().then((bytes) {
              DefaultCacheManager().putFile(
                url,
                bytes,
                fileExtension: attachment.filePath.split('.').last,
                maxAge: const Duration(days: 7),
              );
            }).catchError((_) {});
          }
        });
      }

      if (mounted) {
        setState(() {
          _isComposerUploading = false;
          _composerUploadProgress = null;
          _composerUploadLabel = null;
        });
      }

      if (mounted) {
        context.read<ChatBloc>().add(
          LoadMessages(
            widget.conversationId,
            silent: true,
            currentUserId: currentUserId,
            forceRefresh: true,
          ),
        );
      }
    }

    if (mounted) {
      setState(() {
        _replyTo = null;
        _draftListingAttachment = null;
      });
    }
  }

  Future<void> _sendVoiceMessage(
    String filePath,
    int durationSeconds,
    String? currentUserId,
  ) async {
    final repository = getIt<ChatRepository>();

    if (mounted) {
      setState(() {
        _isComposerUploading = true;
        _composerUploadProgress = 0;
        _composerUploadLabel = AppLocalizations.of(context)!.chatUploadingVoice;
      });
    }

    try {
      final result = await repository.sendMediaMessage(
        conversationId: widget.conversationId,
        filePath: filePath,
        type: 'audio',
        durationSeconds: durationSeconds,
        senderId: currentUserId,
        onSendProgress: (sent, total) {
          if (!mounted) {
            return;
          }
          setState(() {
            _composerUploadProgress = total <= 0
                ? null
                : (sent / total).clamp(0.0, 1.0);
          });
        },
      );

      if (result.isLeft() && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.fold(
                (f) => f.message,
                (_) => AppLocalizations.of(context)!.chatVoiceUploadFailed,
              ),
            ),
          ),
        );
      }

      if (mounted) {
        context.read<ChatBloc>().add(
          LoadMessages(
            widget.conversationId,
            silent: true,
            currentUserId: currentUserId,
            forceRefresh: true,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isComposerUploading = false;
          _composerUploadProgress = null;
          _composerUploadLabel = null;
        });
      }
      // Only delete the local file after a confirmed successful upload.
      // Keep it while the message is pending so retries can re-upload.
      // The repository returns Right(msg) with status==pending on network
      // failure, so we check the remote URL to decide if upload succeeded.
    }
  }

  void _handleBackNavigation() {
    if (context.canPop()) {
      context.pop();
      return;
    }

    context.go(RouteNames.conversations);
  }

  Future<void> _openConversationSearch() async {
    final l10n = AppLocalizations.of(context)!;
    final chatState = context.read<ChatBloc>().state;
    if (chatState is! ChatLoaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.chatMessagesLoading)),
      );
      return;
    }

    final visibleMessages = _cleanupDisplayedMessages(chatState.messages);
    final prepared = visibleMessages
        .map((msg) => _ChatSearchEntry.fromMessage(msg, context))
        .where((entry) => entry.searchableText.isNotEmpty)
        .toList(growable: false)
        .reversed
        .toList(growable: false);

    if (prepared.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.chatNoSearchableMessages)),
      );
      return;
    }

    Timer? debounceTimer;
    var dialogActive = true;

    await showDialog<void>(
      context: context,
      builder: (_) {
        String query = '';

        List<_ChatSearchEntry> buildResults() {
          final normalized = query.trim().toLowerCase();
          if (normalized.isEmpty) {
            return prepared.take(20).toList(growable: false);
          }

          return prepared
              .where(
                (entry) =>
                    entry.searchableText.toLowerCase().contains(normalized),
              )
              .take(40)
              .toList(growable: false);
        }

        return StatefulBuilder(
          builder: (context, setDialogState) {
            final results = buildResults();
            final mediaQuery = MediaQuery.of(context);
            final maxDialogHeight = (mediaQuery.size.height * 0.62).clamp(
              260.0,
              460.0,
            );

            return AlertDialog(
              backgroundColor: const Color(0xFFF7F9FC),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFD8E2ED)),
              ),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 4),
              contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              title: Row(
                children: [
                  const Icon(Icons.search_rounded, color: Color(0xFF2E6DA4)),
                  const SizedBox(width: 8),
                  Text(
                    l10n.chatSearchTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                height: maxDialogHeight,
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    TextField(
                      autofocus: true,
                      onChanged: (value) {
                        debounceTimer?.cancel();

                        if (value.isEmpty) {
                          if (!context.mounted || !dialogActive) {
                            return;
                          }
                          setDialogState(() {
                            query = '';
                          });
                          return;
                        }

                        final nextQuery = value;
                        debounceTimer = Timer(
                          const Duration(milliseconds: 140),
                          () {
                            if (!context.mounted || !dialogActive) {
                              return;
                            }
                            setDialogState(() {
                              query = nextQuery;
                            });
                          },
                        );
                      },
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 16,
                        color: const Color(0xFF1E3552),
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.chatSearchKeywordHint,
                        hintStyle: AdaptiveFonts.imFellDwPicaLike(
                          fontSize: 15,
                          color: const Color(0xFF7388A0),
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(
                          Icons.manage_search_rounded,
                          color: Color(0xFF5E748C),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFD3DEEA),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFD3DEEA),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF2E6DA4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (results.isEmpty)
                      Expanded(
                        child: Center(
                          child: Text(
                            l10n.chatSearchNoMatches,
                            style: AdaptiveFonts.imFellDwPicaLike(
                              fontSize: 16,
                              color: const Color(0xFF5E748C),
                            ),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.separated(
                          itemCount: results.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            color: Color(0xFFE0E8F1),
                          ),
                          itemBuilder: (context, index) {
                            final item = results[index];
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 2,
                              ),
                              leading: Icon(
                                item.isSystem
                                    ? Icons.info_outline_rounded
                                    : Icons.chat_bubble_outline_rounded,
                                size: 19,
                                color: const Color(0xFF5E748C),
                              ),
                              title: Text(
                                item.previewText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AdaptiveFonts.imFellDwPicaLike(
                                  fontSize: 15,
                                  color: const Color(0xFF1E3552),
                                ),
                              ),
                              subtitle: Text(
                                DateFormat('MMM d, HH:mm').format(item.sentAt),
                                style: AdaptiveFonts.spaceMonoLike(
                                  fontSize: 11,
                                  color: const Color(0xFF7A8EA4),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonClose),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      dialogActive = false;
      debounceTimer?.cancel();
    });
  }

  Future<void> _onChatMenuActionSelected(_ChatMenuAction action) async {
    switch (action) {
      case _ChatMenuAction.blockUser:
        await _showBlockUserPlaceholder();
        return;
      case _ChatMenuAction.endChatAccess:
        await _endChatAccess();
        return;
      case _ChatMenuAction.reportUser:
        if (!mounted) return;
        await _showReportUserDialog();
        return;
      case _ChatMenuAction.deleteConversation:
        await _confirmAndDeleteConversation();
        return;
      case _ChatMenuAction.archiveConversation:
        await _archiveConversation();
        return;
    }
  }

  Future<void> _showBlockUserPlaceholder() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final participantId = _participantId;

    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.block_rounded,
      title: l10n.chatBlockUserTitle,
      body: l10n.chatBlockUserMessage,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.chatBlockUserConfirm,
    );

    if (!confirmed || !mounted) return;

    if (participantId == null || participantId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.chatBlockUserFailed)),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final result = await getIt<ChatRepository>().blockUser(participantId);

    if (!mounted) return;

    result.fold(
      (failure) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.chatBlockUserFailed)),
        );
      },
      (_) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.chatBlockUserSuccess)),
        );
        _handleBackNavigation();
      },
    );
  }

  static const _reportReasons = {
    'spam': 'Спам',
    'fraud': 'Мошенничество',
    'inappropriate': 'Неуместный контент',
    'harassment': 'Оскорбления / Харассмент',
    'fake': 'Фейковый аккаунт',
    'other': 'Другое',
  };

  Future<void> _showReportUserDialog() async {
    if (!mounted) return;
    final participantId = _participantId;
    if (participantId == null || participantId.isEmpty) return;

    String selectedReason = 'spam';
    final descController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Пожаловаться на пользователя'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Причина:', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    ..._reportReasons.entries.map(
                      (e) => RadioListTile<String>(
                        title: Text(e.value),
                        value: e.key,
                        groupValue: selectedReason,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (v) => setDialogState(() => selectedReason = v!),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descController,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        hintText: 'Дополнительное описание (необязательно)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.all(10),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Отправить'),
                ),
              ],
            );
          },
        );
      },
    );

    if (submitted != true || !mounted) {
      descController.dispose();
      return;
    }

    try {
      final url = ApiConstants.reportUser.replaceFirst('{id}', participantId);
      await getIt<DioClient>().dio.post(url, data: {
        'reason': selectedReason,
        if (descController.text.trim().isNotEmpty)
          'description': descController.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Жалоба отправлена')),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        final msg = (e.response?.data is Map)
            ? (e.response!.data as Map)['message'] as String? ?? 'Ошибка'
            : 'Ошибка';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } finally {
      descController.dispose();
    }
  }

  Future<void> _endChatAccess() async {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;

    final confirmed = await AppConfirmDialog.show(
      context: context,
      icon: Icons.remove_circle_outline_rounded,
      title: l10n.chatEndAccessTitle,
      body: l10n.chatEndAccessMessage,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.chatEndAccessButton,
    );

    if (!confirmed || !mounted) return;

    await _reviewChatAccess('reject');
  }

  Future<void> _confirmAndDeleteConversation() async {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;

    final shouldDelete = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.delete_sweep_outlined,
      title: l10n.chatDeleteTitle,
      body: l10n.chatDeleteMessage,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.chatDeleteButton,
    );

    if (!shouldDelete || !mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final result = await getIt<ChatRepository>().deleteConversation(
      widget.conversationId,
    );

    if (!mounted) {
      return;
    }

    result.fold(
      (failure) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.chatDeleteFailed(failure.message)),
          ),
        );
      },
      (_) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.chatDeletedSnackbar)),
        );
        _handleBackNavigation();
      },
    );
  }

  Future<void> _archiveConversation() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final result = await getIt<ChatRepository>().archiveConversation(
      widget.conversationId,
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        messenger.showSnackBar(
          SnackBar(content: Text('${l10n.chatArchiveFailed}: ${failure.message}')),
        );
      },
      (_) {
        ChatUnreadSyncBus.request('archive');
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.chatArchiveSuccess)),
        );
        _handleBackNavigation();
      },
    );
  }

  /// Called by the archiver after successfully sending a message —
  /// the backend auto-unarchives so we just flip local state.
  void _onArchiverMessageSent() {
    if (!mounted) return;
    setState(() => _isUnarchived = true);
    ChatUnreadSyncBus.request('archive');
  }

  Future<void> _requestArchivedAccess() async {
    if (_isRequestingAccess || !mounted) return;
    setState(() => _isRequestingAccess = true);
    final result = await getIt<RequestAccessForArchivedConversationUseCase>()(
      RequestAccessForArchivedConversationParams(
        conversationId: widget.conversationId,
      ),
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _isRequestingAccess = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      },
      (_) {
        setState(() {
          _isRequestingAccess = false;
          _accessRequested = true;
        });
      },
    );
  }

  void _handleBackSwipeStart(DragStartDetails details) {
    _isBackSwipeCandidate = details.globalPosition.dx <= 32;
  }

  void _handleBackSwipeEnd(DragEndDetails details) {
    if (!_isBackSwipeCandidate) {
      return;
    }
    _isBackSwipeCandidate = false;

    final velocity = details.primaryVelocity ?? 0;
    if (velocity > _backSwipeVelocityThreshold) {
      _handleBackNavigation();
    }
  }

  void _handleBackSwipeCancel() {
    _isBackSwipeCandidate = false;
  }

  String _normalizeReplyText(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').trim();
    if (!normalized.startsWith('↪ ')) {
      return normalized;
    }

    final lines = normalized.split('\n');
    if (lines.length > 1) {
      final body = lines.skip(1).join('\n').trim();
      if (body.isNotEmpty) {
        return body;
      }
    }

    final firstLine = lines.first.replaceFirst('↪ ', '').trim();
    final colonIndex = firstLine.indexOf(':');
    if (colonIndex > 0 && colonIndex < firstLine.length - 1) {
      final textPart = firstLine.substring(colonIndex + 1).trim();
      if (textPart.isNotEmpty) {
        return textPart;
      }
    }

    return firstLine;
  }

  String _presenceSubtitle() {
    final l10n = AppLocalizations.of(context)!;
    if (_peerIsTyping) {
      return l10n.chatTyping;
    }

    final now = DateTime.now();

    if (_peerIsOnline) {
      return l10n.chatOnline;
    }

    final lastSeen = _peerLastSeenAt;
    if (lastSeen == null) {
      return l10n.chatLastSeenJustNow;
    }

    final diff = now.difference(lastSeen);
    if (diff < const Duration(minutes: 1)) {
      return l10n.chatLastSeenJustNow;
    }
    if (diff < const Duration(hours: 1)) {
      final minutes = diff.inMinutes;
      return l10n.chatLastSeenMinutes(minutes);
    }
    if (diff < const Duration(days: 1)) {
      final hours = diff.inHours;
      return l10n.chatLastSeenHours(hours);
    }
    final days = diff.inDays;
    return l10n.chatLastSeenDays(days);
  }

  int? _tryParseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse('${value ?? ''}');
  }

  double? _tryParseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse('${value ?? ''}');
  }

  /// Normalises a deal-layer source identifier.
  /// Marketplace listing-interaction events emit `source:'product'`; the deal
  /// layer (market_deal_event etc.) uses `'market'`. This bridges that gap so
  /// all downstream code works with the canonical 'market' string.
  static String _normalizeDealSource(String? raw) {
    final s = (raw ?? 'job').trim().toLowerCase();
    return s == 'product' ? 'market' : s;
  }

  /// True if [kind] is one of the unified deal-event message kinds emitted by
  /// the backend (job/market/service deal handlers).
  /// Also accepts 'product_deal_event' for backward-compatibility with
  /// messages stored before source normalisation was introduced.
  bool _isDealEventKind(String kind) =>
      kind == 'job_deal_event' ||
      kind == 'market_deal_event' ||
      kind == 'service_deal_event' ||
      kind == 'product_deal_event'; // backward compat

  /// Extracts source ('job' | 'market' | 'service') from a deal-event kind.
  String? _sourceFromDealEventKind(String kind) {
    switch (kind) {
      case 'job_deal_event':
        return 'job';
      case 'market_deal_event':
      case 'product_deal_event': // backward compat
        return 'market';
      case 'service_deal_event':
        return 'service';
      default:
        return null;
    }
  }

  /// Maps (source, isOwner) to the business role string used by the backend
  /// payload (`actor_role`). Owner = listing author / acceptor.
  ///   - job:     owner=customer,  other=contractor
  ///   - market:  owner=seller,    other=buyer
  ///   - service: owner=provider,  other=client
  String _roleForSource(String source, bool isOwner) {
    switch (source) {
      case 'market':
        return isOwner ? 'seller' : 'buyer';
      case 'service':
        return isOwner ? 'provider' : 'client';
      case 'job':
      default:
        return isOwner ? 'customer' : 'contractor';
    }
  }

  _DealEventMeta? _parseDealEventMeta(Message message) {
    if (message.type != MessageType.system) {
      return null;
    }

    final raw = message.text.trim();
    if (raw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final kind = (decoded['kind']?.toString() ?? '').trim();
      if (!_isDealEventKind(kind)) {
        return null;
      }

      final dealId = _tryParseInt(decoded['deal_id']);
      final action = (decoded['action'] ?? '').toString().trim().toLowerCase();
      if (dealId == null || action.isEmpty) {
        return null;
      }
      final source = _normalizeDealSource(
          (decoded['source'] ?? _sourceFromDealEventKind(kind) ?? '').toString());

      return _DealEventMeta(dealId: dealId, action: action, source: source);
    } catch (_) {
      return null;
    }
  }

  bool _isMessageNewer(Message candidate, Message reference) {
    final candidateId = _parseMessageId(candidate.id);
    final referenceId = _parseMessageId(reference.id);
    if (candidateId != null && referenceId != null) {
      return candidateId > referenceId;
    }
    return candidate.sentAt.isAfter(reference.sentAt);
  }

  bool _hasDealEventAction(List<Message> messages, int dealId, String action) {
    final normalized = action.trim().toLowerCase();
    for (final message in messages) {
      final meta = _parseDealEventMeta(message);
      if (meta == null) {
        continue;
      }
      if (meta.dealId == dealId && meta.action == normalized) {
        return true;
      }
    }
    return false;
  }

  bool _hasCurrentUserReviewPromptMessage(
    List<Message> messages,
    int dealId,
    String source,
    String currentUserId,
  ) {
    for (final message in messages) {
      final meta = _parseDealEventMeta(message);
      if (meta != null &&
          meta.dealId == dealId &&
          meta.source == source &&
          meta.action == 'review_prompt' &&
          message.senderId == currentUserId) {
        return true;
      }
    }
    return false;
  }

  bool _hasCurrentUserReviewLeftMessage(
    List<Message> messages,
    int dealId,
    String source,
    String currentUserId,
  ) {
    for (final message in messages) {
      final meta = _parseDealEventMeta(message);
      if (meta == null) {
        continue;
      }
      if (meta.dealId == dealId &&
          meta.source == source &&
          meta.action == 'review_left' &&
          message.senderId == currentUserId) {
        return true;
      }
    }
    return false;
  }

  List<Message> _cleanupDisplayedMessages(
    List<Message> messages, {
    String? currentUserId,
  }) {
    // Keep the latest review_prompt per (dealId, source, senderId) so each
    // user retains their own prompt even after the counterpart sends theirs.
    // Source is included to avoid cross-table ID collisions (job #1 vs market #1).
    final latestPromptByDealAndSender = <String, Message>{};

    for (final message in messages) {
      final meta = _parseDealEventMeta(message);
      if (meta == null) {
        continue;
      }

      if (meta.action == 'review_prompt') {
        final key = '${meta.dealId}:${meta.source}:${message.senderId}';
        final prev = latestPromptByDealAndSender[key];
        if (prev == null || _isMessageNewer(message, prev)) {
          latestPromptByDealAndSender[key] = message;
        }
      }
    }

    final filtered = <Message>[];
    for (final message in messages) {
      final meta = _parseDealEventMeta(message);
      if (meta == null) {
        filtered.add(message);
        continue;
      }

      if (meta.action == 'review_prompt') {
        // Hide review_prompt messages not sent by the current user —
        // they are personal action items, not shared chat events.
        if (currentUserId != null && message.senderId != currentUserId) {
          continue;
        }
        final key = '${meta.dealId}:${meta.source}:${message.senderId}';
        final latest = latestPromptByDealAndSender[key];
        if (latest != null && latest.id != message.id) {
          continue;
        }
      }

      filtered.add(message);
    }

    return filtered;
  }

  Future<void> _publishPendingReviewIfNeeded(
    _JobDealContext contextData,
    List<Message> messages,
  ) async {
    final dealId = contextData.dealId;
    if (dealId == null || !contextData.isReviewAllowed) {
      return;
    }

    final pending = _pendingReviewsByDealId[dealId];
    if (pending == null) {
      return;
    }

    final currentUserId = _currentUserId();
    if (currentUserId == null) {
      return;
    }

    if (_hasCurrentUserReviewLeftMessage(messages, dealId, _normalizeDealSource(contextData.listingSource ?? 'job'), currentUserId)) {
      if (mounted) {
        setState(() {
          _pendingReviewsByDealId.remove(dealId);
        });
      }
      return;
    }

    if (_pendingReviewPublishInFlight.contains(dealId)) {
      return;
    }

    _pendingReviewPublishInFlight.add(dealId);
    try {
      final source = _normalizeDealSource(contextData.listingSource ?? 'job');
      final listingCardPayload = _buildListingCardPayload(contextData);
      final payload = <String, dynamic>{
        'kind': '${source}_deal_event',
        'source': source,
        'deal_id': dealId,
        if (contextData.jobId != null) 'listing_id': contextData.jobId,
        if (contextData.jobId != null) 'job_id': contextData.jobId, // backwards compat
        'action': 'review_left',
        'actor_role': pending.actorRole,
        'rating': pending.rating,
        'comment': pending.comment,
        if (listingCardPayload != null) 'listing': listingCardPayload,
        'created_at': DateTime.now().toIso8601String(),
      };

      if (!mounted) {
        return;
      }

      context.read<ChatBloc>().add(
        SendMessageEvent(
          conversationId: widget.conversationId,
          text: jsonEncode(payload),
          type: 'system',
          senderId: currentUserId,
        ),
      );

      setState(() {
        _pendingReviewsByDealId.remove(dealId);
      });
    } finally {
      _pendingReviewPublishInFlight.remove(dealId);
    }
  }

  /// Sends a [review_prompt] system message for [contextData] once the
  /// backend's completion/cancellation confirmation message has arrived in
  /// [messages]. This prevents the review prompt from appearing *before* the
  /// system message that triggered it (ordering bug).
  void _sendReviewPromptWhenReady(
    _JobDealContext contextData,
    List<Message> messages,
  ) {
    final dealId = contextData.dealId;
    if (dealId == null) return;

    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final pendingKey = '$dealId:$source';
    if (!_reviewPromptPendingByDeal.contains(pendingKey)) return;

    // Only fire once the deal is actually closed (backend confirmed).
    if (!contextData.isCompleted && !contextData.isCancelled) return;

    // Ensure the backend's own completion/cancellation message is already
    // in the list before we insert the review_prompt after it.
    final backendConfirmed = messages.any((m) {
      if (m.type != MessageType.system) return false;
      try {
        final decoded = jsonDecode(m.text ?? '');
        if (decoded is! Map) return false;
        final mDealId = decoded['deal_id'];
        if (mDealId?.toString() != dealId.toString()) return false;
        final action = decoded['action']?.toString() ?? '';
        return action == 'completed' ||
            action == 'completion_confirmed' ||
            action == 'cancelled';
      } catch (_) {
        return false;
      }
    });

    if (!backendConfirmed) return;

    _reviewPromptPendingByDeal.remove(pendingKey);
    // Dispatch after the current build frame completes — calling
    // chatBloc.add() synchronously inside a BlocBuilder build is not allowed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sendReviewPromptSystemMessages(contextData);
    });
  }

  _JobDealContext? _extractJobDealContext(
    List<Message> messages,
    String? currentUserId,
  ) {
    final orderedMessages = List<Message>.from(messages)
      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

    int? dealId;
    int? jobId;
    double? agreedBudget;
    var isCompleted = false;
    var isCancelled = false;
    var isConflict = false;
    var awaitingSecondSideConfirmation = false;
    var currentUserConfirmedCompletion = false;
    var hasCurrentUserReviewFromMessages = false;
    int? currentUserReviewRating;
    String currentUserReviewComment = '';
    String? currentUserRole;
    String? listingTitle;
    String? listingSource;
    String? listingImageUrl;
    String? offeredPriceLabel;
    String? listingPriceLabel;
    String? counterpartName;
    String? pendingTermsProposalSenderId;
    String? pendingTermsProposalMessageId;

    for (final message in orderedMessages) {
      if (message.type != MessageType.system) {
        continue;
      }

      final raw = message.text.trim();
      if (raw.isEmpty) {
        continue;
      }

      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }

        final kind = (decoded['kind']?.toString() ?? '').trim();
        if (_isDealEventKind(kind)) {
          dealId ??= _tryParseInt(decoded['deal_id']);
          jobId ??= _tryParseInt(decoded['listing_id']) ??
              _tryParseInt(decoded['job_id']);
          final action = (decoded['action'] ?? '')
              .toString()
              .trim()
              .toLowerCase();

          final actorRole = (decoded['actor_role'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          if (actorRole.isNotEmpty &&
              currentUserId != null &&
              message.senderId == currentUserId) {
            currentUserRole = actorRole;
          }

          if (action == 'completion_confirmed') {
            awaitingSecondSideConfirmation = true;
            if (currentUserId != null && message.senderId == currentUserId) {
              currentUserConfirmedCompletion = true;
            }
          }

          if (action == 'completed') {
            isCompleted = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'candidate_cancelled') {
            isCancelled = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'conflict_opened') {
            isConflict = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'review_left' &&
              dealId != null &&
              currentUserId != null &&
              message.senderId == currentUserId) {
            hasCurrentUserReviewFromMessages = true;
            final parsedRating = int.tryParse(
              (decoded['rating'] ?? '').toString(),
            );
            if (parsedRating != null &&
                parsedRating >= 1 &&
                parsedRating <= 5) {
              currentUserReviewRating = parsedRating;
            }
            currentUserReviewComment = (decoded['comment'] ?? '')
                .toString()
                .trim();
          }
          if (action == 'terms_proposed') {
            pendingTermsProposalSenderId = message.senderId;
            pendingTermsProposalMessageId = message.id;
          }
          if (action == 'terms_accepted') {
            final newBudget = _tryParseDouble(decoded['new_budget']);
            if (newBudget != null && newBudget > 0) agreedBudget = newBudget;
            pendingTermsProposalSenderId = null;
            pendingTermsProposalMessageId = null;
          }
          if (action == 'terms_rejected') {
            pendingTermsProposalSenderId = null;
            pendingTermsProposalMessageId = null;
          }
          continue;
        }

        if (kind == 'listing_interaction_event') {
          final action = (decoded['action'] ?? '').toString().trim().toLowerCase();

          // Extract listing details from any listing_interaction_event message
          // (proposals carry the listing card with full details)
          final listingMap = decoded['listing'];
          if (listingMap is Map<String, dynamic>) {
            final lt = (listingMap['title'] ?? '').toString().trim();
            if (lt.isNotEmpty) listingTitle ??= lt;
            final ls = _normalizeDealSource((listingMap['source'] ?? decoded['source'] ?? '').toString());
            if (ls.isNotEmpty) listingSource ??= ls;
            final li = (listingMap['image_url'] ?? '').toString().trim();
            if (li.isNotEmpty) listingImageUrl ??= li;
            final lp = (listingMap['price_label'] ?? '').toString().trim();
            if (lp.isNotEmpty) listingPriceLabel ??= lp;
          }
          if (listingSource == null) {
            final ls = _normalizeDealSource((decoded['source'] ?? '').toString());
            if (ls.isNotEmpty) listingSource = ls;
          }
          final msgOffered = (decoded['offered_price_label'] ?? '').toString().trim();
          if (msgOffered.isNotEmpty) {
            offeredPriceLabel ??= msgOffered;
          }

          if (action == 'interaction_accepted') {
            dealId ??= _tryParseInt(decoded['deal_id']);
            jobId ??= _tryParseInt(decoded['listing_id']);
            // Use offered_price_label as agreedBudget label (already captured above)
            if (currentUserId != null) {
              currentUserRole = message.senderId == currentUserId
                  ? 'customer'
                  : 'contractor';
            }
          } else if (action == 'interaction_rejected' || action == 'auto_rejected_other_selected') {
            isCancelled = true;
          }
          continue;
        }

        if (kind != 'job_hired') {
          continue;
        }

        dealId ??= _tryParseInt(decoded['deal_id']);
        jobId ??=
            _tryParseInt(decoded['job_id']) ??
            _tryParseInt((decoded['job_card'] as Map<String, dynamic>?)?['id']);
        agreedBudget ??=
            _tryParseDouble(decoded['agreed_budget']) ??
            _tryParseDouble(
              (decoded['job_card'] as Map<String, dynamic>?)?['agreed_budget'],
            ) ??
            _tryParseDouble(
              (decoded['job_card'] as Map<String, dynamic>?)?['budget'],
            );

        final jobCard = decoded['job_card'];
        if (jobCard is Map<String, dynamic>) {
          final jt = (jobCard['title'] ?? '').toString().trim();
          if (jt.isNotEmpty) listingTitle ??= jt;
          final imgs = jobCard['images'];
          if (imgs is List && imgs.isNotEmpty) {
            final imgUrl = (imgs.first['url'] ?? '').toString().trim();
            if (imgUrl.isNotEmpty) listingImageUrl ??= imgUrl;
          }
          final on = (jobCard['owner_name'] ?? '').toString().trim();
          if (on.isNotEmpty) counterpartName ??= on;
        }
        listingSource ??= 'job';

        if (currentUserId != null) {
          currentUserRole = message.senderId == currentUserId
              ? 'customer'
              : 'contractor';
        }
      } catch (_) {
        continue;
      }
    }

    final canManage = currentUserId != null && currentUserId.isNotEmpty;
    if (dealId == null && jobId == null) {
      return null;
    }

    final _reviewKey = dealId != null
        ? '$dealId:${_normalizeDealSource(listingSource ?? "job")}'
        : null;
    final hasCurrentUserReview =
        hasCurrentUserReviewFromMessages ||
        (_reviewKey != null && (_hasReviewByDealId[_reviewKey] ?? false));

    return _JobDealContext(
      dealId: dealId,
      jobId: jobId,
      agreedBudget: agreedBudget,
      canManage: canManage,
      isCompleted: isCompleted,
      isCancelled: isCancelled,
      isConflict: isConflict,
      awaitingSecondSideConfirmation: awaitingSecondSideConfirmation,
      currentUserConfirmedCompletion: currentUserConfirmedCompletion,
      currentUserRole: currentUserRole,
      hasCurrentUserReview: hasCurrentUserReview,
      currentUserReviewRating: currentUserReviewRating,
      currentUserReviewComment: currentUserReviewComment,
      listingTitle: listingTitle,
      listingSource: listingSource,
      listingImageUrl: listingImageUrl,
      offeredPriceLabel: offeredPriceLabel,
      listingPriceLabel: listingPriceLabel,
      counterpartName: counterpartName,
      pendingTermsProposalSenderId: pendingTermsProposalSenderId,
      pendingTermsProposalMessageId: pendingTermsProposalMessageId,
    );
  }

  /// Extracts ALL active deal contexts from the conversation messages.
  /// Returns one [_JobDealContext] per unique deal_id found.
  List<_JobDealContext> _extractAllJobDealContexts(
    List<Message> messages,
    String? currentUserId,
  ) {
    final orderedMessages = List<Message>.from(messages)
      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

    // First pass: collect unique deal "anchors".
    // A deal anchor is the creating event for a deal:
    //   - listing_interaction_event with action=interaction_accepted
    //   - job_hired
    //
    // Anchor key = "${source}:${listingId}" for interaction events.
    // This correctly separates product:1, service:1, job:1 even when their
    // numeric deal_id values collide (e.g. MarketDeal#1 and ServiceDeal#1).
    //
    // For job_hired: key = "job_hired:${dealId}".
    //
    // We also store the deal_id per anchor so we can later match
    // job_deal_event state-change messages (which only carry deal_id).

    final anchorKeys = <String>[]; // ordered, no duplicates via set below
    final anchorKeysSet = <String>{};
    final keyToDealId = <String, int?>{};
    final keyToSource = <String, String?>{};
    final keyToListingId = <String, int?>{};

    for (final message in orderedMessages) {
      if (message.type != MessageType.system) continue;
      final raw = message.text.trim();
      if (raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;
        final kind = (decoded['kind']?.toString() ?? '').trim();

        if (kind == 'listing_interaction_event') {
          final action = (decoded['action'] ?? '').toString().trim().toLowerCase();
          if (action == 'interaction_accepted') {
            final source = _normalizeDealSource((decoded['source'] ?? '').toString());
            final listingId = _tryParseInt(decoded['listing_id']);
            final dealId = _tryParseInt(decoded['deal_id']);
            if (source.isNotEmpty) {
              final listingKey = listingId?.toString() ?? message.id;
              final key = '$source:$listingKey';
              if (anchorKeysSet.add(key)) {
                anchorKeys.add(key);
                keyToDealId[key] = dealId;
                keyToSource[key] = source;
                keyToListingId[key] = listingId;
              }
            }
          }
        } else if (kind == 'job_hired') {
          final dealId = _tryParseInt(decoded['deal_id']);
          final jobId = _tryParseInt(decoded['job_id']) ??
              _tryParseInt((decoded['job_card'] as Map<String, dynamic>?)?['id']);
          final numericKey = dealId ?? jobId;
          if (numericKey != null) {
            // Prefer the listing_interaction_event anchor when it already covers
            // this job (avoids showing the same deal twice).
            final listingAnchorKey = jobId != null ? 'job:$jobId' : null;
            if (listingAnchorKey != null && anchorKeysSet.contains(listingAnchorKey)) {
              continue; // already represented; job_hired data merged in _extractContextForAnchor
            }
            final key = 'job_hired:$numericKey';
            if (anchorKeysSet.add(key)) {
              anchorKeys.add(key);
              keyToDealId[key] = dealId;
              keyToSource[key] = 'job';
              keyToListingId[key] = jobId;
            }
          }
        }
      } catch (_) {}
    }

    // Second pass: for each anchor, build its full context.
    return anchorKeys
        .map((key) => _extractContextForAnchor(
              orderedMessages,
              currentUserId,
              anchorDealId: keyToDealId[key],
              anchorSource: keyToSource[key],
              anchorListingId: keyToListingId[key],
            ))
        .where((c) => c != null)
        .cast<_JobDealContext>()
        .toList();
  }

  /// Extracts the deal context for a specific anchor.
  ///
  /// [anchorSource] + [anchorListingId] narrow down which
  /// `listing_interaction_event` messages belong to this deal.
  ///
  /// [anchorDealId] is used to match `job_deal_event` state-change messages
  /// (which only carry `deal_id`, not `source`).
  _JobDealContext? _extractContextForAnchor(
    List<Message> orderedMessages,
    String? currentUserId, {
    int? anchorDealId,
    String? anchorSource,
    int? anchorListingId,
  }) {
    int? dealId = anchorDealId;
    int? jobId;
    double? agreedBudget;
    var isCompleted = false;
    var isCancelled = false;
    var isConflict = false;
    var awaitingSecondSideConfirmation = false;
    var currentUserConfirmedCompletion = false;
    var hasCurrentUserReviewFromMessages = false;
    int? currentUserReviewRating;
    String currentUserReviewComment = '';
    String? currentUserRole;
    String? listingTitle;
    String? listingSource = anchorSource;
    String? listingImageUrl;
    String? offeredPriceLabel;
    String? listingPriceLabel;
    String? counterpartName;
    // Terms proposal tracking: the sender_id of the latest unresolved proposal.
    String? pendingTermsProposalSenderId;
    String? pendingTermsProposalMessageId;

    for (final message in orderedMessages) {
      if (message.type != MessageType.system) continue;
      final raw = message.text.trim();
      if (raw.isEmpty) continue;

      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;

        final kind = (decoded['kind']?.toString() ?? '').trim();

        if (_isDealEventKind(kind)) {
          // State-change messages only carry deal_id; skip if no match.
          // When anchorDealId is null (legacy job deals without deal_id in the
          // interaction_accepted message), try to match by listing_id == anchorListingId.
          final msgDealId = _tryParseInt(decoded['deal_id']);
          final msgListingId = _tryParseInt(decoded['listing_id']) ??
              _tryParseInt(decoded['job_id']);
          final msgSource = _normalizeDealSource((decoded['source'] ?? _sourceFromDealEventKind(kind) ?? '').toString());
          // Source-based disambiguation: when both sides are known, enforce match.
          // This prevents cross-table ID collisions (e.g. market deal #1 vs service deal #1).
          if (msgSource.isNotEmpty && anchorSource != null && msgSource != anchorSource) continue;
          if (anchorDealId == null) {
            // For listing-based anchors: resolve deal_id via listing_id match.
            if (anchorListingId == null || msgListingId != anchorListingId) continue;
            // Capture the deal_id the first time we see it.
            if (msgDealId != null && dealId == null) dealId = msgDealId;
          } else {
            if (msgDealId != anchorDealId) continue;
          }

          jobId ??= msgListingId;
          final action = (decoded['action'] ?? '').toString().trim().toLowerCase();
          final actorRole = (decoded['actor_role'] ?? '').toString().trim().toLowerCase();
          if (actorRole.isNotEmpty && currentUserId != null && message.senderId == currentUserId) {
            currentUserRole = actorRole;
          }
          if (action == 'completion_confirmed') {
            awaitingSecondSideConfirmation = true;
            if (currentUserId != null && message.senderId == currentUserId) {
              currentUserConfirmedCompletion = true;
            }
          }
          if (action == 'completed') {
            isCompleted = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'candidate_cancelled') {
            isCancelled = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'conflict_opened') {
            isConflict = true;
            awaitingSecondSideConfirmation = false;
          }
          if (action == 'review_left' &&
              currentUserId != null &&
              message.senderId == currentUserId) {
            hasCurrentUserReviewFromMessages = true;
            final parsedRating = int.tryParse((decoded['rating'] ?? '').toString());
            if (parsedRating != null && parsedRating >= 1 && parsedRating <= 5) {
              currentUserReviewRating = parsedRating;
            }
            currentUserReviewComment = (decoded['comment'] ?? '').toString().trim();
          }
          // Terms proposal: track whether one is pending and who sent it.
          if (action == 'terms_proposed') {
            pendingTermsProposalSenderId = message.senderId;
            pendingTermsProposalMessageId = message.id;
          }
          if (action == 'terms_accepted') {
            // Update agreed budget to the newly accepted value.
            final newBudget = _tryParseDouble(decoded['new_budget']);
            if (newBudget != null && newBudget > 0) {
              agreedBudget = newBudget;
            }
            pendingTermsProposalSenderId = null;
            pendingTermsProposalMessageId = null;
          }
          if (action == 'terms_rejected') {
            pendingTermsProposalSenderId = null;
            pendingTermsProposalMessageId = null;
          }
          continue;
        }

        if (kind == 'listing_interaction_event') {
          // Match by source + listing_id to avoid cross-type collisions.
          // Normalize 'product' → 'market' so stored interaction events with
          // source='product' are matched against the normalised anchorSource.
          final msgSource = _normalizeDealSource((decoded['source'] ?? '').toString());
          final msgListingId = _tryParseInt(decoded['listing_id']);
          final sourceMatches = anchorSource == null || msgSource == anchorSource;
          final listingMatches = anchorListingId == null || msgListingId == anchorListingId;
          if (!sourceMatches || !listingMatches) continue;

          final action = (decoded['action'] ?? '').toString().trim().toLowerCase();

          final listingMap = decoded['listing'];
          if (listingMap is Map<String, dynamic>) {
            final lt = (listingMap['title'] ?? '').toString().trim();
            if (lt.isNotEmpty) listingTitle ??= lt;
            final ls = _normalizeDealSource((listingMap['source'] ?? decoded['source'] ?? '').toString());
            if (ls.isNotEmpty) listingSource ??= ls;
            final li = (listingMap['image_url'] ?? '').toString().trim();
            if (li.isNotEmpty) listingImageUrl ??= li;
            final lp = (listingMap['price_label'] ?? '').toString().trim();
            if (lp.isNotEmpty) listingPriceLabel ??= lp;
          }
          if (listingSource == null) {
            final ls = _normalizeDealSource((decoded['source'] ?? '').toString());
            if (ls.isNotEmpty) listingSource = ls;
          }
          final msgOffered = (decoded['offered_price_label'] ?? '').toString().trim();
          if (msgOffered.isNotEmpty) offeredPriceLabel ??= msgOffered;

          if (action == 'interaction_accepted') {
            dealId ??= _tryParseInt(decoded['deal_id']);
            jobId ??= msgListingId;
            if (currentUserId != null) {
              // Sender of interaction_accepted is the listing owner (acceptor).
              final isOwner = message.senderId == currentUserId;
              final effectiveSource = (anchorSource ?? msgSource).toLowerCase();
              currentUserRole = _roleForSource(effectiveSource, isOwner);
            }
          } else if (action == 'interaction_rejected' ||
              action == 'auto_rejected_other_selected') {
            isCancelled = true;
          }
          continue;
        }

        if (kind == 'job_hired') {
          // For job_hired-anchored contexts, require deal_id match.
          // For listing_interaction_event-anchored job contexts (where anchorDealId
          // may be null for legacy messages), match by job_id == anchorListingId.
          final msgDealId = _tryParseInt(decoded['deal_id']);
          final msgJobId = _tryParseInt(decoded['job_id']) ??
              _tryParseInt((decoded['job_card'] as Map<String, dynamic>?)?['id']);
          final isJobHiredAnchor = anchorDealId != null && msgDealId == anchorDealId;
          final isListingAnchorForJob = anchorSource == 'job' &&
              anchorListingId != null &&
              msgJobId == anchorListingId;
          if (!isJobHiredAnchor && !isListingAnchorForJob) continue;

          // Capture deal_id if still unknown (legacy interaction_accepted messages).
          if (msgDealId != null) dealId ??= msgDealId;
          jobId ??= msgJobId;
          agreedBudget ??= _tryParseDouble(decoded['agreed_budget']) ??
              _tryParseDouble((decoded['job_card'] as Map<String, dynamic>?)?['agreed_budget']) ??
              _tryParseDouble((decoded['job_card'] as Map<String, dynamic>?)?['budget']);

          final jobCard = decoded['job_card'];
          if (jobCard is Map<String, dynamic>) {
            final jt = (jobCard['title'] ?? '').toString().trim();
            if (jt.isNotEmpty) listingTitle ??= jt;
            final imgs = jobCard['images'];
            if (imgs is List && imgs.isNotEmpty) {
              final imgUrl = (imgs.first['url'] ?? '').toString().trim();
              if (imgUrl.isNotEmpty) listingImageUrl ??= imgUrl;
            }
            final on = (jobCard['owner_name'] ?? '').toString().trim();
            if (on.isNotEmpty) counterpartName ??= on;
          }
          listingSource ??= 'job';
          if (currentUserId != null) {
            currentUserRole = message.senderId == currentUserId ? 'customer' : 'contractor';
          }
          continue;
        }
      } catch (_) {
        continue;
      }
    }

    final canManage = currentUserId != null && currentUserId.isNotEmpty;
    // Need at least a deal_id OR a listingId to be meaningful.
    if (dealId == null && anchorListingId == null) return null;

    final _reviewKey2 = dealId != null
        ? '$dealId:${_normalizeDealSource(listingSource ?? "job")}'
        : null;
    final hasCurrentUserReview = hasCurrentUserReviewFromMessages ||
        (_reviewKey2 != null && (_hasReviewByDealId[_reviewKey2] ?? false));

    return _JobDealContext(
      dealId: dealId,
      jobId: jobId ?? anchorListingId,
      agreedBudget: agreedBudget,
      canManage: canManage,
      isCompleted: isCompleted,
      isCancelled: isCancelled,
      isConflict: isConflict,
      awaitingSecondSideConfirmation: awaitingSecondSideConfirmation,
      currentUserConfirmedCompletion: currentUserConfirmedCompletion,
      currentUserRole: currentUserRole,
      hasCurrentUserReview: hasCurrentUserReview,
      currentUserReviewRating: currentUserReviewRating,
      currentUserReviewComment: currentUserReviewComment,
      listingTitle: listingTitle,
      listingSource: listingSource,
      listingImageUrl: listingImageUrl,
      offeredPriceLabel: offeredPriceLabel,
      listingPriceLabel: listingPriceLabel,
      counterpartName: counterpartName,
      pendingTermsProposalSenderId: pendingTermsProposalSenderId,
      pendingTermsProposalMessageId: pendingTermsProposalMessageId,
    );
  }

  Future<void> _sendDealTermsMessage({
    required _JobDealContext contextData,
    required double newBudget,
    String? comment,
    String? actorRole,
  }) async {
    final normalizedComment = (comment ?? '').trim();
    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final listingCardPayload = _buildListingCardPayload(contextData);
    final payload = <String, dynamic>{
      'kind': '${source}_deal_event',
      'source': source,
      if (contextData.dealId != null) 'deal_id': contextData.dealId,
      if (contextData.jobId != null) 'listing_id': contextData.jobId,
      if (contextData.jobId != null) 'job_id': contextData.jobId, // backwards compat
      'action': 'terms_proposed',
      if (actorRole != null && actorRole.isNotEmpty) 'actor_role': actorRole,
      'new_budget': newBudget,
      'comment': normalizedComment,
      if (listingCardPayload != null) 'listing': listingCardPayload,
      'created_at': DateTime.now().toIso8601String(),
    };

    if (!mounted) {
      return;
    }

    final chatBloc = context.read<ChatBloc>();
    chatBloc.add(
      SendMessageEvent(
        conversationId: widget.conversationId,
        text: jsonEncode(payload),
        type: 'system',
        senderId: _currentUserId(),
      ),
    );
  }

  /// Builds a listing card map from [contextData] to embed in system messages.
  /// Returns null when there is no meaningful listing info available.
  Map<String, dynamic>? _buildListingCardPayload(_JobDealContext contextData) {
    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final listingId = contextData.jobId?.toString() ?? '';
    final title = contextData.listingTitle ?? '';
    final imageUrl = contextData.listingImageUrl;
    final priceLabel = contextData.offeredPriceLabel ?? contextData.listingPriceLabel;

    if (listingId.isEmpty && title.isEmpty && imageUrl == null) {
      return null;
    }

    return <String, dynamic>{
      'source': source,
      'listing_id': listingId,
      if (title.isNotEmpty) 'title': title,
      if (imageUrl != null && imageUrl.isNotEmpty) 'image_url': imageUrl,
      if (priceLabel != null && priceLabel.isNotEmpty) 'price_label': priceLabel,
    };
  }

  Future<void> _reviewTermsProposalFromMessage({
    required String action,
    required double newBudget,
    required int dealId,
    String? source,
    int? listingId,
  }) async {
    if (_isReviewingTermsProposal) return;
    if (!mounted) return;

    setState(() {
      _isReviewingTermsProposal = true;
    });

    try {
      final chatBloc = context.read<ChatBloc>();
      final actorRole = dealId > 0
          ? await _resolveActorRoleByDeal(dealId, source: source)
          : null;
      final normalizedSource = _normalizeDealSource(source ?? 'job');
      final payload = <String, dynamic>{
        'kind': '${normalizedSource}_deal_event',
        'source': normalizedSource,
        if (dealId > 0) 'deal_id': dealId,
        if (listingId != null) 'listing_id': listingId,
        if (listingId != null) 'job_id': listingId, // backwards compat
        'action': action == 'accept' ? 'terms_accepted' : 'terms_rejected',
        if (actorRole != null) 'actor_role': actorRole,
        'new_budget': newBudget,
        'created_at': DateTime.now().toIso8601String(),
      };

      if (!mounted) return;
      chatBloc.add(
        SendMessageEvent(
          conversationId: widget.conversationId,
          text: jsonEncode(payload),
          type: 'system',
          senderId: _currentUserId(),
        ),
      );

      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'accept'
                ? l10n.chatDealTermsAcceptedSnackbar
                : l10n.chatDealTermsRejectedSnackbar,
          ),
        ),
      );
    } catch (_) {
      // ignore errors silently
    } finally {
      if (mounted) {
        setState(() {
          _isReviewingTermsProposal = false;
        });
      }
    }
  }

  String? _currentUserId() {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) {
      return auth.user.id.toString();
    }
    return null;
  }

  /// Resolves the business role of the current user for a deal identified by
  /// (dealId, source).
  ///
  /// For `job` deals — fetches the JobDeal from API and compares user IDs
  /// (preserves existing behaviour).
  ///
  /// For `market` and `service` deals — derives the role from the currently
  /// extracted chat contexts (no API usecase exists yet, but the extractor
  /// already computes `currentUserRole` correctly per source). This keeps the
  /// caller side honest and avoids inventing extra HTTP calls.
  Future<String?> _resolveActorRoleByDeal(int dealId, {String? source}) async {
    final currentUserId = _currentUserId();
    if (currentUserId == null) {
      return null;
    }

    final normalizedSource = _normalizeDealSource(source ?? 'job');

    if (normalizedSource == 'job') {
      try {
        final deal = await getIt<GetJobDealUseCase>()(
          dealId.toString(),
        ).then((r) => r.fold((f) => throw f, (v) => v));
        if (deal.customerUserId == currentUserId) return 'customer';
        if (deal.contractorUserId == currentUserId) return 'contractor';
        return null;
      } catch (_) {
        return _resolveActorRoleFromExtractedContexts(dealId, normalizedSource);
      }
    }

    return _resolveActorRoleFromExtractedContexts(dealId, normalizedSource);
  }

  /// Re-extracts deal contexts from the latest ChatBloc state and returns the
  /// `currentUserRole` for a matching (dealId, source) context.
  String? _resolveActorRoleFromExtractedContexts(int dealId, String source) {
    final blocState = context.read<ChatBloc>().state;
    if (blocState is! ChatLoaded) return null;
    final contexts = _extractAllJobDealContexts(
      blocState.messages,
      _currentUserId(),
    );
    for (final ctx in contexts) {
      if (ctx.dealId == dealId &&
          _normalizeDealSource(ctx.listingSource ?? 'job') == _normalizeDealSource(source)) {
        return ctx.currentUserRole;
      }
    }
    return null;
  }

  Future<String?> _askOptionalComment({
    required String title,
    required String hint,
  }) async {
    var draft = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            maxLines: 3,
            decoration: InputDecoration(hintText: hint),
            onChanged: (value) => draft = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(AppLocalizations.of(dialogContext)!.commonSkip),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(draft.trim()),
              child: Text(AppLocalizations.of(dialogContext)!.commonConfirm),
            ),
          ],
        );
      },
    );
    return result;
  }

  Future<String?> _askTextReason({
    required String title,
    required String hint,
  }) async {
    final controller = TextEditingController();
    // errorText must live OUTSIDE the StatefulBuilder's builder so it
    // survives rebuilds triggered by setState.
    String? errorText;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (sbContext, setState) {
            return AlertDialog(
              title: Text(title),
              content: TextField(
                controller: controller,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: hint,
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setState(() => errorText = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(AppLocalizations.of(dialogContext)!.commonCancel),
                ),
                FilledButton(
                  onPressed: () {
                    final reason = controller.text.trim();
                    if (reason.isEmpty) {
                      setState(() => errorText =
                          AppLocalizations.of(dialogContext)!.chatDealCancelReasonHint);
                      return;
                    }
                    Navigator.of(dialogContext).pop(reason);
                  },
                  child: Text(AppLocalizations.of(dialogContext)!.commonConfirm),
                ),
              ],
            );
          },
        );
      },
    );

    return result;
  }

  // --- Source-aware deal action dispatchers --------------------------------
  // Routes deal lifecycle actions to the correct usecase based on the deal
  // source (job/market/service). Keeps UI handlers (`_onCompleteOrder`,
  // `_onCancelCandidate`, `_onConflict`) generic across all 3 deal types.

  Future<String?> _fetchDealStatus(String source, String dealId) async {
    if (source == 'job') {
      try {
        final deal = await getIt<GetJobDealUseCase>()(dealId)
            .then((r) => r.fold((f) => throw f, (v) => v));
        return deal.status.toLowerCase();
      } catch (_) {
        return null;
      }
    }
    // For market/service we don't currently have a generic 'get deal' usecase
    // exposed in the chat layer; we rely on the start usecase being effectively
    // idempotent at the user-action layer (we swallow "already started" errors).
    return null;
  }

  Future<void> _dispatchStartDeal(String source, String dealId) async {
    try {
      switch (source) {
        case 'market':
          await getIt<StartMarketDealUseCase>()(dealId)
              .then((r) => r.fold((f) => throw f, (_) {}));
          break;
        case 'service':
          await getIt<StartServiceDealUseCase>()(dealId)
              .then((r) => r.fold((f) => throw f, (_) {}));
          break;
        case 'job':
        default:
          await getIt<StartJobDealUseCase>()(dealId)
              .then((r) => r.fold((f) => throw f, (_) {}));
          break;
      }
    } catch (_) {
      // Swallow: starting an already-started deal is not an error from the
      // user's perspective when they click "complete". The subsequent confirm
      // call will surface real failures.
    }
  }

  Future<void> _dispatchConfirmCompletion(
    String source,
    String dealId,
    String comment,
  ) async {
    switch (source) {
      case 'market':
        await getIt<ConfirmMarketDealCompletionUseCase>()(dealId)
            .then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'service':
        await getIt<ConfirmServiceDealCompletionUseCase>()(dealId)
            .then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'job':
      default:
        await getIt<ConfirmJobDealCompletionUseCase>()(
          ConfirmJobDealCompletionParams(dealId: dealId, comment: comment),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
    }
  }

  Future<void> _dispatchCancelDeal(
    String source,
    String dealId,
    String reason,
  ) async {
    switch (source) {
      case 'market':
        await getIt<CancelMarketDealUseCase>()(
          CancelMarketDealParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'service':
        await getIt<CancelServiceDealUseCase>()(
          CancelServiceDealParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'job':
      default:
        await getIt<CancelJobDealUseCase>()(
          CancelJobDealParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
    }
  }

  Future<void> _dispatchOpenConflict(
    String source,
    String dealId,
    String reason,
  ) async {
    switch (source) {
      case 'market':
        await getIt<OpenMarketDealConflictUseCase>()(
          OpenMarketDealConflictParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'service':
        await getIt<OpenServiceDealConflictUseCase>()(
          OpenServiceDealConflictParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
      case 'job':
      default:
        await getIt<OpenJobDealConflictUseCase>()(
          OpenJobDealConflictParams(dealId: dealId, reason: reason),
        ).then((r) => r.fold((f) => throw f, (_) {}));
        break;
    }
  }

  Future<void> _onCompleteOrder(_JobDealContext contextData) async {
    if (contextData.dealId == null || _isDealActionLoading) {
      return;
    }

    setState(() {
      _isDealActionLoading = true;
    });

    try {
      final dealId = contextData.dealId!.toString();
      final source = _normalizeDealSource(contextData.listingSource ?? 'job');
      final comment = await _askOptionalComment(
        title: AppLocalizations.of(context)!.chatDealCompleteTitle,
        hint: AppLocalizations.of(context)!.chatDealCompleteCommentHint,
      );
      if (!mounted) return;

      final status = await _fetchDealStatus(source, dealId);
      if (status == null || status == 'created') {
        await _dispatchStartDeal(source, dealId);
      }

      await _dispatchConfirmCompletion(source, dealId, (comment ?? '').trim());

      // Treat all deal types the same way: the review prompt is deferred until
      // the backend delivers the 'completed' system message (both sides must
      // have confirmed). This matches market/service behaviour for jobs too.
      await _persistDealHistory(
        contextData,
        status: 'one_side_confirmed',
      );

      // Defer review_prompt until the backend's 'completed' message arrives
      // in chat (next poll cycle), so messages appear in the correct order.
      _reviewPromptPendingByDeal.add('${contextData.dealId}:$source');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatDealCompletedSnackbar)),
      );
    } on DioException catch (error) {
      final payload = error.response?.data;
      String? serverMessage;
      if (payload is Map) {
        serverMessage = payload['message']?.toString();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            serverMessage == null || serverMessage.isEmpty
                ? AppLocalizations.of(context)!.chatDealCompleteFailed
                : serverMessage,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatDealCompleteFailedDetail(error.toString()))),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isDealActionLoading = false;
      });
    }
  }

  Future<void> _onEditTerms(_JobDealContext contextData) async {
    final formKey = GlobalKey<FormState>();
    final budgetController = TextEditingController(
      text: contextData.agreedBudget == null
          ? ''
          : contextData.agreedBudget!.toStringAsFixed(
              contextData.agreedBudget! % 1 == 0 ? 0 : 2,
            ),
    );
    final commentController = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(sheetContext)!.chatEditTerms,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: budgetController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(hintText: AppLocalizations.of(sheetContext)!.chatNewPrice),
                    validator: (value) {
                      final raw = (value ?? '').trim();
                      if (raw.isEmpty) {
                        return AppLocalizations.of(sheetContext)!.chatEnterPrice;
                      }
                      final parsed = double.tryParse(raw.replaceAll(',', '.'));
                      if (parsed == null || parsed <= 0) {
                        return AppLocalizations.of(sheetContext)!.chatInvalidPrice;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commentController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(sheetContext)!.chatCommentOptional,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) {
                          return;
                        }
                        final parsed = double.tryParse(
                          budgetController.text.trim().replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed <= 0) {
                          return;
                        }

                        final commentText = commentController.text.trim();

                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }

                        if (!mounted) {
                          return;
                        }

                        String? actorRole;
                        if (contextData.dealId != null) {
                          try {
                            actorRole = await _resolveActorRoleByDeal(
                              contextData.dealId!,
                              source: contextData.listingSource,
                            );
                          } catch (_) {}
                        }

                        if (!mounted) {
                          return;
                        }

                        await _sendDealTermsMessage(
                          contextData: contextData,
                          newBudget: parsed,
                          comment: commentText,
                          actorRole: actorRole,
                        );
                      },
                      child: Text(AppLocalizations.of(sheetContext)!.commonSend),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    // Dispose controllers after the sheet animation fully completes to avoid
    // "TextEditingController used after dispose" when the closing animation
    // still holds a listener to the controller.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      budgetController.dispose();
      commentController.dispose();
    });
  }

  Future<void> _onCancelCandidate(_JobDealContext contextData) async {
    if (contextData.dealId == null || _isDealActionLoading) {
      return;
    }

    final reason = await _askTextReason(
      title: AppLocalizations.of(context)!.chatDealCancelCandidateTitle,
      hint: AppLocalizations.of(context)!.chatDealCancelReasonHint,
    );
    if (reason == null || reason.isEmpty) {
      return;
    }

    setState(() {
      _isDealActionLoading = true;
    });

    try {
      final source = _normalizeDealSource(contextData.listingSource ?? 'job');
      await _dispatchCancelDeal(
        source,
        contextData.dealId!.toString(),
        reason,
      );

      await _persistDealHistory(contextData, status: 'cancelled');

      // Defer review_prompt until the backend's cancellation message arrives.
      _reviewPromptPendingByDeal.add('${contextData.dealId}:$source');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatDealCandidateCancelledSnackbar)),
      );
    } catch (error) {
      if (!mounted) return;
      String message;
      if (error is DioException) {
        final data = error.response?.data;
        message = (data is Map ? data['message']?.toString() : null) ??
            AppLocalizations.of(context)!.chatDealCancelFailed(error.toString());
      } else {
        message = AppLocalizations.of(context)!.chatDealCancelFailed(error.toString());
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isDealActionLoading = false;
      });
    }
  }

  Future<void> _onConflict(_JobDealContext contextData) async {
    if (contextData.dealId == null || _isDealActionLoading) {
      return;
    }

    final reason = await _askTextReason(
      title: AppLocalizations.of(context)!.chatDealConflictTitle,
      hint: AppLocalizations.of(context)!.chatDealConflictReasonHint,
    );
    if (reason == null || reason.isEmpty) {
      return;
    }

    setState(() {
      _isDealActionLoading = true;
    });

    try {
      final source = _normalizeDealSource(contextData.listingSource ?? 'job');
      await _dispatchOpenConflict(
        source,
        contextData.dealId!.toString(),
        reason,
      );

      await _persistDealHistory(contextData, status: 'conflict');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.chatDealConflictOpenedSnackbar)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatDealConflictFailed(error.toString()))),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isDealActionLoading = false;
      });
    }
  }

  Future<void> _ensureReviewLookupLoaded(_JobDealContext contextData) async {
    final dealId = contextData.dealId;
    if (dealId == null) return;

    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final reviewKey = '$dealId:$source';

    if (_hasReviewByDealId.containsKey(reviewKey)) return;
    if (_reviewLookupInFlight.contains(reviewKey)) return;

    // Per-source review lookup. Server endpoint
    // GET /deals/{dealType}/{dealId}/reviews is symmetric across all
    // deal types; we just dispatch to the matching client usecase to
    // keep repository boundaries clean.
    Future<List<Map<String, dynamic>>> Function(String) lookup;
    switch (source) {
      case 'market':
        lookup = (id) => getIt<GetMarketDealReviewsUseCase>()(id)
            .then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
        break;
      case 'service':
        lookup = (id) => getIt<GetServiceDealReviewsUseCase>()(id)
            .then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
        break;
      case 'job':
        lookup = (id) => getIt<GetJobDealReviewsUseCase>()(id)
            .then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
        break;
      default:
        // Other deal types fall back to the local 'review_left' marker only.
        _hasReviewByDealId[reviewKey] = false;
        return;
    }

    _reviewLookupInFlight.add(reviewKey);
    try {
      final currentUserId = _currentUserId();
      if (currentUserId == null) return;

      final reviews = await lookup(dealId.toString());

      final hasReview = reviews.any(
        (review) => (review['authorUserId'] ?? '').toString() == currentUserId,
      );

      if (!mounted) return;

      setState(() {
        _hasReviewByDealId[reviewKey] = hasReview;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasReviewByDealId[reviewKey] = false;
      });
    } finally {
      _reviewLookupInFlight.remove(reviewKey);
    }
  }

  Future<void> _persistDealHistory(
    _JobDealContext contextData, {
    required String status,
    int? rating,
    String? reviewComment,
  }) async {
    final dealId = contextData.dealId;
    if (dealId == null) {
      return;
    }

    await _dealHistoryStore.upsertEntry(
      DealHistoryEntry(
        dealType: 'job',
        dealId: dealId,
        jobId: contextData.jobId,
        status: status,
        currentUserRole: contextData.currentUserRole,
        rating: rating,
        reviewComment: (reviewComment ?? '').trim(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _sendReviewPromptSystemMessages(
    _JobDealContext contextData,
  ) async {
    if (contextData.dealId == null) {
      return;
    }

    final chatState = context.read<ChatBloc>().state;
    if (chatState is ChatLoaded) {
      final dealId = contextData.dealId!;
      final dealSource = _normalizeDealSource(contextData.listingSource ?? 'job');
      final currentUid = _currentUserId();
      // Guard is per-user AND per-source: each participant sends their own
      // review_prompt. Source disambiguates cross-table ID collisions.
      if (currentUid != null) {
        if (_hasCurrentUserReviewPromptMessage(chatState.messages, dealId, dealSource, currentUid) ||
            _hasCurrentUserReviewLeftMessage(chatState.messages, dealId, dealSource, currentUid)) {
          return;
        }
      } else {
        // Unknown user – fall back to the old global guard to be safe.
        if (_hasDealEventAction(chatState.messages, dealId, 'review_prompt') ||
            _hasDealEventAction(chatState.messages, dealId, 'review_left')) {
          return;
        }
      }
    }

    final chatBloc = context.read<ChatBloc>();
    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final listingCardPayload = _buildListingCardPayload(contextData);
    final payload = <String, dynamic>{
      'kind': '${source}_deal_event',
      'source': source,
      'deal_id': contextData.dealId,
      if (contextData.jobId != null) 'listing_id': contextData.jobId,
      if (contextData.jobId != null) 'job_id': contextData.jobId, // backwards compat
      'action': 'review_prompt',
      if (contextData.currentUserRole != null)
        'actor_role': contextData.currentUserRole,
      if (listingCardPayload != null) 'listing': listingCardPayload,
      'created_at': DateTime.now().toIso8601String(),
    };

    chatBloc.add(
      SendMessageEvent(
        conversationId: widget.conversationId,
        text: jsonEncode(payload),
        type: 'system',
        senderId: _currentUserId(),
      ),
    );
  }

  Future<void> _submitDealReview(_JobDealContext contextData) async {
    final dealId = contextData.dealId;
    if (dealId == null) {
      return;
    }
    final source = _normalizeDealSource(contextData.listingSource ?? 'job');
    final dealKey = '$dealId:$source';

    if (_reviewSubmittingByDeal.contains(dealKey)) {
      return;
    }

    final selectedRating = _reviewRatingByDeal[dealKey] ?? 0;
    if (selectedRating < 1 || selectedRating > 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatSelectRating)),
      );
      return;
    }

    final reviewComment = _reviewControllerFor(dealKey).text.trim();

    setState(() {
      _reviewSubmittingByDeal.add(dealKey);
    });

    try {
      switch (source) {
        case 'market':
          await getIt<CreateMarketDealReviewUseCase>()(
            CreateMarketDealReviewParams(
              dealId: dealId.toString(),
              rating: selectedRating,
              body: reviewComment,
            ),
          ).then((r) => r.fold((f) => throw f, (_) {}));
          break;
        case 'service':
          await getIt<CreateServiceDealReviewUseCase>()(
            CreateServiceDealReviewParams(
              dealId: dealId.toString(),
              rating: selectedRating,
              body: reviewComment,
            ),
          ).then((r) => r.fold((f) => throw f, (_) {}));
          break;
        case 'job':
        default:
          await getIt<CreateJobDealReviewUseCase>()(
            CreateJobDealReviewParams(
              dealId: dealId.toString(),
              rating: selectedRating,
              body: reviewComment,
            ),
          ).then((r) => r.fold((f) => throw f, (_) {}));
          break;
      }

      if (!mounted) {
        return;
      }

      final actorRole = contextData.currentUserRole ?? 'participant';
      final listingCardPayload = _buildListingCardPayload(contextData);

      if (contextData.isReviewAllowed) {
        final payload = <String, dynamic>{
          'kind': '${source}_deal_event',
          'source': source,
          'deal_id': dealId,
          if (contextData.jobId != null) 'listing_id': contextData.jobId,
          if (contextData.jobId != null) 'job_id': contextData.jobId, // backwards compat
          'action': 'review_left',
          'actor_role': actorRole,
          'rating': selectedRating,
          'comment': reviewComment,
          if (listingCardPayload != null) 'listing': listingCardPayload,
          'created_at': DateTime.now().toIso8601String(),
        };

        context.read<ChatBloc>().add(
          SendMessageEvent(
            conversationId: widget.conversationId,
            text: jsonEncode(payload),
            type: 'system',
            senderId: _currentUserId(),
          ),
        );
      } else {
        _pendingReviewsByDealId[dealId] = _PendingDealReview(
          rating: selectedRating,
          comment: reviewComment,
          actorRole: actorRole,
        );
      }

      await _persistDealHistory(
        contextData,
        status: contextData.isCompleted ? 'completed' : 'cancelled',
        rating: selectedRating,
        reviewComment: reviewComment,
      );

      final reviewKey = '$dealId:$source';
      setState(() {
        _hasReviewByDealId[reviewKey] = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            contextData.isReviewAllowed
                ? AppLocalizations.of(context)!.chatReviewSubmitted
                : AppLocalizations.of(context)!.chatReviewSavedPending,
          ),
        ),
      );
    } on DioException catch (error) {
      final data = error.response?.data;
      String? serverMessage;
      if (data is Map) {
        serverMessage = data['message']?.toString();
      }

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            serverMessage == null || serverMessage.isEmpty
                ? AppLocalizations.of(context)!.chatDealCompleteFailed
                : serverMessage,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatReviewFailed(error.toString()))),
      );
    } finally {
      if (!mounted) {
        return;
      }
      setState(() {
        _reviewSubmittingByDeal.remove(dealKey);
      });
    }
  }

  Widget _buildFrozenBanner() {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFFFF3CD),
        border: Border(
          top: BorderSide(color: Color(0xFFFFD966)),
          bottom: BorderSide(color: Color(0xFFFFD966)),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: Color(0xFF856404), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.chatFrozenBannerTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF856404),
                  ),
                ),
                Text(
                  l10n.chatFrozenBannerSubtitle,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF856404)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDealsBanner(List<_JobDealContext> deals) {
    final l10n = AppLocalizations.of(context)!;
    final title = deals.length == 1
        ? l10n.chatActiveDealsSection
        : l10n.chatActiveDealsSectionWithCount(deals.length);
    return Material(
      color: const Color(0xFFEAF3FF),
      child: InkWell(
        onTap: () => _showActiveDealModal(deals),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0xFFB8D4F0)),
              bottom: BorderSide(color: Color(0xFFB8D4F0)),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.handshake_outlined, color: Color(0xFF1E3552), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E3552),
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF1E3552), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingProposalBanner(_PendingProposalInfo info) {
    final l10n = AppLocalizations.of(context)!;
    final IconData sourceIcon;
    switch (info.listingSource) {
      case 'product':
        sourceIcon = Icons.shopping_bag_outlined;
        break;
      case 'service':
        sourceIcon = Icons.build_outlined;
        break;
      default:
        sourceIcon = Icons.work_outline_rounded;
    }
    final title = info.listingTitle;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFFFF8E7),
        border: Border(
          top: BorderSide(color: Color(0xFFE0C97A)),
          bottom: BorderSide(color: Color(0xFFE0C97A)),
        ),
      ),
      child: Row(
        children: [
          Icon(sourceIcon, color: const Color(0xFFCC7800), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.chatPendingProposalBannerTitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7A5200),
                  ),
                ),
                if (title != null && title.isNotEmpty)
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF9A6600),
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.hourglass_top_rounded, color: Color(0xFFCC7800), size: 16),
        ],
      ),
    );
  }

  void _showActiveDealModal(List<_JobDealContext> deals) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final l10n = AppLocalizations.of(context)!;
        final initialSize = deals.length == 1 ? 0.6 : 0.85;
        return DraggableScrollableSheet(
          initialChildSize: initialSize,
          minChildSize: 0.35,
          maxChildSize: 0.93,
          expand: false,
          builder: (ctx, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF7F9FC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: Column(
                children: [
                  // Handle + title header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFCDD9E5),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          deals.length == 1
                              ? l10n.chatActiveDealsSection
                              : l10n.chatActiveDealsSectionWithCount(deals.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E3552),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  // Deal cards list
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                      itemCount: deals.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (ctx, index) {
                        void dismissModal() {
                          if (Navigator.canPop(ctx)) Navigator.pop(ctx);
                        }
                        return _buildDealModalCard(deals[index], onClose: dismissModal);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDealModalCard(_JobDealContext contextData, {VoidCallback? onClose}) {
    final l10n = AppLocalizations.of(context)!;
    final hasImage = contextData.listingImageUrl != null &&
        contextData.listingImageUrl!.isNotEmpty;

    // Build action tiles scoped to THIS deal
    final actionTiles = <Widget>[];
    if (contextData.canComplete) {
      actionTiles.add(
        _buildDealActionTile(
          label: contextData.currentUserConfirmedCompletion
              ? l10n.chatWaitingOtherSideLabel
              : l10n.chatCompleteOrderLabel,
          icon: Icons.task_alt_rounded,
          accent: const Color(0xFF2E7D62),
          onTap: contextData.currentUserConfirmedCompletion
              ? () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.chatAlreadyConfirmedCompletion)),
                  )
              : () {
                  onClose?.call();
                  _runDealAction(contextData, () => _onCompleteOrder(contextData));
                },
        ),
      );
    }
    if (contextData.canEditTerms) {
      actionTiles.add(
        _buildDealActionTile(
          label: l10n.chatDealEditTermsTitle,
          icon: Icons.edit_note_rounded,
          accent: const Color(0xFF355E9A),
          onTap: () {
            onClose?.call();
            _runDealAction(contextData, () => _onEditTerms(contextData));
          },
        ),
      );
    }
    if (contextData.canCancel) {
      actionTiles.add(
        _buildDealActionTile(
          label: l10n.chatDealCancelCandidateTitle,
          icon: Icons.cancel_outlined,
          accent: const Color(0xFF6B7280),
          onTap: () {
            onClose?.call();
            // Defer until the bottom sheet close animation completes;
            // showDialog called on a closing route gets dismissed immediately.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _runDealAction(contextData, () => _onCancelCandidate(contextData));
            });
          },
        ),
      );
    }
    if (contextData.canOpenConflict) {
      actionTiles.add(
        _buildDealActionTile(
          label: l10n.chatLabelConflict,
          icon: Icons.report_problem_outlined,
          accent: const Color(0xFFB6453A),
          onTap: () {
            onClose?.call();
            _runDealAction(contextData, () => _onConflict(contextData));
          },
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD6E0EA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A1E3552),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Listing info row
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      contextData.listingImageUrl!,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _buildListingIconPlaceholder(contextData.listingSource),
                    ),
                  )
                else
                  _buildListingIconPlaceholder(contextData.listingSource),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (contextData.listingTitle != null)
                        Text(
                          contextData.listingTitle!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E3552),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (contextData.counterpartName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          contextData.counterpartName!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ],
                      if (contextData.offeredPriceLabel != null ||
                          contextData.agreedBudget != null ||
                          contextData.listingPriceLabel != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          contextData.offeredPriceLabel ?? () {
                            if (contextData.agreedBudget != null) {
                              final b = contextData.agreedBudget!;
                              return b % 1 == 0
                                  ? b.toStringAsFixed(0)
                                  : b.toStringAsFixed(2);
                            }
                            return contextData.listingPriceLabel!;
                          }(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF2E7D62),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Action buttons (active deals) or status row (closed deals)
          if (actionTiles.isNotEmpty) ...[
            Container(height: 1, color: const Color(0xFFE8EEF5)),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 3.45,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                children: actionTiles,
              ),
            ),
          ] else if (contextData.isClosed) ...[
            Container(height: 1, color: const Color(0xFFE8EEF5)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    contextData.isConflict
                        ? Icons.gavel_rounded
                        : contextData.isCompleted
                            ? Icons.check_circle_outline_rounded
                            : Icons.cancel_outlined,
                    size: 16,
                    color: contextData.isConflict
                        ? const Color(0xFF856404)
                        : contextData.isCompleted
                            ? const Color(0xFF2E7D62)
                            : const Color(0xFF6B7280),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    contextData.isConflict
                        ? l10n.chatLabelConflict
                        : contextData.isCompleted
                            ? l10n.chatCompleteOrderLabel
                            : l10n.chatDealCancelCandidateTitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: contextData.isConflict
                          ? const Color(0xFF856404)
                          : contextData.isCompleted
                              ? const Color(0xFF2E7D62)
                              : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildListingIconPlaceholder(String? source) {
    final IconData icon;
    final Color color;
    switch (source) {
      case 'product':
        icon = Icons.shopping_bag_outlined;
        color = const Color(0xFF355E9A);
        break;
      case 'service':
        icon = Icons.build_outlined;
        color = const Color(0xFF2E7D62);
        break;
      default:
        icon = Icons.work_outline_rounded;
        color = const Color(0xFF5E748C);
    }
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color, size: 28),
    );
  }

  Widget _buildDealActionsRow(_JobDealContext contextData) {
    final tiles = <Widget>[];

    if (contextData.canComplete) {
      tiles.add(
        _buildDealActionTile(
          label: contextData.currentUserConfirmedCompletion
              ? AppLocalizations.of(context)!.chatWaitingOtherSideLabel
              : AppLocalizations.of(context)!.chatCompleteOrderLabel,
          icon: Icons.task_alt_rounded,
          accent: const Color(0xFF2E7D62),
          onTap: contextData.currentUserConfirmedCompletion
              ? () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(context)!.chatAlreadyConfirmedCompletion,
                      ),
                    ),
                  );
                }
              : () => _runDealAction(
                  contextData,
                  () => _onCompleteOrder(contextData),
                ),
        ),
      );
    }

    if (contextData.canEditTerms) {
      tiles.add(
        _buildDealActionTile(
          label: AppLocalizations.of(context)!.chatDealEditTermsTitle,
          icon: Icons.edit_note_rounded,
          accent: const Color(0xFF355E9A),
          onTap: () =>
              _runDealAction(contextData, () => _onEditTerms(contextData)),
        ),
      );
    }

    if (contextData.canCancel) {
      tiles.add(
        _buildDealActionTile(
          label: AppLocalizations.of(context)!.chatDealCancelCandidateTitle,
          icon: Icons.cancel_outlined,
          accent: const Color(0xFF6B7280),
          onTap: () => _runDealAction(
            contextData,
            () => _onCancelCandidate(contextData),
          ),
        ),
      );
    }

    if (contextData.canOpenConflict) {
      tiles.add(
        _buildDealActionTile(
          label: AppLocalizations.of(context)!.chatLabelConflict,
          icon: Icons.report_problem_outlined,
          accent: const Color(0xFFB6453A),
          onTap: () =>
              _runDealAction(contextData, () => _onConflict(contextData)),
        ),
      );
    }

    if (tiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        border: const Border(
          top: BorderSide(color: Color(0xFFD6E0EA)),
          bottom: BorderSide(color: Color(0xFFD6E0EA)),
        ),
      ),
      child: Column(
        children: [
          if (tiles.isNotEmpty)
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 3.45,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: tiles,
            ),
        ],
      ),
    );
  }

  bool _isReviewPromptEventMessage(Message message) {
    if (message.type != MessageType.system) {
      return false;
    }

    final raw = message.text.trim();
    if (raw.isEmpty) {
      return false;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return false;
      }

      return _isDealEventKind((decoded['kind']?.toString() ?? '').trim()) &&
          (decoded['action']?.toString() ?? '').trim().toLowerCase() ==
              'review_prompt';
    } catch (_) {
      return false;
    }
  }

  Widget _buildDealActionTile({
    required String label,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFFEAF0F6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD0DCE8)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x106D86A0),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(icon, size: 14, color: accent),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdaptiveFonts.imFellDwPicaLike(
                      color: const Color(0xFF1E3552),
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: const Color(0xFF5E748C),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _runDealAction(
    _JobDealContext contextData,
    Future<void> Function() action,
  ) {
    if (!mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);

    if (_isDealActionLoading) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.chatWaitingPreviousAction),
        ),
      );
      return;
    }

    if (contextData.dealId == null) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.chatDealNotAttached,
          ),
        ),
      );
      return;
    }

    action();
  }

  Future<void> _refreshPresence() async {
    if (_presenceRequestInFlight) {
      return;
    }

    _presenceRequestInFlight = true;
    try {
      final snapshot = await _chatPresenceService.fetchPresence(
        widget.conversationId,
      );

      if (!mounted) {
        return;
      }

      final hasPresenceChanges =
          _peerIsOnline != snapshot.isOnline ||
          _peerLastSeenAt != snapshot.lastSeenAt;

      if (hasPresenceChanges) {
        setState(() {
          _peerIsOnline = snapshot.isOnline;
          _peerLastSeenAt = snapshot.lastSeenAt;
        });
      } else {
        setState(() {});
      }

      _setPeerTyping(snapshot.isTyping);
    } catch (_) {
    } finally {
      _presenceRequestInFlight = false;
    }
  }

  void _startPresencePolling() {
    _presencePollTimer?.cancel();
    _presencePollTimer = Timer.periodic(_presencePollInterval, (_) {
      if (!mounted) {
        return;
      }
      _refreshPresence();
    });
  }

  void _setPeerTyping(bool value) {
    if (value) {
      _peerTypingFallbackTimer?.cancel();
      _peerTypingFallbackTimer = Timer(const Duration(seconds: 9), () {
        if (!mounted) {
          return;
        }
        if (_peerIsTyping) {
          setState(() {
            _peerIsTyping = false;
          });
        }
      });
    } else {
      _peerTypingFallbackTimer?.cancel();
    }

    if (_peerIsTyping == value) {
      return;
    }

    setState(() {
      _peerIsTyping = value;
    });
  }

  Future<void> _pushTyping(bool isTyping) async {
    try {
      await _chatPresenceService.setTyping(
        conversationId: widget.conversationId,
        isTyping: isTyping,
      );
    } catch (_) {}
  }

  void _onTypingChanged(bool hasText) {
    if (!hasText) {
      _typingStopDebounceTimer?.cancel();
      if (_selfTypingSent) {
        _selfTypingSent = false;
        _lastTypingPingAt = null;
        _pushTyping(false);
      }
      return;
    }

    _typingStopDebounceTimer?.cancel();
    _typingStopDebounceTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) {
        return;
      }
      _onTypingChanged(false);
    });

    final now = DateTime.now();
    final shouldPing =
        !_selfTypingSent ||
        _lastTypingPingAt == null ||
        now.difference(_lastTypingPingAt!) >= const Duration(seconds: 4);

    if (!shouldPing) {
      return;
    }

    _selfTypingSent = true;
    _lastTypingPingAt = now;
    _pushTyping(true);
  }

  String _titleInitials() {
    final parts = widget.title
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.characters.take(1).toString().toUpperCase();
    }
    final first = parts[0].characters.take(1).toString();
    final second = parts[1].characters.take(1).toString();
    return '$first$second'.toUpperCase();
  }

  int? _parseMessageId(String? id) {
    if (id == null || id.isEmpty) return null;
    return int.tryParse(id);
  }

  bool _isRealtimeMessageNewer(String messageId) {
    final incoming = _parseMessageId(messageId);
    final current = _parseMessageId(_lastNewestMessageId);
    if (incoming == null || current == null) {
      return true;
    }
    return incoming > current;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) {
      return AppLocalizations.of(context)!.chatToday;
    }

    if (target == today.subtract(const Duration(days: 1))) {
      return AppLocalizations.of(context)!.chatYesterday;
    }

    if (date.year != now.year) {
      return DateFormat('d MMMM yyyy', 'en').format(date);
    }

    return DateFormat('d MMMM', 'en').format(date);
  }

  List<_ChatSection> _buildTimeline(List<Message> messages) {
    final ordered = List<Message>.from(messages)
      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

    final timeline = <_ChatSection>[];

    _ChatSection? currentSection;

    for (var i = 0; i < ordered.length; i++) {
      final current = ordered[i];
      final prev = i > 0 ? ordered[i - 1] : null;
      final next = i < ordered.length - 1 ? ordered[i + 1] : null;

      final shouldInsertDate =
          prev == null || !_isSameDay(prev.sentAt, current.sentAt);
      if (shouldInsertDate) {
        currentSection = _ChatSection(
          dateLabel: _formatDateLabel(current.sentAt),
          items: [],
        );
        timeline.add(currentSection);
      }

      final groupedWithPrevious =
          prev != null &&
          prev.senderId == current.senderId &&
          _isSameDay(prev.sentAt, current.sentAt);
      final groupedWithNext =
          next != null &&
          next.senderId == current.senderId &&
          _isSameDay(next.sentAt, current.sentAt);

      currentSection?.items.add(
        _ChatMessageItem(
          message: current,
          groupedWithPrevious: groupedWithPrevious,
          groupedWithNext: groupedWithNext,
        ),
      );
    }

    return timeline;
  }

  Message? _newestMessage(List<Message> messages) {
    if (messages.isEmpty) return null;

    var newest = messages.first;
    for (final message in messages.skip(1)) {
      final messageId = int.tryParse(message.id);
      final newestId = int.tryParse(newest.id);
      if (messageId != null && newestId != null && messageId != newestId) {
        if (messageId > newestId) {
          newest = message;
        }
      } else if (message.sentAt.isAfter(newest.sentAt)) {
        newest = message;
      }
    }
    return newest;
  }

  bool _isNearBottom() {
    if (!_scrollController.hasClients) {
      return true;
    }

    final position = _scrollController.position;
    final distanceToBottom = position.maxScrollExtent - position.pixels;
    return distanceToBottom <= 140;
  }

  bool _hasRecentPendingOutgoingReadReceipts(
    List<Message> messages,
    String? currentUserId,
  ) {
    if (currentUserId == null) {
      return false;
    }

    final threshold = DateTime.now().subtract(_pendingReadWindow);
    for (final message in messages) {
      if (message.senderId == currentUserId &&
          message.status != MessageStatus.read &&
          message.sentAt.isAfter(threshold)) {
        return true;
      }
    }

    return false;
  }

  void _handleScroll() {
    if (_showJumpToBottom && _isNearBottom()) {
      setState(() {
        _showJumpToBottom = false;
        _pendingNewMessages = 0;
      });
    }

    if (!_scrollController.hasClients) {
      return;
    }

    final position = _scrollController.position;
    if (position.pixels > 56) {
      _olderLoadTriggeredAtTop = false;
    }

    if (position.pixels <= 8) {
      if (_olderLoadTriggeredAtTop) {
        return;
      }

      final chatState = context.read<ChatBloc>().state;
      if (chatState is ChatLoaded &&
          chatState.hasMore &&
          !chatState.isLoadingOlder) {
        if (!_preserveOlderLoadOffset) {
          _preserveOlderLoadOffset = true;
          _olderLoadAnchorPixels = position.pixels;
          _olderLoadAnchorMaxExtent = position.maxScrollExtent;
        }
        _olderLoadTriggeredAtTop = true;
        context.read<ChatBloc>().add(LoadOlderMessages(widget.conversationId));
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is UserScrollNotification) {
      final scrollingUp = notification.direction == ScrollDirection.forward;
      if (_isScrollingUp != scrollingUp) {
        setState(() {
          _isScrollingUp = scrollingUp;
        });
      }
    }

    if (notification is ScrollEndNotification && _isScrollingUp) {
      setState(() {
        _isScrollingUp = false;
      });
    }

    return false;
  }

  void _restoreOffsetAfterOlderLoadIfNeeded(ChatLoaded state) {
    if (state.isLoadingOlder) {
      return;
    }

    if (!_preserveOlderLoadOffset) {
      return;
    }

    final anchorPixels = _olderLoadAnchorPixels;
    final anchorMaxExtent = _olderLoadAnchorMaxExtent;
    _preserveOlderLoadOffset = false;
    _olderLoadAnchorPixels = null;
    _olderLoadAnchorMaxExtent = null;

    if (anchorPixels == null || anchorMaxExtent == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      final position = _scrollController.position;
      final newMaxExtent = position.maxScrollExtent;
      final delta = newMaxExtent - anchorMaxExtent;
      final target = (anchorPixels + delta).clamp(0.0, newMaxExtent);
      if ((position.pixels - target).abs() > 0.5) {
        _scrollController.jumpTo(target);
      }
    });
  }

  void _scrollToBottom({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      final target = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
        _settleToBottom(attempt: 0);
      }
    });
  }

  void _settleToBottom({required int attempt}) {
    if (attempt >= 4) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      final position = _scrollController.position;
      final target = position.maxScrollExtent;
      if ((target - position.pixels).abs() <= 1.0) {
        return;
      }

      _scrollController.jumpTo(target);
      _settleToBottom(attempt: attempt + 1);
    });
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (!mounted) return;
      if (_activeConversationId != widget.conversationId) return;
      if (!TickerMode.of(context)) return;
      final lastRealtime = _lastRealtimeEventAt;
      if (!_hasPendingOutgoingReadReceipts &&
          lastRealtime != null &&
          DateTime.now().difference(lastRealtime) < _pollSuspendAfterRealtime) {
        return;
      }
      _requestMessagesRefresh(
        forceFullRefresh: _hasPendingOutgoingReadReceipts,
      );
    });
  }

  void _requestMessagesRefresh({
    bool fromRealtime = false,
    String? afterId,
    bool forceFullRefresh = false,
  }) {
    if (!mounted) return;
    if (_activeConversationId != widget.conversationId) return;
    if (!TickerMode.of(context)) return;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;

    final now = DateTime.now();
    if (!fromRealtime) {
      if (_lastMessagesLoadAt != null &&
          now.difference(_lastMessagesLoadAt!) < _messagesRefreshDebounce) {
        _deferredRefreshTimer?.cancel();
        final elapsed = now.difference(_lastMessagesLoadAt!);
        final delay = _messagesRefreshDebounce - elapsed;
        _deferredRefreshTimer = Timer(delay, () {
          if (!mounted) return;
          _requestMessagesRefresh();
        });
        return;
      }
      _lastMessagesLoadAt = now;
    }

    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is AuthAuthenticated
        ? authState.user.id.toString()
        : null;
    context.read<ChatBloc>().add(
      LoadMessages(
        widget.conversationId,
        silent: true,
        currentUserId: currentUserId,
        afterId: (fromRealtime && !forceFullRefresh) ? afterId : null,
        forceRefresh: forceFullRefresh,
      ),
    );
  }

  void _setPollInterval(Duration value) {
    if (_pollInterval == value) return;
    _pollInterval = value;
    _startPolling();
  }

  String? _buildAccessHint(String status, bool canReview) {
    final l10n = AppLocalizations.of(context)!;
    if (status == 'pending') {
      if (canReview) {
        return l10n.chatReviewRequest;
      }
      return l10n.chatAccessSent;
    }

    if (status == 'blocked') {
      return l10n.chatAccessDeclinedMsg;
    }

    return null;
  }

  Future<void> _reloadConversationAccessState() async {
    final result = await getIt<ChatRepository>().getConversations();
    result.fold((_) {}, (items) {
      final matches = items
          .where((item) => item.id == widget.conversationId)
          .toList(growable: false);

      if (!mounted || matches.isEmpty) {
        return;
      }

      final match = matches.first;

      final status = match.chatAccessStatus.toLowerCase();
      final canReview = match.canReviewChatAccess;

      setState(() {
        _chatAccessStatus = status;
        _canSendMessages = match.canSendMessage && !match.isFrozen;
        _canReviewChatAccess = canReview;
        _chatAccessHint = _buildAccessHint(status, canReview);
        _participantId = match.participantId.isNotEmpty ? match.participantId : null;
        final rawSourceInteractionId =
            (match.sourceInteractionId ?? '').trim();
        _sourceInteractionId = rawSourceInteractionId.isEmpty
            ? null
            : rawSourceInteractionId;
      });
    });
  }

  Future<void> _decideInteractionFromMessage({
    required String action,
    required String source,
    required String interactionId,
    required String listingId,
    String? offeredPriceLabel,
    String? listingPriceLabel,
    String? listingTitle,
    String? listingImageUrl,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
  }) async {
    if (_isDecidingInteractionInMessage) {
      return;
    }

    final normalizedAction = action.trim().toLowerCase();
    final normalizedSource = source.trim().toLowerCase();
    final normalizedInteractionId = interactionId.trim();
    final normalizedListingId = listingId.trim();

    String? rejectReason;
    if (normalizedAction == 'reject') {
      rejectReason = await _promptDeclineReason();
      if (rejectReason == null) {
        return;
      }
    }

    if (normalizedAction == 'accept') {
      final confirmed = await _showAcceptOfferConfirmation(
        offeredPriceLabel: offeredPriceLabel,
        listingPriceLabel: listingPriceLabel,
        requestedQuantity: requestedQuantity,
        priceIsPerUnit: priceIsPerUnit,
      );
      if (confirmed != true) {
        return;
      }
    }

    setState(() {
      _isDecidingInteractionInMessage = true;
    });

    try {
      final resolvedInteractionId = await _resolveInteractionIdForMessage(
        source: normalizedSource,
        interactionId: normalizedInteractionId,
        listingId: normalizedListingId,
      );

      if (resolvedInteractionId == null || resolvedInteractionId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.chatUnableResolveOffer),
            ),
          );
        }
        return;
      }

      String? resolvedDealId;
      switch (normalizedSource) {
        case 'job':
          final jobsUc = getIt<ConfirmContractorUseCase>();
          final jobsRejectUc = getIt<RejectContractorUseCase>();
          if (normalizedAction == 'accept') {
            resolvedDealId = await jobsUc(ConfirmContractorParams(interactionId: resolvedInteractionId)).then((r) => r.fold((_) => null, (v) => v));
          } else {
            await jobsRejectUc(RejectContractorParams(interactionId: resolvedInteractionId)).then((r) => r.fold((f) => throw f, (_) {}));
          }
          break;
        case 'product':
          final marketConfirmUc = getIt<ConfirmProductInteractionUseCase>();
          final marketRejectUc = getIt<RejectProductInteractionUseCase>();
          if (normalizedAction == 'accept') {
            resolvedDealId = await marketConfirmUc(resolvedInteractionId).then((r) => r.fold((_) => null, (v) => v));
          } else {
            await marketRejectUc(RejectProductInteractionParams(interactionId: resolvedInteractionId, reason: rejectReason)).then((r) => r.fold((f) => throw f, (_) {}));
          }
          break;
        case 'service':
          final serviceAcceptUc = getIt<AcceptServiceInteractionUseCase>();
          final serviceDeclineUc = getIt<DeclineServiceInteractionUseCase>();
          if (normalizedAction == 'accept') {
            resolvedDealId = await serviceAcceptUc(resolvedInteractionId).then((r) => r.fold((_) => null, (v) => v));
          } else {
            await serviceDeclineUc(DeclineServiceInteractionParams(interactionId: resolvedInteractionId, reason: rejectReason)).then((r) => r.fold((f) => throw f, (_) {}));
          }
          break;
        default:
          throw Exception('Unsupported listing source: $normalizedSource');
      }

      await _emitInteractionDecisionSystemMessage(
        source: normalizedSource,
        listingId: normalizedListingId,
        interactionId: resolvedInteractionId,
        accepted: normalizedAction == 'accept',
        reason: rejectReason,
        offeredPriceLabel: offeredPriceLabel,
        dealId: resolvedDealId,
        listingTitle: listingTitle,
        listingImageUrl: listingImageUrl,
      );

      _requestMessagesRefresh(forceFullRefresh: true);
      if (normalizedAction == 'accept') {
        await _tryAutoOpenChatAccess();
      }
      await _reloadConversationAccessState();
      if (!mounted) return;

      setState(() {
        // Scope by source to match the scoped keys used in _extractResolvedInteractionIds.
        final scopedKey = normalizedSource.isNotEmpty
            ? '$normalizedSource::$resolvedInteractionId'
            : resolvedInteractionId;
        _locallyResolvedInteractionIds.add(scopedKey);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            normalizedAction == 'accept'
                ? AppLocalizations.of(context)!.chatOfferAccepted
                : AppLocalizations.of(context)!.chatOfferDeclined,
          ),
        ),
      );
    } on DioException catch (error) {
      final payload = error.response?.data;
      String message = AppLocalizations.of(context)!.chatUpdateFailed;
      if (payload is Map<String, dynamic>) {
        final serverMessage = payload['message']?.toString().trim() ?? '';
        if (serverMessage.isNotEmpty) {
          message = serverMessage;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.chatFailedUpdateInteraction(error.toString()))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDecidingInteractionInMessage = false;
        });
      }
    }
  }

  Future<void> _emitInteractionDecisionSystemMessage({
    required String source,
    required String listingId,
    required String interactionId,
    required bool accepted,
    String? reason,
    String? offeredPriceLabel,
    String? dealId,
    String? listingTitle,
    String? listingImageUrl,
  }) async {
    final normalizedReason = (reason ?? '').trim();
    final normalizedPrice = (offeredPriceLabel ?? '').trim();
    final normalizedDealId = (dealId ?? '').trim();
    final normalizedTitle = (listingTitle ?? '').trim();
    final normalizedImageUrl = (listingImageUrl ?? '').trim();
    final l10n = AppLocalizations.of(context)!;
    final acceptedMessage = normalizedPrice.isNotEmpty
        ? l10n.chatMsgAuthorAcceptedOffer(normalizedPrice)
        : l10n.chatOfferAcceptedFull;
    final payload = <String, dynamic>{
      'kind': 'listing_interaction_event',
      'action': accepted ? 'interaction_accepted' : 'interaction_rejected',
      'source': source,
      if (listingId.isNotEmpty) 'listing_id': listingId,
      'interaction_id': interactionId,
      if (accepted && normalizedDealId.isNotEmpty) 'deal_id': normalizedDealId,
      'message': accepted ? acceptedMessage : l10n.chatOfferDeclinedFull,
      if (normalizedPrice.isNotEmpty) 'offered_price_label': normalizedPrice,
      if (normalizedReason.isNotEmpty) 'comment': normalizedReason,
      if (normalizedTitle.isNotEmpty || normalizedImageUrl.isNotEmpty || listingId.isNotEmpty)
        'listing': <String, dynamic>{
          'listing_id': listingId,
          'source': source,
          if (normalizedTitle.isNotEmpty) 'title': normalizedTitle,
          if (normalizedImageUrl.isNotEmpty) 'image_url': normalizedImageUrl,
        },
      'created_at': DateTime.now().toIso8601String(),
    };

    final authState = context.read<AuthBloc>().state;
    final senderId = authState is AuthAuthenticated
        ? authState.user.id.toString()
        : null;

    await getIt<ChatRepository>().sendMessage(
      conversationId: widget.conversationId,
      text: jsonEncode(payload),
      type: 'system',
      senderId: senderId,
    );
  }

  Future<bool?> _showAcceptOfferConfirmation({
    String? offeredPriceLabel,
    String? listingPriceLabel,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
  }) async {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext)!;
        return Container(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            MediaQuery.of(sheetContext).viewInsets.bottom +
                MediaQuery.of(sheetContext).padding.bottom +
                16,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFF7F9FC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD0D9E2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.chatAcceptOfferTitle,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                const SizedBox(height: 12),
                if (listingPriceLabel != null && listingPriceLabel.isNotEmpty) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.sell_outlined,
                        size: 16,
                        color: Color(0xFF5E748C),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.chatAcceptOfferYourPrice(listingPriceLabel),
                          style: AdaptiveFonts.imFellDwPicaLike(
                            fontSize: 15,
                            color: const Color(0xFF5E748C),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (offeredPriceLabel != null && offeredPriceLabel.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3CD),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE6C34A),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_offer_outlined,
                          size: 16,
                          color: Color(0xFFB8860B),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.chatAcceptOfferBuyerPrice(offeredPriceLabel),
                            style: AdaptiveFonts.imFellDwPicaLike(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF7A5C00),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (requestedQuantity > 1) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.layers_outlined,
                        size: 16,
                        color: Color(0xFF5E748C),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.chatQuantityUnits(requestedQuantity),
                        style: AdaptiveFonts.imFellDwPicaLike(
                          fontSize: 15,
                          color: const Color(0xFF5E748C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  l10n.chatAcceptOfferQuestion,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 15,
                    color: const Color(0xFF667A8F),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: Text(l10n.commonCancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        child: Text(l10n.chatAcceptOfferConfirmButton),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        );
      },
    );
  }

  Future<void> _tryAutoOpenChatAccess() async {
    final currentStatus = (_chatAccessStatus ?? '').toLowerCase();
    if (currentStatus == 'open') return;
    try {
      await getIt<DioClient>().dio.post(
        ApiConstants.reviewChatAccess.replaceFirst(
          '{id}',
          widget.conversationId,
        ),
        data: <String, dynamic>{'action': 'approve'},
        options: DioClient.withRequestSource(source: 'chat.access.auto_approve'),
      );
    } catch (_) {
      // Silently ignore — chat may already be open or access not applicable
    }
  }

  Future<String?> _promptDeclineReason() async {
    final controller = TextEditingController();
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD0D9E2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(sheetContext)!.chatDeclineOfferTitle,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(sheetContext)!.chatDeclineReasonSubtitle,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF667A8F),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  maxLength: 2000,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 17,
                    color: const Color(0xFF2A3F57),
                  ),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(sheetContext)!.chatDeclineReasonHint,
                    hintStyle: AdaptiveFonts.imFellDwPicaLike(
                      fontSize: 16,
                      color: const Color(0xFF7A8EA4),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(null),
                        child: Text(AppLocalizations.of(sheetContext)!.commonCancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(
                          sheetContext,
                        ).pop(controller.text.trim()),
                        child: Text(AppLocalizations.of(sheetContext)!.chatConfirmDecline),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    controller.dispose();
    return result;
  }

  Set<String> _extractResolvedInteractionIds(List<Message> messages) {
    final resolved = <String>{};
    const decisionActions = <String>{
      'interaction_rejected',
      'interaction_accepted',
      'auto_rejected_other_selected',
      'rejected',
      'confirmed',
      'accepted',
    };

    for (final message in messages) {
      if (message.type != MessageType.system) {
        continue;
      }

      final raw = message.text.trim();
      if (raw.isEmpty) {
        continue;
      }

      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }

        final kind = (decoded['kind'] ?? '').toString().trim().toLowerCase();
        if (kind != 'listing_interaction_event') {
          continue;
        }

        final action = (decoded['action'] ?? '').toString().trim().toLowerCase();
        final msgInteractionId = (decoded['interaction_id'] ??
                decoded['interactionId'] ??
                decoded['source_interaction_id'] ??
                '')
            .toString()
            .trim();
        final msgSource = (decoded['source'] ?? '').toString().trim().toLowerCase();

        debugPrint('🔍 [resolved] msg=${message.id} action=$action '
            'interaction_id=$msgInteractionId source=$msgSource '
            'isDecision=${decisionActions.contains(action)}');

        if (!decisionActions.contains(action)) {
          continue;
        }

        if (msgInteractionId.isNotEmpty && msgSource.isNotEmpty) {
          // Scoped key prevents cross-table collisions: job/market/service
          // each have independent auto-increment IDs, so interaction #1 can
          // exist in all three tables simultaneously.
          resolved.add('$msgSource::$msgInteractionId');
        } else if (msgInteractionId.isNotEmpty) {
          // Fallback for messages that somehow lack a source.
          resolved.add(msgInteractionId);
        }
      } catch (_) {
        continue;
      }
    }

    debugPrint('🔍 [resolved] final set: $resolved');
    return resolved;
  }

  /// Returns a [_PendingProposalInfo] if the current user has an outgoing
  /// proposal for this conversation that has not yet been accepted or rejected.
  /// Returns null if no pending proposal exists, or if there is already an
  /// active deal (use [_extractJobDealContext] for that case).
  _PendingProposalInfo? _extractPendingProposalInfo(
    List<Message> messages,
    String? currentUserId,
  ) {
    if (currentUserId == null || currentUserId.isEmpty) return null;

    const proposalActions = <String>{
      'proposal',
      'response',
      'request',
      'offer',
    };
    const resolutionActions = <String>{
      'interaction_accepted',
      'interaction_rejected',
      'auto_rejected_other_selected',
      'rejected',
      'confirmed',
      'accepted',
    };

    // listing_id → pending proposal info
    String? pendingListingId;
    String? pendingTitle;
    String? pendingSource;
    final resolvedListingIds = <String>{};

    for (final message in messages) {
      if (message.type != MessageType.system) continue;
      final raw = message.text.trim();
      if (raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;
        final kind = (decoded['kind'] ?? '').toString().trim();
        if (kind != 'listing_interaction_event') continue;

        final action = (decoded['action'] ?? '').toString().trim().toLowerCase();
        final listingId = (decoded['listing_id'] ?? '').toString().trim();

        if (resolutionActions.contains(action) && listingId.isNotEmpty) {
          resolvedListingIds.add(listingId);
        }

        if (proposalActions.contains(action) &&
            message.senderId == currentUserId &&
            listingId.isNotEmpty &&
            pendingListingId == null) {
          pendingListingId = listingId;
          final listingMap = decoded['listing'];
          if (listingMap is Map<String, dynamic>) {
            final t = (listingMap['title'] ?? '').toString().trim();
            if (t.isNotEmpty) pendingTitle = t;
            final s = (listingMap['source'] ?? decoded['source'] ?? '').toString().trim();
            if (s.isNotEmpty) pendingSource = s;
          } else {
            final s = (decoded['source'] ?? '').toString().trim();
            if (s.isNotEmpty) pendingSource = s;
          }
        }
      } catch (_) {
        continue;
      }
    }

    if (pendingListingId == null) return null;
    if (resolvedListingIds.contains(pendingListingId)) return null;

    return _PendingProposalInfo(
      listingId: pendingListingId,
      listingTitle: pendingTitle,
      listingSource: pendingSource,
    );
  }

  Future<String?> _resolveInteractionIdForMessage({
    required String source,
    required String interactionId,
    required String listingId,
  }) async {
    final direct = interactionId.trim();
    if (direct.isNotEmpty) {
      return direct;
    }

    final fromConversation = (_sourceInteractionId ?? '').trim();
    if (fromConversation.isNotEmpty) {
      return fromConversation;
    }

    final normalizedListingId = listingId.trim();
    if (normalizedListingId.isEmpty) {
      return null;
    }

    switch (source) {
      case 'job':
        final interactions = await getIt<GetJobInteractionsUseCase>()(normalizedListingId).then((r) => r.fold((_) => <JobInteraction>[], (v) => v));
        for (final interaction in interactions) {
          if (_isCandidateInteraction(
            interaction.status,
            interaction.interactionType.name,
          )) {
            final id = interaction.id.trim();
            if (id.isNotEmpty) {
              return id;
            }
          }
        }
        break;
      case 'product':
        final interactions = await getIt<GetProductInteractionsUseCase>()(normalizedListingId).then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
        for (final interaction in interactions) {
          final status = (interaction['status'] ?? '').toString();
          final type = (interaction['interaction_type'] ??
                  interaction['interactionType'] ??
                  '')
              .toString();
          if (_isCandidateInteraction(status, type)) {
            final id = (interaction['id'] ?? interaction['interactionId'] ?? '')
                .toString()
                .trim();
            if (id.isNotEmpty) {
              return id;
            }
          }
        }
        break;
      case 'service':
        final interactions = await getIt<GetServiceInteractionsUseCase>()(normalizedListingId).then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
        for (final interaction in interactions) {
          final status = (interaction['status'] ?? '').toString();
          final type = (interaction['interaction_type'] ??
                  interaction['interactionType'] ??
                  '')
              .toString();
          if (_isCandidateInteraction(status, type)) {
            final id = (interaction['id'] ?? interaction['interactionId'] ?? '')
                .toString()
                .trim();
            if (id.isNotEmpty) {
              return id;
            }
          }
        }
        break;
      default:
        return null;
    }

    return null;
  }

  bool _isCandidateInteraction(String statusRaw, String typeRaw) {
    final status = statusRaw.trim().toUpperCase();
    final type = typeRaw.trim().toLowerCase();
    const allowedTypes = <String>{'proposal', 'response', 'offer', 'request'};
    if (!allowedTypes.contains(type)) {
      return false;
    }

    const terminalStatuses = <String>{
      'CONFIRMED',
      'REJECTED',
      'CANCELLED',
      'RESET',
    };

    return !terminalStatuses.contains(status);
  }

  Future<void> _reviewChatAccess(String action) async {
    if (_isReviewingChatAccess) {
      return;
    }

    setState(() {
      _isReviewingChatAccess = true;
    });

    try {
      await getIt<DioClient>().dio.post(
        ApiConstants.reviewChatAccess.replaceFirst(
          '{id}',
          widget.conversationId,
        ),
        data: <String, dynamic>{'action': action},
        options: DioClient.withRequestSource(source: 'chat.access.review'),
      );

      await _reloadConversationAccessState();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'approve'
                ? AppLocalizations.of(context)!.chatAccessApproved
                : AppLocalizations.of(context)!.chatAccessDeclined,
          ),
        ),
      );
    } on DioException catch (error) {
      final payload = error.response?.data;
      String message = AppLocalizations.of(context)!.chatAccessUpdateFailed;
      if (payload is Map<String, dynamic>) {
        final serverMessage = payload['message']?.toString().trim() ?? '';
        if (serverMessage.isNotEmpty) {
          message = serverMessage;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isReviewingChatAccess = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _draftListingAttachment = _parseListingAttachmentDraft(
      widget.initialListingAttachmentRaw,
    );
    ChatDetailPresence.enter();
    _activeConversationId = widget.conversationId;
    _scrollController.addListener(_handleScroll);
    _refreshPresence();
    _startPresencePolling();
    _realtimeSubscription = getIt<ChatRealtimeService>().events.listen((event) {
      if (!mounted) {
        return;
      }

      if (event.type == 'chat.typing') {
        final authState = context.read<AuthBloc>().state;
        final currentUserId = authState is AuthAuthenticated
            ? authState.user.id.toString()
            : null;

        if (event.conversationId != widget.conversationId) {
          return;
        }

        if (event.userId != null && event.userId == currentUserId) {
          return;
        }

        _setPeerTyping(event.isTyping == true);
        return;
      }

      if (event.type == 'chat.access.updated') {
        // Immediately apply the new status from the event payload so the UI
        // updates without waiting for a full API round-trip.
        final newStatus = (event.accessStatus ?? '').trim().toLowerCase();
        if (newStatus == 'open' || newStatus == 'blocked') {
          setState(() {
            _chatAccessStatus = newStatus;
            _canSendMessages = newStatus == 'open';
            _canReviewChatAccess = false;
            _chatAccessHint = _buildAccessHint(newStatus, false);
          });
        }
        // Also reload from API to get the full, authoritative state.
        _reloadConversationAccessState();
        _requestMessagesRefresh(fromRealtime: true, forceFullRefresh: true);
        return;
      }

      final isReadReceiptEvent =
          event.type == 'chat.read' ||
          ((event.readUptoId != null && event.readUptoId!.isNotEmpty) &&
              (event.messageId == null || event.messageId!.isEmpty));

      if (_activeConversationId != widget.conversationId) {
        return;
      }

      if (!TickerMode.of(context)) {
        return;
      }

      final suppressionEnd = _suppressRealtimeRefreshUntil;
      if (!isReadReceiptEvent &&
          suppressionEnd != null &&
          DateTime.now().isBefore(suppressionEnd)) {
        return;
      }

      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) {
        return;
      }

      if (event.conversationId != null &&
          event.conversationId != widget.conversationId) {
        return;
      }

      if (isReadReceiptEvent) {
        final now = DateTime.now();
        final lastReadRefresh = _lastReadReceiptRefreshAt;
        if (lastReadRefresh != null &&
            now.difference(lastReadRefresh) <
                const Duration(milliseconds: 900)) {
          return;
        }

        final authState = context.read<AuthBloc>().state;
        final currentUserId = authState is AuthAuthenticated
            ? authState.user.id.toString()
            : null;
        final readUptoId = event.readUptoId ?? event.messageId;
        if (currentUserId != null &&
            readUptoId != null &&
            readUptoId.isNotEmpty) {
          context.read<ChatBloc>().add(
            ApplyReadReceiptEvent(
              conversationId: widget.conversationId,
              readUptoId: readUptoId,
              currentUserId: currentUserId,
            ),
          );
        }

        _lastReadReceiptRefreshAt = now;
        _lastRealtimeEventAt = now;
        _requestMessagesRefresh(fromRealtime: true, forceFullRefresh: true);
        return;
      }

      final eventMessageId = event.messageId;
      if (eventMessageId == null || eventMessageId.isEmpty) {
        final now = DateTime.now();
        final lastReadRefresh = _lastReadReceiptRefreshAt;
        if (lastReadRefresh != null &&
            now.difference(lastReadRefresh) <
                const Duration(milliseconds: 900)) {
          return;
        }

        _lastReadReceiptRefreshAt = now;
        _lastRealtimeEventAt = now;
        _requestMessagesRefresh(fromRealtime: true, forceFullRefresh: true);
        return;
      }

      _setPeerTyping(false);

      if (!_isRealtimeMessageNewer(eventMessageId)) {
        return;
      }

      if (eventMessageId == _lastRealtimeRefreshMessageId) {
        return;
      }

      _lastRealtimeEventAt = DateTime.now();
      _lastRealtimeRefreshMessageId = eventMessageId;
      _requestMessagesRefresh(
        fromRealtime: true,
        afterId: _lastNewestMessageId,
      );
    });
    _startPolling();
    _reloadConversationAccessState();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _presencePollTimer?.cancel();
    _deferredRefreshTimer?.cancel();
    _typingStopDebounceTimer?.cancel();
    _peerTypingFallbackTimer?.cancel();
    if (_selfTypingSent) {
      _pushTyping(false);
    }
    _realtimeSubscription?.cancel();
    ChatDetailPresence.leave();
    if (_activeConversationId == widget.conversationId) {
      _activeConversationId = null;
    }
    ChatUnreadSyncBus.request('chat-disposed:${widget.conversationId}');
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    for (final ctrl in _reviewControllerByDeal.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.select<AuthBloc, String?>((authBloc) {
      final authState = authBloc.state;
      if (authState is AuthAuthenticated) {
        return authState.user.id.toString();
      }
      return null;
    });
    final currentUserName = context.select<AuthBloc, String?>((authBloc) {
      final authState = authBloc.state;
      if (authState is AuthAuthenticated) {
        return authState.user.name;
      }
      return null;
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackNavigation();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _handleBackSwipeStart,
        onHorizontalDragEnd: _handleBackSwipeEnd,
        onHorizontalDragCancel: _handleBackSwipeCancel,
        child: Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          appBar: AppBar(
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: const Color(0xFFF7F9FC),
            titleSpacing: 0,
            toolbarHeight: 68,
            automaticallyImplyLeading: false,
            leading: IconButton(
              onPressed: _handleBackNavigation,
              icon: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0F6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: Color(0xFF1E3552),
                ),
              ),
            ),
            title: widget.isSupportChat
                ? GestureDetector(
                    onTap: () => context.push(RouteNames.supportProfile),
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFFE3EDF7),
                              child: const Icon(
                                Icons.support_agent_rounded,
                                size: 20,
                                color: Color(0xFF2E6DA4),
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4CAF50),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFF7F9FC),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1E3552),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: Color(0xFF2E6DA4),
                                  ),
                                ],
                              ),
                              Text(
                                AppLocalizations.of(context)!.chatOnline,
                                style: AdaptiveFonts.imFellDwPicaLike(
                                  fontSize: 13,
                                  color: const Color(0xFF4CAF50),
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFF3C78AE),
                        child: Text(
                          _titleInitials(),
                          style: AdaptiveFonts.soraLike(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AdaptiveFonts.soraLike(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1E3552),
                              ),
                            ),
                            Text(
                              _presenceSubtitle(),
                              style: AdaptiveFonts.imFellDwPicaLike(
                                fontSize: 13,
                                color: const Color(0xFF5E748C),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
            actions: widget.isSupportChat
                ? null
                : [
                    IconButton(
                      tooltip: AppLocalizations.of(context)!.chatSearchTooltip,
                      onPressed: _openConversationSearch,
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF0F6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: Color(0xFF1E3552),
                        ),
                      ),
                    ),
                    PopupMenuButton<_ChatMenuAction>(
                      tooltip: AppLocalizations.of(context)!.chatMoreOptions,
                      color: const Color(0xFFF7F9FC),
                      surfaceTintColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFD8E2ED)),
                      ),
                      onSelected: _onChatMenuActionSelected,
                      itemBuilder: (context) => [
                        PopupMenuItem<_ChatMenuAction>(
                          value: _ChatMenuAction.blockUser,
                          child: _ChatMenuItemRow(
                            icon: Icons.block_rounded,
                            label: AppLocalizations.of(context)!.chatBlockUserTitle,
                          ),
                        ),
                        PopupMenuItem<_ChatMenuAction>(
                          value: _ChatMenuAction.endChatAccess,
                          child: _ChatMenuItemRow(
                            icon: Icons.lock_person_rounded,
                            label: AppLocalizations.of(context)!.chatEndAccessTitle,
                          ),
                        ),
                        PopupMenuItem<_ChatMenuAction>(
                          value: _ChatMenuAction.reportUser,
                          child: _ChatMenuItemRow(
                            icon: Icons.flag_outlined,
                            label: AppLocalizations.of(context)!.chatReportUser,
                          ),
                        ),
                        const PopupMenuDivider(height: 2),
                        PopupMenuItem<_ChatMenuAction>(
                          value: _ChatMenuAction.archiveConversation,
                          child: _ChatMenuItemRow(
                            icon: Icons.archive_outlined,
                            label: AppLocalizations.of(context)!.chatArchiveAction,
                          ),
                        ),
                        PopupMenuItem<_ChatMenuAction>(
                          value: _ChatMenuAction.deleteConversation,
                          child: _ChatMenuItemRow(
                            icon: Icons.delete_outline_rounded,
                            label: AppLocalizations.of(context)!.chatDeleteTitle,
                            isDestructive: true,
                          ),
                        ),
                      ],
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF0F6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: Color(0xFF1E3552),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: const Color(0xFFD8E2ED)),
            ),
          ),
          body: Column(
            children: [
              if (widget.isArchived)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: const Color(0xFFEAF1FB),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.archive_outlined,
                        size: 16,
                        color: Color(0xFF3473B1),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalizations.of(context)!.chatArchivedBannerTitle,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF3473B1),
                        ),
                      ),
                    ],
                  ),
                ),
              BlocBuilder<ChatBloc, ChatState>(
                builder: (context, state) {
                  if (state is! ChatLoaded) {
                    return const SizedBox.shrink();
                  }

                  final allDeals = _extractAllJobDealContexts(
                    state.messages,
                    currentUserId,
                  );

                  if (allDeals.isEmpty) {
                    // No deals — check for a pending outgoing proposal
                    final pendingProposal = _extractPendingProposalInfo(
                      state.messages,
                      currentUserId,
                    );
                    if (pendingProposal != null) {
                      return _buildPendingProposalBanner(pendingProposal);
                    }
                    return const SizedBox.shrink();
                  }

                  for (final deal in allDeals) {
                    _ensureReviewLookupLoaded(deal);
                  }

                  final activeDeals = allDeals.where((d) => !d.isClosed).toList();

                  // All deals are in conflict with no other active deals
                  if (activeDeals.isEmpty && allDeals.every((d) => d.isConflict)) {
                    return _buildFrozenBanner();
                  }

                  if (activeDeals.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  return _buildActiveDealsBanner(activeDeals);
                },
              ),
              Expanded(
                child: BlocBuilder<ChatBloc, ChatState>(
                  builder: (context, state) {
                    if (state is ChatLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (state is ChatLoaded) {
                      _restoreOffsetAfterOlderLoadIfNeeded(state);
                      final allDeals = _extractAllJobDealContexts(
                        state.messages,
                        currentUserId,
                      );
                      for (final deal in allDeals) {
                        _ensureReviewLookupLoaded(deal);
                        _publishPendingReviewIfNeeded(deal, state.messages);
                        _sendReviewPromptWhenReady(deal, state.messages);
                      }
                      // For review prompts in message bubbles we need a single
                      // context. Use the first reviewable (closed) deal, or
                      // fall back to any deal.
                      final _JobDealContext? contextData = allDeals.isEmpty
                          ? null
                          : (allDeals.firstWhere(
                                (d) => d.isReviewAllowed,
                                orElse: () => allDeals.first,
                              ));

                      final visibleMessages = _cleanupDisplayedMessages(
                        state.messages,
                        currentUserId: currentUserId,
                      );

                      final newest = _newestMessage(visibleMessages);
                      final newestId = newest?.id;
                      final newestChanged = newestId != _lastNewestMessageId;
                      final hasChanges =
                          newestChanged ||
                          visibleMessages.length != _lastMessageCount;
                      final isMineNewest =
                          newest != null &&
                          currentUserId != null &&
                          newest.senderId == currentUserId;

                      if (hasChanges) {
                        _stablePollTicks = 0;
                        final hasPendingReadReceipts =
                            _hasRecentPendingOutgoingReadReceipts(
                              visibleMessages,
                              currentUserId,
                            );

                        _hasPendingOutgoingReadReceipts =
                            hasPendingReadReceipts;
                        _setPollInterval(
                          hasPendingReadReceipts
                              ? _pendingReadPollInterval
                              : const Duration(seconds: 8),
                        );

                        final previousMessageCount = _lastMessageCount;
                        final messagesDelta =
                            visibleMessages.length - previousMessageCount;
                        final olderMessagesPrepended =
                            !newestChanged && messagesDelta > 0;
                        final isInitialLoad = previousMessageCount == 0;
                        final shouldAutoScroll =
                            isInitialLoad || isMineNewest || _isNearBottom();

                        _lastNewestMessageId = newestId;
                        _lastMessageCount = visibleMessages.length;

                        // Fallback: if access status is still 'pending' but new
                        // messages arrived (e.g. the server's access-approved
                        // system message), re-fetch the authoritative state in
                        // case the SSE chat.access.updated event was missed.
                        if (newestChanged &&
                            (_chatAccessStatus ?? '').toLowerCase() == 'pending') {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _reloadConversationAccessState();
                          });
                        }

                        if (shouldAutoScroll) {
                          _showJumpToBottom = false;
                          _pendingNewMessages = 0;
                          _scrollToBottom(animated: !isInitialLoad);
                        } else if (!olderMessagesPrepended && newestChanged) {
                          _showJumpToBottom = true;
                          final additional = messagesDelta > 0
                              ? messagesDelta
                              : 1;
                          _pendingNewMessages += additional;
                        }
                      } else {
                        _stablePollTicks++;
                        final hasPendingReadReceipts =
                            _hasRecentPendingOutgoingReadReceipts(
                              visibleMessages,
                              currentUserId,
                            );

                        _hasPendingOutgoingReadReceipts =
                            hasPendingReadReceipts;
                        if (hasPendingReadReceipts) {
                          _setPollInterval(_pendingReadPollInterval);
                        } else if (_stablePollTicks >= 15) {
                          _setPollInterval(const Duration(seconds: 12));
                        } else if (_stablePollTicks >= 6) {
                          _setPollInterval(const Duration(seconds: 10));
                        }
                      }

                      final timeline = _buildTimeline(visibleMessages);
                      final resolvedInteractionIds = <String>{
                        ..._extractResolvedInteractionIds(visibleMessages),
                        ..._locallyResolvedInteractionIds,
                      };

                      if (timeline.isEmpty) {
                        if (!_retriedEmptyInitialLoad) {
                          _retriedEmptyInitialLoad = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            final authState = context.read<AuthBloc>().state;
                            final forcedCurrentUserId =
                                authState is AuthAuthenticated
                                ? authState.user.id.toString()
                                : null;
                            context.read<ChatBloc>().add(
                              LoadMessages(
                                widget.conversationId,
                                currentUserId: forcedCurrentUserId,
                              ),
                            );
                          });
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        return Center(
                          child: Text(AppLocalizations.of(context)!.chatStartConversationFirst),
                        );
                      }

                      _retriedEmptyInitialLoad = false;

                      return Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFF7FAFE),
                                  Color(0xFFF2F6FB),
                                  Color(0xFFEDF3F9),
                                ],
                              ),
                            ),
                          ),
                          NotificationListener<ScrollNotification>(
                            onNotification: _handleScrollNotification,
                            child: CustomScrollView(
                              controller: _scrollController,
                              physics: const ClampingScrollPhysics(),
                              slivers: [
                                const SliverToBoxAdapter(
                                  child: SizedBox(height: 8),
                                ),
                                if (state.isLoadingOlder)
                                  const SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Center(
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ...timeline.expand((section) {
                                  return [
                                    SliverPersistentHeader(
                                      pinned: true,
                                      delegate: _DateHeaderDelegate(
                                        label: section.dateLabel,
                                        showPinned: _isScrollingUp,
                                      ),
                                    ),
                                    SliverList(
                                      delegate: SliverChildBuilderDelegate((
                                        context,
                                        index,
                                      ) {
                                        final item = section.items[index];
                                        final message = item.message;
                                        final isMine =
                                            currentUserId != null &&
                                            message.senderId == currentUserId;

                                        // Find the specific deal context that has
                                        // this message as its pending terms proposal.
                                        // contextData (single) may belong to a
                                        // different deal in multi-deal conversations.
                                        final _JobDealContext? termsDealContext =
                                            allDeals.cast<_JobDealContext?>().firstWhere(
                                              (d) => d?.pendingTermsProposalMessageId == message.id,
                                              orElse: () => null,
                                            );

                                        // Find the deal context matching this specific
                                        // review_prompt message by its deal_id so the
                                        // inline review composer is scoped to the right deal.
                                        _JobDealContext? reviewDealContext;
                                        if (isMine && _isReviewPromptEventMessage(message)) {
                                          try {
                                            final decoded = jsonDecode(message.text.trim()) as Map<String, dynamic>;
                                            final msgDealId = _tryParseInt(decoded['deal_id']);
                                            final msgSource = _normalizeDealSource(
                                                (decoded['source'] ?? '').toString());
                                            reviewDealContext = msgDealId != null
                                                ? allDeals.cast<_JobDealContext?>().firstWhere(
                                                    (d) => d?.dealId == msgDealId &&
                                                        _normalizeDealSource(d?.listingSource ?? 'job') == msgSource,
                                                    orElse: () => null,
                                                  )
                                                : null;
                                          } catch (_) {}
                                        }

                                        return MessageBubble(
                                          message: message,
                                          isMine: isMine,
                                          currentUserName: currentUserName,
                                          peerName: widget.title,
                                          // Only show the review composer for the user
                                          // who sent this review_prompt (isMine) and
                                          // only when they haven't reviewed yet.
                                          showInlineReviewComposer:
                                              reviewDealContext != null &&
                                              !reviewDealContext.hasCurrentUserReview,
                                          inlineReviewRating:
                                              reviewDealContext
                                                      ?.hasCurrentUserReview ==
                                                  true
                                              ? (reviewDealContext
                                                        ?.currentUserReviewRating ??
                                                    0)
                                              : (() {
                                                  final rdc = reviewDealContext;
                                                  if (rdc == null) return 0;
                                                  final rKey = '${rdc.dealId}:${_normalizeDealSource(rdc.listingSource ?? "job")}';
                                                  return _reviewRatingByDeal[rKey] ?? 0;
                                                })(),
                                          inlineReviewCommentText:
                                              reviewDealContext
                                                      ?.hasCurrentUserReview ==
                                                  true
                                              ? (reviewDealContext
                                                        ?.currentUserReviewComment ??
                                                    '')
                                              : (() {
                                                  final rdc = reviewDealContext;
                                                  if (rdc == null) return '';
                                                  final rKey = '${rdc.dealId}:${_normalizeDealSource(rdc.listingSource ?? "job")}';
                                                  return _reviewControllerFor(rKey).text;
                                                })(),
                                          inlineReviewCommentController:
                                              reviewDealContext == null
                                              ? null
                                              : _reviewControllerFor('${reviewDealContext!.dealId}:${_normalizeDealSource(reviewDealContext!.listingSource ?? "job")}'),
                                          isInlineReviewSubmitting: (() {
                                            final rdc = reviewDealContext;
                                            if (rdc == null) return false;
                                            final rKey = '${rdc.dealId}:${_normalizeDealSource(rdc.listingSource ?? "job")}';
                                            return _reviewSubmittingByDeal.contains(rKey);
                                          })(),
                                          isInlineReviewAllowed:
                                              reviewDealContext?.isReviewAllowed ??
                                              false,
                                          onInlineReviewRatingChanged:
                                              reviewDealContext
                                                      ?.hasCurrentUserReview ==
                                                  true
                                              ? null
                                              : (rating) {
                                                  final rdc = reviewDealContext;
                                                  if (rdc == null) return;
                                                  final rKey = '${rdc.dealId}:${_normalizeDealSource(rdc.listingSource ?? "job")}';
                                                  setState(() {
                                                    _reviewRatingByDeal[rKey] = rating;
                                                  });
                                                },
                                          onInlineReviewSubmit:
                                              reviewDealContext == null ||
                                                  reviewDealContext
                                                      .hasCurrentUserReview
                                              ? null
                                              : () => _submitDealReview(
                                                  reviewDealContext!,
                                                ),
                                          groupedWithPrevious:
                                              item.groupedWithPrevious,
                                          groupedWithNext: item.groupedWithNext,
                                          onOpenJob: _openJobFromMessage,
                                          onOpenListing:
                                              _openListingFromAttachment,
                                            canReviewChatAccessInMessage: true,
                                            isReviewingChatAccessInMessage:
                                              _isDecidingInteractionInMessage,
                                            fallbackInteractionIdFromConversation:
                                              _sourceInteractionId,
                                            resolvedInteractionIds:
                                              resolvedInteractionIds,
                                            onReviewChatAccessFromMessage:
                                              _decideInteractionFromMessage,
                                          canReviewTermsProposalInMessage: termsDealContext != null &&
                                              termsDealContext.pendingTermsProposalSenderId != null &&
                                              termsDealContext.pendingTermsProposalSenderId != currentUserId,
                                          isReviewingTermsProposalInMessage:
                                              _isReviewingTermsProposal,
                                          onReviewTermsProposalFromMessage:
                                              _reviewTermsProposalFromMessage,
                                          onReply: () {
                                            setState(() {
                                              _replyTo = message;
                                            });
                                          },
                                        );
                                      }, childCount: section.items.length),
                                    ),
                                  ];
                                }),
                                const SliverToBoxAdapter(
                                  child: SizedBox(height: 8),
                                ),
                              ],
                            ),
                          ),
                          if (_showJumpToBottom)
                            Positioned(
                              right: 16,
                              bottom: 12,
                              child: FloatingActionButton.small(
                                heroTag: 'chat-jump-down',
                                backgroundColor: const Color(0xFF2E6DA4),
                                foregroundColor: Colors.white,
                                onPressed: () {
                                  _scrollToBottom(animated: true);
                                  setState(() {
                                    _showJumpToBottom = false;
                                    _pendingNewMessages = 0;
                                  });
                                },
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    const Icon(Icons.arrow_downward_rounded),
                                    if (_pendingNewMessages > 0)
                                      Positioned(
                                        right: -8,
                                        top: -8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFB6453A),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            _pendingNewMessages > 99
                                                ? '99+'
                                                : '$_pendingNewMessages',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    }
                    if (state is ChatError) {
                      final errorText = state.message == 'error_unknown'
                          ? AppLocalizations.of(context)!.errorUnknown
                          : state.message;
                      return Center(child: Text(errorText));
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
              if (_chatAccessStatus != null && _chatAccessStatus != 'open')
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    6,
                    12,
                    MediaQuery.of(context).padding.bottom + 12,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _chatAccessStatus == 'blocked'
                          ? const Color(0xFFFDF3F2)
                          : const Color(0xFFF0F6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _chatAccessStatus == 'blocked'
                            ? const Color(0xFFE8C5C2)
                            : const Color(0xFFB8D0ED),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              _chatAccessStatus == 'blocked'
                                  ? Icons.block_outlined
                                  : Icons.hourglass_top_rounded,
                              size: 18,
                              color: _chatAccessStatus == 'blocked'
                                  ? const Color(0xFFB6453A)
                                  : const Color(0xFF2E6DA4),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _chatAccessStatus == 'blocked'
                                  ? AppLocalizations.of(context)!.chatAccessDeclinedBanner
                                  : AppLocalizations.of(context)!.chatAccessPending,
                              style: AdaptiveFonts.soraLike(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _chatAccessStatus == 'blocked'
                                    ? const Color(0xFFB6453A)
                                    : const Color(0xFF1E3552),
                              ),
                            ),
                          ],
                        ),
                        if (_chatAccessHint != null &&
                            _chatAccessHint!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _chatAccessHint!,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF5E748C),
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (_canReviewChatAccess) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _isReviewingChatAccess
                                      ? null
                                      : () => _reviewChatAccess('reject'),
                                  child: Text(AppLocalizations.of(context)!.chatDecline),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _isReviewingChatAccess
                                      ? null
                                      : () => _reviewChatAccess('approve'),
                                  child: Text(AppLocalizations.of(context)!.chatApprove),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              // Archived-chat input block — shown instead of the normal composer
              // when the conversation is archived and not yet locally unarchived.
              if (widget.isArchived && !_isUnarchived)
                _ArchivedChatInputBlock(
                  archivedByMe: widget.archivedByMe,
                  accessRequested: _accessRequested,
                  isLoading: _isRequestingAccess,
                  onWriteMessage: (text) async {
                    if (text.trim().isEmpty) return;
                    // Guard: only flip to unarchived if we actually had
                    // permission to send (sendComposerPayload returns early
                    // when _canSendMessages is false).
                    if (!_canSendMessages) return;
                    await _sendComposerPayload(text, [], currentUserId);
                    _onArchiverMessageSent();
                  },
                  onRequestAccess: _requestArchivedAccess,
                )
              else if (!widget.isArchived ||
                  _isUnarchived ||
                  _chatAccessStatus == null ||
                  _chatAccessStatus == 'open' ||
                  _canSendMessages ||
                  _canReviewChatAccess)
                Builder(
                  builder: (context) => MessageInput(
                    replyPreview: _replyTo == null
                      ? null
                      : _normalizeReplyText(_replyTo!.text),
                  listingAttachmentTitle: _draftListingAttachment?.title,
                  listingAttachmentSubtitle:
                      _draftListingAttachment?.subtitleLabel(context),
                  listingAttachmentImageUrl: _draftListingAttachment?.imageUrl,
                  onCancelListingAttachment: _draftListingAttachment == null
                      ? null
                      : () {
                          setState(() {
                            _draftListingAttachment = null;
                          });
                        },
                  onCancelReply: () => setState(() => _replyTo = null),
                  onTypingChanged: _onTypingChanged,
                  enabled: _canSendMessages,
                  isUploading: _isComposerUploading,
                  uploadProgress: _composerUploadProgress,
                  uploadLabel: _composerUploadLabel,
                  disabledHint: _chatAccessHint,
                  onSend: (text, attachments) async {
                    await _sendComposerPayload(
                      text,
                      attachments,
                      currentUserId,
                    );
                    Future<void>.delayed(const Duration(milliseconds: 500), () {
                      if (!mounted) {
                        return;
                      }
                      _reloadConversationAccessState();
                    });
                  },
                  onSendVoice: (filePath, durationSeconds) async {
                    await _sendVoiceMessage(
                      filePath,
                      durationSeconds,
                      currentUserId,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Archived chat bottom input block
// ─────────────────────────────────────────────────────────────────────────────

/// Replaces the normal [MessageInput] when a conversation is archived.
///
/// * [archivedByMe] = true  → "Write a message (unarchive)" flow for the archiver.
/// * [archivedByMe] = false → "Request access" flow for the other party.
class _ArchivedChatInputBlock extends StatefulWidget {
  final bool archivedByMe;
  final bool accessRequested;
  final bool isLoading;
  final Future<void> Function(String text) onWriteMessage;
  final VoidCallback onRequestAccess;

  const _ArchivedChatInputBlock({
    required this.archivedByMe,
    required this.accessRequested,
    required this.isLoading,
    required this.onWriteMessage,
    required this.onRequestAccess,
  });

  @override
  State<_ArchivedChatInputBlock> createState() =>
      _ArchivedChatInputBlockState();
}

class _ArchivedChatInputBlockState extends State<_ArchivedChatInputBlock> {
  bool _showInput = false;
  final _controller = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      await widget.onWriteMessage(text);
      _controller.clear();
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFD8E2ED))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: widget.archivedByMe
              ? _buildArchiverBlock(l10n)
              : _buildOtherPartyBlock(l10n),
        ),
      ),
    );
  }

  Widget _buildArchiverBlock(AppLocalizations l10n) {
    if (_showInput) {
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              autofocus: true,
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: l10n.chatTypeMessageHint,
                hintStyle: const TextStyle(
                  color: Color(0xFF8FA3B1),
                  fontSize: 14,
                ),
                filled: true,
                fillColor: const Color(0xFFF3F7FB),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _isSending ? null : _send,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _isSending
                    ? const Color(0xFF8FA3B1)
                    : const Color(0xFF3473B1),
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                  : const Icon(Icons.send_rounded,
                      color: Colors.white, size: 18),
            ),
          ),
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => setState(() => _showInput = true),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF3473B1),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(
          l10n.chatArchivedWriteMessageButton,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildOtherPartyBlock(AppLocalizations l10n) {
    if (widget.accessRequested) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FB),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 16,
              color: Color(0xFF3473B1),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.chatArchivedAccessRequestSent,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3473B1),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: widget.isLoading ? null : widget.onRequestAccess,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFEAF1FB),
          foregroundColor: const Color(0xFF3473B1),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFBDD2EB)),
          ),
          elevation: 0,
        ),
        icon: widget.isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.lock_open_outlined, size: 18),
        label: Text(
          l10n.chatArchivedRequestAccessButton,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

enum _ChatMenuAction {
  blockUser,
  endChatAccess,
  reportUser,
  deleteConversation,
  archiveConversation,
}

class _ChatMenuItemRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDestructive;

  const _ChatMenuItemRow({
    required this.icon,
    required this.label,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive
        ? const Color(0xFFB6453A)
        : const Color(0xFF1E3552);

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: AdaptiveFonts.soraLike(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _ChatSearchEntry {
  final DateTime sentAt;
  final String searchableText;
  final String previewText;
  final bool isSystem;

  const _ChatSearchEntry({
    required this.sentAt,
    required this.searchableText,
    required this.previewText,
    required this.isSystem,
  });

  factory _ChatSearchEntry.fromMessage(Message message, BuildContext context) {
    final normalized = _extractReadableSearchText(
      message,
      context,
    ).replaceAll('\r\n', '\n').replaceAll('\n', ' ').trim();
    final fallback = _fallbackSearchLabel(message, context);

    final preview = normalized.isEmpty
        ? fallback
        : (normalized.length <= 120
              ? normalized
              : '${normalized.substring(0, 117)}...');

    return _ChatSearchEntry(
      sentAt: message.sentAt,
      searchableText: normalized,
      previewText: preview,
      isSystem: message.type == MessageType.system,
    );
  }

  static const String _listingCardPrefix = '[[listing_card]]';

  static String _fallbackSearchLabel(Message message, BuildContext context) {
    if (message.type == MessageType.system) {
      return AppLocalizations.of(context)!.chatSystemMessage;
    }

    final l10n = AppLocalizations.of(context)!;
    switch (message.type) {
      case MessageType.image:
        return l10n.chatImageAttachment;
      case MessageType.video:
        return l10n.chatVideoAttachment;
      case MessageType.audio:
        return l10n.chatVoiceMessage;
      case MessageType.file:
        return message.fileName?.trim().isNotEmpty == true
            ? l10n.chatFileLabel(message.fileName!.trim())
            : l10n.chatFileAttachment;
      case MessageType.system:
      case MessageType.text:
        return l10n.chatMessageLabel;
    }
  }

  static String _extractReadableSearchText(Message message, BuildContext context) {
    final raw = message.text.trim();
    if (raw.isEmpty) {
      return '';
    }

    final fromReply = _extractReplyBody(raw);
    if (fromReply != null && fromReply.isNotEmpty) {
      return fromReply;
    }

    final fromListing = _extractListingCardText(raw, context);
    if (fromListing != null && fromListing.isNotEmpty) {
      return fromListing;
    }

    final fromJson = _extractReadableJsonText(raw, context);
    if (fromJson != null && fromJson.isNotEmpty) {
      return fromJson;
    }

    return raw;
  }

  static String? _extractReplyBody(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').trim();
    if (!normalized.startsWith('↪ ')) {
      return null;
    }

    final lines = normalized.split('\n');
    if (lines.length > 1) {
      final body = lines.skip(1).join('\n').trim();
      if (body.isNotEmpty) {
        return body;
      }
    }

    final header = lines.first.replaceFirst('↪ ', '').trim();
    try {
      final decoded = jsonDecode(header);
      if (decoded is Map<String, dynamic>) {
        final quote = (decoded['q']?.toString() ?? '').trim();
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

  static String? _extractListingCardText(String raw, BuildContext context) {
    final normalized = raw.replaceAll('\r\n', '\n').trim();
    if (!normalized.startsWith(_listingCardPrefix)) {
      return null;
    }

    final newLineIndex = normalized.indexOf('\n');
    final payloadRaw = newLineIndex == -1
        ? normalized.substring(_listingCardPrefix.length).trim()
        : normalized.substring(_listingCardPrefix.length, newLineIndex).trim();
    final body = newLineIndex == -1
        ? ''
        : normalized.substring(newLineIndex + 1).trim();

    String title = '';
    if (payloadRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(payloadRaw);
        if (decoded is Map<String, dynamic>) {
          title = (decoded['title']?.toString() ?? '').trim();
        }
      } catch (_) {}
    }

    final l10n = AppLocalizations.of(context)!;
    final parts = <String>[];
    if (title.isNotEmpty) {
      parts.add(l10n.chatListingLabel(title));
    }
    if (body.isNotEmpty) {
      parts.add(body);
    }

    if (parts.isEmpty) {
      return l10n.chatListingShared;
    }

    return parts.join(' ');
  }

  static String? _extractReadableJsonText(String raw, BuildContext context) {
    if (!raw.startsWith('{') || !raw.endsWith('}')) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final message = (decoded['message']?.toString() ?? '').trim();
      if (message.isNotEmpty) {
        return message;
      }

      final l10n = AppLocalizations.of(context)!;
      final kind = (decoded['kind']?.toString() ?? '').trim();
      if (kind == 'job_hired') {
        final jobTitle = (decoded['job_title']?.toString() ?? '').trim();
        return jobTitle.isNotEmpty
            ? l10n.chatContractorSelectedFor(jobTitle)
            : l10n.chatContractorSelected;
      }

      if (kind == 'job_deal_event' ||
          kind == 'market_deal_event' ||
          kind == 'service_deal_event') {
        final action = (decoded['action']?.toString() ?? '').trim();
        final comment = (decoded['comment']?.toString() ?? '').trim();
        if (comment.isNotEmpty) {
          return comment;
        }
        if (action.isNotEmpty) {
          return l10n.chatDealUpdate(action);
        }
      }

      final candidates = <String>[
        (decoded['text']?.toString() ?? '').trim(),
        (decoded['title']?.toString() ?? '').trim(),
        (decoded['description']?.toString() ?? '').trim(),
        (decoded['comment']?.toString() ?? '').trim(),
        (decoded['name']?.toString() ?? '').trim(),
      ];

      for (final candidate in candidates) {
        if (candidate.isNotEmpty) {
          return candidate;
        }
      }
    } catch (_) {
      return null;
    }

    return null;
  }
}

class _ListingAttachmentDraft {
  final String source;
  final String listingId;
  final String title;
  final String? priceLabel;
  final String? location;
  final String? aiBadge;
  final String? imageUrl;

  const _ListingAttachmentDraft({
    required this.source,
    required this.listingId,
    required this.title,
    required this.priceLabel,
    required this.location,
    required this.aiBadge,
    required this.imageUrl,
  });

  factory _ListingAttachmentDraft.fromJson(Map<String, dynamic> json) {
    return _ListingAttachmentDraft(
      source: (json['source']?.toString() ?? '').trim(),
      listingId: (json['listing_id']?.toString() ?? '').trim(),
      title: (json['title']?.toString() ?? '').trim(),
      priceLabel: (json['price_label']?.toString() ?? '').trim(),
      location: (json['location']?.toString() ?? '').trim(),
      aiBadge: _resolveBadgeLabel(json),
      imageUrl: (json['image_url']?.toString() ?? '').trim(),
    );
  }

  static String? _resolveBadgeLabel(Map<String, dynamic> json) {
    final candidates = <String?>[
      json['ai_badge']?.toString(),
      json['aiBadge']?.toString(),
      json['ai_badge_label']?.toString(),
      json['aiBadgeLabel']?.toString(),
      json['badge']?.toString(),
      json['category_name']?.toString(),
      json['categoryName']?.toString(),
    ];

    for (final candidate in candidates) {
      final normalized = _shortBadgeLabel(candidate);
      if (normalized != null) {
        return normalized;
      }
    }

    return null;
  }

  static String? _shortBadgeLabel(String? raw) {
    final normalized = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return null;
    }

    final chunks = normalized
        .split(RegExp(r'\s*(?:>|&|/|\||•|,)\s*'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);

    final value = chunks.isEmpty ? normalized : chunks.first;
    if (value.length <= 18) {
      return value;
    }

    return '${value.substring(0, 17).trimRight()}…';
  }

  Map<String, dynamic> toJson() {
    return {
      'kind': 'listing_card',
      'source': source,
      'listing_id': listingId,
      'title': title,
      'price_label': priceLabel,
      'location': location,
      'ai_badge': aiBadge,
      'image_url': imageUrl,
    };
  }

  String subtitleLabel(BuildContext context) {
    final parts = <String>[];
    final price = (priceLabel ?? '').trim();
    final place = (location ?? '').trim();
    if (price.isNotEmpty) {
      parts.add(price);
    }
    if (place.isNotEmpty) {
      parts.add(place);
    }
    if (parts.isEmpty) {
      return AppLocalizations.of(context)!.chatListingAttachment;
    }
    return parts.join(' • ');
  }
}

/// Holds info about an outgoing proposal from the current user that
/// has not yet been accepted or rejected.
class _PendingProposalInfo {
  final String listingId;
  final String? listingTitle;
  final String? listingSource;

  const _PendingProposalInfo({
    required this.listingId,
    this.listingTitle,
    this.listingSource,
  });
}

class _JobDealContext {
  final int? dealId;
  final int? jobId;
  final double? agreedBudget;
  final bool canManage;
  final bool isCompleted;
  final bool isCancelled;
  final bool isConflict;
  final bool awaitingSecondSideConfirmation;
  final bool currentUserConfirmedCompletion;
  final String? currentUserRole;
  final bool hasCurrentUserReview;
  final int? currentUserReviewRating;
  final String currentUserReviewComment;
  // Listing detail fields for the modal
  final String? listingTitle;
  final String? listingSource;
  final String? listingImageUrl;
  final String? offeredPriceLabel;
  final String? listingPriceLabel;
  final String? counterpartName;
  /// The sender_id of the latest unresolved `terms_proposed` message.
  /// Null when there is no pending terms proposal for this deal.
  final String? pendingTermsProposalSenderId;
  /// The message.id of the latest unresolved `terms_proposed` message.
  /// Used to show accept/decline buttons only on that specific message.
  final String? pendingTermsProposalMessageId;

  const _JobDealContext({
    required this.dealId,
    required this.jobId,
    required this.agreedBudget,
    required this.canManage,
    required this.isCompleted,
    required this.isCancelled,
    required this.isConflict,
    required this.awaitingSecondSideConfirmation,
    required this.currentUserConfirmedCompletion,
    required this.currentUserRole,
    required this.hasCurrentUserReview,
    required this.currentUserReviewRating,
    required this.currentUserReviewComment,
    this.listingTitle,
    this.listingSource,
    this.listingImageUrl,
    this.offeredPriceLabel,
    this.listingPriceLabel,
    this.counterpartName,
    this.pendingTermsProposalSenderId,
    this.pendingTermsProposalMessageId,
  });

  bool get isClosed => isCompleted || isCancelled || isConflict;

  bool get isReviewAllowed => isCompleted || isCancelled;

  bool get isJobDeal => listingSource == 'job' || (listingSource == null && dealId != null);

  bool get canComplete => !isClosed;

  /// Can propose new terms only when no terms proposal is currently pending.
  bool get canEditTerms => !isClosed && !awaitingSecondSideConfirmation && pendingTermsProposalSenderId == null;

  bool get canCancel => !isClosed;

  bool get canOpenConflict => !isClosed;
}

class _ChatSection {
  final String dateLabel;
  final List<_ChatMessageItem> items;

  const _ChatSection({required this.dateLabel, required this.items});
}

class _ChatMessageItem {
  final Message message;
  final bool groupedWithPrevious;
  final bool groupedWithNext;

  const _ChatMessageItem({
    required this.message,
    required this.groupedWithPrevious,
    required this.groupedWithNext,
  });
}

class _DealEventMeta {
  final int dealId;
  final String action;
  /// Canonical source: 'job' | 'market' | 'service'. Used to disambiguate
  /// deals from different tables that share the same numeric id.
  final String source;

  const _DealEventMeta({
    required this.dealId,
    required this.action,
    required this.source,
  });
}

class _PendingDealReview {
  final int rating;
  final String comment;
  final String actorRole;

  const _PendingDealReview({
    required this.rating,
    required this.comment,
    required this.actorRole,
  });
}

class _DateHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String label;
  final bool showPinned;

  const _DateHeaderDelegate({required this.label, required this.showPinned});

  @override
  double get minExtent => 30;

  @override
  double get maxExtent => 30;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isBoundaryInViewport = shrinkOffset <= 0.01;
    final shouldShow = isBoundaryInViewport || showPinned;

    return Container(
      alignment: Alignment.center,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        opacity: shouldShow ? 1 : 0,
        child: IgnorePointer(
          ignoring: !shouldShow,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE7EEF6),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFD0DCE8)),
            ),
            child: Text(
              label,
              style: AdaptiveFonts.imFellDwPicaLike(
                color: const Color(0xFF5E748C),
                fontWeight: FontWeight.w400,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _DateHeaderDelegate oldDelegate) {
    return oldDelegate.label != label || oldDelegate.showPinned != showPinned;
  }
}
