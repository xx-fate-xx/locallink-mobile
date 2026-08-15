import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/features/chat/domain/usecases/create_conversation_usecase.dart';
import 'package:locallink/features/chat/presentation/navigation/chat_navigation_guard.dart';
import 'package:locallink/features/chat/presentation/services/chat_detail_presence.dart';
import 'package:locallink/features/chat/presentation/services/chat_realtime_service.dart';
import 'package:locallink/features/notifications/data/services/fcm_service.dart';
import 'package:locallink/features/chat/presentation/services/chat_unread_sync_bus.dart';
import 'package:locallink/features/jobs/domain/entities/job.dart';
import 'package:locallink/features/jobs/domain/entities/job_interaction.dart';
import 'package:locallink/features/jobs/domain/entities/job_type.dart';
import 'package:locallink/features/jobs/domain/usecases/get_jobs_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/get_job_interactions_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/reply_to_interaction_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/confirm_contractor_usecase.dart';
import 'package:locallink/features/jobs/domain/usecases/reject_contractor_usecase.dart';
import 'package:locallink/features/market/domain/usecases/get_products_usecase.dart';
import 'package:locallink/features/market/domain/usecases/get_product_interactions_usecase.dart';
import 'package:locallink/features/market/domain/usecases/reply_to_product_interaction_usecase.dart';
import 'package:locallink/features/market/domain/usecases/confirm_product_interaction_usecase.dart';
import 'package:locallink/features/market/domain/usecases/reject_product_interaction_usecase.dart';
import 'package:locallink/features/services/domain/usecases/get_services_usecase.dart';
import 'package:locallink/features/services/domain/usecases/get_service_interactions_usecase.dart';
import 'package:locallink/features/services/domain/usecases/reply_to_service_interaction_usecase.dart';
import 'package:locallink/features/services/domain/usecases/accept_service_interaction_usecase.dart';
import 'package:locallink/features/services/domain/usecases/decline_service_interaction_usecase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:locallink/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:locallink/features/auth/presentation/bloc/auth_state.dart';
import 'package:locallink/features/notifications/domain/usecases/get_notifications_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_notification_as_read_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_all_notifications_read_usecase.dart';
import 'package:locallink/features/notifications/presentation/bloc/notifications_bloc.dart';
import 'package:locallink/features/notifications/presentation/widgets/notification_filter_widget.dart';
import 'package:locallink/features/notifications/presentation/widgets/notification_item.dart';
import 'package:locallink/features/chat/domain/usecases/get_support_conversation_usecase.dart';
import 'package:locallink/core/usecases/usecase.dart';

import '../bloc/archived_conversations/archived_conversations_bloc.dart';
import '../bloc/archived_conversations/archived_conversations_event.dart';
import '../bloc/archived_conversations/archived_conversations_state.dart';
import '../bloc/conversations/conversations_bloc.dart';
import '../bloc/conversations/conversations_event.dart';
import '../bloc/conversations/conversations_state.dart';
import '../widgets/conversation_item.dart';

