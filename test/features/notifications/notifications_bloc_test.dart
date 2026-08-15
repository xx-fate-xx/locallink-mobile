import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/features/notifications/domain/entities/notification.dart';
import 'package:locallink/features/notifications/domain/usecases/delete_notification_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/get_notifications_usecase.dart';
import 'package:locallink/features/notifications/domain/usecases/mark_notification_as_read_usecase.dart';
import 'package:locallink/features/notifications/presentation/bloc/notifications_bloc.dart';

import 'notifications_bloc_test.mocks.dart';

// ─── test data ────────────────────────────────────────────────

AppNotification makeNotification({
  String id = '1',
  String type = 'job.hired',
  String title = 'Test',
  String body = 'Body',
  bool isRead = false,
}) =>
    AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      isRead: isRead,
      createdAt: DateTime(2026, 1, 1),
    );

// ─────────────────────────────────────────────────────────────

@GenerateMocks([
  GetNotificationsUseCase,
  MarkNotificationAsReadUseCase,
  MarkAllNotificationsReadUseCase,
])
void main() {
  late MockGetNotificationsUseCase mockGetNotifications;
  late MockMarkNotificationAsReadUseCase mockMarkAsRead;
  late MockMarkAllNotificationsReadUseCase mockMarkAllAsRead;

  setUp(() {
    mockGetNotifications = MockGetNotificationsUseCase();
    mockMarkAsRead = MockMarkNotificationAsReadUseCase();
    mockMarkAllAsRead = MockMarkAllNotificationsReadUseCase();
  });

  NotificationsBloc makeBloc() => NotificationsBloc(
        getNotifications: mockGetNotifications,
        markAsRead: mockMarkAsRead,
        markAllAsRead: mockMarkAllAsRead,
      );

  // ─── LoadNotifications ─────────────────────────────────────

  group('LoadNotifications', () {
    final notifications = [
      makeNotification(id: '1', isRead: false),
      makeNotification(id: '2', isRead: true),
    ];

    blocTest<NotificationsBloc, NotificationsState>(
      'emits [loading, success] when use case returns data',
      build: makeBloc,
      setUp: () {
        when(mockGetNotifications(any))
            .thenAnswer((_) async => Right(notifications));
      },
      act: (bloc) => bloc.add(const LoadNotifications()),
      expect: () => [
        const NotificationsState(status: NotificationsStatus.loading),
        NotificationsState(
          status: NotificationsStatus.success,
          notifications: notifications,
          unreadCount: 1, // only id='1' is unread
        ),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'emits [loading, failure] when use case returns failure',
      build: makeBloc,
      setUp: () {
        when(mockGetNotifications(any))
            .thenAnswer((_) async => const Left(ServerFailure('Network error')));
      },
      act: (bloc) => bloc.add(const LoadNotifications()),
      expect: () => [
        const NotificationsState(status: NotificationsStatus.loading),
        const NotificationsState(
          status: NotificationsStatus.failure,
          error: 'Network error',
        ),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'passes unreadOnly flag to use case and sets showUnreadOnly in state',
      build: makeBloc,
      setUp: () {
        when(mockGetNotifications(any)).thenAnswer((_) async => const Right([]));
      },
      act: (bloc) => bloc.add(const LoadNotifications(unreadOnly: true)),
      verify: (_) {
        final captured = verify(mockGetNotifications(captureAny)).captured.single
            as GetNotificationsParams;
        expect(captured.unreadOnly, isTrue);
      },
      expect: () => [
        const NotificationsState(
          status: NotificationsStatus.loading,
          showUnreadOnly: true,
        ),
        const NotificationsState(
          status: NotificationsStatus.success,
          showUnreadOnly: true,
          unreadCount: 0,
        ),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'calculates unread_count correctly from returned list',
      build: makeBloc,
      setUp: () {
        final items = [
          makeNotification(id: '1', isRead: false),
          makeNotification(id: '2', isRead: false),
          makeNotification(id: '3', isRead: true),
        ];
        when(mockGetNotifications(any)).thenAnswer((_) async => Right(items));
      },
      act: (bloc) => bloc.add(const LoadNotifications()),
      expect: () => [
        const NotificationsState(status: NotificationsStatus.loading),
        isA<NotificationsState>()
            .having((s) => s.unreadCount, 'unreadCount', 2)
            .having((s) => s.status, 'status', NotificationsStatus.success),
      ],
    );
  });

  // ─── RefreshNotifications ──────────────────────────────────

  group('RefreshNotifications', () {
    blocTest<NotificationsBloc, NotificationsState>(
      'replaces notifications on success without emitting loading',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [makeNotification(id: '1')],
        unreadCount: 1,
      ),
      setUp: () {
        final fresh = [
          makeNotification(id: '1', isRead: true),
          makeNotification(id: '2', isRead: false),
        ];
        when(mockGetNotifications(any)).thenAnswer((_) async => Right(fresh));
      },
      act: (bloc) => bloc.add(const RefreshNotifications()),
      expect: () => [
        isA<NotificationsState>()
            .having((s) => s.status, 'status', NotificationsStatus.success)
            .having((s) => s.notifications.length, 'count', 2)
            .having((s) => s.unreadCount, 'unreadCount', 1),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'does not emit new state on refresh failure',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [makeNotification()],
      ),
      setUp: () {
        when(mockGetNotifications(any))
            .thenAnswer((_) async => const Left(ServerFailure('timeout')));
      },
      act: (bloc) => bloc.add(const RefreshNotifications()),
      expect: () => [], // silently ignored
    );
  });

  // ─── MarkNotificationRead ─────────────────────────────────

  group('MarkNotificationRead', () {
    blocTest<NotificationsBloc, NotificationsState>(
      'optimistically marks notification as read',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [
          makeNotification(id: '1', isRead: false),
          makeNotification(id: '2', isRead: false),
        ],
        unreadCount: 2,
      ),
      setUp: () {
        when(mockMarkAsRead(any)).thenAnswer((_) async => const Right(null));
      },
      act: (bloc) => bloc.add(const MarkNotificationRead('1')),
      expect: () => [
        isA<NotificationsState>()
            .having((s) => s.unreadCount, 'unreadCount', 1)
            .having(
              (s) => s.notifications.firstWhere((n) => n.id == '1').isRead,
              'id=1 isRead',
              true,
            )
            .having(
              (s) => s.notifications.firstWhere((n) => n.id == '2').isRead,
              'id=2 isRead',
              false,
            ),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'does not emit state when markAsRead fails',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [makeNotification(id: '1', isRead: false)],
        unreadCount: 1,
      ),
      setUp: () {
        when(mockMarkAsRead(any))
            .thenAnswer((_) async => const Left(ServerFailure('error')));
      },
      act: (bloc) => bloc.add(const MarkNotificationRead('1')),
      expect: () => [],
    );
  });

  // ─── MarkAllNotificationsRead ─────────────────────────────

  group('MarkAllNotificationsRead', () {
    blocTest<NotificationsBloc, NotificationsState>(
      'marks all unread notifications as read',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [
          makeNotification(id: '1', isRead: false),
          makeNotification(id: '2', isRead: false),
          makeNotification(id: '3', isRead: true),
        ],
        unreadCount: 2,
      ),
      setUp: () {
        when(mockMarkAllAsRead()).thenAnswer((_) async => const Right(null));
      },
      act: (bloc) => bloc.add(const MarkAllNotificationsRead()),
      expect: () => [
        isA<NotificationsState>()
            .having((s) => s.unreadCount, 'unreadCount', 0)
            .having(
              (s) => s.notifications.every((n) => n.isRead),
              'all isRead',
              true,
            ),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'does not emit state when markAllAsRead fails',
      build: makeBloc,
      seed: () => NotificationsState(
        status: NotificationsStatus.success,
        notifications: [makeNotification(id: '1', isRead: false)],
        unreadCount: 1,
      ),
      setUp: () {
        when(mockMarkAllAsRead())
            .thenAnswer((_) async => const Left(ServerFailure('error')));
      },
      act: (bloc) => bloc.add(const MarkAllNotificationsRead()),
      expect: () => [],
    );
  });

  // ─── initial state ─────────────────────────────────────────

  test('initial state has correct defaults', () {
    final bloc = makeBloc();
    expect(bloc.state.status, NotificationsStatus.initial);
    expect(bloc.state.notifications, isEmpty);
    expect(bloc.state.unreadCount, 0);
    expect(bloc.state.error, isNull);
    expect(bloc.state.showUnreadOnly, isFalse);
    bloc.close();
  });
}
