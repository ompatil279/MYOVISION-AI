import 'dart:async';

/// Each frame moves the deadline. Only reschedule when the timer wakes early.
class FrameDeadline {
  FrameDeadline(this.now, this.delay);
  final int Function() now;
  final int delay;
  Timer? _alarm;
  int _until = 0;
  void Function()? _action;
  void refresh(void Function() action) {
    _until = now() + delay;
    _action = action;
    _alarm ??= Timer(Duration(milliseconds: delay), _check);
  }

  void _check() {
    final remaining = _until - now();
    if (remaining > 0) {
      _alarm = Timer(Duration(milliseconds: remaining), _check);
      return;
    }
    final task = _action;
    _alarm = null;
    _action = null;
    task?.call();
  }

  void cancel() {
    _alarm?.cancel();
    _alarm = null;
    _action = null;
  }
}
