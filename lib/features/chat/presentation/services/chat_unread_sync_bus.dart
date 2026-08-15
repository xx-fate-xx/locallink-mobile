import 'dart:async';

class ChatUnreadSyncBus {
  ChatUnreadSyncBus._();

  static final StreamController<String> _controller =
      StreamController<String>.broadcast();

  static Stream<String> get events => _controller.stream;

  static void request(String reason) {
    if (_controller.isClosed) {
      return;
    }
    _controller.add(reason);
  }
}
