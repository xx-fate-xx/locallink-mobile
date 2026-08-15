part of 'sessions_bloc.dart';

abstract class SessionsEvent {
  const SessionsEvent();
}

class SessionsLoadRequested extends SessionsEvent {
  const SessionsLoadRequested();
}

class SessionRevokeRequested extends SessionsEvent {
  final int id;
  const SessionRevokeRequested(this.id);
}

class SessionsRevokeOthersRequested extends SessionsEvent {
  const SessionsRevokeOthersRequested();
}
