import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:locallink/features/notifications/domain/entities/notification.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_all_notifications_read_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/get_notifications_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_notification_as_read_usecase.dart';

// ─────────────────────────────────────────────────────────────
// Events
// ─────────────────────────────────────────────────────────────

abstract class NotificationsEvent extends Equatable {
  const NotificationsEvent();
  @override
  List<Object?> get props => [];
}

class LoadNotifications extends NotificationsEvent {
  final bool unreadOnly;
  const LoadNotifications({this.unreadOnly = false});
  @override
  List<Object?> get props => [unreadOnly];
}

class RefreshNotifications extends NotificationsEvent {
  const RefreshNotifications();
}

class MarkNotificationRead extends NotificationsEvent {
  final String id;
  const MarkNotificationRead(this.id);
  @override
  List<Object?> get props => [id];
}

class MarkAllNotificationsRead extends NotificationsEvent {
  const MarkAllNotificationsRead();
}

// ─────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────

enum NotificationsStatus { initial, loading, success, failure }

class NotificationsState extends Equatable {
  final NotificationsStatus status;
  final List<AppNotification> notifications;
  final int unreadCount;
  final String? error;
  final bool showUnreadOnly;

  const NotificationsState({
    this.status = NotificationsStatus.initial,
    this.notifications = const [],
    this.unreadCount = 0,
    this.error,
    this.showUnreadOnly = false,
  });

  NotificationsState copyWith({
    NotificationsStatus? status,
    List<AppNotification>? notifications,
    int? unreadCount,
    String? error,
    bool? showUnreadOnly,
  }) =>
      NotificationsState(
        status: status ?? this.status,
        notifications: notifications ?? this.notifications,
        unreadCount: unreadCount ?? this.unreadCount,
        error: error,
        showUnreadOnly: showUnreadOnly ?? this.showUnreadOnly,
      );

  @override
  List<Object?> get props => [status, notifications, unreadCount, error, showUnreadOnly];
}

// ─────────────────────────────────────────────────────────────
// Bloc
// ─────────────────────────────────────────────────────────────

class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  final GetNotificationsUseCase _getNotifications;
  final MarkNotificationAsReadUseCase _markAsRead;
  final MarkAllNotificationsReadUseCase _markAllAsRead;

  NotificationsBloc({
    required GetNotificationsUseCase getNotifications,
    required MarkNotificationAsReadUseCase markAsRead,
    required MarkAllNotificationsReadUseCase markAllAsRead,
  })  : _getNotifications = getNotifications,
        _markAsRead = markAsRead,
        _markAllAsRead = markAllAsRead,
        super(const NotificationsState()) {
    on<LoadNotifications>(_onLoad);
    on<RefreshNotifications>(_onRefresh);
    on<MarkNotificationRead>(_onMarkRead);
    on<MarkAllNotificationsRead>(_onMarkAllRead);
  }

  Future<void> _onLoad(
    LoadNotifications event,
    Emitter<NotificationsState> emit,
  ) async {
    emit(state.copyWith(
      status: NotificationsStatus.loading,
      showUnreadOnly: event.unreadOnly,
    ));
    final result = await _getNotifications(
      GetNotificationsParams(unreadOnly: event.unreadOnly),
    );
    result.fold(
      (failure) => emit(state.copyWith(
        status: NotificationsStatus.failure,
        error: failure.message,
      )),
      (items) => emit(state.copyWith(
        status: NotificationsStatus.success,
        notifications: items,
        unreadCount: items.where((n) => !n.isRead).length,
      )),
    );
  }

  Future<void> _onRefresh(
    RefreshNotifications event,
    Emitter<NotificationsState> emit,
  ) async {
    final result = await _getNotifications(
      GetNotificationsParams(unreadOnly: state.showUnreadOnly),
    );
    result.fold(
      (_) {/* silently ignore refresh failure */},
      (items) => emit(state.copyWith(
        status: NotificationsStatus.success,
        notifications: items,
        unreadCount: items.where((n) => !n.isRead).length,
      )),
    );
  }

  Future<void> _onMarkRead(
    MarkNotificationRead event,
    Emitter<NotificationsState> emit,
  ) async {
    final result = await _markAsRead(event.id);
    result.fold(
      (_) {/* ignore */},
      (_) {
        final updated = state.notifications.map((n) {
          if (n.id == event.id) {
            return AppNotification(
              id: n.id,
              type: n.type,
              title: n.title,
              body: n.body,
              data: n.data,
              isRead: true,
              readAt: DateTime.now(),
              createdAt: n.createdAt,
            );
          }
          return n;
        }).toList();
        emit(state.copyWith(
          notifications: updated,
          unreadCount: updated.where((n) => !n.isRead).length,
        ));
      },
    );
  }

  Future<void> _onMarkAllRead(
    MarkAllNotificationsRead event,
    Emitter<NotificationsState> emit,
  ) async {
    final result = await _markAllAsRead();
    result.fold(
      (_) {/* ignore */},
      (_) {
        final now = DateTime.now();
        final updated = state.notifications.map((n) {
          if (!n.isRead) {
            return AppNotification(
              id: n.id,
              type: n.type,
              title: n.title,
              body: n.body,
              data: n.data,
              isRead: true,
              readAt: now,
              createdAt: n.createdAt,
            );
          }
          return n;
        }).toList();
        emit(state.copyWith(notifications: updated, unreadCount: 0));
      },
    );
  }
}


