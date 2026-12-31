import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/preload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Five sets of bench press, a set every three and a half minutes.
Session day() {
  final t0 = DateTime(2026, 11, 1, 18);
  return Session(workoutId: 'w', workoutName: 'A', date: t0, exercises: [
    ExerciseLog(name: 'Bankdrücken', weight: 80, targetReps: 5, reps: [5, 5, 5, 5, 5],
        doneAt: [for (var i = 0; i < 5; i++) t0.add(Duration(seconds: 210 * i))]),
  ]);
}

/// Adds [n] sets of [name] (Dips share the chest with the bench press, squats don't) 3 min apart, before
/// the bench press or [after] it; without timestamps unless [timed].
Session plus(Session s, String name, int n, {bool after = false, bool timed = true}) {
  final bench = s.exercises.first;
  final t = after ? bench.doneAt.last!.add(const Duration(minutes: 3)) : bench.doneAt.first!.subtract(Duration(minutes: 3 * n));
  s.exercises.add(ExerciseLog(
    name: name,
    weight: 0,
    targetReps: 10,
    reps: List.filled(n, 10),
    doneAt: [for (var i = 0; i < n; i++) timed ? t.add(Duration(minutes: 3 * i)) : null],
  ));
  return s;
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
  });

  test('preload from the timestamps: what came before, sharing a primary muscle', () {
    PreloadInfo of(Session s) => preloadOf(s, s.exercises.first);
    expect(of(day()).stage, Preload.none);
    expect(of(plus(day(), 'Dips', 3)), (stage: Preload.loaded, by: 'Dips', sets: 3));
    expect(of(plus(day(), 'Dips', 1)).stage, Preload.none, reason: 'one set is below the threshold');
    expect(of(plus(day(), 'Kniebeuge', 3)).stage, Preload.none, reason: 'no shared primary muscle');
    expect(of(plus(day(), 'Dips', 3, after: true)).stage, Preload.none, reason: 'reordered: dips after');
    expect(of(plus(day(), 'Dips', 2, timed: false)).stage, Preload.unknown, reason: 'could have been before');
    expect(of(plus(day(), 'Atemübung', 2)).stage, Preload.unknown, reason: 'muscles unknown');
    expect(of(plus(day(), 'Atemübung', 1)).stage, Preload.none, reason: 'one set of it cannot make two');

    // Nested: Dips between the second and third set raise the preload within the exercise.
    Session nested(String name) {
      final s = day();
      final t = s.exercises.first.doneAt[1]!;
      s.exercises.add(ExerciseLog(name: name, weight: 0, targetReps: 10, reps: [10, 10], doneAt: [
        t.add(const Duration(seconds: 30)),
        t.add(const Duration(seconds: 60)),
      ]));
      return s;
    }

    expect(of(nested('Dips')).stage, Preload.unknown);
    expect(of(nested('Kniebeuge')).stage, Preload.none, reason: 'squats in between change nothing');
  });
}
