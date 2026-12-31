import 'dart:convert';

import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_chart.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('progressive overload and JSON round trip', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final w = Workout(
      name: 'A',
      exercises: [
        Exercise(name: 'Kniebeuge', weight: 100, sets: 2, reps: 5, increment: 2.5),
        Exercise(name: 'Bankdrücken', weight: 60, sets: 2, reps: 5, increment: 2.5),
      ],
    );
    await store.saveWorkout(w);

    final s = Session.start(w);
    s.exercises[0].reps.setAll(0, [5, 5]); // success -> +2.5
    s.exercises[1].reps.setAll(0, [5, 3]); // missed reps -> stays
    await store.finishSession(s);

    expect(w.exercises[0].weight, 102.5);
    expect(w.exercises[1].weight, 60);
    expect(store.lastSessionOf(w), s);
    expect(store.historyOf('Kniebeuge').single.$2.volume, 1000);

    final reopened = await Store.open();
    expect(reopened.workouts.single.exercises.first.weight, 102.5);
    expect(reopened.sessions.single.exercises[1].reps, [5, 3]);
    expect(jsonDecode(reopened.exportJson())['sessions'], hasLength(1));
  });

  test('an exercise skipped entirely is not a miss', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final pullUps = Exercise(name: 'Klimmzüge', weight: 0, sets: 3, reps: 5, down: true, failsToDeload: 1);
    final w = Workout(name: 'A', exercises: [pullUps, Exercise(name: 'Kniebeuge', weight: 100, sets: 1, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    s.exercises[1].reps[0] = 5;
    await store.finishSession(s);
    expect((pullUps.weight, pullUps.fails), (0, 0));
  });

  test('week streak', () {
    final now = DateTime(2026, 11, 4); // Wednesday
    expect(weekStreak([], now), 0);
    // This week, last week, two weeks ago, then a gap.
    expect(
      weekStreak([DateTime(2026, 11, 2), DateTime(2026, 10, 30), DateTime(2026, 10, 19), DateTime(2026, 10, 5)], now),
      3,
    );
    // Nothing yet this week: the streak still counts from last week.
    expect(weekStreak([DateTime(2026, 10, 26), DateTime(2026, 10, 25)], now), 2);
    // Last training two weeks ago: broken.
    expect(weekStreak([DateTime(2026, 10, 22)], now), 0);
    // Goal 2× per week: last week had 2, the week before only 1; this week (1 so far) doesn't count yet.
    final twice = [DateTime(2026, 11, 3), DateTime(2026, 10, 27), DateTime(2026, 10, 29), DateTime(2026, 10, 21)];
    expect(weekStreak(twice, now, perWeek: 2), 1);
    expect(weekStreak([...twice, DateTime(2026, 11, 4)], now, perWeek: 2), 2, reason: 'this week reached 2');
    expect(weekStreak(twice, now, perWeek: 1), 3);
    expect(weekStreak([DateTime(2026, 11, 2, 9), DateTime(2026, 11, 2, 18)], now, perWeek: 2), 0,
        reason: 'a training in two parts is one day');
  });

  test('per-set weights: old data, grouping, working weight', () {
    final old = ExerciseLog.fromJson({
      'name': 'Squat',
      'weight': 100,
      'targetReps': 5,
      'reps': [5, 5, 3],
    });
    expect(old.weights, [100, 100, 100]);
    final log = ExerciseLog(name: 'Bench', weight: 0, targetReps: 5, reps: [5, 5, 3], weights: [72.5, 72.5, 70]);
    expect(log.weight, 72.5);
    expect(log.volume, 5 * 72.5 * 2 + 3 * 70);
    expect(ExerciseLog.fromJson(log.toJson()).weights, [72.5, 72.5, 70]);
    expect(groupByWeight(log.weights).map((g) => '${g.$1}: ${g.$2}'), ['72.5: [0, 1]', '70.0: [2]']);
  });

  test('cardio: one set, goal is distance or duration, survives JSON, never auto-adjusted', () {
    final run = Exercise.cardio(name: 'Laufen', minutes: 30, km: 5);
    final w = Workout(
      name: 'Mix',
      exercises: [
        Exercise(name: 'Kniebeuge'),
        run,
      ],
    );
    final again = Workout.fromJson(jsonDecode(jsonEncode(w.toJson()))).exercises.last;
    expect((again.cardio, again.reps, again.km, again.sets), (true, 0, 5.0, 1), reason: 'distance goal');

    final log = Session.start(w).exercises.last;
    expect((log.cardio, log.targetReps, log.targetKm, log.reps.length, log.reps.first), (true, 0, 5.0, 1, null));
    log
      ..reps[0] = 25
      ..km = 4.2;
    final logAgain = ExerciseLog.fromJson(jsonDecode(jsonEncode(log.toJson())));
    expect((logAgain.cardio, logAgain.reps.single, logAgain.km, logAgain.succeeded), (true, 25, 4.2, false));
    logAgain.km = 5.1;
    expect(logAgain.succeeded, true, reason: 'distance reached, time does not matter');
    expect(logAgain.volume, 0);

    run.applyResult(log);
    expect((run.reps, run.km, run.weight), (0, 5.0, 0.0));
  });

  test('weekly summary', () {
    final now = DateTime(2026, 11, 4); // Wednesday
    Session at(DateTime d, {int? cardioMinutes}) => Session(
      workoutId: 'w',
      workoutName: 'A',
      date: d,
      exercises: [
        ExerciseLog(name: 'Kniebeuge', weight: 80, targetReps: 5, reps: [5]),
        if (cardioMinutes != null)
          ExerciseLog(name: 'Laufen', weight: 0, targetReps: 30, reps: [cardioMinutes], cardio: true),
      ],
    );
    final weeks = weeklySummary(
      [at(DateTime(2026, 11, 3, 18)), at(DateTime(2026, 11, 3), cardioMinutes: 25), at(DateTime(2026, 11, 2)), at(DateTime(2026, 10, 28))],
      now,
      weeks: 3,
    );
    expect(weeks.map((w) => (w.$1.day, w.$2, w.$3)), [(19, 0, 0), (26, 1, 0), (2, 2, 25)]);

  });

  test('1RM from all sets, setbacks, trend', () {
    ExerciseLog squat(double kg, List<int?> reps) => ExerciseLog(name: 'Kniebeuge', weight: kg, targetReps: 5, reps: reps);
    expect(estimated1rm(squat(90, [5, 5, 5])), 105);
    expect(estimated1rm(squat(90, [5, 5, 2])), 105, reason: 'the best set counts, a missed one does not lower it');
    expect(estimated1rm(squat(90, [null, null, null])), 0);

    final now = DateTime(2026, 11, 4);
    final history = [
      (DateTime(2026, 9, 1), squat(80, [5, 5, 5])),
      (DateTime(2026, 9, 3), squat(82.5, [5, 5, 4])), // new weight missed: normal, no setback
      (DateTime(2026, 9, 5), squat(82.5, [3, 3, 3])), // same weight, clearly worse: setback
      (DateTime(2026, 9, 20), squat(75, [5, 5, 5])), // deload after a break: no setback
      (DateTime(2026, 10, 1), squat(80, [5, 5, 4])), // missed a weight managed before: setback
      (DateTime(2026, 10, 20), squat(80, [5, 5, 5])),
      (DateTime(2026, 11, 3), squat(82.5, [5, 5, 5])),
    ];
    expect(setbacks(history), {2, 4});

    final (trend, change) = trendOf(history, now)!;
    expect(trend, Trend.up);
    // Per training the mean of all sets; three before Oct 7 (82.5 × 3/3/3, 75 × 5/5/5, 80 × 5/5/4), two since.
    const before = (82.5 * 33 / 30 + 75 * 35 / 30 + 80 * (35 + 35 + 34) / 90) / 3, after = (80 + 82.5) / 2 * 35 / 30;
    expect(change, closeTo((after / before - 1) * 100, .01));
    expect(trendOf([(DateTime(2026, 10, 1), squat(80, [5, 5, 5])), (DateTime(2026, 11, 3), squat(80, [5, 5, 5]))], now)!.$1,
        Trend.flat);
    expect(trendOf(history.take(3).toList(), DateTime(2026, 9, 6))!.$1, Trend.stuck, reason: 'two of the last three missed');
    expect(trendOf([...history.take(2), (DateTime(2026, 9, 5), squat(85, [5, 5, 4]))], DateTime(2026, 9, 6))!.$1, Trend.up,
        reason: 'two misses, but the 1RM still rose');
    expect(trendOf([history.last], now), isNull);

    ExerciseLog pull(List<int?> reps) => ExerciseLog(name: 'Klimmzüge', weight: 0, targetReps: 5, reps: reps);
    final pullUps = [(now.subtract(const Duration(days: 30)), pull([5, 4, 3])), (now, pull([5, 5, 5]))];
    expect(trendOf(pullUps, now)?.$1, Trend.up, reason: 'bodyweight: more reps is progress');
  });

  test('a raised rep target missed with no fewer reps than managed before is no setback', () {
    ExerciseLog squat(double kg, int target, List<int> reps) =>
        ExerciseLog(name: 'Kniebeuge', weight: kg, targetReps: target, reps: reps);
    ExerciseHistory days(List<ExerciseLog> logs) => [for (final (i, l) in logs.indexed) (DateTime(2026, 12, i + 1), l)];
    expect(setbacks(days([squat(100, 5, [5, 5, 5]), squat(100, 6, [5, 6, 5])])), isEmpty, reason: 'one rep more, not all of them');
    expect(setbacks(days([squat(100, 5, [5, 5, 5]), squat(100, 6, [5, 6, 4])])), {1}, reason: 'fewer than managed');
    expect(setbacks(days([squat(100, 6, [6, 6, 6]), squat(100, 6, [5, 6, 5])])), {1}, reason: '6 were managed');
    expect(setbacks(days([squat(110, 5, [5, 5, 5]), squat(100, 6, [5, 4, 5])])), {1}, reason: '5 were managed even heavier');
    expect(setbacks(days([squat(110, 5, [5, 5, 5]), squat(100, 8, [7, 7, 6])])), isEmpty, reason: '8 were never managed');
  });

  test('trend: several trainings and all sets, one day or one set more does not make it', () {
    final now = DateTime(2026, 12, 22);
    ExerciseLog press(double kg, List<int> reps) => ExerciseLog(name: 'Schulterdrücken', weight: kg, targetReps: 5, reps: reps);
    (Trend, double)? trend(Map<int, ExerciseLog> daysAgo) =>
        trendOf([for (final MapEntry(:key, :value) in daysAgo.entries) (now.subtract(Duration(days: key)), value)], now);
    final five = press(50, [5, 5, 5]);
    expect(trend({30: press(50, [5, 3, 3]), 1: five})!.$1, Trend.up, reason: 'more reps in the later sets count');
    expect(trend({30: press(50, [5, 5, 5]), 1: press(50, [5, 5, 5, 5])}), (Trend.flat, 0.0), reason: 'a set more is no strength');
    expect(trend({40: five, 35: five, 30: five, 12: five, 6: five, 1: press(50, [5, 4, 4])})!.$1, Trend.flat, reason: 'one bad day');
    expect(trend({40: five, 35: five, 30: press(55, [5, 5, 5]), 12: five, 6: five, 1: five})!.$2, closeTo(-3.226, .001),
        reason: 'one great day weighs a third, not all');
    expect(trend({90: press(40, [5, 5, 5]), 60: five}), isNull, reason: 'not trained in four weeks');
    // New: nothing before the window, so the first half against the latest, never a training on both sides.
    expect(trend({20: press(40, [5, 5, 5]), 10: press(70, [5, 5, 5]), 1: five})!.$2, closeTo(25, .001));
  });

  test('trend from bodyweight to added weight compares the whole load, not reps with a 1RM', () {
    final now = DateTime(2026, 11, 24);
    ExerciseLog pull(double kg, List<int> reps, {bool timed = false}) =>
        ExerciseLog(name: 'Klimmzüge', weight: kg, targetReps: 5, reps: reps, timed: timed);
    (Trend, double)? trend(ExerciseLog a, ExerciseLog b, {double? bodyWeight = 80}) => trendOf(
        [(now.subtract(const Duration(days: 28)), a), (now, b)], now, bodyWeightOf: (_) => bodyWeight);
    final (up, change) = trend(pull(0, [5, 5, 5]), pull(5, [5, 5, 5]))!;
    expect(up, Trend.up);
    expect(change, closeTo(6.25, .001), reason: '85 instead of 80 kg moved');
    expect(trend(pull(5, [5, 5, 5]), pull(0, [5, 5, 5]))!.$1, Trend.down, reason: 'and the other way round');
    expect(trend(pull(0, [30, 30], timed: true), pull(5, [30, 30], timed: true))!.$2, closeTo(6.25, .001), reason: 'holds too');
    expect(trend(pull(0, [5, 5, 5]), pull(5, [5, 5, 5]), bodyWeight: null), isNull, reason: 'not comparable without it');
    expect(trend(pull(5, [5, 5, 5]), pull(10, [5, 5, 5]), bodyWeight: null)!.$2, closeTo(100, .001), reason: 'both weighted: 1RM as before');
    expect(trend(pull(0, [5, 5, 4]), pull(0, [5, 5, 5]), bodyWeight: null)!.$1, Trend.up, reason: 'both without: reps as before');
  });

  test('partial exercise logs keep volume and do not enter strength comparisons', () {
    ExerciseLog press(List<int?> reps, {Progression? progression}) =>
        ExerciseLog(name: 'Schulterdrücken', weight: 50, targetReps: 5, reps: reps, progression: progression);
    final now = DateTime(2026, 12, 1);
    final partial = press([5, 5, null]);
    final removed = press([5, 5], progression: Progression.fewer);
    final completed = [
      (now.subtract(const Duration(days: 7)), press([5, 5, 5])),
      (now.subtract(const Duration(days: 3)), press([5, 5, 5])),
    ];
    final all = [...completed, (now.subtract(const Duration(days: 1)), partial), (now, removed)];
    expect((partial.volume, removed.volume, estimated1rm(partial), estimated1rm(removed)), (500.0, 500.0, 0.0, 0.0));
    expect(trendOf(all, now), (Trend.flat, 0.0));
    expect(setbacks(all), isEmpty);
    expect(setbacks([...all, (now, press([5, 5, 3]))]), {4});
  });

  test('assisted trend uses per-set help and measured body weight; backoff is excluded', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final now = DateTime(2026, 11, 24);
    Session train(int day, double? bodyWeight, List<double> weights, List<int> reps, {int? backoff}) => Session(
      workoutId: 'w', workoutName: 'A', date: DateTime(2026, 11, day), bodyWeight: bodyWeight,
      exercises: [ExerciseLog(name: 'Klimmzüge', weight: 0, weights: weights, targetReps: 5, reps: reps, backoff: backoff)],
    );
    final newest = train(24, 82, [-4, -8, -16], [6, 5, 4]);
    final baseline = train(10, 80, [0, 0, 0], [6, 5, 4]);
    store.sessions = [newest, baseline];
    (Trend, double)? trend() => store.exerciseTrend(store.historyOf('Klimmzüge'), now);
    double load(double kg, int reps) => kg * (1 + reps / 30);
    final start = load(80, 6) + load(80, 5) + load(80, 4);
    expect(trend()!.$2, closeTo(((load(78, 6) + load(74, 5) + load(66, 4)) / start - 1) * 100, .001));
    expect(newest.exercises.single.assisted, isTrue);

    final earlier = train(22, 81, [0, -12, -16], [6, 5, 5]);
    store.sessions = [train(24, 82, [-4, -8, -16], [6, 5, 4], backoff: 5), earlier, baseline];
    expect(trend()!.$2, closeTo(((load(81, 6) + load(69, 5) + load(65, 5)) / start - 1) * 100, .001));
    earlier.bodyWeight = null;
    expect(trend(), isNull);

    ExerciseLog row(double weight, {int? backoff}) =>
        ExerciseLog(name: 'Rudern', weight: weight, targetReps: 6, reps: [6, 6, 6], backoff: backoff);
    final rowing = [(baseline.date, row(40)), (earlier.date, row(38)), (newest.date, row(35, backoff: 5))];
    final (direction, change) = trendOf(rowing, now)!;
    expect(direction, Trend.down);
    expect(change, closeTo(-5, .001));
  });

  test('switching increase/decrease off keeps the step; old files with 0 read as off', () {
    final e = Exercise(name: 'Kniebeuge', weight: 100, sets: 1, reps: 5, increment: 5, up: false);
    final back = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
    expect((back.up, back.increment, back.down), (false, 5.0, false));
    back.applyResult(ExerciseLog(name: 'Kniebeuge', weight: 100, reps: [5], targetReps: 5));
    expect(back.weight, 100, reason: 'off: no increase');

    final old = Exercise.fromJson({'name': 'X', 'weight': 50, 'sets': 3, 'reps': 5, 'increment': 0, 'decrement': 5});
    expect((old.up, old.increment, old.down, old.decrement), (false, 2.5, true, 5.0));
  });

  test('assistance: negative weight, up means less help, through 0 into added weight; no 1RM or volume', () {
    unit.value = WeightUnit.kg;
    final e = Exercise(name: 'Klimmzüge', weight: -20, sets: 3, reps: 5, up: true, down: true, failsToDeload: 1);
    ExerciseLog log(double kg, List<int?> reps) => ExerciseLog(name: 'Klimmzüge', weight: kg, reps: reps, targetReps: 5);
    e.applyResult(log(-20, [5, 5, 5]));
    expect(e.weight, -17.5, reason: 'done: a step less help');
    e.applyResult(log(-17.5, [5, 4, 3]));
    expect(e.weight, -20, reason: 'deload: more help');
    final near = Exercise(name: 'Klimmzüge', weight: -2.5, sets: 1, reps: 5, up: true);
    near.applyResult(log(-2.5, [5]));
    near.applyResult(log(0, [5]));
    expect(near.weight, 2.5, reason: 'past 0 into added weight');
    final light = Exercise(name: 'Dips', weight: 2.5, sets: 1, reps: 5, down: true, failsToDeload: 1, decrement: 5);
    light.applyResult(ExerciseLog(name: 'Dips', weight: 2.5, reps: [2], targetReps: 5));
    expect(light.weight, 0, reason: 'added weight never turns into assistance by itself');

    expect((estimated1rm(log(-10, [5, 5, 5])), log(-10, [5, 5, 5]).volume), (0, 0));
    expect((weightLabel(-10), weightNum(-12.5)), ('−10 kg', '−12,5'));
    expect((parseWeight('−10'), parseWeight('-7,5')), (-10, -7.5));
    final back = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
    expect(back.weight, -20);
  });

  test('rep range: weight goes up only when every set reaches the top; custom reps per set', () {
    final e = Exercise(name: 'Rudern', weight: 50, sets: 2, reps: 5, maxReps: 8, failRestSeconds: 180);
    final again = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
    expect((again.maxReps, again.failRestSeconds), (8, 180));
    ExerciseLog log(List<int?> reps) =>
        Session.start(Workout(name: 'A', exercises: [again])).exercises.single..reps.setAll(0, reps);
    again.applyResult(log([8, 6]));
    expect((again.weight, again.fails), (50, 0), reason: 'in the range, not at the top');
    again.applyResult(log([8, 8]));
    expect(again.weight, 52.5);
    again.applyResult(log([4, 8]));
    expect(again.fails, 1, reason: 'below the bottom counts as a miss');

    final pyramid = Exercise(name: 'Bank', sets: 3, reps: 10, setReps: [10, 8, 6]);
    final l = Session.start(Workout(name: 'B', exercises: [pyramid])).exercises.single;
    expect(l.targets, [10, 8, 6]);
    l.reps.setAll(0, [10, 8, 6]);
    final back = ExerciseLog.fromJson(jsonDecode(jsonEncode(l.toJson())));
    expect(back.targets, [10, 8, 6]);
    expect(back.succeeded, true);
    expect(setsLabel(pyramid.repsPerSet, null), '10/8/6');
    expect(setsLabel([5, 5, 5], 8), '3×5–8');
  });

  test('period stats: per week from the first training, volume against the period before, records, duration', () {
    final now = DateTime(2026, 11, 3, 20);
    Session at(int daysAgo, double kg, {int minutes = 0}) {
      final d = now.subtract(Duration(days: daysAgo));
      return Session(
        workoutId: 'w',
        workoutName: 'A',
        date: d,
        finishedAt: minutes == 0 ? null : d.add(Duration(minutes: minutes)),
        exercises: [
          ExerciseLog(name: 'Kniebeuge', weight: kg, targetReps: 5, reps: [5, 5]),
        ],
      );
    }

    final sessions = [at(1, 100, minutes: 50), at(8, 90, minutes: 70), at(14, 80), at(120, 70), at(200, 60)];
    final p = periodStats(sessions, now, days: 90);
    expect(p.trainings, 3);
    expect(p.perWeek, closeTo(3 / (90 / 7), .01), reason: 'trained before the period: a break in it counts');
    expect(periodStats(sessions.take(3).toList(), now, days: 90).perWeek, closeTo(3 / 2, .01),
        reason: 'the very first training 2 weeks ago: a new user is not averaged down');
    expect(p.volume, 2700);
    expect(p.volumeBefore, isNull, reason: 'one training day in the 90 days before against three now: no comparison');
    expect(periodStats([...sessions, at(121, 70)], now, days: 90).volumeBefore, 1400, reason: 'two against three');
    expect(periodStats([...sessions.take(4), at(121, 70)], now, days: 90).volumeBefore, isNull,
        reason: 'the period before began before the very first training');
    expect((p.lifts, p.recordLifts), (1, 1), reason: '80, 90, 100 each beat everything before');
    expect(p.lastRecord, ('Kniebeuge', 100.0, now.subtract(const Duration(days: 1))));
    expect(p.typicalDuration, const Duration(minutes: 60), reason: 'only trainings with an end time');
    final parts = [at(1, 90, minutes: 4), at(1, 100, minutes: 60), at(3, 100, minutes: 60), at(5, 90, minutes: 62)];
    final q = periodStats(parts, now, days: 30);
    expect((q.trainings, q.perWeek), (4, 3), reason: 'two entries on one day are one training day');
    expect(q.typicalDuration, const Duration(minutes: 60), reason: 'the short part does not pull it down');
    final all = periodStats(sessions, now);
    expect((all.trainings, all.volumeBefore, all.recordLifts), (5, null, 1));
    expect(periodStats([at(1, 90), at(8, 100)], now, days: 90).lastRecord, isNull, reason: 'lighter than before');
  });

  test('a training left running ends at its last activity after 30 minutes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final w = Workout(
      name: 'A',
      exercises: [Exercise(name: 'Kniebeuge', sets: 1, reps: 5)],
    );
    store.workouts.add(w);
    final s = Session.start(w);
    await store.saveActive(s);
    expect(await store.autoFinish(DateTime.now().add(const Duration(hours: 2))), false, reason: 'nothing logged yet');
    s.exercises.single.reps[0] = 5;
    await store.saveActive(s);
    final last = s.lastActivity!;
    expect(await store.autoFinish(last.add(const Duration(minutes: 20))), false);
    expect(await store.autoFinish(last.add(const Duration(minutes: 31))), true);
    expect((store.active, store.sessions.first.finishedAt), (null, last));

    SharedPreferences.setMockInitialValues({'session.autoFinish': false});
    final off = await Store.open();
    await off.saveActive(Session.start(w)..exercises.single.reps[0] = 5);
    expect(await off.autoFinish(DateTime.now().add(const Duration(hours: 5))), false, reason: 'switched off in the settings');
  });

  test('session recap: sets, volume vs last time, records; body weight, note and tags survive JSON', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final w = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 100, sets: 2, reps: 5),
      Exercise(name: 'Rudern', weight: 50, sets: 2, reps: 5),
    ]);
    await store.saveWorkout(w);

    Future<Session> train(DateTime date, List<int?> rows) async {
      final s = Session.start(w);
      final dated = Session(workoutId: s.workoutId, workoutName: s.workoutName, date: date, exercises: s.exercises);
      dated.exercises[0].reps.setAll(0, [5, 5]);
      dated.exercises[1].reps.setAll(0, rows);
      await store.finishSession(dated);
      return dated;
    }

    final first = await train(DateTime(2026, 11, 1), [5, 5]);
    var r = sessionRecap(first, store.sessions);
    expect((r.setsDone, r.sets, r.succeeded, r.volumeBefore), (4, 4, 2, null));
    expect(r.records, isEmpty, reason: 'a first training sets no record');

    final second = await train(DateTime(2026, 11, 3), [5, null]); // squat +2.5, a row set skipped
    r = sessionRecap(second, store.sessions);
    expect((r.setsDone, r.succeeded), (3, 1));
    expect(r.volume, 102.5 * 10 + 52.5 * 5);
    expect(r.volumeBefore, 100 * 10 + 50 * 10);
    expect(r.records, [('Kniebeuge', 102.5), ('Rudern', 52.5)]);

    second
      ..bodyWeight = 82.4
      ..note = 'Gut geschlafen'
      ..mood = 3
      ..tags = ['Alkohol', 'Stress'];
    await store.updateSession(second);
    final reopened = await Store.open();
    expect(reopened.sessions.first.bodyWeight, 82.4);
    expect(reopened.sessions.first.note, 'Gut geschlafen');
    expect(reopened.sessions.first.mood, 3);
    expect(reopened.sessions.first.tags, ['Alkohol', 'Stress']);
  });

  test('changed during the training: swapped and added exercises and other set counts leave the plan as it is', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    final w = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, increment: 2.5),
      Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, increment: 2.5),
      Exercise(name: 'Rudern', weight: 50, sets: 3, reps: 5, increment: 2.5),
      Exercise(name: 'Dips', weight: 10, sets: 3, reps: 8, increment: 2.5, setWeights: [10, 10, 5]),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    final [squat, bench, row, dips] = s.exercises;
    // Kniebeuge: four sets instead of three, all hit. Bankdrücken: two of three, all hit.
    s.exercises[0] = squat.withSets(reps: [5, 5, 5, 5], targets: [5, 5, 5, 5], weights: [100, 100, 100, 100], doneAt: List.filled(4, null));
    s.exercises[1] = bench.withSets(reps: [5, 5], targets: [5, 5], weights: [60, 60], doneAt: [null, null]);
    // Rudern swapped for Kabelrudern before the first set; Dips four sets with their own per-set weights.
    s.exercises[2] = ExerciseLog.fromPlan(Exercise(name: 'Kabelrudern', weight: 45, sets: 3, reps: 10, restSeconds: 90), replaces: 'Rudern')
      ..reps.setAll(0, [10, 10, 10]);
    s.exercises[3] = dips.withSets(reps: [8, 8, 8, 8], targets: [8, 8, 8, 8], weights: [10, 10, 5, 5], doneAt: List.filled(4, null));
    s.exercises.add(ExerciseLog.fromPlan(Exercise(name: 'Facepulls', weight: 15, sets: 2, reps: 12), added: true)..reps.setAll(0, [12, 12]));
    await store.finishSession(s);

    expect([for (final e in w.exercises) (e.name, e.sets, e.weight)],
        [('Kniebeuge', 3, 102.5), ('Bankdrücken', 3, 60.0), ('Rudern', 3, 50.0), ('Dips', 3, 12.5)],
        reason: 'more sets: normal progression; fewer: weight holds; swapped out: untouched; no new plan entries');
    expect(w.exercises[3].setWeights, [12.5, 12.5, 7.5], reason: 'the plan keeps its three per-set weights');
    expect(w.exercises[1].fails, 0, reason: 'fewer sets is no miss');

    final j = jsonDecode(jsonEncode(s.toJson()))['exercises'] as List;
    expect((j[0]['replaces'], j[0]['restSeconds']), (null, null), reason: 'planned: rest lives in the plan');
    expect((j[2]['replaces'], j[2]['restSeconds'], j[4]['added']), ('Rudern', 90, true));
    final back = Session.fromJson(jsonDecode(jsonEncode(s.toJson())));
    expect((back.exercises[2].replaces, back.exercises[2].restSeconds, back.exercises[4].added), ('Rudern', 90, true));
  });

  test('reshaped: open sets take the edit, logged ones stay where they are', () {
    final log = ExerciseLog(name: 'Rudern', weight: 50, targetReps: 8, reps: [8, null, 7, null],
        doneAt: [DateTime(2026, 11, 12, 18), null, DateTime(2026, 11, 12, 18, 4), null]);
    final more = log.reshaped(Exercise(name: 'Rudern', weight: 55, sets: 5, reps: 10, maxReps: 12));
    expect(more.reps, [8, null, 7, null, null]);
    expect(more.targets, [8, 10, 8, 10, 10]);
    expect(more.weights, [50, 55, 50, 55, 55]);
    expect(more.doneAt, [DateTime(2026, 11, 12, 18), null, DateTime(2026, 11, 12, 18, 4), null, null]);
    expect(more.maxReps, 12);
    final fewer = log.reshaped(Exercise(name: 'Rudern', weight: 50, sets: 1, reps: 8));
    expect(fewer.reps, [8, null, 7], reason: 'never below the last logged set');
    final ramp = log.reshaped(Exercise(name: 'Rudern', sets: 4, reps: 8, setWeights: [40, 45, 50, 55], setReps: [10, 8, 8, 6]));
    expect(ramp.weights, [50, 45, 50, 55]);
    expect(ramp.targets, [8, 8, 8, 6]);
    final run = ExerciseLog(name: 'Laufen', weight: 0, targetReps: 20, reps: [null], cardio: true);
    expect(run.reshaped(Exercise.cardio(name: 'Laufen', minutes: 0, km: 5)).targetKm, 5);
  });

  test('reps in reserve: stored with the log, gone when its last set is open again', () {
    final log = ExerciseLog(name: 'Bankdrücken', weight: 70, targetReps: 5, reps: [5, 5, 5], rir: 2);
    expect(log.toJson()['rir'], 2);
    expect(ExerciseLog.fromJson(log.toJson()).rir, 2);
    expect(ExerciseLog(name: 'Bankdrücken', weight: 70, targetReps: 5, reps: [5]).toJson().containsKey('rir'), isFalse);
    expect(log.reshaped(Exercise(name: 'Bankdrücken', weight: 70, sets: 3, reps: 5)).rir, 2);
    expect(log.reshaped(Exercise(name: 'Bankdrücken', weight: 70, sets: 4, reps: 5)).rir, isNull, reason: 'a set more to do');
    expect(rirLabel(0), 'am Limit');
    expect([1, 4].map(rirLabel), ['1 Wdh. Reserve', '4+ Wdh. Reserve']);
  });

  test('heart rate: sampled every few seconds, stored, summed up', () {
    final start = DateTime(2026, 11, 26, 18);
    final s = Session(workoutId: 'w', workoutName: 'A', date: start, exercises: []);
    expect(s.recordPulse(90, start), isTrue);
    expect(s.recordPulse(95, start.add(const Duration(seconds: 2))), isFalse, reason: 'too soon');
    expect(s.recordPulse(120, start.add(const Duration(seconds: 5))), isTrue);
    expect(s.recordPulse(80, start.subtract(const Duration(seconds: 5))), isFalse, reason: 'before the start');
    s.recordPulse(130, start.add(const Duration(seconds: 10)));
    expect(s.toJson()['pulse'], [[0, 90], [5, 120], [10, 130]]);
    expect(Session.fromJson(jsonDecode(jsonEncode(s.toJson()))).pulse, s.pulse);
    expect(Session(workoutId: 'w', workoutName: 'A', exercises: []).toJson().containsKey('pulse'), isFalse);

    final sum = pulseSummary(s.pulse)!;
    expect((sum.avg, sum.max), (113, 130));
    expect(sum.above, const Duration(seconds: 5), reason: 'only from 120 on, above the threshold');
    s.pulse.add((600, 140));
    expect(pulseSummary(s.pulse)!.above, const Duration(seconds: 5), reason: 'a gap counts nothing');
    expect(pulseSummary([(0, 90)]), isNull);
  });

  test('a weight corrected in the training goes into the plan, by set', () {
    final press = Exercise(name: 'Schulterdrücken', weight: 51.25, sets: 3, reps: 5);
    press.setPlanWeights({1: 50, 2: 50});
    expect(press.weight, 51.25);
    expect(press.setWeights, [51.25, 50.0, 50.0], reason: 'set 1 was done already');
    press.setPlanWeights({0: 50});
    expect((press.weight, press.setWeights), (50.0, null), reason: 'all the same again: one weight');
    final ramp = Exercise(name: 'Rudern', sets: 3, reps: 8, setWeights: [40, 45, 50]);
    ramp.setPlanWeights({2: 47.5});
    expect(ramp.weight, 47.5);
    expect(ramp.setWeights, [40.0, 45.0, 47.5]);
  });

  test('settings changed in the training: steps, progression and rests, not sets', () {
    final plan = Exercise(name: 'Kniebeuge', weight: 100, sets: 5, reps: 5);
    final edited = Exercise(name: 'Kniebeuge', weight: 90, sets: 2, reps: 8, increment: 5, loadStep: 2.5,
        restSeconds: 180, failRestSeconds: 300, restPulse: false, down: true);
    plan.takeSettings(edited);
    expect((plan.increment, plan.loadStep, plan.restSeconds, plan.failRestSeconds, plan.restPulse, plan.down),
        (5.0, 2.5, 180, 300, false, true));
    expect((plan.weight, plan.sets, plan.reps), (100.0, 5, 5));
  });

  test('data from versions that learned rests: loads, the set rest applies, an old test stays readable', () {
    final old = Exercise.fromJson({
      ...Exercise(name: 'Kniebeuge', weight: 100, sets: 5, reps: 5, restSeconds: 180).toJson(),
      'learnRest': true,
      'setRests': {'2': 150},
      'restTrial': {'set': 4, 'seconds': 240, 'kg': 100, 'target': 5, 'since': '2026-11-01T18:00:00.000'},
      'restDeclined': '2026-11-01T18:00:00.000',
    });
    expect(old.restSeconds, 180);
    expect(old.toJson().keys, isNot(anyElement(isIn(['learnRest', 'setRests', 'restTrial', 'restDeclined']))));
    final log = ExerciseLog.fromJson({
      ...ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5, 5, 5, 5]).toJson(),
      'restTrial': {'set': 4, 'seconds': 240},
    });
    expect(log.toJson()['restTrial'], {'set': 4, 'seconds': 240});
  });

  test('the training rests follow the editor', () {
    final log = ExerciseLog.fromPlan(Exercise(name: 'Rudern', restSeconds: 90), added: true);
    final next = log.reshaped(Exercise(name: 'Rudern', restSeconds: 150, failRestSeconds: 200));
    expect((next.restSeconds, next.failRestSeconds), (150, 200));
  });

  group('0.11 sets actually lifted', () {
    final now = DateTime(2026, 12, 12, 20);
    Session at(int daysAgo, ExerciseLog log) =>
        Session(workoutId: 'w', workoutName: 'A', date: now.subtract(Duration(days: daysAgo)), exercises: [log]);

    test('11.1 a skipped heavier set sets no record and no estimate', () {
      final before = ExerciseLog(name: 'Kniebeuge', weight: 90, targetReps: 5, reps: [5, 5]);
      final today = ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, null], weights: [80, 100]);
      expect(today.weight, 100, reason: 'the configured weight stays for editing and progression');
      expect((today.topLoad, today.liftedWeight), (80.0, 80.0));
      expect(today.volume, 400);
      expect(estimated1rm(today), 0, reason: 'incomplete: no new estimate');
      final sessions = [at(0, today), at(3, before)];
      final p = periodStats(sessions, now, days: 30);
      expect((p.recordLifts, p.lastRecord, p.volume), (0, null, 400 + 900.0));
      expect(sessionRecap(sessions.first, sessions).records, isEmpty);
    });

    test('a heavier set done in a partly done exercise is a record, a tie is not', () {
      final first = ExerciseLog(name: 'Bankdrücken', weight: 60, targetReps: 5, reps: [5, 5]);
      final partial = ExerciseLog(name: 'Bankdrücken', weight: 65, targetReps: 5, reps: [5, null], weights: [65, 60]);
      final tie = ExerciseLog(name: 'Bankdrücken', weight: 65, targetReps: 5, reps: [5, 5]);
      expect(periodStats([at(1, partial), at(5, first)], now).lastRecord?.$2, 65);
      expect(periodStats([at(0, tie), at(1, partial), at(5, first)], now).lastRecord?.$3, now.subtract(const Duration(days: 1)));
      expect(periodStats([at(5, first)], now).recordLifts, 0, reason: 'a first training is the baseline');
    });

    test('11.2 best set estimate from the strongest single set', () {
      final log = ExerciseLog(name: 'Bankdrücken', weight: 52.5, targetReps: 5, reps: [5, 4, 3], weights: [52.5, 52.5, 45]);
      final best = bestSetEstimate(log)!;
      expect(best.kg, closeTo(61.25, 1e-9));
      expect((best.set.index, best.set.reps, best.set.kg), (0, 5, 52.5));
      expect(estimated1rm(log), best.kg);
    });

    test('no estimate for assistance, holds, unloaded or non-finite sets', () {
      expect(bestSetEstimate(ExerciseLog(name: 'Klimmzüge', weight: -10, targetReps: 5, reps: [5, 5])), isNull);
      expect(bestSetEstimate(ExerciseLog(name: 'Farmers Walk', weight: 24, targetReps: 30, reps: [30], timed: true)), isNull);
      expect(bestSetEstimate(ExerciseLog(name: 'Liegestütze', weight: 0, targetReps: 10, reps: [10])), isNull);
      final broken = ExerciseLog(name: 'X', weight: 50, targetReps: 5, reps: [5, 5], weights: [double.nan, 50]);
      expect((broken.liftedSets.length, broken.topLoad, broken.volume), (1, 50.0, 250.0));
      final zero = ExerciseLog(name: 'X', weight: 50, targetReps: 5, reps: [0, 5], weights: [80, 50]);
      expect(zero.topLoad, 50, reason: 'zero reps are no set done');
    });

    test('kg/lb parity: the estimate is in kg, the unit only changes the display', () {
      final kg = ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5]);
      unit.value = WeightUnit.lb;
      try {
        expect(estimated1rm(kg), closeTo(100 * (1 + 5 / 30), 1e-9));
      } finally {
        unit.value = WeightUnit.kg;
      }
    });
  });

  group('0.11 logging apart from planning', () {
    Future<(Store, Workout, Workout)> setup() async {
      SharedPreferences.setMockInitialValues({});
      final store = await Store.open();
      final a = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 80, sets: 2, reps: 5, fails: 1)]);
      final b = Workout(name: 'B', exercises: [Exercise(name: 'Kniebeuge', weight: 80, sets: 2, reps: 5)]);
      await store.saveWorkout(a);
      await store.saveWorkout(b);
      return (store, a, b);
    }

    test('11.3 today only survives a restart, holds both plans; the plan option changes A only', () async {
      var (store, a, b) = await setup();
      final s = store.startSession(a);
      s.exercises.single
        ..weights.setAll(0, [75, 75])
        ..weightOverride = true
        ..reps.setAll(0, [5, 5]);
      await store.saveActive(s);

      store = await Store.open(); // restart
      final resumed = store.active!;
      expect(resumed.exercises.single.weightOverride, isTrue);
      await store.finishSession(resumed);
      a = store.workouts.first;
      b = store.workouts.last;
      expect(store.sessions.single.exercises.single.weights, [75, 75]);
      expect((a.exercises.single.weight, b.exercises.single.weight, a.exercises.single.fails), (80.0, 80.0, 1),
          reason: 'held: no step, the fail counter as it was');
      expect(store.sessions.single.exercises.single.decision?.outcome, Progression.override);

      final heavier = store.startSession(a);
      heavier.exercises.single
        ..weights.setAll(0, [100, 100])
        ..weightOverride = true
        ..reps.setAll(0, [5, 5]);
      await store.finishSession(heavier);
      expect(a.exercises.single.weight, 80, reason: 'a heavier one-off does not sneak into the plan');

      final edit = store.startSession(a);
      edit.exercises.single
        ..weights.setAll(0, [75, 75])
        ..planWeights = [75, 75]
        ..reps.setAll(0, [5, 5]);
      await store.finishSession(edit);
      expect((a.exercises.single.weight, b.exercises.single.weight), (75.0, 80.0), reason: 'no increase on top this time');
      expect(edit.exercises.single.decision?.outcome, Progression.planEdited);

      await store.deleteSession(edit);
      expect(a.exercises.single.weight, 80, reason: 'the pre-edit snapshot undoes it');
    });

    test('a staged per-set plan change goes back on delete, normal logging still progresses', () async {
      final (store, a, _) = await setup();
      final s = store.startSession(a);
      s.exercises.single
        ..planWeights = [80, 70]
        ..reps.setAll(0, [5, 5]);
      await store.finishSession(s);
      expect(a.exercises.single.setWeights, [80, 70]);
      await store.deleteSession(s);
      expect((a.exercises.single.weight, a.exercises.single.setWeights), (80.0, null));

      final normal = store.startSession(a);
      normal.exercises.single.reps.setAll(0, [5, 5]);
      await store.finishSession(normal);
      expect(a.exercises.single.weight, 82.5);
    });

    test('override and staged plan survive JSON; discarding drops them', () {
      final log = ExerciseLog(name: 'X', weight: 50, targetReps: 5, reps: [null], weightOverride: true, planWeights: [45]);
      final back = ExerciseLog.fromJson(jsonDecode(jsonEncode(log.toJson())));
      expect(back.weightOverride, isTrue);
      expect(back.planWeights, [45]);
      final old = ExerciseLog.fromJson({'name': 'X', 'weight': 50, 'targetReps': 5, 'reps': [5]});
      expect((old.weightOverride, old.planWeights), (false, null), reason: 'older data: no override');
    });
  });
}

