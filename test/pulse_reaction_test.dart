import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_reaction.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 11, 20, 18);

ExerciseLog lift(
  String name,
  List<int?> taps, {
  List<int?>? seconds,
  bool cardio = false,
}) => ExerciseLog(
  name: name,
  weight: 20,
  targetReps: 30,
  reps: seconds ?? List.filled(taps.length, 30),
  timed: !cardio,
  cardio: cardio,
  doneAt: [
    for (final t in taps) t == null ? null : t0.add(Duration(seconds: t)),
  ],
);

List<(int, int)> trace({
  int until = 440,
  int Function(int second)? bpm,
  bool Function(int second)? omit,
}) => [
  for (var t = 0; t <= until; t += 5)
    if (!(omit?.call(t) ?? false)) (t, bpm?.call(t) ?? 115),
];

Session training(List<ExerciseLog> logs, List<(int, int)> samples) => Session(
  workoutId: 'w',
  workoutName: 'Workout',
  date: t0,
  pulse: samples,
  exercises: logs,
);

int repsTrace(int t) {
  if (t >= 50 && t <= 65) return 145;
  if (t >= 175 && t < 190) return 118;
  if (t >= 210 && t <= 225) return 150;
  return 115;
}

void main() {
  test(
    'two rises produce three markers including a flat set and ordered recovery',
    () {
      final squat = lift('Squat', [60, 220, 380]);
      final rows = setPulseReactions(
        training([squat], trace(bpm: repsTrace)),
      )[squat]!;
      expect(rows.map((s) => (s.set, s.start, s.done, s.delta)), [
        (0, 30.0, 60.0, 30),
        (1, 190.0, 220.0, 32),
        (2, 350.0, 380.0, 0),
      ]);
      expect((rows[0].baseline, rows[0].peak), (115, 145));
      expect(rows[0].recovery, (
        from: 145,
        to: 118,
        pause: const Duration(seconds: 130),
      ));
      expect(rows.last.recovery, isNull);
    },
  );

  test(
    'median ignores a one-sample spike; negative and zero differences are not missing',
    () {
      final squat = lift('Squat', [60, 220]);
      final rows = setPulseReactions(
        training(
          [squat],
          trace(
            bpm: (t) {
              if (t == 55) return 220;
              if (t >= 175 && t < 190) return 120;
              return 115;
            },
          ),
        ),
      )[squat]!;
      expect(rows.map((s) => (s.peak, s.delta)), [(115, 0), (115, -5)]);
    },
  );

  test(
    'missing baseline keeps the smoothed peak, with a completed untimed set in the denominator',
    () {
      final squat = lift(
        'Squat',
        [60, null, 220, 340],
        seconds: [30, 30, null, 30],
      );
      final rows = setPulseReactions(
        training([
          squat,
        ], trace(bpm: repsTrace, omit: (t) => t == 15 || t == 25)),
      )[squat]!;
      expect(rows.map((s) => s.set), [0, 1, 3]);
      expect(rows.map((s) => s.done), [60.0, null, 340.0]);
      expect(
        (rows.first.baseline, rows.first.peak, rows.first.delta),
        (null, 145, null),
      );
      expect(rows.where((r) => r.delta != null), hasLength(1));
    },
  );

  test(
    'overlapping work drops shared points, including a same-exercise superset',
    () {
      final squat = lift('Squat', [65, 75], seconds: [30, 25]);
      final rows = setPulseReactions(
        training([squat], trace(bpm: (t) => t >= 50 && t <= 65 ? 200 : 115)),
      )[squat]!;
      expect(rows.first.end, 65, reason: 'overlapping work prevents any tail');
      expect(
        rows.first.peak,
        115,
        reason: 'high points in the overlap belong to neither',
      );
      expect(
        rows.last.peak,
        115,
        reason: 'high points in the overlap belong to neither',
      );
      expect(rows.last.baseline, isNull);
      expect(rows.first.recovery, isNull);
    },
  );

  test(
    'a later logged long set cuts the first tail even with an intermediate tap',
    () {
      final squat = lift('Squat', [60]);
      final row = lift('Row', [115]);
      final carry = lift('Carry', [130], seconds: [55]);
      final results = setPulseReactions(
        training([
          squat,
          row,
          carry,
        ], trace(bpm: (t) => t >= 75 && t <= 90 ? 195 : 115)),
      );
      expect(results[squat]!.single.end, 75);
      expect(results[squat]!.single.peak, 115);
    },
  );

  test(
    'pause gaps suppress recovery but not either independently measurable reaction',
    () {
      final squat = lift('Squat', [60, 220]);
      final rows = setPulseReactions(
        training([
          squat,
        ], trace(bpm: repsTrace, omit: (t) => t >= 100 && t <= 155)),
      )[squat]!;
      expect(rows.map((s) => s.delta), [30, 32]);
      expect(rows.first.recovery, isNull);
    },
  );

  test('smoothing never joins measurements over a signal gap', () {
    final carry = lift('Carry', [70], seconds: [50]);
    final rows = setPulseReactions(
      training(
        [carry],
        trace(
          bpm: (t) => t == 25 || t == 65 ? 180 : 115,
          omit: (t) => t >= 30 && t <= 60,
        ),
      ),
    )[carry]!;
    expect(rows.single.baseline, 115);
    expect(rows.single.peak, isNull);
  });

  test(
    'in-between lifting and cardio both block recovery between same-exercise sets',
    () {
      final squat = lift('Squat', [60, 220]);
      final row = lift('Row', [130]);
      final bike = lift('Bike', [135], seconds: [1], cardio: true);
      for (final other in [row, bike]) {
        final result = setPulseReactions(
          training([squat, other], trace(bpm: repsTrace)),
        );
        expect(result[squat]!.first.recovery, isNull);
        expect(result.containsKey(other), !other.cardio);
        if (other.cardio) {
          expect(
            result[squat]!.first.end,
            60,
            reason:
                'one rounded minute may be 89 s, so the tail stops at 135 - 90',
          );
        }
      }
    },
  );

  test(
    'a preceding tail overlapping the baseline leaves the baseline unknown',
    () {
      final squat = lift('Squat', [60, 130]);
      final rows = setPulseReactions(training([squat], trace()))[squat]!;
      expect(rows.first.end, 90);
      expect(
        (rows.last.baseline, rows.last.peak, rows.last.delta),
        (null, 115, null),
      );
    },
  );

  test('simultaneous short activities cannot share a baseline or a tail', () {
    final squat = lift('Squat', [60], seconds: [5]);
    final row = lift('Row', [60], seconds: [5]);
    final result = setPulseReactions(
      training([squat, row], trace(bpm: repsTrace)),
    );
    for (final l in [squat, row]) {
      final set = result[l]!.single;
      expect(
        (set.end, set.baseline, set.peak, set.delta),
        (90, null, null, null),
      );
    }
  });

  test(
    'tail ends 30 seconds from the tap even when the next set is far away',
    () {
      final squat = lift('Squat', [60, 220]);
      final sets = setPulseReactions(
        training([squat], trace(bpm: (t) => t >= 95 && t <= 125 ? 190 : 115)),
      )[squat]!;
      expect((sets.first.end, sets.first.peak), (90, 115));
    },
  );

  test(
    'older log and sensorless sets retain missing data instead of a zero change',
    () {
      final squat = lift('Squat', [null, 220]);
      final rows = setPulseReactions(training([squat], const []))[squat]!;
      expect(rows.map((r) => (r.done, r.peak, r.delta)), [
        (null, null, null),
        (220.0, null, null),
      ]);
    },
  );

  test(
    'an untimed set of another exercise blocks recovery only if it may fall in the pause',
    () {
      final squat = lift('Squat', [60, 220]);
      // The row's untimed set 1 lies between its stamps at 20 and 400: maybe in the pause.
      final open = lift('Row', [20, null, 400], seconds: [5, 5, 5]);
      // Here a later row set was done at 30, before the pause began at 60.
      final before = lift('Row', [10, null, 30], seconds: [5, 5, 5]);
      Session session(ExerciseLog row) =>
          training([squat, row], trace(until: 500, bpm: repsTrace));
      expect(setPulseReactions(session(open))[squat]!.first.recovery, isNull);
      expect(
        setPulseReactions(session(before))[squat]!.first.recovery,
        isNotNull,
      );
    },
  );

  test(
    'cardio rounded down to a minute never lends its pulse to a strength peak',
    () {
      // Squat ends at 60, the bike runs 65..150 (85 s, logged as 1 min, no startedAt).
      final squat = lift('Squat', [60]);
      final bike = lift('Bike', [150], seconds: [1], cardio: true);
      final rows = setPulseReactions(
        training([
          squat,
          bike,
        ], trace(bpm: (t) => t >= 65 && t <= 90 ? 170 : 115)),
      )[squat]!;
      expect(rows.single.end, 60);
      expect(rows.single.peak, 115);
    },
  );

  test('a signal gap right after the pause ends suppresses recovery', () {
    // Next set starts at 190; samples 175..185 give its baseline, then nothing until 215.
    final squat = lift('Squat', [60, 220]);
    final rows = setPulseReactions(
      training([squat], trace(bpm: repsTrace, omit: (t) => t > 185 && t < 215)),
    )[squat]!;
    expect(rows.last.baseline, 118);
    expect(rows.first.recovery, isNull);
  });
}
