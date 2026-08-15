class ChatDetailPresence {
  ChatDetailPresence._();

  static int _openCount = 0;

  static bool get isOpen => _openCount > 0;

  static void enter() {
    _openCount++;
  }

  static void leave() {
    if (_openCount > 0) {
      _openCount--;
    }
  }
}
