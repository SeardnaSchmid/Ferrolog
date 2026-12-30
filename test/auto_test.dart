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

  test('uses the last set reserve and the original target to choose weight or another rep', () {
    final light = _squat(kg: 10)..reps = 6;
    light.state = AutoState(bridgeFrom: 5);
    final log = _log(10, [6, 6, 6], target: 6, rir: 2);
    expect(light.applyResult(log, grid: .5), Progression.up);
    expect((light.weight, light.reps, light.state!.bridgeFrom), (10.5, 5, null));

    final coarse = _squat(kg: 10)..reps = 6;
    coarse.state = AutoState(bridgeFrom: 5);
    expect(coarse.applyResult(_log(10, [6, 6, 6], target: 6), grid: 2.5), Progression.reserveNeeded);
    expect(coarse.applyResult(_log(10, [6, 6, 6], target: 6, rir: 1), grid: 2.5), Progression.bridge);
    expect((coarse.weight, coarse.reps, coarse.state!.bridgeFrom), (10, 7, 5));
    expect(progressionLabel(Progression.bridge, coarse), 'Wiederholungsbrücke: Ziel 7, ursprünglich 5 Wdh.');
    expect(coarse.applyResult(_log(10, [7, 7, 7], target: 7, rir: 2), grid: 2.5), Progression.bridge);
    expect(coarse.applyResult(_log(10, [8, 8, 8], target: 8, rir: 4), grid: 2.5), Progression.stepTooLarge);
    expect((coarse.weight, coarse.reps), (10, 8));
  });

  test('a positive reserve supports one available step at the original goal', () {
    for (final (kg, rir) in [(80.0, 2), (130.0, 1)]) {
      final exercise = _squat(kg: kg);
      expect(exercise.applyResult(_log(kg, [5, 5, 5], rir: rir), grid: 2.5), Progression.up);
      expect((exercise.weight, exercise.reps), (kg + 2.5, 5));
    }
    final atLimit = _squat(kg: 80);
    expect(atLimit.applyResult(_log(80, [5, 5, 5], rir: 0)), Progression.limit);
    expect((atLimit.weight, atLimit.reps), (80, 5));
    expect(atLimit.applyResult(_log(80, [8, 8, 8])), Progression.reserveNeeded);
    expect(atLimit.applyResult(_log(80, [7, 7, 7], rir: 0)), Progression.limit, reason: '82.5 kg for 5, but none to spare');
    expect(atLimit.applyResult(_log(80, [8, 8, 8], rir: 0)), Progression.up, reason: '8 reps alone carry 82.5 kg for 6');
    expect((atLimit.weight, atLimit.reps), (82.5, 5));
    final range = Exercise(name: 'Curls', weight: 40, sets: 3, reps: 8, maxReps: 12, auto: true);
    expect(range.applyResult(_log(40, [12, 12, 12], target: 8, maxReps: 12, rir: 0), grid: 2.5), Progression.up);
  });

  test('deload moves down by whole steps from the actual load', () {
    final e = _squat(kg: 101)..loadStep = 5;
    for (final p in [Progression.miss, Progression.miss, Progression.deload]) {
      expect(e.applyResult(_log(101, [5, 5, 3])), p);
    }
    expect(e.weight, 91);
    expect(deloadTo(92, 5), 82);
    expect(deloadTo(12.5, 10), 2.5);
    expect(deloadTo(10, 10), 10);
  });

  test('bad days excuse twice in a row; pain holds everything', () {
    final e = _squat();
    expect(e.applyResult(_log(100, [5, 4, 4]), grid: 2.5, badDay: true), Progression.badDay);
    expect(e.applyResult(_log(100, [5, 4, 4]), grid: 2.5, badDay: true), Progression.badDay);
    expect(e.fails, 0);
    expect(e.applyResult(_log(100, [5, 4, 4]), grid: 2.5, badDay: true), Progression.miss, reason: 'the third counts');
    expect(e.fails, 1);
    expect(e.applyResult(_log(100, [5, 5, 5], rir: 4), grid: 2.5, pain: true), Progression.pain);
    expect((e.weight, e.fails), (100.0, 1));
  });

  test('the bridge keeps different set targets and a second miss ends it', () {
    final e = Exercise(name: 'Curls', weight: 12, sets: 2, reps: 10, setReps: [10, 8], auto: true);
    ExerciseLog done(double kg, List<int> targets, List<int> reps) =>
        ExerciseLog(name: e.name, weight: kg, targetReps: targets.first, targets: targets, reps: reps, rir: 2);
    expect(e.applyResult(done(12, [10, 8], [10, 8]), grid: 2), Progression.bridge);
    expect(e.repsPerSet, [11, 9]);
    final miss = done(12, [11, 9], [11, 7]);
    expect(e.applyResult(miss, grid: 2), Progression.miss);
    expect(e.applyResult(miss, grid: 2), Progression.reset);
    expect(e.repsPerSet, [10, 8]);
  });

  test('the last set reserve does not raise a heavier set before it', () {
    Exercise plan() => Exercise(
        name: 'Bankdrücken', weight: 100, sets: 3, reps: 3, setWeights: [100, 70, 70], setReps: [3, 8, 8], auto: true);
    ExerciseLog done(List<int> reps, int rir) => ExerciseLog(
        name: 'Bankdrücken', weight: 100, targetReps: 3, targets: [3, 8, 8], reps: reps, rir: rir, weights: [100, 70, 70]);
    final e = plan();
    expect(e.applyResult(done([3, 8, 8], 4), grid: 2.5), Progression.bridge, reason: 'reserve 4 belongs to the light set');
    expect(e.weights, [100, 70, 70]);
    expect(plan().applyResult(done([5, 8, 8], 4), grid: 2.5), Progression.up, reason: 'extra reps on the heavy set count');

    expect(plan().applyResult(done([3, 8, 8], 1), grid: 5), Progression.limit);
    expect(plan().applyResult(done([4, 8, 8], 1), grid: 5), Progression.bridge);

    final ramp = Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, setWeights: [90, 95, 100], auto: true);
    final rampLog = ExerciseLog(
        name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5, 5], rir: 3, weights: [90, 95, 100]);
    expect(ramp.applyResult(rampLog, grid: 2.5), Progression.up, reason: 'lighter earlier sets share the reserve');
  });

  test('a deliberate rep range stays in place, including at the top', () {
    final range = Exercise(name: 'Curls', weight: 12, sets: 3, reps: 8, maxReps: 12, auto: true);
    expect(range.applyResult(_log(12, [12, 11, 10], target: 8, maxReps: 12), grid: 2), Progression.range);
    expect(range.applyResult(_log(12, [12, 12, 12], target: 8, maxReps: 12, rir: 1), grid: 2.5), Progression.bridge);
    expect((range.weight, range.reps, range.maxReps), (12, 8, 13), reason: 'the top rises, the bottom stays');
    expect(range.applyResult(_log(12, [12, 12, 12], target: 8, maxReps: 13, rir: 3), grid: .5), Progression.range);
    expect(range.applyResult(_log(12, [13, 13, 13], target: 8, maxReps: 13, rir: 3), grid: .5), Progression.up);
    expect((range.weight, range.reps, range.maxReps), (12.5, 8, 12));
  });

  test('at the top of a range the new weight is judged at the range bottom', () {
    final rows = Exercise(name: 'Langhantelrudern', weight: 40, sets: 3, reps: 6, maxReps: 8, loadStep: 5, auto: true);
    ExerciseLog done(int rir) =>
        ExerciseLog(name: rows.name, weight: 40, targetReps: 6, maxReps: 8, reps: [8, 8, 8], rir: rir);
    expect(rows.applyResult(done(2), grid: 5), Progression.bridge, reason: '40 kg × 8 + 2 fall short of 45 kg for 6');
    rows.endBridge();
    expect(rows.maxReps, 8);
    expect(rows.applyResult(done(4), grid: 5), Progression.up, reason: '40 kg × 8 + 4 cover 45 kg for 6');
    expect((rows.weight, rows.reps, rows.maxReps), (45, 6, 8));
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

    test('auto judges the real next weight, per set, and drops to the closest lighter one', () {
      Exercise plan(double kg) => Exercise(name: 'Beinpresse', weight: kg, sets: 3, reps: 5, auto: true, loads: loads);
      final fits = plan(20);
      expect(fits.applyResult(_log(20, [10, 10, 10], rir: 4), grid: 5), Progression.up);
      expect(fits.weight, 25);
      final far = plan(12);
      expect(far.applyResult(_log(12, [5, 5, 5], rir: 4), grid: 2.5), Progression.bridge, reason: '20 kg, not 14.5');
      expect(far.weight, 12);
      final mixed = Exercise(name: 'x', weight: 25, sets: 2, reps: 5, setWeights: [20, 5], auto: true, loads: loads);
      expect(mixed.applyResult(_log(20, [15, 15], weights: [20, 5], rir: 4), grid: 5), Progression.up);
      expect(mixed.weights, [25, 7]);
      final top = plan(25);
      for (var i = 0; i < 3; i++) {
        expect(top.applyResult(_log(25, List.filled(3, top.reps), rir: 4), grid: 5), Progression.bridge);
      }
      expect(top.applyResult(_log(25, [8, 8, 8], rir: 4), grid: 5), Progression.limit, reason: 'no weight left');
      final down = plan(20)..fails = 2;
      expect(down.applyResult(_log(20, [5, 5, 3]), grid: 5), Progression.deload);
      expect(down.weight, 12);
      final least = plan(5)..fails = 2;
      expect(least.applyResult(_log(5, [5, 5, 3]), grid: 5), Progression.deload);
      expect(least.weight, 5);
      final help = plan(-12);
      expect(help.applyResult(_log(-12, [5, 5, 5], rir: 2), grid: 5), Progression.up);
      expect(help.weight, -7);
    });

    test('the fixed mode takes the next one too', () {
      final e = Exercise(name: 'x', weight: 12, sets: 3, reps: 5, loads: loads, down: true, decrement: 5);
      expect(e.decide(_log(12, [5, 5, 5])), Progression.up);
      expect(e.weight, 20);
      e.fails = 2;
      expect(e.decide(_log(20, [5, 5, 4])), Progression.deload);
      expect(e.weight, 12, reason: 'closest to 15');
      e.weight = 25;
      expect((e.decide(_log(25, [5, 5, 5])), e.weight), (Progression.limit, 25));
    });
  });

  test('a range at a coarse step: up to three reps more, then the next weight unless it is far off', () {
    ExerciseLog done(Exercise e, int rir) => ExerciseLog(
        name: e.name, weight: e.weight, targetReps: e.reps, maxReps: e.maxReps, reps: List.filled(3, e.maxReps), rir: rir);
    Exercise raises(double kg) => Exercise(name: 'Seitheben', weight: kg, sets: 3, reps: 10, maxReps: 12, auto: true);
    final e = raises(8);
    for (final top in [13, 14, 15]) {
      expect(e.applyResult(done(e, 3), grid: 2), Progression.bridge);
      expect((e.weight, e.reps, e.maxReps, e.state!.topFrom), (8, 10, top, 12));
    }
    expect(progressionLabel(Progression.bridge, e), 'Spanne verlängert: bis 15 Wdh., dann mehr Gewicht');
    final back = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
    expect((back.maxReps, back.state!.topFrom), (15, 12));
    expect(e.copy().applyResult(done(e, 0), grid: 2), Progression.limit);
    expect(e.copy().applyResult(done(e, 3), grid: 2), Progression.stepTooLarge, reason: '10 kg for about 8 reps');
    expect(e.applyResult(done(e, 4), grid: 2), Progression.up, reason: '10 kg for about 9 reps');
    expect((e.weight, e.reps, e.maxReps, e.state!.topFrom), (10, 10, 12, null));

    final tiny = raises(2);
    for (var i = 0; i < 3; i++) {
      tiny.applyResult(done(tiny, 4), grid: 2);
    }
    expect(tiny.applyResult(done(tiny, 4), grid: 2), Progression.stepTooLarge, reason: 'twice the weight stays out of reach');
  });

  test('assistance: nothing left in reserve holds the help, no answer or some reserve takes a step', () {
    for (final (rir, kg, why) in [(0, -20.0, Progression.limit), (1, -17.5, Progression.up), (null, -17.5, Progression.up)]) {
      final dips = Exercise(name: 'Dips', weight: -20, sets: 3, reps: 8, auto: true);
      expect(dips.applyResult(_log(-20, [8, 8, 8], target: 8, rir: rir), grid: 2.5), why);
      expect(dips.weight, kg);
    }
  });

  test('a weight raised by hand ends the bridge', () {
    Exercise bridged() => _squat(kg: 10)
      ..reps = 7
      ..state = AutoState(bridgeFrom: 5);
    final edited = bridged()..setPlanWeights({0: 12.5, 1: 12.5, 2: 12.5});
    expect((edited.weight, edited.reps, edited.state!.bridgeFrom), (12.5, 5, null));
    final lowered = bridged()..setPlanWeights({0: 7.5, 1: 7.5, 2: 7.5});
    expect((lowered.weight, lowered.reps), (7.5, 7), reason: 'less weight is no step taken');

    final lifted = bridged();
    expect(lifted.applyResult(_log(12.5, [5, 5, 5], target: 7, rir: 1), grid: 2.5), Progression.bridge);
    expect((lifted.weight, lifted.reps, lifted.state!.bridgeFrom), (12.5, 6, 5), reason: 'a new bridge from the original goal');
    final missed = bridged();
    expect(missed.applyResult(_log(12.5, [5, 5, 4], target: 7, rir: 0), grid: 2.5), Progression.miss);
    expect((missed.weight, missed.reps), (10, 7));
  });

  test('a range without room is a fixed target', () {
    final e = Exercise(name: 'Kniebeuge', weight: 10, sets: 3, reps: 5, maxReps: 5, auto: true);
    expect(e.maxReps, isNull);
    expect(e.applyResult(_log(10, [5, 5, 5], maxReps: 5, rir: 2), grid: 2.5), Progression.bridge);
    expect(e.reps, 6);
    expect(Exercise(name: 'x', sets: 2, reps: 10, setReps: [10, 8], maxReps: 10).maxReps, 10, reason: 'room above one set');
  });

  test('holding times: a small step goes up at once, a larger one first adds seconds', () {
    ExerciseLog held(double kg, List<int> s, {int? maxReps}) =>
        ExerciseLog(name: 'Farmers Walk', weight: kg, targetReps: s.first, maxReps: maxReps, reps: s, timed: true);
    final heavy = Exercise(name: 'Farmers Walk', weight: 100, sets: 3, reps: 30, timed: true, auto: true);
    expect(heavy.applyResult(held(100, [30, 30, 30]), grid: 2), Progression.up, reason: '2 kg is 2 % of 100 kg');

    final walk = Exercise(name: 'Farmers Walk', weight: 48, sets: 3, reps: 30, timed: true, auto: true);
    expect(walk.applyResult(held(48, [30, 30, 30]), grid: 2), Progression.bridge);
    expect((walk.weight, walk.reps, walk.state!.bridgeFrom), (48, 35, 30));
    expect(progressionLabel(Progression.bridge, walk), 'Zeitbrücke: Ziel 35 s, ursprünglich 30 s');
    expect(walk.applyResult(held(48, [35, 35, 35]), grid: 2), Progression.up, reason: '35 s instead of 30 s pay for 4 %');
    expect((walk.weight, walk.reps, walk.state!.bridgeFrom), (50, 30, null));

    final big = Exercise(name: 'Farmers Walk', weight: 20, sets: 1, reps: 20, timed: true, auto: true);
    for (final s in [20, 25]) {
      expect(big.applyResult(held(20, [s]), grid: 12), Progression.bridge);
    }
    expect(big.applyResult(held(20, [30]), grid: 12), Progression.stepTooLarge, reason: 'at most half the goal on top');
    expect(big.reps, 30);

    final range = Exercise(name: 'Farmers Walk', weight: 48, sets: 3, reps: 30, maxReps: 45, timed: true, auto: true);
    expect(range.applyResult(held(48, [45, 45, 45], maxReps: 45), grid: 2), Progression.up);
    expect((range.weight, range.reps), (50, 30));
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
    final e = _squat(kg: 72.5);
    for (var i = 0; i < 3; i++) {
      e.applyResult(_log(72.5, [5, 5, 3]), grid: 7.5, bar: bar);
    }
    expect(e.weight, 70);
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
    expect(easyExtra.applyResult(_log(100, [5, 5, 5, 5], rir: 4, weights: [100, 100, 100, 60])), isNot(Progression.up),
        reason: 'the reserve of a light set says nothing about the heavy ones');
    expect(easyExtra.weight, 100);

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
      expect((d.step, d.stepSource, d.outcome), (12, LoadSource.list, Progression.bridge));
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
        ..reps.setAll(0, [5, 5, 5])
        ..rir = 2;
      s.exercises[1] = s.exercises[1].reshaped(bench.copy()..loadStep = 5)
        ..reps.setAll(0, [5, 5, 5]);
      final saved = Session.fromJson(jsonDecode(jsonEncode(s.toJson())));
      await store.finishSession(saved);
      expect((squat.weight, squat.reps, squat.state?.bridgeFrom), (130, 6, 5));
      expect(saved.exercises[0].progression, Progression.bridge);
      expect(bench.weight, 60, reason: 'the fixed 2.5 kg increase does not fit');
      expect(squat.loadStep, isNull, reason: 'a training-only edit stays local');
      store.reapplyProgression(saved);
      expect((squat.weight, squat.reps), (130, 6));
    });

    test('one rep in reserve bridges, raises and replays from the previous plan', () async {
      final press = w.exercises.first..weight = 80;
      final first = await train(DateTime(2026, 11, 2), [5, 5, 5], rir: 1);
      expect(first.exercises.first.progression, Progression.bridge);
      expect((press.weight, press.reps, press.state?.bridgeFrom), (80, 6, 5));

      final second = await train(DateTime(2026, 11, 4), [6, 6, 6], rir: 1);
      expect(second.exercises.first.progression, Progression.up);
      expect((press.weight, press.reps, press.state?.bridgeFrom), (82.5, 5, null));
      store.reapplyProgression(second);
      expect((press.weight, press.reps), (82.5, 5));

      final edited = second.copy();
      edited.exercises.first.rir = 0;
      await store.replaceSession(edited);
      expect(edited.exercises.first.progression, Progression.limit);
      expect((press.weight, press.reps, press.state?.bridgeFrom), (80, 6, 5));

      await store.replaceSession(second);
      expect((press.weight, press.reps), (82.5, 5));
      await store.deleteSession(second);
      expect((press.weight, press.reps, press.state?.bridgeFrom), (80, 6, 5));
    });

    test('a training: auto takes one step, curls bridge, fixed progression still works', () async {
      final s = await train(DateTime(2026, 11, 2, 18), [5, 5, 5], rir: 3);
      expect(w.exercises[0].weight, 102.5, reason: 'one available step');
      expect(s.exercises[0].progression, Progression.up);
      expect((w.exercises[1].weight, s.exercises[1].progression), (62.5, null));
      expect((w.exercises[2].weight, w.exercises[2].reps), (12.0, 11));
      expect(s.exercises[2].progression, Progression.bridge);

      await store.deleteSession(s);
      expect((w.exercises[0].weight, w.exercises[2].reps), (100.0, 10), reason: 'deleting takes the bridge back too');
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
      await train(DateTime(2026, 6, 1, 18), [5, 5, 5], rir: 0);
      final first = await train(DateTime(2026, 9, 1, 18), [5, 5, 5], rir: 3);
      expect((first.exercises[0].backoff, first.exercises[0].weight), (20, 80));
      final second = await train(DateTime(2026, 9, 4, 18), [5, 5, 5], rir: 3);
      expect((second.exercises[0].backoff, second.exercises[0].weight), (10, 90));
      expect(store.comebackOf(e, DateTime(2026, 9, 7)), isNull, reason: 'back at full weight');
      expect((e.weight, e.fails), (100, 0));

      await train(DateTime(2026, 9, 7, 18), [5, 5, 5], rir: 0);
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

    test('a range taken further goes back with its training', () async {
      w.exercises[2].maxReps = 12;
      final s = store.startSession(w, DateTime(2026, 11, 2));
      s.exercises[2]
        ..reps.setAll(0, [12, 12, 12])
        ..rir = 1;
      await store.finishSession(s, at: DateTime(2026, 11, 2, 19));
      expect((w.exercises[2].maxReps, w.exercises[2].state!.topFrom), (13, 12));
      store.reapplyProgression(s);
      expect(w.exercises[2].maxReps, 13, reason: 'once, not twice');
      await store.deleteSession(s);
      expect((w.exercises[2].maxReps, w.exercises[2].state), (12, null));
    });

    test('lighter and incomplete sets retain an earlier miss; lower targets cannot trigger a raise', () {
      final press = _squat(kg: 50);
      expect(press.applyResult(_log(50, [5, 5, 4])), Progression.miss);
      expect(press.applyResult(_log(50, [5, null, 4])), Progression.fewer);
      expect(press.applyResult(_log(50, [5, 4, 4], weights: [52.5, 52.5, 45]), badDay: true), Progression.lighter);
      expect((press.weight, press.fails), (50, 1));
      expect(press.applyResult(_log(52.5, [4, 4, 4], target: 4, rir: 4)), Progression.miss);
      expect((press.weight, press.fails), (50, 2));
    });

    test('tags entered on the recap: a bad day excuses, pain holds, the mood doesn\'t count', () async {
      final s = await train(DateTime(2026, 11, 2, 18), [5, 5, 3]);
      expect((w.exercises[0].fails, s.exercises[0].progression), (1, Progression.miss));
      s.tags = ['Stress'];
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].fails, s.exercises[0].progression), (0, Progression.badDay));
      s
        ..tags = []
        ..mood = 1;
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].fails, s.exercises[0].progression), (1, Progression.miss));
      s.tags = ['Schmerzen'];
      await store.updateSession(s, replan: true);
      expect((w.exercises[0].fails, s.exercises[0].progression), (0, Progression.pain));
    });

    test('stored and exported', () async {
      final s = await train(DateTime(2026, 10, 1, 18), [5, 5, 5], rir: 3);
      expect(Session.fromJson(jsonDecode(jsonEncode(s.toJson()))).exercises[0].progression, Progression.up);
      final back = Exercise.fromJson(jsonDecode(jsonEncode(w.exercises[2].toJson())));
      expect((back.auto, back.reps, back.state?.bridgeFrom), (true, 11, 10));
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

  group('without weight', () {
    Exercise pullUps({int reps = 8, int? top, bool timed = false}) =>
        Exercise(name: 'Klimmzüge', weight: 0, sets: 3, reps: reps, maxReps: top, auto: true, timed: timed);
    ExerciseLog done(Exercise e, {int? rir, double kg = 0}) => ExerciseLog(
        name: e.name, weight: kg, targetReps: e.reps, reps: List.filled(3, e.maxReps ?? e.reps), rir: rir, maxReps: e.maxReps, timed: e.timed);

    test('a rep more per set with something in reserve, up to the limit', () {
      final e = pullUps();
      expect(e.applyResult(done(e)), Progression.reserveNeeded);
      expect(e.applyResult(done(e, rir: 0)), Progression.limit);
      expect(e.reps, 8);
      expect(e.applyResult(done(e, rir: 1)), Progression.moreReps);
      expect((e.reps, e.weight, e.state!.bridgeFrom), (9, 0, null));
      e.setReps = [10, 9, 8];
      e.reps = 10;
      expect(e.applyResult(ExerciseLog(name: e.name, weight: 0, targetReps: 10, reps: [10, 9, 8], rir: 2)), Progression.moreReps);
      expect(e.setReps, [11, 10, 9]);
      final top = pullUps(reps: maxBodyweightReps);
      expect((top.applyResult(done(top, rir: 4)), top.reps), (Progression.addWeight, maxBodyweightReps));
    });

    test('a range stays and suggests weight at its top; weight added on the day becomes the plan', () {
      final e = pullUps(top: 11);
      expect(e.applyResult(done(e, rir: 4)), Progression.addWeight);
      expect((e.reps, e.maxReps, e.weight), (8, 11, 0));
      e.applyResult(done(e, rir: 2, kg: 5));
      expect(e.weight, 5);
    });

    test('holding times grow by seconds without a reserve', () {
      final e = pullUps(reps: 30, timed: true);
      expect((e.applyResult(done(e)), e.reps), (Progression.moreReps, 35));
      final top = pullUps(reps: maxBodyweightSeconds, timed: true);
      expect((top.applyResult(done(top)), top.reps), (Progression.addWeight, maxBodyweightSeconds));
    });
  });
}
