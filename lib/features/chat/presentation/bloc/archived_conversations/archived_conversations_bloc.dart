import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dartz/dartz.dart';

import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/features/chat/domain/usecases/get_archived_conversations_usecase.dart';
import 'archived_conversations_event.dart';
import 'archived_conversations_state.dart';

class ArchivedConversationsBloc
    extends Bloc<ArchivedConversationsEvent, ArchivedConversationsState> {
  final GetArchivedConversationsUseCase getArchivedConversationsUseCase;

  bool _isLoadInFlight = false;
  LoadArchivedConversations? _pendingLoad;

  ArchivedConversationsBloc({required this.getArchivedConversationsUseCase})
      : super(ArchivedConversationsInitial()) {
    on<LoadArchivedConversations>(_onLoad);
  }

  Future<void> _onLoad(
    LoadArchivedConversations event,
    Emitter<ArchivedConversationsState> emit,
  ) async {
    if (_isLoadInFlight) {
      if (_pendingLoad == null) {
        _pendingLoad = event;
      } else {
        _pendingLoad = LoadArchivedConversations(
          silent: _pendingLoad!.silent && event.silent,
        );
      }
      return;
    }

    _isLoadInFlight = true;

    try {
      if (!event.silent || state is! ArchivedConversationsLoaded) {
        emit(ArchivedConversationsLoading());
      }
      final Either<Failure, List<Conversation>> result =
          await getArchivedConversationsUseCase(NoParams());
      result.fold(
        (failure) => emit(ArchivedConversationsError(failure.message)),
        (data) => emit(ArchivedConversationsLoaded(data)),
      );
    } finally {
      _isLoadInFlight = false;
      final pending = _pendingLoad;
      _pendingLoad = null;
      if (pending != null && !isClosed) {
        add(pending);
      }
    }
  }
}