class ConversationsPage extends StatefulWidget {
  const ConversationsPage({Key? key}) : super(key: key);

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

enum _ChatTab { messages, activity }

enum _ActivityInteractionsFilter { all, comment, proposal, response }

enum _ActivitySource { job, market, service }

class _ConversationsPageState extends State<ConversationsPage>
    with WidgetsBindingObserver {
  _ChatTab _activeTab = _ChatTab.messages;
  bool _showArchivedChats = false;
  int _activityRefreshVersion = 0;
  late final _ChatApprovalStore _approvalStore;
  late final ConversationsBloc _conversationsBloc;
  late final ArchivedConversationsBloc _archivedConversationsBloc;
  late final NotificationsBloc _notificationsBloc;
  Timer? _messagesRefreshTimer;
  StreamSubscription<ChatRealtimeEvent>? _chatRealtimeSubscription;
  StreamSubscription<String>? _syncBusSubscription;
  bool _wasCurrentRoute = false;
  DateTime? _lastConversationsRefreshAt;
  String? _lastRealtimeMessageId;

  static const Duration _pollInterval = Duration(seconds: 45);
  static const Duration _refreshDebounce = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _approvalStore = _ChatApprovalStore(getIt<SharedPreferences>());
    _conversationsBloc = getIt<ConversationsBloc>();
    _archivedConversationsBloc = getIt<ArchivedConversationsBloc>();
    _notificationsBloc = NotificationsBloc(
      getNotifications: getIt<GetNotificationsUseCase>(),
      markAsRead: getIt<MarkNotificationAsReadUseCase>(),
      markAllAsRead: getIt<MarkAllNotificationsReadUseCase>(),
    );
    getIt<FcmService>().onForegroundNotification = () {
      if (!mounted) return;
      _notificationsBloc.add(const RefreshNotifications());
    };
    _syncBusSubscription = ChatUnreadSyncBus.events.listen((reason) {
      if (!mounted) return;
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return;
      _conversationsBloc.add(LoadConversations(silent: true));
      _archivedConversationsBloc.add(LoadArchivedConversations(silent: true));
    });
    _chatRealtimeSubscription = getIt<ChatRealtimeService>().events.listen((
      event,
    ) {
      if (!mounted || _activeTab != _ChatTab.messages) {
        return;
      }

      if (ChatDetailPresence.isOpen) {
        return;
      }

      final hasSignal =
          (event.messageId != null && event.messageId!.isNotEmpty) ||
          event.unreadTotal != null;
      if (!hasSignal) {
        return;
      }

      if (!_isConversationsListVisible()) {
        return;
      }

      final eventMessageId = event.messageId;
      final isDuplicateMessage =
          eventMessageId != null &&
          eventMessageId.isNotEmpty &&
          eventMessageId == _lastRealtimeMessageId;

      if (isDuplicateMessage) {
        return;
      }

      if (eventMessageId != null && eventMessageId.isNotEmpty) {
        _lastRealtimeMessageId = eventMessageId;
      }

      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return;

      _conversationsBloc.add(LoadConversations(silent: true));
    });

    _messagesRefreshTimer = Timer.periodic(_pollInterval, (_) {
      if (!mounted) return;
      final isCurrentRoute = _isConversationsListVisible();
      if (isCurrentRoute && !_wasCurrentRoute) {
        _refreshConversations();
      } else if (isCurrentRoute) {
        _refreshConversations();
      }

      _wasCurrentRoute = isCurrentRoute;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshConversations();
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        _archivedConversationsBloc.add(LoadArchivedConversations(silent: true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_activeTab == _ChatTab.messages) {
        _refreshConversations(force: true);
        if (mounted) {
          final authState = context.read<AuthBloc>().state;
          if (authState is AuthAuthenticated) {
            _archivedConversationsBloc.add(LoadArchivedConversations(silent: true));
          }
        }
      } else {
        setState(() {
          _activityRefreshVersion++;
        });
      }
    }
  }

  void _refreshConversations({bool force = false}) {
    if (_activeTab != _ChatTab.messages || _showArchivedChats) {
      return;
    }
    if (!mounted) return;
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;
    if (ChatDetailPresence.isOpen && !force) {
      return;
    }
    if (!_isConversationsListVisible() && !force) {
      return;
    }
    final now = DateTime.now();
    if (!force &&
        _lastConversationsRefreshAt != null &&
        now.difference(_lastConversationsRefreshAt!) < _refreshDebounce) {
      return;
    }

    _lastConversationsRefreshAt = now;
    _conversationsBloc.add(LoadConversations(silent: !force));
  }

  void _onTabChanged(_ChatTab tab) {
    if (_activeTab == tab) {
      return;
    }
    setState(() {
      _activeTab = tab;
      _showArchivedChats = false;
      if (tab == _ChatTab.activity) {
        _activityRefreshVersion++;
      }
    });
    if (tab == _ChatTab.messages) {
      _refreshConversations();
    } else {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        _notificationsBloc.add(const RefreshNotifications());
      }
    }
  }

  void _openArchivedChats() {
    _archivedConversationsBloc.add(LoadArchivedConversations());
    setState(() => _showArchivedChats = true);
  }

  void _closeArchivedChats() {
    setState(() => _showArchivedChats = false);
  }

  bool _isCurrentRoute() {
    final route = ModalRoute.of(context);
    return route?.isCurrent ?? false;
  }

  bool _isConversationsListVisible() {
    if (!_isCurrentRoute()) {
      return false;
    }

    try {
      final routerState = GoRouterState.of(context);
      final matchedLocation = routerState.matchedLocation;
      final currentPath = routerState.uri.path;
      return matchedLocation == RouteNames.conversations &&
          currentPath == RouteNames.conversations;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _messagesRefreshTimer?.cancel();
    _chatRealtimeSubscription?.cancel();
    _syncBusSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    getIt<FcmService>().onForegroundNotification = null;
    _conversationsBloc.close();
    _archivedConversationsBloc.close();
    _notificationsBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ConversationsBloc>.value(value: _conversationsBloc),
        BlocProvider<ArchivedConversationsBloc>.value(
          value: _archivedConversationsBloc,
        ),
        BlocProvider<NotificationsBloc>.value(value: _notificationsBloc),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          // Load chat/notification data when the user logs in
          // while the conversations tab is already mounted.
          if (state is AuthAuthenticated) {
            _conversationsBloc.add(LoadConversations());
            _archivedConversationsBloc.add(LoadArchivedConversations(silent: true));
          }
        },
        child: Scaffold(
        backgroundColor: const Color(0xFFF1F5FA),
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _ChatsTabs(activeTab: _activeTab, onChanged: _onTabChanged),
              ),
              const SizedBox(height: 10),
              if (_activeTab == _ChatTab.messages) ...[
                const SizedBox(height: 2),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: _activeTab == _ChatTab.messages
                      ? (_showArchivedChats
                          ? _ArchiveSubView(onBack: _closeArchivedChats)
                          : _MessagesTabWithArchive(
                              onArchiveTap: _openArchivedChats,
                            ))
                      : const _NotificationsTabBody(),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _MessagesTabWithArchive extends StatelessWidget {
  final VoidCallback onArchiveTap;

  const _MessagesTabWithArchive({required this.onArchiveTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ArchiveFolderRow(onTap: onArchiveTap),
        const SizedBox(height: 8),
        Expanded(
          child: BlocBuilder<ConversationsBloc, ConversationsState>(
            builder: (context, state) {
              if (state is ConversationsLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state is ConversationsLoaded) {
                final items = state.conversations
                    .where((c) => !c.isSupportChat)
                    .toList();
                return Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFD8E2ED)),
                  ),
                  child: RefreshIndicator(
                    color: const Color(0xFF2E6DA4),
                    onRefresh: () async {
                      context.read<ConversationsBloc>().add(LoadConversations());
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                      itemCount: items.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) return const _SupportChatRow();
                        return ConversationItem(conversation: items[index - 1]);
                      },
                    ),
                  ),
                );
              }
              if (state is ConversationsError) {
                return Center(child: Text(state.message));
              }
              // Even in initial/error state show support entry
              return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFD8E2ED)),
                ),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  children: [
                    const _SupportChatRow(),
                    const SizedBox(height: 60),
                    Center(
                      child: Text(AppLocalizations.of(context)!.commonNoMessagesYet),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ─── Pinned support chat row ─────────────────────────────────────────────────

class _SupportChatRow extends StatefulWidget {
  const _SupportChatRow();

  @override
  State<_SupportChatRow> createState() => _SupportChatRowState();
}

class _SupportChatRowState extends State<_SupportChatRow> {
  bool _loading = false;

  Future<void> _open() async {
    if (_loading) return;

    // Guests (unauthenticated) go to the dedicated guest support chat.
    final authState = context.read<AuthBloc>().state;
    final isAuthenticated = authState is AuthAuthenticated;

    if (!isAuthenticated) {
      context.push(RouteNames.guestSupportChat);
      return;
    }

    setState(() => _loading = true);

    try {
      final result = await getIt<GetSupportConversationUseCase>()(NoParams());

      if (!mounted) return;

      result.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        ),
        (conversation) => ChatNavigationGuard.pushChat(
          context,
          conversationId: conversation.id,
          title: AppLocalizations.of(context)!.profileSectionSupport,
          isSupportChat: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _open,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDCE5EE)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFFE3EDF7),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF2E6DA4),
                          ),
                        )
                      : const Icon(
                          Icons.support_agent_rounded,
                          size: 22,
                          color: Color(0xFF2E6DA4),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.profileSectionSupport,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 12.75,
                              color: const Color(0xFF1E3552),
                              fontWeight: FontWeight.w700,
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
                      const SizedBox(height: 2),
                      Text(
                        l10n.profileSupportContact,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Archive folder row (Telegram-style) ────────────────────────────────────

class _ArchiveFolderRow extends StatelessWidget {
  final VoidCallback onTap;

  const _ArchiveFolderRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocBuilder<ArchivedConversationsBloc, ArchivedConversationsState>(
      builder: (context, state) {
        int unreadCount = 0;
        String? lastPreview;
        if (state is ArchivedConversationsLoaded) {
          unreadCount = state.conversations.fold(
            0,
            (sum, c) => sum + c.unreadCount,
          );
          if (state.conversations.isNotEmpty) {
            lastPreview = state.conversations.first.lastMessage;
          }
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Ink(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFEEF4FB), Color(0xFFE6EFF9)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBDD2EB)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E6DA4),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.archive_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.chatArchivedBannerTitle,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 15,
                              color: const Color(0xFF1E3552),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (lastPreview != null && lastPreview.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              lastPreview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AdaptiveFonts.imFellDwPicaLike(
                                fontSize: 14,
                                color: const Color(0xFF60778F),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (unreadCount > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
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
                          '$unreadCount',
                          textAlign: TextAlign.center,
                          style: AdaptiveFonts.spaceMonoLike(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF7A9BBD),
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── Archive sub-view (opened when folder row is tapped) ─────────────────────

class _ArchiveSubView extends StatelessWidget {
  final VoidCallback onBack;

  const _ArchiveSubView({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        // Header with back button
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              GestureDetector(
                onTap: onBack,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF0F6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: Color(0xFF1E3552),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                l10n.chatArchivedBannerTitle,
                style: AdaptiveFonts.soraLike(
                  fontSize: 16,
                  color: const Color(0xFF1E3552),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        // Archive list
        Expanded(child: _ArchiveList()),
      ],
    );
  }
}

class _ArchiveList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocBuilder<ArchivedConversationsBloc, ArchivedConversationsState>(
      builder: (context, state) {
        if (state is ArchivedConversationsLoading ||
            state is ArchivedConversationsInitial) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is ArchivedConversationsError) {
          return RefreshIndicator(
            color: const Color(0xFF2E6DA4),
            onRefresh: () async {
              context
                  .read<ArchivedConversationsBloc>()
                  .add(LoadArchivedConversations());
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                Center(child: Text(state.message)),
              ],
            ),
          );
        }
        if (state is ArchivedConversationsLoaded) {
          final items = state.conversations;
          if (items.isEmpty) {
            return RefreshIndicator(
              color: const Color(0xFF2E6DA4),
              onRefresh: () async {
                context
                    .read<ArchivedConversationsBloc>()
                    .add(LoadArchivedConversations());
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 80),
                  Center(child: Text(l10n.commonNoMessagesYet)),
                ],
              ),
            );
          }
          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD8E2ED)),
            ),
            child: RefreshIndicator(
              color: const Color(0xFF2E6DA4),
              onRefresh: () async {
                context
                    .read<ArchivedConversationsBloc>()
                    .add(LoadArchivedConversations());
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  return ConversationItem(
                    conversation: items[index],
                    isArchived: true,
                  );
                },
              ),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

class _ActivityTab extends StatefulWidget {
  final _ChatApprovalStore approvalStore;

  const _ActivityTab({super.key, required this.approvalStore});

  @override
  State<_ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<_ActivityTab> {
  late Future<List<_ActivityGroup>> _future;
  bool _busy = false;
  _ActivityGroup? _selectedGroup;
  _ActivityInteractionsFilter _selectedInteractionsFilter =
      _ActivityInteractionsFilter.all;
  final Map<String, List<_LocalReplyPreview>> _localRepliesByInteractionId =
      <String, List<_LocalReplyPreview>>{};
  final TextEditingController _inlineReplyController = TextEditingController();
  String? _activeReplyInteractionId;
  String? _activeReplyParentReplyId;
  final Set<String> _expandedReplyNodeKeys = <String>{};
  final Set<String> _expandedRootReplyInteractionIds = <String>{};
  static const Color _activityCardBorderColor = Color(0xFFE4E9F2);
  static const Color _activityCardTitleColor = Color(0xFF1E1E1E);
  static const Color _activityMetaColor = Color(0xFF5F6E86);
  static const Color _activityBodyColor = Color(0xFF23344A);
  static const Color _activitySurfaceColor = Color(0xFFF5F8FD);
  static const BorderRadius _activityCardRadius = BorderRadius.all(
    Radius.circular(14),
  );
  static const BorderRadius _activityInnerRadius = BorderRadius.all(
    Radius.circular(10),
  );
  static const TextStyle _activityTitleTextStyle = TextStyle(
    fontWeight: FontWeight.w700,
    fontSize: 15,
    color: _activityCardTitleColor,
  );
  static const TextStyle _activityMetaTextStyle = TextStyle(
    fontSize: 12,
    color: _activityMetaColor,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle _activityBodyTextStyle = TextStyle(
    fontSize: 13,
    color: _activityBodyColor,
    height: 1.25,
  );
  static final DateFormat _activityDateTimeFormat = DateFormat(
    'dd.MM.yyyy HH:mm',
  );
  static final DateFormat _activityTimeFormat = DateFormat('HH:mm');

  @override
  void initState() {
    super.initState();
    _future = _loadActivity();
  }

  @override
  void reassemble() {
    super.reassemble();
    _future = _loadActivity();
    _selectedGroup = null;
  }

  @override
  void dispose() {
    _inlineReplyController.dispose();
    super.dispose();
  }

  Future<List<_ActivityGroup>> _loadActivity() async {
    final myJobs = await getIt<GetJobsUseCase>()(
      GetJobsParams(onlyMine: true),
    ).then((r) => r.fold((_) => <Job>[], (v) => v));
    final myProducts = await getIt<GetProductsUseCase>()(
      GetProductsParams(onlyMine: true),
    ).then((r) => r.fold((_) => <dynamic>[], (v) => v));
    final myServices = await getIt<GetServicesUseCase>()(
      GetServicesParams(onlyMine: true),
    ).then((r) => r.fold((_) => <dynamic>[], (v) => v));

    final tasks = <Future<_ActivityGroup?>>[
      ...myJobs.map((job) => _mapJobToGroup(job)),
      ...myProducts.map((product) => _mapProductToGroup(product)),
      ...myServices.map((service) => _mapServiceToGroup(service)),
    ];

    if (tasks.isEmpty) {
      return const <_ActivityGroup>[];
    }

    final chunks = await Future.wait(tasks);
    final groups = chunks.whereType<_ActivityGroup>().toList();

    groups.sort((a, b) {
      final aHasNew = widget.approvalStore.unseenCount(a.entries) > 0;
      final bHasNew = widget.approvalStore.unseenCount(b.entries) > 0;
      if (aHasNew != bHasNew) {
        return aHasNew ? -1 : 1;
      }
      return b.lastActivityAt.compareTo(a.lastActivityAt);
    });

    return groups;
  }

  Future<_ActivityGroup?> _mapJobToGroup(
    Job job,
  ) async {
    final interactions = await getIt<GetJobInteractionsUseCase>()(job.id).then((r) => r.fold((_) => <JobInteraction>[], (v) => v));
    final entries =
        interactions
            .where((item) => !item.isMine)
            .map(
              (interaction) =>
                  _ActivityEntry(
                    source: _ActivitySource.job,
                    job: job,
                    interaction: interaction,
                  ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (entries.isEmpty) {
      return null;
    }

    return _ActivityGroup(
      source: _ActivitySource.job,
      job: job,
      entries: entries,
    );
  }

  Future<_ActivityGroup?> _mapProductToGroup(
    dynamic product,
  ) async {
    final interactions = await getIt<GetProductInteractionsUseCase>()(product.id as String).then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
    final ownerName = (product.ownerName ?? '').toString().trim();
    final ownerId = (product.ownerId ?? '').toString().trim();
    final virtualJobId = 'market_${product.id}';

    final entries = interactions
        .map(
          (raw) => _ActivityEntry(
            source: _ActivitySource.market,
            job: _buildVirtualJob(
              id: virtualJobId,
              title: (product.title ?? '').toString(),
              status: (product.status ?? '').toString(),
              ownerName: ownerName,
              currency: (product.currency ?? 'UZS').toString(),
            ),
            interaction: _mapExternalInteraction(
              raw: raw,
              virtualJobId: virtualJobId,
              fallbackAuthorName: ownerName.isEmpty ? AppLocalizations.of(context)!.commonUser : ownerName,
              ownerUserId: ownerId,
            ),
          ),
        )
        .where((item) => !item.interaction.isMine)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (entries.isEmpty) {
      return null;
    }

    return _ActivityGroup(
      source: _ActivitySource.market,
      job: entries.first.job,
      entries: entries,
    );
  }

  Future<_ActivityGroup?> _mapServiceToGroup(
    dynamic service,
  ) async {
    final interactions = await getIt<GetServiceInteractionsUseCase>()(service.id as String).then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
    final ownerName = (service.ownerName ?? '').toString().trim();
    final virtualJobId = 'service_${service.id}';

    final entries = interactions
        .map(
          (raw) => _ActivityEntry(
            source: _ActivitySource.service,
            job: _buildVirtualJob(
              id: virtualJobId,
              title: (service.title ?? '').toString(),
              status: (service.status ?? '').toString(),
              ownerName: ownerName,
              currency: (service.currency ?? 'UZS').toString(),
            ),
            interaction: _mapExternalInteraction(
              raw: raw,
              virtualJobId: virtualJobId,
              fallbackAuthorName: ownerName.isEmpty ? AppLocalizations.of(context)!.commonUser : ownerName,
              ownerUserId: '',
            ),
          ),
        )
        .where((item) => !item.interaction.isMine)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (entries.isEmpty) {
      return null;
    }

    return _ActivityGroup(
      source: _ActivitySource.service,
      job: entries.first.job,
      entries: entries,
    );
  }

  Job _buildVirtualJob({
    required String id,
    required String title,
    required String status,
    required String ownerName,
    required String currency,
  }) {
    return Job(
      id: id,
      title: title,
      description: '',
      price: 0,
      currency: currency,
      location: '',
      categoryId: '',
      jobType: JobType.oneTime,
      status: status,
      ownerName: ownerName,
      ownerAvatarUrl: null,
      isMine: true,
      createdAt: DateTime.now(),
    );
  }

  JobInteraction _mapExternalInteraction({
    required Map<String, dynamic> raw,
    required String virtualJobId,
    required String fallbackAuthorName,
    required String ownerUserId,
  }) {
    final interactionType =
        (raw['interactionType'] ?? 'request').toString().trim().toLowerCase();
    final type = interactionType == 'comment'
        ? JobInteractionType.comment
        : interactionType == 'offer'
            ? JobInteractionType.proposal
            : JobInteractionType.response;

    final userId = (raw['userId'] ?? '').toString().trim();
    final isMine = ownerUserId.isNotEmpty && userId.isNotEmpty && userId == ownerUserId;
    final rawReplies = (raw['replies'] as List?) ?? const <dynamic>[];
    final replies = rawReplies
      .whereType<Map>()
      .map((item) {
        final mapped = Map<String, dynamic>.from(item);
        return JobInteractionReply(
        id: (mapped['id'] ?? '').toString(),
        parentReplyId: (mapped['parentReplyId'] ?? '').toString().trim().isEmpty
          ? null
          : (mapped['parentReplyId']).toString(),
        message: (mapped['message'] ?? '').toString(),
        userId: (mapped['userId'] ?? '').toString(),
        authorName: (mapped['authorName'] ?? '').toString().trim().isEmpty
          ? null
          : (mapped['authorName']).toString(),
        createdAt:
          DateTime.tryParse((mapped['createdAt'] ?? '').toString()) ??
          DateTime.now(),
        );
      })
      .toList(growable: false);

    return JobInteraction(
      id: (raw['id'] ?? '').toString(),
      listingId: virtualJobId,
      userId: userId,
      authorName: (raw['authorName'] ?? fallbackAuthorName).toString(),
      interactionType: type,
      message: (raw['message'] ?? '').toString(),
      expectedPrice: (raw['expectedPrice'] as num?)?.toDouble(),
      latitude: (raw['latitude'] as num?)?.toDouble(),
      longitude: (raw['longitude'] as num?)?.toDouble(),
      status: (raw['status'] ?? 'PENDING').toString(),
      replyMessage: (raw['replyMessage'] ?? '').toString(),
      repliedAt: DateTime.tryParse((raw['repliedAt'] ?? '').toString()),
      replies: replies,
      isMine: isMine,
      createdAt:
          DateTime.tryParse((raw['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  Future<void> _refresh() async {
    final selectedJobId = _selectedGroup?.job.id;
    final future = _loadActivity();
    setState(() {
      _future = future;
      if (selectedJobId == null) {
        _selectedGroup = null;
      }
    });

    final groups = await future;
    if (!mounted || selectedJobId == null) {
      return;
    }

    _ActivityGroup? selected;
    for (final group in groups) {
      if (group.job.id == selectedJobId) {
        selected = group;
        break;
      }
    }

    setState(() {
      _selectedGroup = selected;
    });
  }

  Future<void> _openGroup(_ActivityGroup group) async {
    await widget.approvalStore.markSeen(
      group.entries.map((item) => item.interaction.id).toList(),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedGroup = group;
      _selectedInteractionsFilter = _ActivityInteractionsFilter.all;
    });
  }

  void _closeGroup() {
    setState(() {
      _selectedGroup = null;
    });
  }

  Future<void> _allowAndOpen(_ActivityEntry entry) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final existingConversationId = widget.approvalStore
          .getConversationIdByInteraction(entry.interaction.id);
      String? conversationId = existingConversationId;

      if (conversationId == null || conversationId.isEmpty) {
        final result = await getIt<CreateConversationUseCase>()(
          CreateConversationParams(
            participantId: entry.interaction.userId,
            interactionId: entry.interaction.id,
          ),
        );

        result.fold((failure) => throw Exception(failure.message), (
          conversation,
        ) {
          conversationId = conversation.id;
        });
      }

      if (conversationId == null || conversationId!.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.chatUnableToCreate)),
          );
        }
        return;
      }

      await widget.approvalStore.allow(
        interactionId: entry.interaction.id,
        conversationId: conversationId!,
      );

      if (!mounted) return;

      context.read<ConversationsBloc>().add(LoadConversations());

      await ChatNavigationGuard.pushChat(
        context,
        conversationId: conversationId!,
        title: entry.interaction.authorName,
      );

      if (!mounted) return;
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      final message = error is Failure
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message.isEmpty ? AppLocalizations.of(context)!.chatAllowChatFailed : message),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ActivityGroup>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(snapshot.error.toString()),
            ),
          );
        }

        final groups = snapshot.data ?? const <_ActivityGroup>[];

        if (groups.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                Center(child: Text(AppLocalizations.of(context)!.chatsNoActivityYet)),
              ],
            ),
          );
        }

        final selected = _selectedGroup != null
            ? groups
                  .where((item) => item.job.id == _selectedGroup!.job.id)
                  .cast<_ActivityGroup?>()
                  .firstWhere(
                    (item) => item != null,
                    orElse: () => _selectedGroup,
                  )
            : null;

        if (selected != null) {
          final filteredEntries = _filteredEntries(selected.entries);
          final questionsCount = _countByType(
            selected.entries,
            JobInteractionType.comment,
          );
          final proposalsCount = _countByType(
            selected.entries,
            JobInteractionType.proposal,
          );
          final responsesCount = _countByType(
            selected.entries,
            JobInteractionType.response,
          );

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _closeGroup,
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Text(
                        selected.job.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            _buildInteractionFilterRow(
                              totalCount: selected.entries.length,
                              questionsCount: questionsCount,
                              proposalsCount: proposalsCount,
                              responsesCount: responsesCount,
                            ),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                      if (filteredEntries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            AppLocalizations.of(context)!.chatNoInteractions,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8C8C8C),
                            ),
                          ),
                        )
                      else
                        ...List.generate(filteredEntries.length, (index) {
                          final item = filteredEntries[index];
                          final canAllow =
                              selected.source == _ActivitySource.job &&
                              (item.interaction.interactionType ==
                                      JobInteractionType.response ||
                                  item.interaction.interactionType ==
                                      JobInteractionType.proposal) &&
                              !widget.approvalStore.isAllowed(
                                item.interaction.id,
                              );
                          final createdAt = _formatDateTime(item.createdAt);
                          final typeLabel = _typeLabel(
                            item.interaction.interactionType,
                          );

                          return Padding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              0,
                              12,
                              index == filteredEntries.length - 1 ? 6 : 10,
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: _activityCardRadius,
                                border: Border.all(
                                  color: _activityCardBorderColor,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  12,
                                  12,
                                  12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.interaction.authorName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: _activityTitleTextStyle,
                                          ),
                                        ),
                                        _buildInteractionTypeBadge(typeLabel),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            createdAt,
                                            style: _activityMetaTextStyle,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _activitySurfaceColor,
                                        borderRadius: _activityInnerRadius,
                                      ),
                                      child: Text(
                                        item.interaction.message,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: _activityBodyTextStyle,
                                      ),
                                    ),
                                    if (_canReplyToInteraction(
                                      selected.source,
                                      selected.job,
                                      item.interaction,
                                    )) ...[
                                      const SizedBox(height: 2),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: IconButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _openInlineReplyComposer(
                                                  item,
                                                ),
                                          icon: const Icon(
                                            Icons.chat_bubble_outline,
                                            size: 18,
                                          ),
                                          tooltip: AppLocalizations.of(context)!.chatReply,
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (_isJobCompletedStatus(selected.job.status))
                                          _buildStatusBadge(AppLocalizations.of(context)!.chatStatusCompleted),
                                        _buildStatusBadge(
                                          item.interaction.status,
                                        ),
                                        if (item.interaction.expectedPrice !=
                                            null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEFF7EE),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              AppLocalizations.of(context)!.chatOfferBadge('${item.interaction.expectedPrice}', item.job.currency),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1F6C34),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    if (canAllow) ...[
                                      const SizedBox(height: 12),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: ElevatedButton.icon(
                                          onPressed: _busy
                                              ? null
                                              : () => _allowAndOpen(item),
                                          icon: const Icon(
                                            Icons.chat_bubble_outline,
                                            size: 16,
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          label: Text(AppLocalizations.of(context)!.chatsAllowChat),
                                        ),
                                      ),
                                    ],
                                    if (_isInlineComposerVisibleFor(
                                      item,
                                      parentReplyId: null,
                                    )) ...[
                                      const SizedBox(height: 10),
                                      _buildInlineReplyComposer(item),
                                    ],
                                    if (_collectThreadReplies(
                                      item,
                                    ).isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildRepliesPreview(item),
                                    ],
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (_canConfirmContractorInteraction(
                                          selected.source,
                                          selected.job,
                                          item.interaction,
                                        ))
                                          _buildDecisionActionButton(
                                            onPressed: _busy
                                                ? null
                                                : () =>
                                                      _confirmInteraction(item),
                                            icon: Icons.check_circle_rounded,
                                            label: AppLocalizations.of(context)!.commonSelect,
                                            backgroundColor: const Color(
                                              0xFF43B86D,
                                            ),
                                          ),
                                        if (_canRejectContractorInteraction(
                                          selected.source,
                                          selected.job,
                                          item.interaction,
                                        ))
                                          _buildDecisionActionButton(
                                            onPressed: _busy
                                                ? null
                                                : () =>
                                                      _rejectInteraction(item),
                                            icon: Icons.cancel_rounded,
                                            label: AppLocalizations.of(context)!.commonReject,
                                            backgroundColor: const Color(
                                              0xFFE74C3C,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            itemCount: groups.length,
            itemBuilder: (context, index) {
              final effectiveIndex = index;
              final group = groups[effectiveIndex];
              final latest = group.entries.first;
              final unseenCount = widget.approvalStore.unseenCount(
                group.entries,
              );
              final questionsCount = group.typeCount(
                JobInteractionType.comment,
              );
              final proposalsCount = group.typeCount(
                JobInteractionType.proposal,
              );
              final responsesCount = group.typeCount(
                JobInteractionType.response,
              );
              final latestDateTime = _formatDateTime(latest.createdAt);

              return Padding(
                padding: EdgeInsets.only(
                  bottom: effectiveIndex == groups.length - 1 ? 0 : 10,
                ),
                child: InkWell(
                  borderRadius: _activityCardRadius,
                  onTap: () => _openGroup(group),
                  child: Ink(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: _activityCardRadius,
                      border: Border.all(color: _activityCardBorderColor),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  group.job.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _activityTitleTextStyle,
                                ),
                              ),
                              if (unseenCount > 0)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3473B1),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    AppLocalizations.of(context)!.chatNewBadge(unseenCount),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.chevron_right,
                                color: Color(0xFF7D8CA5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildActivityCountChip(
                                label: AppLocalizations.of(context)!.chatChipQ,
                                value: questionsCount,
                              ),
                              _buildActivityCountChip(
                                label: AppLocalizations.of(context)!.chatChipP,
                                value: proposalsCount,
                              ),
                              _buildActivityCountChip(
                                label: AppLocalizations.of(context)!.chatChipR,
                                value: responsesCount,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${latest.interaction.authorName} • ${_typeLabel(latest.interaction.interactionType)} • $latestDateTime',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _activityMetaTextStyle,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _activitySurfaceColor,
                              borderRadius: _activityInnerRadius,
                            ),
                            child: Text(
                              latest.interaction.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _activityBodyTextStyle,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildStatusBadge(
                            _isJobCompletedStatus(group.job.status)
                                ? AppLocalizations.of(context)!.chatStatusCompleted
                                : latest.interaction.status,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _typeLabel(JobInteractionType type) {
    final l10n = AppLocalizations.of(context)!;
    switch (type) {
      case JobInteractionType.response:
        return l10n.chatsTypeResponse;
      case JobInteractionType.proposal:
        return l10n.chatsTypeProposal;
      case JobInteractionType.comment:
        return l10n.chatsTypeQuestion;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final l10n = AppLocalizations.of(context)!;
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final targetDay = DateUtils.dateOnly(local);
    final yesterday = today.subtract(const Duration(days: 1));

    if (targetDay == today) {
      return l10n.chatsTimeToday(_activityTimeFormat.format(local));
    }

    if (targetDay == yesterday) {
      return l10n.chatsTimeYesterday(_activityTimeFormat.format(local));
    }

    return _activityDateTimeFormat.format(local);
  }

  int _countByType(List<_ActivityEntry> entries, JobInteractionType type) {
    return entries
        .where((item) => item.interaction.interactionType == type)
        .length;
  }

  List<_ActivityEntry> _filteredEntries(List<_ActivityEntry> entries) {
    switch (_selectedInteractionsFilter) {
      case _ActivityInteractionsFilter.all:
        return entries;
      case _ActivityInteractionsFilter.comment:
        return entries
            .where(
              (item) =>
                  item.interaction.interactionType ==
                  JobInteractionType.comment,
            )
            .toList(growable: false);
      case _ActivityInteractionsFilter.proposal:
        return entries
            .where(
              (item) =>
                  item.interaction.interactionType ==
                  JobInteractionType.proposal,
            )
            .toList(growable: false);
      case _ActivityInteractionsFilter.response:
        return entries
            .where(
              (item) =>
                  item.interaction.interactionType ==
                  JobInteractionType.response,
            )
            .toList(growable: false);
    }
  }

  Widget _buildInteractionFilterRow({
    required int totalCount,
    required int questionsCount,
    required int proposalsCount,
    required int responsesCount,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterChip(_ActivityInteractionsFilter.all, l10n.chatFilterAll(totalCount)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildFilterChip(
              _ActivityInteractionsFilter.comment,
              l10n.chatFilterComments(questionsCount),
            ),
            _buildFilterChip(
              _ActivityInteractionsFilter.proposal,
              l10n.chatFilterProposals(proposalsCount),
            ),
            _buildFilterChip(
              _ActivityInteractionsFilter.response,
              l10n.chatFilterResponses(responsesCount),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterChip(_ActivityInteractionsFilter filter, String label) {
    final isSelected = _selectedInteractionsFilter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: GoogleFonts.balsamiqSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isSelected ? Colors.white : const Color(0xFF3473B1),
        ),
      ),
      selected: isSelected,
      onSelected: (_) {
        if (isSelected) {
          return;
        }
        setState(() {
          _selectedInteractionsFilter = filter;
        });
      },
      selectedColor: const Color(0xFF3473B1),
      backgroundColor: Colors.white,
      showCheckmark: false,
      side: const BorderSide(color: Color(0xFF3473B1)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    );
  }

  Widget _buildActivityCountChip({required String label, required int value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1FB),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF3473B1),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildInteractionTypeBadge(String typeLabel) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1FB),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Text(
        typeLabel,
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF3473B1),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final normalized = status.trim().toUpperCase();
    final isAccepted = normalized.contains('ACCEPT');
    final isRejected = normalized.contains('REJECT');
    final isPending = normalized.contains('PENDING');

    final Color bgColor;
    final Color fgColor;
    if (isAccepted) {
      bgColor = const Color(0xFFEAF7EE);
      fgColor = const Color(0xFF1F6C34);
    } else if (isRejected) {
      bgColor = const Color(0xFFFDEDED);
      fgColor = const Color(0xFFB3261E);
    } else if (isPending) {
      bgColor = const Color(0xFFFFF5E9);
      fgColor = const Color(0xFF9A5A00);
    } else {
      bgColor = const Color(0xFFEFF1F5);
      fgColor = const Color(0xFF516074);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fgColor,
        ),
      ),
    );
  }

  Widget _buildDecisionActionButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required Color backgroundColor,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          minimumSize: const Size(102, 38),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildRepliesPreview(_ActivityEntry entry) {
    final replies = _collectThreadReplies(entry);
    final byParent = <String?, List<_ThreadReplyItem>>{};
    for (final reply in replies) {
      byParent
          .putIfAbsent(reply.parentReplyId, () => <_ThreadReplyItem>[])
          .add(reply);
    }

    for (final bucket in byParent.values) {
      bucket.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    final rootReplies = byParent[null] ?? const <_ThreadReplyItem>[];
    final interactionId = entry.interaction.id;
    final rootExpanded = _expandedRootReplyInteractionIds.contains(
      interactionId,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: _activityInnerRadius,
        border: Border.all(color: const Color(0xFFE4E9F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: () {
              setState(() {
                if (rootExpanded) {
                  _expandedRootReplyInteractionIds.remove(interactionId);
                } else {
                  _expandedRootReplyInteractionIds.add(interactionId);
                }
              });
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(0, 24),
              foregroundColor: const Color(0xFF3473B1),
            ),
            child: Text(
              rootExpanded ? AppLocalizations.of(context)!.chatsHideReplies : AppLocalizations.of(context)!.chatsRepliesCount(rootReplies.length),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
          if (rootExpanded) ...[
            const SizedBox(height: 6),
            ...rootReplies.map(
              (reply) => _buildReplyNode(
                entry: entry,
                node: reply,
                byParent: byParent,
                depth: 0,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReplyNode({
    required _ActivityEntry entry,
    required _ThreadReplyItem node,
    required Map<String?, List<_ThreadReplyItem>> byParent,
    required int depth,
  }) {
    final children = byParent[node.id] ?? const <_ThreadReplyItem>[];
    final level = depth > 8 ? 8 : depth;
    final leftPadding = level * 12.0;
    final canReply = _canReplyToInteraction(
      entry.source,
      entry.job,
      entry.interaction,
    );
    final nodeKey = '${entry.interaction.id}:${node.id}';
    final isExpanded = _expandedReplyNodeKeys.contains(nodeKey);
    final isAuthorReply =
        node.replyToLabel.trim().toLowerCase() ==
        entry.job.ownerName.trim().toLowerCase();

    return Padding(
      padding: EdgeInsets.only(left: leftPadding, bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          border: depth == 0
              ? null
              : const Border(
                  left: BorderSide(color: Color(0xFFD7E3F5), width: 1),
                ),
        ),
        padding: EdgeInsets.only(left: depth == 0 ? 0 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE1E9F5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            node.label == 'Your Reply'
                                ? AppLocalizations.of(context)!.chatsYourReply
                                : node.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF3473B1),
                            ),
                          ),
                        ),
                        if (isAuthorReply) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFB9D6FF),
                              ),
                            ),
                            child: Text(
                              AppLocalizations.of(context)!.commonAuthor,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF3473B1),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _formatDateTime(node.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF6E7D93),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      node.message,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF2E3E55),
                      ),
                    ),
                    if (canReply) ...[
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            onPressed: _busy
                                ? null
                                : () => _openInlineReplyComposer(
                                    entry,
                                    parentReplyId: node.id,
                                  ),
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 16,
                            ),
                            tooltip: AppLocalizations.of(context)!.chatReply,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ],
                    if (_isInlineComposerVisibleFor(
                      entry,
                      parentReplyId: node.id,
                    )) ...[
                      const SizedBox(height: 6),
                      _buildInlineReplyComposer(
                        entry,
                        replyToLabel: node.replyToLabel,
                      ),
                    ],
                    if (children.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedReplyNodeKeys.remove(nodeKey);
                            } else {
                              _expandedReplyNodeKeys.add(nodeKey);
                            }
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(0, 24),
                          foregroundColor: const Color(0xFF3473B1),
                        ),
                        child: Text(
                          isExpanded
                              ? AppLocalizations.of(context)!.chatHideReplies
                              : AppLocalizations.of(context)!.chatRepliesCount(children.length),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isExpanded)
                        ...children.map(
                          (child) => _buildReplyNode(
                            entry: entry,
                            node: child,
                            byParent: byParent,
                            depth: depth + 1,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInlineReplyComposer(_ActivityEntry entry, {String? parentReplyId}) {
    setState(() {
      _activeReplyInteractionId = entry.interaction.id;
      _activeReplyParentReplyId = parentReplyId;
      _inlineReplyController.clear();
    });
  }

  bool _isInlineComposerVisibleFor(
    _ActivityEntry entry, {
    required String? parentReplyId,
  }) {
    return _activeReplyInteractionId == entry.interaction.id &&
        _activeReplyParentReplyId == parentReplyId;
  }

  Widget _buildInlineReplyComposer(
    _ActivityEntry entry, {
    String? replyToLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD9E2EF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inlineReplyController,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: replyToLabel == null
                    ? AppLocalizations.of(context)!.chatsWriteReplyHint
                    : AppLocalizations.of(context)!.chatsReplyToHint(replyToLabel),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            onPressed: _busy ? null : () => _sendInlineReply(entry),
            icon: const Icon(Icons.send_rounded, size: 18),
            tooltip: AppLocalizations.of(context)!.chatSend,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Future<void> _sendInlineReply(_ActivityEntry entry) async {
    final message = _inlineReplyController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorEnterMessage)));
      return;
    }

    final parentReplyId = _activeReplyParentReplyId;
    _inlineReplyController.clear();
    setState(() {
      _activeReplyInteractionId = null;
      _activeReplyParentReplyId = null;
    });

    await _replyToInteraction(entry, message, parentReplyId: parentReplyId);
  }

  List<_ThreadReplyItem> _collectThreadReplies(_ActivityEntry entry) {
    final interaction = entry.interaction;
    final items = <_ThreadReplyItem>[];
    final yourReplyLabel = AppLocalizations.of(context)!.chatYourReply;

    for (final reply in interaction.replies) {
      final text = reply.message.trim();
      if (text.isEmpty) continue;

      final isFromInteractionAuthor =
          reply.userId.trim() == interaction.userId.trim();
      final authorLabel =
          (reply.authorName != null && reply.authorName!.trim().isNotEmpty)
          ? reply.authorName!.trim()
          : interaction.authorName;
      final isMyReply = entry.job.isMine
          ? !isFromInteractionAuthor
          : isFromInteractionAuthor;

      items.add(
        _ThreadReplyItem(
          id: reply.id.isEmpty
              ? 'server_${interaction.id}_${reply.createdAt.microsecondsSinceEpoch}'
              : reply.id,
          parentReplyId:
              (reply.parentReplyId == null ||
                  reply.parentReplyId!.trim().isEmpty)
              ? null
              : reply.parentReplyId!.trim(),
          message: text,
          createdAt: reply.createdAt,
          label: isMyReply ? yourReplyLabel : authorLabel,
          replyToLabel:
              (reply.authorName != null && reply.authorName!.trim().isNotEmpty)
              ? reply.authorName!.trim()
              : interaction.authorName,
        ),
      );
    }

    if (interaction.replies.isEmpty &&
        interaction.replyMessage != null &&
        interaction.replyMessage!.trim().isNotEmpty) {
      items.add(
        _ThreadReplyItem(
          id: 'legacy_${interaction.id}',
          parentReplyId: null,
          message: interaction.replyMessage!.trim(),
          createdAt: interaction.repliedAt ?? interaction.createdAt,
          label: interaction.authorName,
          replyToLabel: interaction.authorName,
        ),
      );
    }

    final local =
        _localRepliesByInteractionId[interaction.id] ??
        const <_LocalReplyPreview>[];
    for (final reply in local) {
      final text = reply.message.trim();
      if (text.isEmpty) continue;

      items.add(
        _ThreadReplyItem(
          id: reply.id,
          parentReplyId: reply.parentReplyId,
          message: text,
          createdAt: reply.createdAt,
          label: reply.isMine ? yourReplyLabel : interaction.authorName,
          replyToLabel: interaction.authorName,
        ),
      );
    }

    final deduped = <String, _ThreadReplyItem>{};
    for (final item in items) {
      final key = item.id.startsWith('server_') || item.id.startsWith('legacy_')
          ? '${item.parentReplyId ?? ''}|${item.createdAt.toUtc().millisecondsSinceEpoch ~/ 60000}|${item.message.toLowerCase()}'
          : item.id;
      final existing = deduped[key];
      if (existing == null) {
        deduped[key] = item;
      } else if (existing.label != 'Your Reply' && item.label == 'Your Reply') {
        deduped[key] = item;
      }
    }

    return deduped.values.toList();
  }

  String _addLocalReply(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) {
    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    final entry = _LocalReplyPreview(
      id: localId,
      parentReplyId: parentReplyId,
      message: message,
      createdAt: DateTime.now(),
      isMine: true,
    );

    setState(() {
      final current = List<_LocalReplyPreview>.from(
        _localRepliesByInteractionId[interactionId] ??
            const <_LocalReplyPreview>[],
      );
      current.add(entry);
      _localRepliesByInteractionId[interactionId] = current;
    });

    return localId;
  }

  void _removeLocalReply(String interactionId, String localId) {
    if (!_localRepliesByInteractionId.containsKey(interactionId)) {
      return;
    }

    setState(() {
      final current = List<_LocalReplyPreview>.from(
        _localRepliesByInteractionId[interactionId] ??
            const <_LocalReplyPreview>[],
      );
      current.removeWhere((item) => item.id == localId);
      if (current.isEmpty) {
        _localRepliesByInteractionId.remove(interactionId);
      } else {
        _localRepliesByInteractionId[interactionId] = current;
      }
    });
  }

  bool _canConfirmContractorInteraction(
    _ActivitySource source,
    Job job,
    JobInteraction interaction,
  ) {
    if (_isJobCompletedStatus(job.status)) {
      return false;
    }

    if (!job.isMine) {
      return false;
    }

    if (source != _ActivitySource.job && source != _ActivitySource.market && source != _ActivitySource.service) {
      return false;
    }

    final isContractorCandidate =
        interaction.interactionType == JobInteractionType.response ||
        interaction.interactionType == JobInteractionType.proposal;
    if (!isContractorCandidate) {
      return false;
    }

    return !_isTerminalInteractionStatus(interaction.status);
  }

  bool _canRejectContractorInteraction(
    _ActivitySource source,
    Job job,
    JobInteraction interaction,
  ) {
    if (_isJobCompletedStatus(job.status)) {
      return false;
    }

    if (!job.isMine) {
      return false;
    }

    if (source != _ActivitySource.job && source != _ActivitySource.market && source != _ActivitySource.service) {
      return false;
    }

    final isContractorCandidate =
        interaction.interactionType == JobInteractionType.response ||
        interaction.interactionType == JobInteractionType.proposal;
    if (!isContractorCandidate) {
      return false;
    }

    final status = interaction.status.trim().toUpperCase();
    if (status == 'CONFIRMED' || status == 'ACCEPTED' || status == 'HIRED') {
      return false;
    }

    return !_isTerminalInteractionStatus(status);
  }

  bool _isTerminalInteractionStatus(String rawStatus) {
    final status = rawStatus.trim().toUpperCase();
    if (status.isEmpty) {
      return false;
    }

    const terminalStatuses = <String>{
      'CONFIRMED',
      'ACCEPTED',
      'HIRED',
      'REJECTED',
      'DECLINED',
      'CANCELLED',
      'CANCELED',
      'ARCHIVED',
      'COMPLETED',
      'CLOSED',
    };

    return terminalStatuses.contains(status);
  }

  bool _isJobCompletedStatus(String rawStatus) {
    final status = rawStatus.trim().toUpperCase();
    return status == 'COMPLETED' ||
        status == 'CLOSED' ||
        status == 'DONE' ||
        status == 'FINISHED';
  }

  bool _canReplyToInteraction(
    _ActivitySource source,
    Job job,
    JobInteraction interaction,
  ) {
    if (source == _ActivitySource.market || source == _ActivitySource.service) {
      return job.isMine && !_isTerminalInteractionStatus(interaction.status);
    }

    switch (interaction.interactionType) {
      case JobInteractionType.response:
      case JobInteractionType.proposal:
        return job.isMine;
      case JobInteractionType.comment:
        return true;
    }
  }

  Future<void> _replyToInteraction(
    _ActivityEntry entry,
    String message, {
    String? parentReplyId,
  }) async {
    final localReplyId = _addLocalReply(
      entry.interaction.id,
      message,
      parentReplyId: parentReplyId,
    );

    Future<void> action() {
      switch (entry.source) {
        case _ActivitySource.job:
          return getIt<ReplyToInteractionUseCase>()(
            ReplyToInteractionParams(
              interactionId: entry.interaction.id,
              message: message,
              parentReplyId: parentReplyId,
            ),
          ).then((_) {});
        case _ActivitySource.market:
          return getIt<ReplyToProductInteractionUseCase>()(
            ReplyToProductInteractionParams(
              interactionId: entry.interaction.id,
              message: message,
              parentReplyId: parentReplyId,
            ),
          ).then((_) {});
        case _ActivitySource.service:
          return getIt<ReplyToServiceInteractionUseCase>()(
            ReplyToServiceInteractionParams(
              interactionId: entry.interaction.id,
              message: message,
              parentReplyId: parentReplyId,
            ),
          ).then((_) {});
      }
    }

    await _runInteractionAction(
      action: action,
      successMessage: AppLocalizations.of(context)!.chatReplySent,
      onError: () => _removeLocalReply(entry.interaction.id, localReplyId),
    );
  }

  Future<void> _confirmInteraction(_ActivityEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(dialogContext)!.chatsConfirmContractorTitle),
        content: Text(
          AppLocalizations.of(dialogContext)!.chatsConfirmContractorMessage(entry.interaction.authorName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppLocalizations.of(dialogContext)!.commonCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppLocalizations.of(dialogContext)!.commonConfirm),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    Future<void> action() {
      switch (entry.source) {
        case _ActivitySource.job:
          return getIt<ConfirmContractorUseCase>()(
            ConfirmContractorParams(interactionId: entry.interaction.id),
          ).then((_) {});
        case _ActivitySource.market:
          return getIt<ConfirmProductInteractionUseCase>()(entry.interaction.id)
              .then((_) {});
        case _ActivitySource.service:
          return getIt<AcceptServiceInteractionUseCase>()(entry.interaction.id)
              .then((_) {});
      }
    }

    await _runInteractionAction(
      action: action,
      successMessage: AppLocalizations.of(context)!.chatContractorConfirmed,
    );
  }

  Future<void> _rejectInteraction(_ActivityEntry entry) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.cancel_outlined,
      title: l10n.commonRejectProposal,
      body: l10n.commonRejectProposalConfirm(entry.interaction.authorName),
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.commonReject,
    );

    if (!confirmed) return;

    Future<void> action() {
      switch (entry.source) {
        case _ActivitySource.job:
          return getIt<RejectContractorUseCase>()(
            RejectContractorParams(interactionId: entry.interaction.id),
          ).then((_) {});
        case _ActivitySource.market:
          return getIt<RejectProductInteractionUseCase>()(
            RejectProductInteractionParams(interactionId: entry.interaction.id),
          ).then((_) {});
        case _ActivitySource.service:
          return getIt<DeclineServiceInteractionUseCase>()(
            DeclineServiceInteractionParams(interactionId: entry.interaction.id),
          ).then((_) {});
      }
    }

    await _runInteractionAction(
      action: action,
      successMessage: AppLocalizations.of(context)!.chatProposalRejected,
    );
  }

  Future<void> _runInteractionAction({
    required Future<void> Function() action,
    required String successMessage,
    VoidCallback? onError,
  }) async {
    if (_busy) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await action();
      await _refresh();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
    } catch (error) {
      onError?.call();
      if (!mounted) {
        return;
      }
      final message = _extractActionError(error);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  String _extractActionError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message']?.toString();
        if (message != null && message.trim().isNotEmpty) {
          return message;
        }
      }
      if (error.message != null && error.message!.trim().isNotEmpty) {
        return error.message!;
      }
    }

    final raw = error.toString();
    if (raw.startsWith('Exception: ')) {
      return raw.substring('Exception: '.length);
    }
    return raw;
  }
}

