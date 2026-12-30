import 'dart:math';

/// A fall of at least this many beats from one sample to the next, down to below [_low], is no
/// recovery: the optical sensor slipped or locked on to something else.
const _fall = 40, _low = 100;

/// Longer than this between two samples and a fall may be real.
const _step = 10;

/// Which samples of [pulse] (seconds, bpm) are implausible: from a sudden fall until the heart rate is
/// back up. Only a guess, so the samples themselves stay as measured. A reconnect alone doesn't end it,
/// the sensor may still sit wrong. Sudden rises aren't marked: they are often the way back.
List<bool> unsurePulse(List<(int, int)> pulse) {
  final out = List.filled(pulse.length, false);
  int? until;
  for (var i = 1; i < pulse.length; i++) {
    final (t, bpm) = pulse[i];
    if (until != null) {
      if (bpm < until) {
        out[i] = true;
        continue;
      }
      until = null;
    }
    final (before, last) = pulse[i - 1];
    if (i < 3 || t - before > _step || bpm >= _low || last - bpm < _fall) continue;
    // Against the last half minute too, so the way down from a single spike doesn't count.
    final recent = [for (final p in pulse.sublist(max(0, i - 6), i)) p.$2]..sort();
    final usual = recent[recent.length ~/ 2];
    if (usual - bpm < _fall) continue;
    until = min(usual - 30, bpm + 25);
    out[i] = true;
  }
  return out;
}

/// Whether [bpm] at second [t], after the recorded [pulse], is implausible as in [unsurePulse].
bool unsureReading(List<(int, int)> pulse, int t, int bpm) =>
    unsurePulse([...pulse.where((p) => p.$1 < t), (t, bpm)]).last;

/// [pulse] without the implausible samples (see [unsurePulse]); they become gaps.
List<(int, int)> surePulse(List<(int, int)> pulse) {
  final unsure = unsurePulse(pulse);
  return unsure.contains(true) ? [for (final (i, p) in pulse.indexed) if (!unsure[i]) p] : pulse;
}

/// The implausible stretches of [pulse] as (first, last) second.
List<(int, int)> unsurePulseRanges(List<(int, int)> pulse) {
  final unsure = unsurePulse(pulse);
  final out = <(int, int)>[];
  for (var i = 0; i < pulse.length; i++) {
    if (!unsure[i]) continue;
    final from = i > 0 && unsure[i - 1] ? out.removeLast().$1 : pulse[i].$1;
    out.add((from, pulse[i].$1));
  }
  return out;
}
