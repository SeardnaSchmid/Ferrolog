import 'dart:math';

const pulseRestThreshold = 110;

/// Tracks the optional recovery hint. It can start only if readings were
/// available before the pause ended, and never changes the timer or signals.
class PulseRest {
  bool pending = false;
  int? endedAfter;

  void update({required int elapsed, required int minimum, required int? bpm}) {
    if (endedAfter != null) return;
    if (elapsed < minimum) {
      pending = bpm != null;
      return;
    }
    if (!pending) return;
    if (elapsed >= minimum * 2 || bpm == null || bpm < pulseRestThreshold) {
      endedAfter = min(elapsed, minimum * 2);
      pending = false;
    }
  }

  int endAfter(int minimum) => endedAfter ?? (pending ? minimum * 2 : minimum);
}
