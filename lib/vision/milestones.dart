/// Consume a milestone even when speech is busy, avoiding stale prompts.
class Milestones {
  int _goal = 0, _previous = 0, _next = 0;
  String? update({
    required int ms,
    required int goal,
    required int progress,
    required bool timed,
    required bool available,
  }) {
    if (goal != _goal) {
      _previous = 0;
      _goal = goal;
    }
    final before = _previous;
    _previous = progress;
    if (goal < 5 ||
        progress >= goal ||
        progress <= before ||
        !available ||
        ms < _next) {
      return null;
    }
    final half = (goal / 2).ceil();
    final remaining = goal - progress;
    final closing = timed ? 5 : 2;
    String? message;
    if (goal >= 10 && remaining == closing) {
      message = timed ? 'Five seconds left.' : 'Two reps left.';
    } else if (progress == half) {
      message = 'Halfway.';
    }
    if (message != null) _next = ms + 4500;
    return message;
  }
}
