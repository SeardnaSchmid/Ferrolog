import 'dart:convert';

import 'package:ferrolog/loading.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ExerciseLog _log(double kg, List<int?> reps, {int target = 5, int? rir, int? maxReps, List<double>? weights}) =>
    ExerciseLog(name: 'Kniebeuge', weight: kg, targetReps: target, reps: reps, rir: rir, maxReps: maxReps, weights: weights);

Exercise _squat({double kg = 100}) => Exercise(name: 'Kniebeuge', weight: kg, sets: 3, reps: 5, auto: true);

void main() {
  setUp(() => unit.value = WeightUnit.kg);

  /// A squat-like exercise and what one training makes of it, as "weight reps/reps/reps".
  String plan(Exercise e) =>
      '${e.setWeights?.map((w) => w.toStringAsFixed(1)).join('/') ?? e.weight.toStringAsFixed(1)} ${e.repsPerSet.join('/')}';

  /// Trains [e] making every goal, [n] times; the plan after each.
  List<String> climb(Exercise e, int n, {required double step, double percent = 2.5, double? bodyWeight, int? rir}) => [
        for (var i = 0; i < n; i++)
          () {
            e.applyResult(
                ExerciseLog(
                    name: e.name, weight: e.weight, weights: e.weights, targetReps: e.reps, targets: e.repsPerSet,
                    maxReps: e.maxReps, reps: List.of(e.repsPerSet), timed: e.timed, rir: rir),
                grid: step, percent: percent, bodyWeight: bodyWeight);
            return plan(e);
          }(),
      ];

  Exercise lift(double kg, int sets, int reps, {int? top, bool timed = false}) =>
      Exercise(name: 'Übung', weight: kg, sets: sets, reps: reps, maxReps: top, timed: timed, auto: true);

  test('the examples of the plan document: weight first, else single reps spread over the sets', () {
    expect(climb(lift(117.5, 3, 5), 1, step: 2.5), ['120.0 5/5/5']);
    expect(climb(lift(80, 3, 5), 2, step: 2.5), ['80.0 6/5/5', '82.5 5/5/5']);
    expect(climb(lift(140, 3, 5), 2, step: 10), ['140.0 6/5/5', '150.0 5/5/5']);
    expect(climb(lift(45, 3, 6), 3, step: 5), ['45.0 7/6/6', '45.0 7/7/6', '50.0 6/6/6']);
    final curls = climb(lift(10, 3, 10), 8, step: 2.5);
    expect(curls.sublist(0, 3), ['10.0 11/10/10', '10.0 11/11/10', '10.0 11/11/11']);
    expect(curls.sublist(6), ['10.0 13/12/12', '12.5 10/10/10']);
  });

  test('no answer about the reserve, or none left, never holds; an answer is a shortcut of one step at most', () {
    for (final rir in [null, 0]) {
      expect(climb(lift(80, 3, 5), 2, step: 2.5, rir: rir), ['80.0 6/5/5', '82.5 5/5/5'], reason: '$rir');
    }
    expect(climb(lift(45, 3, 6), 1, step: 5, rir: 2), ['50.0 6/6/6'], reason: '18 + 2 reps = 900 kg');
    expect(climb(lift(45, 3, 6), 1, step: 5, rir: 1), ['45.0 7/7/6'], reason: 'one stage skipped');
    expect(climb(lift(200, 3, 5), 1, step: 2.5, rir: 4), ['202.5 5/5/5'], reason: 'never two steps');
    final e = lift(45, 3, 6);
    expect(e.applyResult(_log(45, [6, 6, 5], target: 6, rir: 4), grid: 5), Progression.miss, reason: 'a miss: the reserve does not count');
    expect(plan(e), '45.0 6/6/6');
  });

  test('more reps than asked count', () {
    final e = lift(45, 3, 6);
    expect(e.applyResult(_log(45, [8, 7, 6], target: 6), grid: 5), Progression.up);
    expect(plan(e), '50.0 6/6/6');
  });

  test('the percent is adjustable', () {
    expect(climb(lift(80, 3, 5), 1, step: 2.5, percent: 5), ['82.5 5/5/5']);
    expect(climb(lift(117.5, 3, 5), 2, step: 2.5, percent: 1), ['117.5 6/5/5', '120.0 5/5/5']);
  });

  test('missed: the goal follows what was done, never above the old one, far below it one step down', () {
    final e = lift(80, 3, 5);
    expect(e.applyResult(_log(80, [5, 5, 4]), grid: 2.5), Progression.miss);
    expect(plan(e), '80.0 5/5/5', reason: '14 reps + 2.5 % round up to the old goal');
    expect(e.applyResult(_log(80, [5, 4, 4]), grid: 2.5), Progression.goalDown);
    expect(plan(e), '80.0 5/5/4');
    expect(e.baseReps, [5, 5, 5]);
    expect(climb(e, 3, step: 2.5), ['80.0 5/5/5', '80.0 6/5/5', '82.5 5/5/5'], reason: 'and up again');

    final interim = lift(45, 3, 6)..setGoal([7, 7, 6]);
    expect(interim.applyResult(_log(45, [7, 6, 5], target: 7), grid: 5), Progression.goalDown);
    expect(plan(interim), '45.0 7/6/6');

    final far = lift(80, 3, 5);
    expect(far.applyResult(_log(80, [4, 3, 2]), grid: 2.5), Progression.weightDown);
    expect(plan(far), '77.5 5/5/5');
    final bar = lift(72.5, 3, 5);
    expect(bar.applyResult(_log(72.5, [3, 2, 2]), grid: 7.5, bar: BarbellSetup(20, const [20, 10, 5])), Progression.weightDown);
    expect(bar.weight, 70, reason: 'what the plates can load');
    final least = lift(2.5, 3, 5);
    expect(least.applyResult(_log(2.5, [3, 2, 2]), grid: 2.5), Progression.goalDown, reason: 'nothing lighter with weight left');
    expect(plan(least), '2.5 3/3/2');
  });

  test('never stuck: from any result the plan moves on, whatever the reserve', () {
    for (final (kg, step) in [(2.0, 2.0), (8.0, 2.0), (40.0, 5.0), (100.0, 2.5)]) {
      final e = lift(kg, 3, 8);
      final seen = <String>{plan(e)};
      for (final after in climb(e, 40, step: step)) {
        expect(seen.add(after), isTrue, reason: '$kg kg: $after twice');
      }
      expect(e.weight, greaterThan(kg));
    }
  });

  test('bad days hold the goal twice in a row, pain always', () {
    final e = _squat();
    for (final why in [Progression.badDay, Progression.badDay, Progression.goalDown]) {
      expect(e.applyResult(_log(100, [5, 4, 4]), grid: 2.5, badDay: true), why);
    }
    expect(e.applyResult(_log(100, [5, 5, 5], rir: 4), grid: 2.5, pain: true), Progression.pain);
    expect(plan(e), '100.0 5/5/4');
  });

  test('different sets: the volume of all, the next rep where least was added', () {
    final e = Exercise(name: 'Curls', weight: 12, sets: 2, reps: 10, setReps: [10, 8], auto: true);
    expect(climb(e, 3, step: 2).first, '12.0 11/8');
    expect(e.baseReps, [10, 8]);
    final top = Exercise(name: 'x', weight: 100, sets: 3, reps: 3, setWeights: [100, 70, 70], setReps: [3, 8, 8], auto: true);
    expect(climb(top, 1, step: 2.5), ['100.0/70.0/70.0 4/8/8']);
    expect(climb(top, 1, step: 2.5), ['102.5/72.5/72.5 3/8/8']);
  });

  test('a range: the goal climbs to its top, then the weight goes up whatever the step, and the range never grows', () {
    final e = lift(8, 3, 10, top: 12);
    expect(climb(e, 7, step: 4),
        ['8.0 11/10/10', '8.0 11/11/10', '8.0 11/11/11', '8.0 12/11/11', '8.0 12/12/11', '8.0 12/12/12', '12.0 10/10/10']);
    expect(e.maxReps, 12);
    e.applyResult(_log(12, [12, 12, 11], target: 10, maxReps: 12, rir: 4), grid: 4);
    expect(plan(e), '12.0 12/12/12', reason: 'the reserve shortens the climb, the weight waits for the top');
    final last = Exercise(name: 'x', weight: 20, sets: 2, reps: 8, maxReps: 9, auto: true, loads: const [10, 20]);
    expect(last.applyResult(_log(20, [9, 9], target: 8, maxReps: 9), grid: 10), Progression.limit);
    expect(Exercise.fromJson(jsonDecode(jsonEncode((lift(8, 3, 10, top: 12)..setGoal([12, 12, 12])).toJson()))).maxReps, 12,
        reason: 'a goal at the top is still a range');
  });

  test('holding times: five seconds in one set at a time', () {
    expect(climb(lift(24, 3, 30, timed: true), 4, step: 2),
        ['24.0 35/30/30', '24.0 35/35/30', '26.0 30/30/30', '26.0 35/30/30']);
    expect(climb(lift(0, 3, 30, timed: true), 2, step: 2.5), ['0.0 35/30/30', '0.0 35/35/30']);
    expect(climb(lift(48, 2, 40, top: 45, timed: true), 3, step: 2), ['48.0 45/40', '48.0 45/45', '50.0 40/40']);
  });

  test('without weight: reps without an upper limit, one hint on the way, a range is a limit', () {
    final e = lift(0, 3, 19);
    PlanDecision train() => decideExercise(
        e,
        ExerciseLog(name: e.name, weight: 0, targetReps: e.reps, targets: e.repsPerSet, reps: List.of(e.repsPerSet)),
        (badDay: false, pain: false, step: 2.5, source: LoadSource.guess, bar: null, percent: 2.5, bodyWeight: null))!;
    final first = train(), second = train();
    expect([first.after.setReps, second.after.setReps], [[20, 20, 19], [21, 20, 20]]);
    String label(PlanDecision d) => progressionLabel(d.outcome!, before: d.before, after: d.after);
    expect(label(first), contains('Zusatzgewicht'));
    expect(label(second), isNot(contains('Zusatzgewicht')), reason: 'only once');
    final range = lift(0, 3, 8, top: 9);
    expect(climb(range, 4, step: 2.5), ['0.0 9/8/8', '0.0 9/9/8', '0.0 9/9/9', '0.0 9/9/9']);
    expect(range.applyResult(_log(0, [9, 9, 9], target: 9, maxReps: 9)), Progression.addWeight);
  });

  test('assistance: body weight less the help where known, else always one stage in between', () {
    expect(climb(lift(-10, 3, 5), 3, step: 5, bodyWeight: 90), ['-10.0 6/5/5', '-5.0 5/5/5', '-5.0 6/5/5']);
    expect(climb(lift(-10, 3, 5), 4, step: 5), ['-10.0 6/5/5', '-5.0 5/5/5', '-5.0 6/5/5', '0.0 5/5/5']);
    expect(climb(lift(-10, 3, 5), 1, step: 5, rir: 1), ['-5.0 5/5/5'], reason: 'the reserve skips the stage');
    expect(climb(lift(-2, 3, 5)..setGoal([6, 5, 5]), 1, step: 5), ['0.0 5/5/5'], reason: 'less than the least help is none');
    final missed = lift(-10, 3, 5);
    expect(missed.applyResult(_log(-10, [3, 2, 2]), grid: 5, bodyWeight: 90), Progression.weightDown);
    expect(plan(missed), '-15.0 5/5/5');
    final odd = lift(-100, 3, 5);
    expect(odd.decide(_log(-100, [5, 5, 5]), grid: 5, bodyWeight: 90).$2!.bodyWeight, isNull, reason: 'more help than body weight');
  });

  test('a weight changed by hand: raised it starts at the base goal, lowered it keeps extra reps but no lowered goal', () {
    Exercise at(List<int> goal) => lift(10, 3, 5)..setGoal(goal);
    void all(Exercise e, double kg) => e.setPlanWeights({0: kg, 1: kg, 2: kg});
    final up = at([7, 7, 6]);
    all(up, 12.5);
    expect((plan(up), up.state!.base), ('12.5 5/5/5', null));
    final down = at([7, 7, 6]);
    all(down, 7.5);
    expect(plan(down), '7.5 7/7/6');
    final low = at([5, 4, 4]);
    all(low, 7.5);
    expect(plan(low), '7.5 5/5/5');

    final lifted = at([7, 7, 7]);
    expect(lifted.applyResult(_log(12.5, [5, 5, 5], target: 7), grid: 2.5), Progression.moreReps);
    expect(plan(lifted), '12.5 6/5/5', reason: 'heavier than planned at the base goal: that step is taken');
  });

  test('deload moves down by whole steps from the actual load', () {
    final e = _squat(kg: 101)..loadStep = 5;
    expect(e.applyResult(_log(101, [3, 3, 2])), Progression.weightDown);
    expect(e.weight, 96, reason: 'one step');
    expect(deloadTo(92, 5), 82);
    expect(deloadTo(12.5, 10), 2.5);
    expect(deloadTo(10, 10), 10);
  });

  group('a machine with uneven weights', () {
    const loads = <double>[5, 7, 12, 20, 25];

    test('typed with spaces, semicolons or commas; a decimal comma stays one', () {
      expect(parseLoads('5 7  12,5 20'), [5, 7, 12.5, 20]);
      expect(parseLoads('20, 5; 7,5\n7.5'), [5, 7.5, 20]);
      expect(parseLoads('5 x'), isNull);
      expect(parseLoads('5 -7'), isNull);
      expect(parseLoads(''), isEmpty);
    });

    test('plus and minus go to the next one, help the other way round', () {
      expect(nudgeWeight(7, 2.5, 1, loads: loads), 12);
      expect(nudgeWeight(8, 2.5, -1, loads: loads), 7);
      expect((nudgeWeight(25, 2.5, 1, loads: loads), nudgeWeight(5, 2.5, -1, loads: loads)), (25, 5));
      expect((nudgeWeight(-12, 2.5, 1, loads: loads), nudgeWeight(-12, 2.5, -1, loads: loads)), (-7, -20));
      expect(nudgeWeight(-5, 2.5, 1, loads: loads), 0, reason: 'less than the least help is none');
    });

    test('auto goes to the next one, per set, and one down', () {
      Exercise plan(double kg) => Exercise(name: 'Beinpresse', weight: kg, sets: 3, reps: 5, auto: true, loads: loads);
      final fits = plan(20);
      expect(fits.applyResult(_log(20, [7, 6, 6]), grid: 5), Progression.up);
      expect(fits.weight, 25);
      final far = plan(12);
      expect(far.applyResult(_log(12, [5, 5, 5], rir: 4), grid: 2.5), Progression.moreReps, reason: '20 kg, not 14.5');
      expect(far.weight, 12);
      final mixed = Exercise(name: 'x', weight: 25, sets: 2, reps: 5, setWeights: [20, 5], auto: true, loads: loads);
      expect(mixed.applyResult(_log(20, [15, 15], weights: [20, 5]), grid: 5), Progression.up);
      expect(mixed.weights, [25, 7]);
      final top = plan(25);
      for (var i = 0; i < 9; i++) {
        expect(top.applyResult(_log(25, List.of(top.repsPerSet)), grid: 5), Progression.moreReps, reason: 'no weight left');
      }
      expect([top.weight, top.repsPerSet], [25, [8, 8, 8]]);
      final down = plan(20);
      expect(down.applyResult(_log(20, [3, 3, 3]), grid: 5), Progression.weightDown);
      expect(down.weight, 12);
      final least = plan(5);
      expect(least.applyResult(_log(5, [3, 3, 3]), grid: 5), Progression.goalDown);
      expect(least.weight, 5);
      final help = plan(-12);
      expect(help.applyResult(_log(-12, [5, 5, 5], rir: 2), grid: 5), Progression.up);
      expect(help.weight, -7);
    });

    test('the fixed mode takes the next one too', () {
      final e = Exercise(name: 'x', weight: 12, sets: 3, reps: 5, loads: loads, down: true, decrement: 5);
      expect(e.decide(_log(12, [5, 5, 5])).$1, Progression.up);
      expect(e.weight, 20);
      e.fails = 2;
      expect(e.decide(_log(20, [5, 5, 4])).$1, Progression.deload);
      expect(e.weight, 12, reason: 'closest to 15');
      e.weight = 25;
      expect((e.decide(_log(25, [5, 5, 5])).$1, e.weight), (Progression.limit, 25));
    });
  });

  test('a range without room is a fixed target', () {
    final e = Exercise(name: 'Kniebeuge', weight: 10, sets: 3, reps: 5, maxReps: 5, auto: true);
    expect(e.maxReps, isNull);
    expect(e.applyResult(_log(10, [5, 5, 5], maxReps: 5), grid: 2.5), Progression.moreReps);
    expect(e.repsPerSet, [6, 5, 5]);
    expect(Exercise(name: 'x', sets: 2, reps: 10, setReps: [10, 8], maxReps: 10).maxReps, 10, reason: 'room above one set');
  });

  test('the fixed mode is untouched', () {
    final fixed = Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5);
    expect(fixed.applyResult(_log(100, [5, 5, 5], rir: 4)), isNull);
    expect(fixed.weight, 102.5);
    expect(fixed.state, isNull);
  });

  test('deload takes the closest load, plates included', () {
    expect(deloadTo(52.5, 5), 47.5, reason: '−9.5 %, not −19 %');
    expect(deloadTo(150, 10), 130, reason: 'equally close: the lighter');
    expect(deloadTo(100, 2.5), 90);
    expect(deloadTo(52.5, 5, share: .95), 47.5, reason: 'at least one step');
    final bar = BarbellSetup(20, const [20, 10, 5]);
    expect(deloadTo(72.5, 7.5, bar: bar), 70, reason: '65.25 is closest to 70 (25 a side), 65 can\'t be loaded');
    expect(deloadTo(30, 10, bar: bar), 20, reason: 'down to the bare bar');
    expect(deloadTo(15, 2.5, bar: bar), 12.5, reason: 'below the bar: another bar, plain steps');
  });

  test('the step of the plates leads to the next load they can make', () {
    BarbellSetup bar(List<double> plates) => BarbellSetup(20, plates);
    expect(platesStep(bar([20, 10, 5]), [72.5]), 7.5, reason: '80 kg');
    expect(platesStep(bar([25, 20, 15, 10]), [80]), 10, reason: '35 a side');
    expect(platesStep(bar([25, 20, 15, 10]), [20]), 20, reason: 'from the bare bar');
    expect(platesStep(bar([20, 10, 5, 2.5, 1.25]), [100]), 2.5);
    expect(platesStep(bar([20, 10, 5]), [80, 90, 100]), 10);
    expect(platesStep(bar([20, 15]), [60, 80]), 20, reason: '+10 fails: no 25 a side');
    expect(platesStep(bar([20, 10, 5]), [12.5]), 10, reason: 'below the bar');
    expect(platesStep(bar(const []), [80]), isNull);
    unit.value = WeightUnit.lb;
    expect(shown(platesStep(BarbellSetup(45, const [45, 25, 10, 5]), [toKg(225)])!), 10);
    expect(isLoadable(toKg(225), BarbellSetup(45, const [45])), isTrue);
  });

  test('sets added in the training are extra work: only the planned ones steer the plan', () {
    final heavier = _squat();
    expect(heavier.applyResult(_log(100, [5, 5, 5, 3], rir: 2, weights: [100, 100, 100, 110])), Progression.up);
    expect(heavier.weight, 102.5);

    final missedExtra = _squat();
    expect(missedExtra.applyResult(_log(100, [5, 5, 5, 2], rir: 2)), Progression.up);
    expect((missedExtra.weight, missedExtra.fails), (102.5, 0));

    final easyExtra = _squat();
    expect(easyExtra.decide(_log(100, [5, 5, 5, 5], rir: 4, weights: [100, 100, 100, 60])).$2!.reserve, 0,
        reason: 'the reserve of a light set says nothing about the heavy ones');

    final ramp = Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, setWeights: [90, 95, 100]);
    ramp.applyResult(_log(100, [5, 5, 5, 5], weights: [90, 95, 100, 60]));
    expect(ramp.setWeights, [92.5, 97.5, 102.5]);
  });

  group('store', () {
    late Store store;
    late Workout w;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = Store(await SharedPreferences.getInstance());
      w = Workout(name: 'A', exercises: [
        Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, auto: true),
        Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5),
        Exercise(name: 'Kurzhantel-Curls', weight: 12, sets: 3, reps: 10, auto: true),
      ]);
      await store.saveWorkout(w);
    });

    Future<Session> train(DateTime date, List<int> squat, {int? rir, List<String> tags = const []}) async {
      final s = store.startSession(w, date)..date = date;
      s.exercises[0]
        ..reps.setAll(0, squat)
        ..rir = rir;
      s.exercises[1].reps.setAll(0, [5, 5, 5]);
      s.exercises[2]
        ..reps.setAll(0, List.filled(3, s.exercises[2].targets.first))
        ..rir = 2;
      s.tags = [...tags];
      await store.finishSession(s, at: date.add(const Duration(hours: 1)));
      return s;
    }

    test('uneven weights: the step, its source, the comeback and the stored plan', () async {
      final e = w.exercises[0]
        ..weight = 20
        ..loadStep = 5
        ..loads = const [5, 7, 12, 20, 32];
      expect(store.loadStepOf(e), (12, LoadSource.list), reason: 'before a step set by hand');
      expect(store.loadStepOf(e, from: [32]), (12, LoadSource.list), reason: 'the last one: the gap below');
      expect(store.comebackWeights(e, 20), [12, 12, 12]);
      final back = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
      expect(back.loads, [5, 7, 12, 20, 32]);
      expect(Exercise(name: 'x').toJson().containsKey('loads'), isFalse);
      final s = await train(DateTime(2026, 11, 2, 18), [5, 5, 5], rir: 4);
      final d = s.exercises[0].decision!;
      expect((d.step, d.stepSource, d.outcome), (12, LoadSource.list, Progression.moreReps));
      expect(PlanDecision.fromJson(jsonDecode(jsonEncode(d.toJson())))!.stepSource, LoadSource.list);
    });

    test('load steps: the exercise’s plates, learned from the weights used, else a start value', () {
      expect(store.loadStepOf(w.exercises[0]), (2.5, LoadSource.guess));
      w.exercises[0].barbellSetups = {WeightUnit.kg: BarbellSetup(20, [20, 10, 5, 2.5, 1.25])};
      expect(store.loadStepOf(w.exercises[0]), (2.5, LoadSource.plates));
      expect(store.loadStepOf(w.exercises[1]), (2.5, LoadSource.guess), reason: 'bench keeps its own setup');
      expect(store.loadStepOf(w.exercises[2]), (2.0, LoadSource.guess));
      expect(store.loadStepOf(Exercise(name: 'Latzug')), (2.5, LoadSource.guess));
      final raise = Exercise(name: 'Seitheben', weight: 10, increment: 1.25);
      expect(store.loadStepOf(raise), (2.5, LoadSource.guess));
      store.sessions = [
        for (final (i, kg) in [6.0, 8.0, 10.0].indexed)
          Session(workoutId: 'x', workoutName: 'X', date: DateTime(2026, 10, i + 1), exercises: [
            ExerciseLog(name: 'Seitheben', weight: kg, targetReps: 12, reps: [12]),
          ]),
      ];
      expect(store.loadStepOf(raise), (2.0, LoadSource.learned));
      raise.loadStep = 2.5;
      expect(store.loadStepOf(raise), (2.5, LoadSource.set), reason: 'set by hand wins');
      final press = Exercise(name: 'Kniebeuge', weight: 100, auto: true, loadStep: 5);
      expect(store.loadStepOf(press), (5.0, LoadSource.set), reason: 'over the plates too');
      expect(Exercise.fromJson(press.toJson()).loadStep, 5);
      expect(Exercise.fromJson((press..auto = false).toJson()).loadStep, 5, reason: 'fixed mode keeps the step too');
    });

    test('learned step: one odd weight doesn\'t count, a finer step does, help counts too', () {
      void trained(List<double> kgs) => store.sessions = [
            for (final (i, kg) in kgs.indexed)
              Session(workoutId: 'x', workoutName: 'X', date: DateTime(2026, 10, 20 - i), exercises: [
                ExerciseLog(name: 'Latzug', weight: kg, targetReps: 8, reps: [8]),
              ]),
          ];
      (double, LoadSource) step(double plan) => store.loadStepOf(Exercise(name: 'Latzug', weight: plan));
      trained([62.5, 61, 60, 60]);
      expect(step(62.5), (2.5, LoadSource.learned));
      expect(step(61), (.5, LoadSource.learned), reason: 'planned on purpose');
      trained([62.5, 61, 61, 60]);
      expect(step(62.5), (.5, LoadSource.learned), reason: 'used twice');
      trained([12.5, 11.25, 10, 10]);
      expect(step(12.5), (1.25, LoadSource.learned), reason: 'half steps are real');
      trained([-20, -25, -30]);
      expect(step(-20), (5.0, LoadSource.learned));
      expect(step(20), (2.5, LoadSource.guess), reason: 'help says nothing about added weight');
    });

    test('plates: the plan only goes to loads they can make', () async {
      final squat = w.exercises[0]
        ..weight = 72.5
        ..barbellSetups = {WeightUnit.kg: BarbellSetup(20, const [20, 10, 5])};
      final s = await train(DateTime(2026, 10, 1, 18), [5, 5, 5], rir: 4);
      expect((squat.weight, s.exercises[0].decision!.step), (80, 7.5));
      expect(store.comebackWeights(squat, 10), [70, 70, 70]);
    });

    test('fixed mode accepts whole multiples of the configured step', () {
      final fixed = Exercise(name: 'Beinpresse', weight: 100, sets: 3, reps: 5, loadStep: 5);
      fixed.applyResult(_log(100, [5, 5, 5]));
      expect(fixed.weight, 100);
      fixed.increment = 10;
      fixed.applyResult(_log(100, [5, 5, 5]));
      expect(fixed.weight, 110);
      expect(ExerciseLog.fromJson(ExerciseLog.fromPlan(fixed).toJson()).loadStep, 5);
    });

    test('a recorded equipment step governs progression when the plan has none', () async {
      final squat = w.exercises[0]..weight = 122.5;
      final bench = w.exercises[1];
      final s = store.startSession(w);
      s.exercises[0] = s.exercises[0].reshaped(squat.copy()..loadStep = 10)
        ..weights.setAll(0, [130, 130, 130])
        ..reps.setAll(0, [5, 5, 5]);
      s.exercises[1] = s.exercises[1].reshaped(bench.copy()..loadStep = 5)
        ..reps.setAll(0, [5, 5, 5]);
      final saved = Session.fromJson(jsonDecode(jsonEncode(s.toJson())));
      await store.finishSession(saved);
      expect([squat.weight, squat.repsPerSet, squat.baseReps], [130, [6, 5, 5], [5, 5, 5]]);
      expect(saved.exercises[0].progression, Progression.moreReps);
      expect(bench.weight, 60, reason: 'the fixed 2.5 kg increase does not fit');
      expect(squat.loadStep, isNull, reason: 'a training-only edit stays local');
      store.reapplyProgression(saved);
      expect([squat.weight, squat.repsPerSet], [130, [6, 5, 5]]);
    });

    test('replays from the plan before: edited, put back and deleted', () async {
      final press = w.exercises.first..weight = 80;
      final first = await train(DateTime(2026, 11, 2), [5, 5, 5]);
      expect(first.exercises.first.progression, Progression.moreReps);
      expect([press.weight, press.repsPerSet, press.baseReps], [80, [6, 5, 5], [5, 5, 5]]);

      final second = await train(DateTime(2026, 11, 4), [6, 5, 5]);
      expect(second.exercises.first.progression, Progression.up);
      expect([press.weight, press.repsPerSet, press.state?.base], [82.5, [5, 5, 5], null]);
      store.reapplyProgression(second);
      expect((press.weight, press.reps), (82.5, 5));

      final edited = second.copy();
      edited.exercises.first.reps.setAll(0, [6, 4, 3]);
      await store.replaceSession(edited);
      expect(edited.exercises.first.progression, Progression.goalDown);
      expect([press.weight, press.repsPerSet], [80, [5, 5, 4]]);

      await store.replaceSession(second);
      expect((press.weight, press.reps), (82.5, 5));
      await store.deleteSession(second);
      expect([press.weight, press.repsPerSet, press.baseReps], [80, [6, 5, 5], [5, 5, 5]]);
    });

    test('redone with the percent and body weight of then; a change counts from the next training on', () async {
      final e = w.exercises.first..weight = -10;
      e.loadStep = 5;
      final weighed = await train(DateTime(2026, 11, 1), [5, 5, 5]);
      expect(weighed.exercises.first.decision!.auto!.bodyWeight, isNull);
      weighed.bodyWeight = 90;
      final s = await train(DateTime(2026, 11, 3), [6, 5, 5]);
      final math = s.exercises.first.decision!.auto!;
      expect((math.percent, math.bodyWeight, math.volume, math.unit), (2.5, 90, 1280, VolumeUnit.kg));
      expect(e.weight, -5);

      await store.setAutoPercent(1);
      weighed.bodyWeight = 60;
      store.reapplyProgression(s);
      expect(s.exercises.first.decision!.auto!, math);
      expect(e.weight, -5);
      expect(Store(await SharedPreferences.getInstance()).autoPercent, 1, reason: 'stored with the data');
      expect(jsonDecode(store.exportJson())['autoPercent'], 1);
      final next = await train(DateTime(2026, 11, 5), [5, 5, 5]);
      expect((next.exercises.first.decision!.auto!.percent, next.exercises.first.decision!.auto!.bodyWeight), (1, 60));
    });

    test('version 1: bridges become base goals, extended ranges get their top back, the goal now stays', () async {
      final old = {
        'app': 'ferrolog',
        'version': 1,
        'workouts': [
          {
            'id': 'x',
            'name': 'X',
            'exercises': [
              {...Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 6, auto: true).toJson(), 'autoState': {'bridgeFrom': 5}},
              {
                ...Exercise(name: 'Curls', weight: 10, sets: 2, reps: 9, setReps: [9, 7], auto: true).toJson(),
                'autoState': {'bridgeFrom': 7, 'excused': 1},
              },
              {...Exercise(name: 'Seitheben', weight: 8, sets: 3, reps: 10, maxReps: 14, auto: true).toJson(), 'autoState': {'topFrom': 12}},
            ],
          },
        ],
        'sessions': [
          {
            'id': 's',
            'workoutId': 'x',
            'workoutName': 'X',
            'date': '2026-11-01T18:00:00.000',
            'planBefore': {
              'Bankdrücken': {'weight': 80.0, 'fails': 0, 'auto': {'reps': 6, 'maxReps': null, 'state': {'bridgeFrom': 5}}},
            },
            'exercises': [
              {
                ...ExerciseLog(name: 'Bankdrücken', weight: 80, targetReps: 6, reps: [6, 6, 6]).toJson(),
                'progression': 'reserveNeeded',
                'decision': {
                  'before': {'sets': 3, 'weight': 80, 'reps': 6, 'fails': 0, 'bridgeFrom': 5},
                  'loadStep': 2.5,
                  'loadStepSource': 'guess',
                  'outcome': 'reserveNeeded',
                  'after': {'sets': 3, 'weight': 80, 'reps': 6, 'fails': 0, 'bridgeFrom': 5},
                },
              },
            ],
          },
        ],
      };
      final before = jsonEncode(old);
      await store.importJson(old, merge: false);
      expect(jsonEncode(old), before, reason: 'the file read is not touched');
      final [bench, curls, raise] = store.workouts.single.exercises;
      expect([bench.repsPerSet, bench.baseReps], [[6, 6, 6], [5, 5, 5]]);
      expect([curls.repsPerSet, curls.baseReps, curls.state!.excused], [[9, 7], [7, 5], 1]);
      expect((raise.maxReps, raise.reps), (12, 10));
      final log = store.sessions.single.exercises.single;
      expect([log.decision!.outcome, log.decision!.before.base], [Progression.reserveNeeded, [5, 5, 5]], reason: 'readable as it was');
      expect(store.autoPercent, defaultAutoPercent);
      expect(jsonDecode(store.exportJson())['version'], 2);
      log.rir = 0;
      store.reapplyProgression(store.sessions.single);
      expect([bench.weight, bench.repsPerSet], [82.5, [5, 5, 5]], reason: '18 reps at 80 kg cover 82.5 kg for 15');
      await store.deleteSession(store.sessions.single);
      expect([bench.weight, bench.repsPerSet, bench.baseReps], [80, [6, 6, 6], [5, 5, 5]]);
    });

    test('a training: auto and fixed exercises side by side, deleting takes both back', () async {
      final s = await train(DateTime(2026, 11, 2, 18), [5, 5, 5], rir: 3);
      expect(w.exercises[0].weight, 102.5, reason: 'one available step');
      expect(s.exercises[0].progression, Progression.up);
      expect((w.exercises[1].weight, s.exercises[1].progression), (62.5, null));
      expect([w.exercises[2].weight, w.exercises[2].repsPerSet], [12.0, [11, 11, 11]], reason: '30 + 2 reps + 2.5 %');
      expect(s.exercises[2].progression, Progression.moreReps);

      await store.deleteSession(s);
      expect([w.exercises[0].weight, w.exercises[2].repsPerSet], [100.0, [10, 10, 10]]);
      expect(w.exercises[2].state, isNull);
    });

    test('back after a break: 5/10/20 % lighter for the session, same plan and targets', () async {
      await train(DateTime(2026, 10, 1, 18), [5, 5, 5], rir: 3);
      expect(w.exercises[0].weight, 102.5);
      for (final (now, pct) in [
        (DateTime(2026, 10, 14), null),
        (DateTime(2026, 10, 16), 5),
        (DateTime(2026, 10, 30), 10),
        (DateTime(2026, 11, 27), 20),
      ]) {
        expect(store.comebackOf(w.exercises[0], now), pct, reason: '$now');
      }
      expect(store.comebackOf(w.exercises[1], DateTime(2026, 11, 30)), isNull, reason: 'fixed mode');

      final s = await train(DateTime(2026, 10, 20, 18), [5, 5, 5], rir: 2);
      expect(s.exercises[0].backoff, 5);
      expect(s.exercises[0].weights, [97.5, 97.5, 97.5], reason: 'closest to 5 % below 102.5');
      expect(s.exercises[0].targets, [5, 5, 5]);
      expect(s.exercises[0].progression, Progression.lighter);
      expect(s.exercises[1].weights, [62.5, 62.5, 62.5], reason: 'fixed mode starts as planned');
      expect((w.exercises[0].weight, w.exercises[0].fails), (102.5, 0));

      store.reapplyProgression(s);
      expect(w.exercises[0].weight, 102.5);

      await store.deleteSession(s);
      expect(w.exercises[0].weight, 102.5);
    });

    test('after eight weeks two lighter trainings; a missed one is repeated and the third miss lowers the plan', () async {
      final e = w.exercises[0];
      await train(DateTime(2026, 6, 1, 18), [5, 5, 4]);
      final first = await train(DateTime(2026, 9, 1, 18), [5, 5, 5], rir: 3);
      expect((first.exercises[0].backoff, first.exercises[0].weight), (20, 80));
      final second = await train(DateTime(2026, 9, 4, 18), [5, 5, 5], rir: 3);
      expect((second.exercises[0].backoff, second.exercises[0].weight), (10, 90));
      expect(store.comebackOf(e, DateTime(2026, 9, 7)), isNull, reason: 'back at full weight');
      expect((e.weight, e.fails), (100, 0));

      await train(DateTime(2026, 9, 7, 18), [5, 5, 4]);
      final missed = await train(DateTime(2026, 12, 1, 18), [5, 4, 3]);
      expect((missed.exercises[0].backoff, missed.exercises[0].progression, e.fails), (20, Progression.lighter, 1));
      final again = await train(DateTime(2026, 12, 4, 18), [5, 5, 4]);
      expect((again.exercises[0].backoff, e.fails, e.weight), (20, 2, 100));
      final third = await train(DateTime(2026, 12, 7, 18), [5, 5, 4]);
      expect((third.exercises[0].progression, e.weight, e.fails), (Progression.deload, 80, 0));
      expect(store.comebackOf(e, DateTime(2026, 12, 10)), isNull, reason: 'the plan is that light now');
      await store.deleteSession(third);
      expect((e.weight, e.fails), (100, 2));
    });

    test('tags entered on the recap: a bad day excuses, pain holds, the mood doesn\'t count', () async {
      final s = await train(DateTime(2026, 11, 2, 18), [5, 5, 3]);
      expect((w.exercises[0].repsPerSet.last, s.exercises[0].progression), (4, Progression.goalDown));
      s.tags = ['Stress'];
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].repsPerSet.last, s.exercises[0].progression), (5, Progression.badDay));
      s
        ..tags = []
        ..mood = 1;
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].repsPerSet.last, s.exercises[0].progression), (4, Progression.goalDown));
      s.tags = ['Schmerzen'];
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].repsPerSet.last, s.exercises[0].progression), (5, Progression.pain));
    });

    test('stored and exported', () async {
      final s = await train(DateTime(2026, 10, 1, 18), [5, 5, 5], rir: 3);
      expect(Session.fromJson(jsonDecode(jsonEncode(s.toJson()))).exercises[0].progression, Progression.up);
      final back = Exercise.fromJson(jsonDecode(jsonEncode(w.exercises[2].toJson())));
      expect([back.auto, back.repsPerSet, back.baseReps], [true, [11, 11, 11], [10, 10, 10]]);
      expect(w.exercises[1].toJson().keys, isNot(anyElement(startsWith('auto'))));
      final reopened = Store(await SharedPreferences.getInstance());
      expect(reopened.sessions.first.planBefore?['Kurzhantel-Curls']?.auto?['reps'], 10);
      final later = store.startSession(w, DateTime(2026, 11, 1));
      expect(ExerciseLog.fromJson(later.exercises[0].toJson()).backoff, 10);
      expect(later.exercises[0].reshaped(w.exercises[0]).backoff, 10, reason: 'editing during the training keeps it');
      final format = jsonDecode(store.exportJson())['format'] as String;
      expect(format, allOf(contains('"auto": true'), contains('autoState'), contains('exercises[].backoff'),
          contains('exercises[].progression')));
    });
  });
}
