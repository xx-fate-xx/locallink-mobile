import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dartz/dartz.dart';

import 'package:locallink/features/chat/domain/usecases/get_conversations_usecase.dart';
import 'package:locallink/features/chat/domain/entities/conversation.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/core/usecases/usecase.dart';
import 'conversations_event.dart';
import 'conversations_state.dart';

class ConversationsBloc extends Bloc<ConversationsEvent, ConversationsState> {
  final GetConversationsUseCase getConversationsUseCase;
  bool _isLoadInFlight = false;
  LoadConversations? _pendingLoad;

  ConversationsBloc({required this.getConversationsUseCase})
    : super(ConversationsInitial()) {
    on<LoadConversations>(_onLoad);
  }

  Future<void> _onLoad(
    LoadConversations event,
    Emitter<ConversationsState> emit,
  ) async {
    if (_isLoadInFlight) {
      if (_pendingLoad == null) {
        _pendingLoad = event;
      } else {
        _pendingLoad = LoadConversations(
          silent: _pendingLoad!.silent && event.silent,
        );
      }
      return;
    }

    _isLoadInFlight = true;

    try {
      if (!event.silent || state is! ConversationsLoaded) {
        emit(ConversationsLoading());
      }
      final Either<Failure, List<Conversation>> result =
          await getConversationsUseCase(NoParams());
      result.fold(
        (failure) {
          // On silent refresh keep the existing loaded list — don't replace
          // a healthy UI with an error state because of a transient glitch.
          if (event.silent && state is ConversationsLoaded) return;
          emit(ConversationsError(failure.message));
        },
        (data) => emit(ConversationsLoaded(data)),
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
