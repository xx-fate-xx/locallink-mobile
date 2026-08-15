import 'package:flutter_bloc/flutter_bloc.dart';

/// Shared state and helpers for list BLoCs that load and search items
/// with request-cancellation and optional refresh throttle.
///
/// Usage:
/// ```dart
/// class MyListBloc extends Bloc<MyEvent, MyState> with ListBlocMixin {
///   ...
/// }
/// ```
mixin ListBlocMixin<E, S> on Bloc<E, S> {
  /// Incremented before every load/search operation; stale callbacks check
  /// `requestId != searchRequestId` to self-cancel.
  int searchRequestId = 0;

  /// Guards against concurrent reload operations (used by market & services).
  bool isReloadInProgress = false;

  /// Timestamp of the last successful refresh (used for throttle checks).
  DateTime? lastRefreshAt;

  /// Minimum time between two consecutive refresh operations.
  static const Duration minRefreshInterval = Duration(seconds: 2);

  /// Returns `true` when a refresh should be skipped due to the throttle.
  bool isRefreshThrottled(DateTime now) {
    final last = lastRefreshAt;
    return last != null && now.difference(last) < minRefreshInterval;
  }
}