class _ThreadReplyItem {
  final String id;
  final String? parentReplyId;
  final String message;
  final DateTime createdAt;
  final String label;
  final String replyToLabel;

  const _ThreadReplyItem({
    required this.id,
    required this.parentReplyId,
    required this.message,
    required this.createdAt,
    required this.label,
    required this.replyToLabel,
  });
}

class _LocalReplyPreview {
  final String id;
  final String? parentReplyId;
  final String message;
  final DateTime createdAt;
  final bool isMine;

  const _LocalReplyPreview({
    required this.id,
    required this.parentReplyId,
    required this.message,
    required this.createdAt,
    required this.isMine,
  });
}

// ─── Notifications tab body (embedded, no AppBar/Scaffold) ──────────────────

class _NotificationsTabBody extends StatelessWidget {
  const _NotificationsTabBody();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocBuilder<NotificationsBloc, NotificationsState>(
      builder: (context, state) {
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: NotificationFilterWidget(
                    showUnreadOnly: state.showUnreadOnly,
                    onChanged: (unreadOnly) => context
                        .read<NotificationsBloc>()
                        .add(LoadNotifications(unreadOnly: unreadOnly)),
                  ),
                ),
                if (state.unreadCount > 0)
                  TextButton(
                    onPressed: () => context
                        .read<NotificationsBloc>()
                        .add(const MarkAllNotificationsRead()),
                    child: Text(
                      l10n.notifMarkAllRead,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2E6DA4),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(child: _buildNotificationsBody(context, state, l10n)),
          ],
        );
      },
    );
  }

  Widget _buildNotificationsBody(
    BuildContext context,
    NotificationsState state,
    AppLocalizations l10n,
  ) {
    if (state.status == NotificationsStatus.loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF2E6DA4)));
    }
    if (state.status == NotificationsStatus.failure) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Color(0xFFEF4444)),
            const SizedBox(height: 12),
            Text(
              state.error ?? l10n.notifLoadFailed,
              style: AdaptiveFonts.soraLike(fontSize: 14, color: const Color(0xFF60778F)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.read<NotificationsBloc>().add(const RefreshNotifications()),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E6DA4),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }
    if (state.notifications.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.notifications_none_rounded, size: 64, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 12),
            Text(
              l10n.notificationsPagePlaceholder,
              style: AdaptiveFonts.soraLike(fontSize: 15, color: const Color(0xFF7A8EA4)),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFF2E6DA4),
      onRefresh: () async =>
          context.read<NotificationsBloc>().add(const RefreshNotifications()),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        itemCount: state.notifications.length,
        itemBuilder: (context, index) {
          final notification = state.notifications[index];
          return NotificationItem(
            notification: notification,
            onTap: () {
              if (!notification.isRead) {
                context.read<NotificationsBloc>().add(
                  MarkNotificationRead(notification.id),
                );
              }
              _navigateForNotification(context, notification.type, notification.data);
            },
          );
        },
      ),
    );
  }

  void _navigateForNotification(
    BuildContext context,
    String type,
    Map<String, dynamic>? data,
  ) {
    final d = data ?? {};

    if (type.startsWith('job.')) {
      final jobId = d['job_id']?.toString();
      if (jobId != null) context.push('/jobs/$jobId');
      return;
    }

    if (type.startsWith('market.')) {
      final productId = d['product_id']?.toString();
      if (productId != null) context.push('/market/products/$productId');
      return;
    }

    if (type.startsWith('service.')) {
      final serviceId = d['service_id']?.toString();
      if (serviceId != null) context.push('/services/$serviceId');
      return;
    }

    if (type.startsWith('chat.')) {
      final conversationId = d['conversation_id']?.toString();
      if (conversationId != null) context.push('/chat/$conversationId');
      return;
    }

    // review.*, system.* — stay on notifications tab
  }
}

