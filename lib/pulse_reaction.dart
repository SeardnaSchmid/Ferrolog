import 'dart:math';

import 'model.dart';
import 'pulse_chart.dart' show pulseGap;
import 'pulse_compare.dart' show pulseTail;
import 'pulse_quality.dart';
import 'timing.dart' show median, setWorkSeconds;

/// Time is in seconds relative to the session. A missing stamp still leaves a completed set row.
typedef SetPulseReaction = ({
  int set,
  double? start,
  double? done,
  double? end,
  int? baseline,
  int? peak,
  int? delta,
  SetPulseRecovery? recovery,
});

typedef SetPulseRecovery = ({int from, int to, Duration pause});
typedef _Activity = ({ExerciseLog log, int set, double start, double done});

const pulseBaselineSeconds = 15;

/// Pulse response for all completed strength sets, independent of the existing absolute peaks.
/// Membership is resolved against the whole session, not the selected exercise or plan order.
Map<ExerciseLog, List<SetPulseReaction>> setPulseReactions(Session session) {
  final activities = <_Activity>[];
  final untimed = <(ExerciseLog, int)>[];
  double seconds(DateTime t) =>
      t.difference(session.date).inMilliseconds / 1000;

  for (final log in session.exercises) {
    for (final (i, reps) in log.reps.indexed) {
      if (reps == null) continue;
      final stamp = log.doneAt.elementAtOrNull(i);
      if (stamp == null || stamp.isBefore(session.date)) {
        untimed.add((log, i));
        continue;
      }
      final done = seconds(stamp);
      // The cardio stopwatch clears startedAt on stop and keeps whole minutes, rounded (at
      // least one). Take the earliest plausible start, so no tail reaches into the cardio.
      final start = log.cardio
          ? (log.startedAt == null
                ? done - reps * 60 - 30
                : seconds(log.startedAt!))
          : done - setWorkSeconds(log, reps);
      activities.add((log: log, set: i, start: min(start, done), done: done));
    }
  }
  activities.sort((a, b) => a.done.compareTo(b.done));

  // If estimated work overlaps, keep the full work windows to detect ambiguity, but never
  // extend a tail into the work of a later activity (even if its tap was delayed).
  final ends = List<double>.filled(activities.length, 0);
  var nextStart = double.infinity;
  // Identical tap times have no order. Give them the same tail boundary so their
  // shared measurements are dropped, not assigned to an arbitrary last set.
  for (var i = activities.length; i > 0;) {
    final done = activities[i - 1].done;
    final end = max(done, min(done + pulseTail, nextStart));
    do {
      i--;
      ends[i] = end;
      nextStart = min(nextStart, activities[i].start);
    } while (i > 0 && activities[i - 1].done == done);
  }

  final samples = pulseReactionSamples(session);
  final owned = List.generate(activities.length, (_) => <(int, (int, int))>[]);
  for (final (index, sample) in samples.indexed) {
    int? owner;
    for (final (i, a) in activities.indexed) {
      if (sample.$1 < a.start || sample.$1 > ends[i]) continue;
      if (owner != null) {
        owner = null;
        break;
      }
      owner = i;
    }
    if (owner != null) owned[owner].add((index, sample));
  }

  final baselines = List<int?>.filled(activities.length, null);
  final peaks = List<({int bpm, int through})?>.filled(activities.length, null);
  for (final (i, a) in activities.indexed) {
    if (a.log.cardio) continue;
    final from = a.start - pulseBaselineSeconds;
    final overlaps = activities.indexed.any((entry) {
      final (j, other) = entry;
      return j != i && other.start <= a.start && ends[j] >= from;
    });
    if (!overlaps) {
      final before = samples
          .where((p) => p.$1 >= from && p.$1 < a.start)
          .toList();
      if (before.length >= 3) {
        baselines[i] = median([
          for (final p in before) p.$2.toDouble(),
        ]).round();
      }
    }

    final work = owned[i];
    if (work.length < 3 ||
        !_covered([for (final (_, p) in work) p], a.start, a.done)) {
      continue;
    }
    for (var j = 2; j < work.length; j++) {
      if (work[j].$1 - work[j - 2].$1 != 2) continue;
      final values = [work[j - 2].$2.$2, work[j - 1].$2.$2, work[j].$2.$2]
        ..sort();
      if (values[1] > (peaks[i]?.bpm ?? 0)) {
        // For recovery, all three measurements must precede the next baseline.
        peaks[i] = (bpm: values[1], through: work[j].$2.$1);
      }
    }
  }

  final indexed = {for (final (i, a) in activities.indexed) (a.log, a.set): i};
  SetPulseReaction reaction(ExerciseLog log, int set) {
    final i = indexed[(log, set)];
    if (i == null) {
      return (
        set: set,
        start: null,
        done: null,
        end: null,
        baseline: null,
        peak: null,
        delta: null,
        recovery: null,
      );
    }
    final a = activities[i];
    final baseline = baselines[i];
    final peak = peaks[i];
    SetPulseRecovery? recovery;
    if (peak != null && i + 1 < activities.length && baselines[i + 1] != null) {
      final next = activities[i + 1];
      // An untimed set from another log blocks it unless a stamped set of its own log
      // places it outside this pause (sets of a log are done in order). Within the log,
      // an untimed set between these also blocks it.
      final unknown = untimed.any(
        (u) => u.$1 != log
            ? !_outside(u.$1, u.$2, a.done, next.start, seconds, session.date)
            : u.$2 > min(set, next.set) && u.$2 < max(set, next.set),
      );
      final ordered =
          (i == 0 || activities[i - 1].done < a.done) &&
          (i + 2 == activities.length || next.done < activities[i + 2].done);
      if (next.log == log &&
          ordered &&
          !unknown &&
          next.start > a.done &&
          peak.through < next.start - pulseBaselineSeconds) {
        final pause = samples
            .where((p) => p.$1 >= a.done && p.$1 < next.start)
            .toList();
        final before = samples.lastWhere(
          (p) => p.$1 < a.done,
          orElse: () => (-1, 0),
        );
        final after = samples.firstWhere(
          (p) => p.$1 >= next.start,
          orElse: () => (-1, 0),
        );
        // A gap around either end of the pause breaks the curve, even when the
        // samples inside it are dense enough on their own.
        final crossesGap =
            pause.isNotEmpty &&
            ((before.$1 >= 0 && pause.first.$1 - before.$1 > pulseGap) ||
                (after.$1 >= 0 && after.$1 - pause.last.$1 > pulseGap));
        if (!crossesGap && _covered(pause, a.done, next.start)) {
          recovery = (
            from: peak.bpm,
            to: baselines[i + 1]!,
            pause: Duration(
              milliseconds: ((next.start - a.done) * 1000).round(),
            ),
          );
        }
      }
    }
    return (
      set: set,
      start: a.start,
      done: a.done,
      end: ends[i],
      baseline: baseline,
      peak: peak?.bpm,
      delta: baseline == null || peak == null ? null : peak.bpm - baseline,
      recovery: recovery,
    );
  }

  return {
    for (final log in session.exercises)
      if (!log.cardio && log.setsDone > 0)
        log: [
          for (final (i, reps) in log.reps.indexed)
            if (reps != null) reaction(log, i),
        ],
  };
}

