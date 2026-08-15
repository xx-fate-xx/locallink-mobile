import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_all_notifications_read_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/get_notifications_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_notification_as_read_usecase.dart';
import 'package:locallink/features/notifications/presentation/bloc/notifications_bloc.dart';
import 'package:locallink/features/notifications/presentation/widgets/notification_filter_widget.dart';
import 'package:locallink/features/notifications/presentation/widgets/notification_item.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsBloc(
        getNotifications: getIt<GetNotificationsUseCase>(),
        markAsRead: getIt<MarkNotificationAsReadUseCase>(),
        markAllAsRead: getIt<MarkAllNotificationsReadUseCase>(),
      )..add(const LoadNotifications()),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F5FA),
        elevation: 0,
        title: Text(
          l10n.notificationsTitle,
          style: AdaptiveFonts.soraLike(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Color(0xFF1E3552),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          BlocBuilder<NotificationsBloc, NotificationsState>(
            builder: (context, state) {
              if (state.unreadCount == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () =>
                    context.read<NotificationsBloc>().add(const MarkAllNotificationsRead()),
                child: Text(
                  l10n.notifMarkAllRead,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF2E6DA4),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationsBloc, NotificationsState>(
        builder: (context, state) {
          return Column(
            children: [
              NotificationFilterWidget(
                showUnreadOnly: state.showUnreadOnly,
                onChanged: (unreadOnly) => context
                    .read<NotificationsBloc>()
                    .add(LoadNotifications(unreadOnly: unreadOnly)),
              ),
              Expanded(child: _buildBody(context, state, l10n)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationsState state,
    AppLocalizations l10n,
  ) {
    if (state.status == NotificationsStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2E6DA4)),
      );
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
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                color: const Color(0xFF60778F),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  context.read<NotificationsBloc>().add(const RefreshNotifications()),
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
            const Icon(
              Icons.notifications_none_rounded,
              size: 64,
              color: Color(0xFFD8E2ED),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.notificationsPagePlaceholder,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF2E6DA4),
      onRefresh: () async {
        context.read<NotificationsBloc>().add(const RefreshNotifications());
      },
      child: ListView.separated(
        itemCount: state.notifications.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          color: Color(0xFFD8E2ED),
          indent: 70,
        ),
        itemBuilder: (context, index) {
          final notification = state.notifications[index];
          return NotificationItem(
            notification: notification,
            onTap: () {
              if (!notification.isRead) {
                context
                    .read<NotificationsBloc>()
                    .add(MarkNotificationRead(notification.id));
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

    // review.*, system.*, test.* — stay on notifications page
  }
}
