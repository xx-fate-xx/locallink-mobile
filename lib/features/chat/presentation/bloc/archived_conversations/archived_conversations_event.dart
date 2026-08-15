import 'package:equatable/equatable.dart';

abstract class ArchivedConversationsEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class LoadArchivedConversations extends ArchivedConversationsEvent {
  final bool silent;

  LoadArchivedConversations({this.silent = false});

  @override
  List<Object?> get props => [silent];
}
