import 'package:equatable/equatable.dart';
import '../../../domain/entities/conversation.dart';

abstract class ArchivedConversationsState extends Equatable {
  @override
  List<Object?> get props => [];
}

class ArchivedConversationsInitial extends ArchivedConversationsState {}

class ArchivedConversationsLoading extends ArchivedConversationsState {}

class ArchivedConversationsLoaded extends ArchivedConversationsState {
  final List<Conversation> conversations;

  ArchivedConversationsLoaded(this.conversations);

  @override
  List<Object?> get props => [conversations];
}

class ArchivedConversationsError extends ArchivedConversationsState {
  final String message;

  ArchivedConversationsError(this.message);

  @override
  List<Object?> get props => [message];
}
