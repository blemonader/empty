/// Counts discrete gestures, expiring the sequence after a quiet interval.
class GestureSequence {
  GestureSequence({
    this.requiredCount = 5,
    this.interval = const Duration(milliseconds: 900),
  });
  final int requiredCount;
  final Duration interval;
  int count = 0;
  Duration? _last;

  bool add(Duration time) {
    if (_last != null && (time - _last! > interval || time < _last!)) reset();
    _last = time;
    count++;
    if (count < requiredCount) return false;
    reset();
    return true;
  }

  void reset() {
    count = 0;
    _last = null;
  }
}
