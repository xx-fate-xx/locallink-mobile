import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/session.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/usecases/get_sessions_usecase.dart';
import '../../../domain/usecases/revoke_session_usecase.dart';

part 'sessions_event.dart';
part 'sessions_state.dart';

class SessionsBloc extends Bloc<SessionsEvent, SessionsState> {
  final GetSessionsUseCase _getSessions;
  final RevokeSessionUseCase _revokeSession;
  final AuthRepository _repo;

  SessionsBloc({
    required GetSessionsUseCase getSessions,
    required RevokeSessionUseCase revokeSession,
    required AuthRepository repo,
  })  : _getSessions = getSessions,
        _revokeSession = revokeSession,
        _repo = repo,
        super(const SessionsInitial()) {
    on<SessionsLoadRequested>(_onLoad);
    on<SessionRevokeRequested>(_onRevoke);
    on<SessionsRevokeOthersRequested>(_onRevokeOthers);
  }

  Future<void> _onLoad(
    SessionsLoadRequested event,
    Emitter<SessionsState> emit,
  ) async {
    emit(const SessionsLoading());
    try {
      final sessions = await _getSessions();
      emit(SessionsLoaded(sessions));
    } catch (e) {
      emit(SessionsError(e.toString()));
    }
  }

  Future<void> _onRevoke(
    SessionRevokeRequested event,
    Emitter<SessionsState> emit,
  ) async {
    final previousState = state;
    try {
      await _revokeSession(event.id);
      add(const SessionsLoadRequested());
    } catch (e) {
      // Restore the previously loaded list so the UI doesn't show an empty
      // error screen — the user can see that the session was not removed.
      if (previousState is SessionsLoaded) {
        emit(previousState);
      } else {
        emit(SessionsError(e.toString()));
      }
    }
  }

  Future<void> _onRevokeOthers(
    SessionsRevokeOthersRequested event,
    Emitter<SessionsState> emit,
  ) async {
    final previousState = state;
    try {
      await _repo.revokeAllOtherSessions();
      add(const SessionsLoadRequested());
    } catch (e) {
      if (previousState is SessionsLoaded) {
        emit(previousState);
      } else {
        emit(SessionsError(e.toString()));
      }
    }
  }
}