class _ChatsTabs extends StatelessWidget {
  final _ChatTab activeTab;
  final ValueChanged<_ChatTab> onChanged;

  const _ChatsTabs({required this.activeTab, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child:         SizedBox(
          height: 56,
          child: Row(
            children: [
              Expanded(
                child: _TabButton(
                  label: AppLocalizations.of(context)!.chatsTabMessages,
                  isActive: activeTab == _ChatTab.messages,
                  onTap: () => onChanged(_ChatTab.messages),
                ),
              ),
              Expanded(
                child: BlocBuilder<NotificationsBloc, NotificationsState>(
                  builder: (context, notifState) => _TabButton(
                    label: AppLocalizations.of(context)!.notificationsTitle,
                    isActive: activeTab == _ChatTab.activity,
                    onTap: () => onChanged(_ChatTab.activity),
                    badgeCount: notifState.unreadCount,
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final int badgeCount;

  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF2E6DA4) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Text(
                  label,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 19,
                    color: isActive ? Colors.white : const Color(0xFF55708A),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                if (badgeCount > 0)
                  Positioned(
                    top: -6,
                    right: -14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaddedChatsSearchBar extends StatelessWidget {
  const _PaddedChatsSearchBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFD6E0EA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A6D86A0),
              offset: Offset(0, 2),
              blurRadius: 8,
            ),
          ],
        ),
        child: TextField(
          style: AdaptiveFonts.imFellDwPicaLike(
            fontSize: 16,
            color: const Color(0xFF2A3F57),
          ),
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context)!.chatsSearchHint,
            hintStyle: AdaptiveFonts.imFellDwPicaLike(
              fontSize: 16,
              color: const Color(0xFF7A8EA4),
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF5E748C)),
            filled: true,
            fillColor: Colors.transparent,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityEntry {
  final _ActivitySource source;
  final Job job;
  final JobInteraction interaction;

  const _ActivityEntry({
    required this.source,
    required this.job,
    required this.interaction,
  });

  DateTime get createdAt => interaction.createdAt;
}

class _ActivityGroup {
  final _ActivitySource source;
  final Job job;
  final List<_ActivityEntry> entries;

  const _ActivityGroup({
    required this.source,
    required this.job,
    required this.entries,
  });

  DateTime get lastActivityAt => entries.first.createdAt;

  int typeCount(JobInteractionType type) {
    return entries
        .where((item) => item.interaction.interactionType == type)
        .length;
  }
}

class _ChatApprovalStore {
  static const _allowedInteractionsKey = 'chat_allowed_interactions_v1';
  static const _interactionToConversationKey =
      'chat_interaction_to_conversation_v1';
  static const _seenActivityInteractionsKey =
      'chat_seen_activity_interactions_v1';

  final SharedPreferences _preferences;

  const _ChatApprovalStore(this._preferences);

  bool isAllowed(String interactionId) {
    final items = _preferences.getStringList(_allowedInteractionsKey) ?? [];
    return items.contains(interactionId);
  }

  int unseenCount(List<_ActivityEntry> entries) {
    final seen =
        _preferences.getStringList(_seenActivityInteractionsKey) ??
        const <String>[];
    final seenSet = seen.toSet();
    var unseen = 0;
    for (final item in entries) {
      if (!seenSet.contains(item.interaction.id)) {
        unseen += 1;
      }
    }
    return unseen;
  }

  Future<void> markSeen(List<String> interactionIds) async {
    if (interactionIds.isEmpty) {
      return;
    }

    final current =
        _preferences.getStringList(_seenActivityInteractionsKey) ??
        const <String>[];
    final merged = <String>{...current, ...interactionIds}.toList();
    await _preferences.setStringList(_seenActivityInteractionsKey, merged);
  }

  String? getConversationIdByInteraction(String interactionId) {
    final raw = _preferences.getString(_interactionToConversationKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) {
        return null;
      }

      final value = data[interactionId];
      if (value == null) {
        return null;
      }

      final mapped = value.toString();
      return mapped.isEmpty ? null : mapped;
    } catch (_) {
      return null;
    }
  }

  Future<void> allow({
    required String interactionId,
    required String conversationId,
  }) async {
    final current = _preferences.getStringList(_allowedInteractionsKey) ?? [];
    if (!current.contains(interactionId)) {
      current.add(interactionId);
      await _preferences.setStringList(_allowedInteractionsKey, current);
    }

    final raw = _preferences.getString(_interactionToConversationKey);
    Map<String, dynamic> mapping = <String, dynamic>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          mapping = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }

    mapping[interactionId] = conversationId;
    await _preferences.setString(
      _interactionToConversationKey,
      jsonEncode(mapping),
    );
  }
}
