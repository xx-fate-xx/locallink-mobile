import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/app/theme/app_colors.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/core/utils/logger.dart';
import 'package:locallink/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/presentation/pages/conversations_page.dart';
import 'package:locallink/features/chat/presentation/navigation/chat_navigation_guard.dart';
import 'package:locallink/features/chat/presentation/services/chat_detail_presence.dart';
import 'package:locallink/features/chat/presentation/services/chat_realtime_service.dart';
import 'package:locallink/features/chat/presentation/services/chat_unread_sync_bus.dart';
import 'package:locallink/features/chat/domain/usecases/get_conversations_usecase.dart';
import 'package:locallink/features/jobs/presentation/pages/jobs_page.dart';
import 'package:locallink/features/map/presentation/pages/map_page.dart';
import 'package:locallink/features/map/presentation/state/map_startup_gate.dart';
import 'package:locallink/features/market/presentation/pages/products_page.dart';
import 'package:locallink/features/profile/presentation/pages/profile_page.dart';
import 'package:locallink/features/services/presentation/pages/services_page.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/widgets/swipe_pull_tab_switcher.dart';
import '../widgets/custom_bottom_nav_bar.dart';
import '../widgets/plus_actions_sheet.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  static const int _branchCount = 6;
  static const Set<String> _rootTabPaths = {
    RouteNames.map,
    RouteNames.jobs,
    RouteNames.market,
    RouteNames.services,
    RouteNames.conversations,
    RouteNames.profile,
  };

  Timer? _unreadPollTimer;
  Timer? _realtimeUnreadDeferredTimer;
  StreamSubscription<ChatRealtimeEvent>? _chatRealtimeSubscription;
  StreamSubscription<String>? _chatUnreadSyncBusSubscription;
  int _chatUnreadCount = 0;
  int _chatBadgePulseTick = 0;
  bool _isUnreadLoading = false;
  bool _hasQueuedUnreadRefresh = false;
  bool _hasPendingRealtimeUnreadSync = false;
  DateTime? _lastUnreadLoadAt;
  DateTime? _lastRealtimeUnreadSyncAt;
  DateTime? _lastHireNoticeAt;
  String? _lastHireNoticeKey;
  int _unreadSyncSeq = 0;
  final GlobalKey _activeBranchSnapshotKey = GlobalKey();
  final Map<int, Uint8List> _branchSnapshots = <int, Uint8List>{};
  Timer? _mapThrottleReleaseTimer;
  bool _snapshotInFlight = false;
  int? _lastObservedCurrentIndex;

  bool _isAuthenticated() {
    try {
      return context.read<AuthBloc>().state is AuthAuthenticated;
    } catch (_) {
      return false;
    }
  }

  static const Duration _unreadDebounce = Duration(seconds: 4);
  static const Duration _realtimeUnreadMinInterval = Duration(seconds: 2);
  static const Duration _hireNoticeDedupWindow = Duration(seconds: 5);

  Future<void> _showHireNoticeDialog(ChatRealtimeEvent event) async {
    if (!mounted) {
      return;
    }

    final notice = (event.noticeMessage ?? '').trim();
    if (notice.isEmpty) {
      return;
    }

    final dedupKey = [
      event.type,
      event.interactionId ?? '',
      event.conversationId ?? '',
      notice,
    ].join('|');

    final now = DateTime.now();
    if (_lastHireNoticeKey == dedupKey &&
        _lastHireNoticeAt != null &&
        now.difference(_lastHireNoticeAt!) < _hireNoticeDedupWindow) {
      return;
    }

    _lastHireNoticeKey = dedupKey;
    _lastHireNoticeAt = now;

    final conversationId = int.tryParse(event.conversationId ?? '');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.commonContractorConfirmed),
        content: Text(notice),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context)!.commonClose),
          ),
          if (conversationId != null)
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                final targetPath = '/chat/$conversationId';
                final currentPath = GoRouterState.of(context).uri.path;
                if (currentPath != targetPath) {
                  unawaited(
                    ChatNavigationGuard.pushChat(
                      context,
                      conversationId: '$conversationId',
                      title: event.jobTitle?.trim().isNotEmpty == true
                          ? event.jobTitle!.trim()
                          : AppLocalizations.of(context)!.routeChat,
                    ),
                  );
                }
              },
              child: Text(AppLocalizations.of(context)!.mainOpenChat),
            ),
        ],
      ),
    );
  }

  bool _isChatDetailVisible() {
    try {
      final path = GoRouterState.of(context).uri.path;
      return path.startsWith('/chat/');
    } catch (_) {
      return false;
    }
  }

  bool _isConversationsListVisible() {
    try {
      final path = GoRouterState.of(context).uri.path;
      return path == '/chat';
    } catch (_) {
      return false;
    }
  }

  void _scheduleDeferredRealtimeUnreadSync() {
    final timer = _realtimeUnreadDeferredTimer;
    if (timer != null && timer.isActive) {
      return;
    }

    final now = DateTime.now();
    final lastSync = _lastRealtimeUnreadSyncAt;
    final elapsed = lastSync == null
        ? _realtimeUnreadMinInterval
        : now.difference(lastSync);
    final delay = elapsed >= _realtimeUnreadMinInterval
        ? Duration.zero
        : _realtimeUnreadMinInterval - elapsed;

    _realtimeUnreadDeferredTimer = Timer(delay, () {
      if (!mounted) {
        return;
      }

      if (!_hasPendingRealtimeUnreadSync) {
        return;
      }

      if (widget.navigationShell.currentIndex == 4) {
        return;
      }

      _hasPendingRealtimeUnreadSync = false;
      _lastRealtimeUnreadSyncAt = DateTime.now();
      unawaited(_loadUnreadCount(force: true, reason: 'realtime:deferred'));
    });
  }

  void _applyUnreadCount(int totalUnread) {
    if (!mounted) {
      return;
    }

    if (totalUnread != _chatUnreadCount) {
      setState(() {
        if (totalUnread > _chatUnreadCount) {
          _chatBadgePulseTick++;
        }
        _chatUnreadCount = totalUnread;
      });
    }
  }

  bool _isOnRootTabPath() {
    try {
      final path = GoRouterState.of(context).uri.path;
      return _rootTabPaths.contains(path);
    } catch (_) {
      return false;
    }
  }

  void _scheduleSnapshotCapture(int branchIndex) {
    if (branchIndex == 0) {
      return;
    }

    if (_snapshotInFlight) {
      return;
    }

    _snapshotInFlight = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final renderObject = _activeBranchSnapshotKey.currentContext
            ?.findRenderObject();
        if (renderObject is! RenderRepaintBoundary || !mounted) {
          return;
        }

        if (renderObject.debugNeedsPaint) {
          return;
        }

        final pixelRatio = MediaQuery.of(
          context,
        ).devicePixelRatio.clamp(0.6, 1.0);
        final image = await renderObject.toImage(pixelRatio: pixelRatio);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null || !mounted) {
            return;
          }

          final bytes = data.buffer.asUint8List();
          setState(() {
            _branchSnapshots[branchIndex] = bytes;
          });
        } finally {
          image.dispose();
        }
      } catch (_) {
        // Best effort preview capture.
      } finally {
        _snapshotInFlight = false;
      }
    });
  }

  Future<void> _captureCurrentBranchNow(int branchIndex) async {
    if (branchIndex == 0) {
      return;
    }

    if (_snapshotInFlight || !mounted) {
      return;
    }

    final renderObject = _activeBranchSnapshotKey.currentContext
        ?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      return;
    }

    if (renderObject.debugNeedsPaint) {
      return;
    }

    _snapshotInFlight = true;
    try {
      final pixelRatio = MediaQuery.of(
        context,
      ).devicePixelRatio.clamp(0.6, 1.0);
      final image = await renderObject.toImage(pixelRatio: pixelRatio);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null || !mounted) {
          return;
        }

        final bytes = data.buffer.asUint8List();
        setState(() {
          _branchSnapshots[branchIndex] = bytes;
        });
      } finally {
        image.dispose();
      }
    } catch (_) {
      // Best effort preview capture.
    } finally {
      _snapshotInFlight = false;
    }
  }

  void _scheduleSettledSnapshotCapture(int branchIndex) {
    if (branchIndex == 0) {
      return;
    }

    const delays = <Duration>[
      Duration(milliseconds: 700),
      Duration(milliseconds: 1600),
      Duration(milliseconds: 3000),
    ];

    for (final delay in delays) {
      Future<void>.delayed(delay, () {
        if (!mounted) {
          return;
        }
        if (widget.navigationShell.currentIndex != branchIndex) {
          return;
        }
        _scheduleSnapshotCapture(branchIndex);
      });
    }
  }

  Widget _buildInitialBranchPreview(int branchIndex) {
    switch (branchIndex) {
      case 0:
        return _buildMapPreviewPlaceholder();
      case 1:
        return const JobsPage();
      case 2:
        return const ProductsPage();
      case 3:
        return const ServicesPage();
      case 4:
        return const ConversationsPage();
      case 5:
      default:
        return const ProfilePage();
    }
  }

  Widget _buildMapPreviewPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD7E8D0), Color(0xFFBFD9E8), Color(0xFFE9E2CB)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.map_rounded, size: 42, color: Color(0xFF2F4A55)),
      ),
    );
  }

  Widget _buildSnapshotPreview({required int targetBranchIndex}) {
    if (targetBranchIndex == 0) {
      // Keep map-target preview strictly opaque to avoid compositor residue
      // appearing through transparent hybrid map layers after the switch.
      return const IgnorePointer(child: ColoredBox(color: Color(0xFF0F1115)));
    }

    final bytes = _branchSnapshots[targetBranchIndex];
    if (bytes == null) {
      return IgnorePointer(
        child: TickerMode(
          enabled: false,
          child: _buildInitialBranchPreview(targetBranchIndex),
        ),
      );
    }

    return IgnorePointer(
      child: Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
      ),
    );
  }

  Future<void> _loadUnreadCount({
    bool force = false,
    String reason = 'unknown',
  }) async {
    if (!_isAuthenticated()) {
      _applyUnreadCount(0);
      return;
    }

    if (_isUnreadLoading) {
      if (force) {
        _hasQueuedUnreadRefresh = true;
        if (AppLogger.isChatVerboseEnabled) {
          AppLogger.d('💬 unreadSync queued reason=$reason force=$force');
        }
      }
      return;
    }

    final now = DateTime.now();
    if (!force &&
        _lastUnreadLoadAt != null &&
        now.difference(_lastUnreadLoadAt!) < _unreadDebounce) {
      return;
    }

    _lastUnreadLoadAt = now;
    final stopwatch = Stopwatch()..start();

    _isUnreadLoading = true;
    try {
      if (AppLogger.isChatVerboseEnabled) {
        AppLogger.d('💬 unreadSync start reason=$reason force=$force');
      }
      final Either<Failure, List<Conversation>> result =
          await getIt<GetConversationsUseCase>()(const NoParams());

      if (!mounted) {
        return;
      }

      result.fold((_) {}, (conversations) {
        final totalUnread = conversations.fold<int>(
          0,
          (sum, item) => sum + item.unreadCount,
        );
        if (AppLogger.isChatVerboseEnabled) {
          AppLogger.d(
            '💬 unreadSync done reason=$reason unread=$totalUnread in ${stopwatch.elapsedMilliseconds}ms',
          );
        }
        _applyUnreadCount(totalUnread);
      });
    } finally {
      _isUnreadLoading = false;
      if (_hasQueuedUnreadRefresh) {
        _hasQueuedUnreadRefresh = false;
        unawaited(_loadUnreadCount(force: true, reason: 'queued'));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatRealtimeSubscription = getIt<ChatRealtimeService>().events.listen((
      event,
    ) {
      if (!_isAuthenticated()) {
        return;
      }

      if (event.type == 'job.hired') {
        unawaited(_showHireNoticeDialog(event));
        return;
      }

      final syncSeq = ++_unreadSyncSeq;
      if (AppLogger.isChatVerboseEnabled) {
        AppLogger.d(
          '💬 realtime#$syncSeq type=${event.type} conv=${event.conversationId} msg=${event.messageId} unreadTotal=${event.unreadTotal}',
        );
      }

      final hasSignal =
          (event.messageId != null && event.messageId!.isNotEmpty) ||
          event.unreadTotal != null;
      if (!hasSignal) {
        return;
      }

      final unreadTotal = event.unreadTotal;
      if (unreadTotal != null) {
        _applyUnreadCount(unreadTotal);
      }

      final isChatDetailVisible =
          ChatDetailPresence.isOpen && _isChatDetailVisible();
      if (isChatDetailVisible) {
        return;
      }

      final lastRealtimeSync = _lastRealtimeUnreadSyncAt;
      final now = DateTime.now();
      if (lastRealtimeSync != null &&
          now.difference(lastRealtimeSync) < _realtimeUnreadMinInterval) {
        _hasPendingRealtimeUnreadSync = true;
        _scheduleDeferredRealtimeUnreadSync();
        return;
      }
      _lastRealtimeUnreadSyncAt = now;

      unawaited(
        _loadUnreadCount(force: true, reason: 'realtime#$syncSeq:immediate'),
      );
    });
    _loadUnreadCount(reason: 'init');
    _chatUnreadSyncBusSubscription = ChatUnreadSyncBus.events.listen((reason) {
      if (!mounted) {
        return;
      }

      if (reason.startsWith('chat-disposed:')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          unawaited(
            _loadUnreadCount(force: true, reason: 'bus:$reason:post-frame'),
          );
        });
        return;
      }

      if (widget.navigationShell.currentIndex != 4) {
        if (ChatDetailPresence.isOpen) {
          return;
        }
        unawaited(_loadUnreadCount(force: true, reason: 'bus:$reason'));
        return;
      }

      if (_isConversationsListVisible() && !_isChatDetailVisible()) {
        unawaited(_loadUnreadCount(force: true, reason: 'bus:$reason'));
      }
    });

    _unreadPollTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!_isAuthenticated()) {
        return;
      }

      if (widget.navigationShell.currentIndex == 4) {
        return;
      }
      _loadUnreadCount(reason: 'poll');
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUnreadCount(reason: 'resume');
    }
  }

  @override
  void dispose() {
    _mapThrottleReleaseTimer?.cancel();
    _unreadPollTimer?.cancel();
    _realtimeUnreadDeferredTimer?.cancel();
    _chatRealtimeSubscription?.cancel();
    _chatUnreadSyncBusSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    String reselectTargetForIndex(int index) {
      final root = switch (index) {
        0 => RouteNames.map,
        1 => RouteNames.jobs,
        2 => RouteNames.market,
        3 => RouteNames.services,
        4 => RouteNames.conversations,
        _ => RouteNames.profile,
      };

      if (index == 1 || index == 2 || index == 3) {
        final token = DateTime.now().microsecondsSinceEpoch.toString();
        return '$root?reset=1&returnToken=$token';
      }

      return root;
    }

    void goBranch(int index) {
      final currentIndex = widget.navigationShell.currentIndex;
      if (index == currentIndex) {
        context.go(reselectTargetForIndex(index));
        return;
      }

      // Throttle map rendering immediately when leaving map tab to reduce
      // transition jank on weaker devices.
      if (currentIndex == 0 && index != 0) {
        _mapThrottleReleaseTimer?.cancel();
        if (!mapBackgroundThrottleGate.value) {
          mapBackgroundThrottleGate.value = true;
        }
      }

      // Keep map throttled for a short moment when coming back so tab switch
      // animation finishes before heavy renderer options are restored.
      if (currentIndex != 0 && index == 0) {
        _mapThrottleReleaseTimer?.cancel();
        mapBackgroundThrottleGate.value = true;
        _mapThrottleReleaseTimer = Timer(const Duration(milliseconds: 420), () {
          if (!mounted) return;
          if (widget.navigationShell.currentIndex == 0) {
            mapBackgroundThrottleGate.value = false;
          }
        });
      }

      if (index != currentIndex) {
        unawaited(_captureCurrentBranchNow(currentIndex));
      }

      widget.navigationShell.goBranch(index, initialLocation: false);
    }

    final currentIndex = widget.navigationShell.currentIndex;
    final shouldThrottleMapInBackground =
        currentIndex != 0 && !(_mapThrottleReleaseTimer?.isActive ?? false);
    if (mapBackgroundThrottleGate.value != shouldThrottleMapInBackground) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          mapBackgroundThrottleGate.value = shouldThrottleMapInBackground;
        }
      });
    }
    final previousIndex = (currentIndex - 1 + _branchCount) % _branchCount;
    final nextIndex = (currentIndex + 1) % _branchCount;
    final isMapBranchActive = currentIndex == 0;
    final isOnRootTabPath = _isOnRootTabPath();
    final isCurrentTopRoute = ModalRoute.of(context)?.isCurrent ?? true;
    if (_lastObservedCurrentIndex != currentIndex) {
      _lastObservedCurrentIndex = currentIndex;
      _scheduleSnapshotCapture(currentIndex);
      _scheduleSettledSnapshotCapture(currentIndex);
    }

    final navigationShell = RepaintBoundary(
      key: _activeBranchSnapshotKey,
      child: widget.navigationShell,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: mapRoutePlannerSheetOpen,
      builder: (context, isRoutePlannerOpen, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: mapFilterSheetOpen,
          builder: (context, isFilterSheetOpen, _) {
            final isMapRootTab =
                isOnRootTabPath &&
                currentIndex == 0 &&
                isCurrentTopRoute &&
                !isRoutePlannerOpen &&
                !isFilterSheetOpen; // Hide FAB when filter sheet is open

            final body = !isOnRootTabPath
                ? navigationShell
                : isMapBranchActive
                ? navigationShell
                : SwipePullTabSwitcher(
                    maxPullPx: screenWidth,
                    onSwipeLeft: () => goBranch(nextIndex),
                    onSwipeRight: () => goBranch(previousIndex),
                    leftPreviewBuilder: nextIndex == 0
                        ? null
                        : (_) => _buildSnapshotPreview(
                            targetBranchIndex: nextIndex,
                          ),
                    rightPreviewBuilder: previousIndex == 0
                        ? null
                        : (_) => _buildSnapshotPreview(
                            targetBranchIndex: previousIndex,
                          ),
                    child: navigationShell,
                  );

            return Scaffold(
              backgroundColor: AppColors.backgroundLight,
              body: body,
              floatingActionButtonLocation:
                  FloatingActionButtonLocation.centerDocked,
              floatingActionButton: isMapRootTab
                  ? GestureDetector(
                      key: const ValueKey('plus_action_button'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showPlusActionsSheet(context),
                      child: SizedBox(
                        width: 75,
                        height: 75,
                        child: SvgPicture.asset(
                          'assets/icons/nav_plus_button.svg',
                          fit: BoxFit.contain,
                        ),
                      ),
                    )
                  : null,
              bottomNavigationBar: CustomBottomNavBar(
                currentIndex: widget.navigationShell.currentIndex,
                showPlusButton: isMapRootTab,
                chatUnreadCount: _chatUnreadCount,
                chatBadgePulseTick: _chatBadgePulseTick,
                onTap: (index) {
                  goBranch(index);
                },
              ),
            );
          },
        );
      },
    );
  }
}
