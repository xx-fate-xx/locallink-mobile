import 'package:equatable/equatable.dart';

abstract class ConversationsEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class LoadConversations extends ConversationsEvent {
  final bool silent;

  LoadConversations({this.silent = false});

  @override
  List<Object?> get props => [silent];
}