/// Whether untimed set [k] of [log] is known to lie outside the pause [from]..[to]: a later
/// set of the log was done before the pause started, or an earlier one after it ended.
bool _outside(
  ExerciseLog log,
  int k,
  double from,
  double to,
  double Function(DateTime) seconds,
  DateTime sessionStart,
) {
  for (final (j, stamp) in log.doneAt.indexed) {
    if (stamp == null ||
        stamp.isBefore(sessionStart) ||
        log.reps.elementAtOrNull(j) == null) {
      continue;
    }
    final t = seconds(stamp);
    if (j > k && t <= from) return true;
    if (j < k && t >= to) return true;
  }
  return false;
}

/// Same gap and endpoint tolerance as the absolute-peak analysis; no smoothing across a break.
bool _covered(List<(int, int)> samples, double from, double through) {
  if (samples.length < 2 ||
      samples.first.$1 - from > pulseGap ||
      through - samples.last.$1 > pulseGap) {
    return false;
  }
  for (var i = 1; i < samples.length; i++) {
    if (samples[i].$1 - samples[i - 1].$1 > pulseGap) return false;
  }
  return true;
}

/// The recording normally supplies ordered, unique times and positive values. Treat duplicate
/// timestamps in older imports as ambiguous rather than counting them as independent measurements.
List<(int, int)> pulseReactionSamples(Session session) {
  final samples = [
    for (final p in surePulse(session.pulse))
      if (p.$1 >= 0 && p.$2 > 0) p,
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (i, p) in samples.indexed)
      if ((i == 0 || samples[i - 1].$1 != p.$1) &&
          (i == samples.length - 1 || samples[i + 1].$1 != p.$1))
        p,
  ];
}
