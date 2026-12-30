import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'language.dart';
import 'loading.dart' 
    show BarbellSetup, barbellSetupsFromJson, barbellSetupsToJson, cleanLoads, lighterLoad, loadableTotals, nextLoad, platesStep;
import 'pulse_quality.dart';
import 'pulse_rest.dart';
import 'rest_learning.dart';
import 'timing.dart' show median;
import 'units.dart';


DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// The days trained on: a training saved in several parts, or two on one day, count once wherever trainings are
/// counted per week (goal, streak, per-week average).
Set<DateTime> trainingDays(Iterable<DateTime> dates) => {for (final d in dates) DateTime(d.year, d.month, d.day)};

/// The Mondays of the current streak, newest first: weeks in a row (Monday to Sunday) with at least
/// [perWeek] training days ([trainingDays]). A week that falls short only breaks the streak once it's over, so the current
/// week may still be below the goal.
List<DateTime> streakWeeks(Iterable<DateTime> dates, DateTime now, {int perWeek = 1}) {
  final counts = <DateTime, int>{};
  for (final d in trainingDays(dates)) {
    counts.update(mondayOf(d), (n) => n + 1, ifAbsent: () => 1);
  }
  bool hit(DateTime week) => (counts[week] ?? 0) >= perWeek;
  var week = mondayOf(now);
  if (!hit(week)) week = DateTime(week.year, week.month, week.day - 7);
  final streak = <DateTime>[];
  while (hit(week)) {
    streak.add(week);
    week = DateTime(week.year, week.month, week.day - 7);
  }
  return streak;
}

/// The last [weeks] calendar weeks, oldest first: (Monday, training days, cardio minutes).
List<(DateTime, int, int)> weeklySummary(List<Session> sessions, DateTime now, {int weeks = 10}) {
  if (weeks <= 0) return [];
  final thisWeek = mondayOf(now);
  final totals = {
    for (var i = weeks - 1; i >= 0; i--)
      DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7 * i): (0, 0),
  };
  final days = <DateTime>{};
  for (final session in sessions) {
    final week = mondayOf(session.date);
    if (totals[week] case (final count, final minutes)) {
      final d = session.date;
      final newDay = days.add(DateTime(d.year, d.month, d.day));
      final cardio = session.exercises.where((e) => e.cardio).fold(0, (n, e) => n + (e.reps.first ?? 0));
      totals[week] = (count + (newDay ? 1 : 0), minutes + cardio);
    }
  }
  return [
    for (final MapEntry(key: monday, value: (count, minutes)) in totals.entries) (monday, count, minutes),
  ];
}

/// Epley's estimate for one set: [kg] × (1 + [reps] / 30). Unrounded; round only for display.
double epley(double kg, int reps) => kg * (1 + reps / 30);

/// The best set estimate of a complete strength exercise: the set ([LiftedSet.index]) whose Epley estimate is
/// highest, and that estimate. Null for incomplete exercises (the complete-exercise rule of trends stays),
/// cardio, holds, assistance and sets without load. A display metric: the auto mode never reads it.
({double kg, LiftedSet set})? bestSetEstimate(ExerciseLog log) {
  if (log.cardio || log.timed || log.incomplete || log.assisted) return null;
  ({double kg, LiftedSet set})? best;
  for (final s in log.liftedSets) {
    if (s.kg <= 0) continue;
    final e = epley(s.kg, s.reps);
    if (best == null || e > best.kg) best = (kg: e, set: s);
  }
  return best;
}

/// Estimated one-rep max, see [bestSetEstimate]; 0 without one.
double estimated1rm(ExerciseLog log) => bestSetEstimate(log)?.kg ?? 0;

/// Trainings of [history] (oldest first, by index) that went backwards: reps missed although the
/// weight wasn't new, i.e. a lower 1RM than the previous complete log at the same or a heavier weight, or fewer reps
/// than a target managed before at this weight or more. A raised target missed with the reps managed before is no
/// step back. Deloads and restarts after a break are lighter and succeed, so they don't count.
Set<int> setbacks(ExerciseHistory history) {
  final result = <int>{};
  final managed = <(double, List<int>)>[]; // weight and targets of the trainings that succeeded
  ExerciseLog? previous;
  for (var i = 0; i < history.length; i++) {
    final log = history[i].$2;
    if (log.incomplete) continue;
    final weight = log.liftedWeight ?? 0;
    if (log.succeeded) {
      managed.add((weight, log.targets));
    } else if (previous != null && !log.cardio && weight > 0) {
      bool fewerThan(List<int> targets) =>
          log.reps.indexed.any((entry) => entry.$1 < targets.length && entry.$2! < targets[entry.$1]);
      if (managed.any((m) => weight <= m.$1 && fewerThan(m.$2)) ||
          (weight >= (previous.liftedWeight ?? 0) && estimated1rm(log) < estimated1rm(previous) * .97)) {
        result.add(i);
      }
    }
    previous = log;
  }
  return result;
}

enum Trend { up, flat, stuck, down }

/// What a training of an exercise achieved per set, for its trend: the mean over all sets of the estimated 1RM;
/// without load the reps or seconds, holds times their load. A mean, so one set more or less is no progress by
/// itself, while a rep more in any set counts. With [bodyWeight] the 1RM goes by the whole load moved (body weight
/// plus the added or minus the assisting weight), for holds load × seconds.
double progressOf(ExerciseLog log, {double? bodyWeight}) {
  if (log.cardio || log.reps.isEmpty) return 0;
  final loaded = bodyWeight != null || log.topLoad > 0;
  var sum = 0.0;
  for (final (i, r) in log.reps.indexed) {
    final reps = r ?? 0;
    final kg = max(0.0, (bodyWeight ?? 0) + log.weights[i]);
    sum += reps == 0
        ? 0
        : !loaded
            ? reps
            : log.timed
                ? reps * kg
                : epley(kg, reps);
  }
  return sum / log.reps.length;
}

/// How many trainings each side of a trend averages at most, so one good or bad day doesn't make it.
const trendTrainings = 3;

/// Change over the last [days]: the mean [progressOf] of the latest trainings in them against that of the last
/// ones before, up to [trendTrainings] each. Without any before, the first against the latest of the trainings
/// there are, no training on both sides. Excludes incomplete exercises and deliberately lighter comeback sessions;
/// null without a training in the last [days] or anything to compare. When assistance is involved, or only some of
/// the compared trainings had a load, the whole load counts, body weight included, and only trainings where that
/// was measured.
(Trend, double)? trendOf(List<(DateTime, ExerciseLog)> history, DateTime now,
    {int days = 28, double? Function(ExerciseLog)? bodyWeightOf}) {
  final regular = history.where((entry) => entry.$2.backoff == null && !entry.$2.incomplete).toList();
  final cutoff = now.subtract(Duration(days: days));
  // The trainings compared: (before, now).
  (List<ExerciseLog>, List<ExerciseLog>)? pick(List<(DateTime, ExerciseLog)> from) {
    final early = [for (final (d, l) in from) if (!d.isAfter(cutoff)) l];
    final late = [for (final (d, l) in from) if (d.isAfter(cutoff)) l];
    if (late.isEmpty || from.length < 2) return null;
    List<ExerciseLog> latest(List<ExerciseLog> logs, int n) => logs.sublist(max(0, logs.length - n));
    if (early.isNotEmpty) return (latest(early, trendTrainings), latest(late, trendTrainings));
    final n = min(trendTrainings, late.length ~/ 2);
    return (late.sublist(0, n), latest(late, n));
  }

  double? weightOf(ExerciseLog l) => switch (bodyWeightOf?.call(l)) { final kg? when kg > 0 => kg, _ => null };
  var picked = pick(regular);
  if (picked == null) return null;
  final compared = [...picked.$1, ...picked.$2];
  final wholeLoad = !compared.last.cardio &&
      (compared.any((l) => l.assisted) || compared.map((l) => l.topLoad > 0).toSet().length > 1);
  if (wholeLoad) picked = pick([for (final h in regular) if (weightOf(h.$2) != null) h]);
  if (picked == null) return null;
  double level(List<ExerciseLog> logs) =>
      logs.fold(0.0, (sum, l) => sum + progressOf(l, bodyWeight: wholeLoad ? weightOf(l) : null)) / logs.length;
  final before = level(picked.$1), after = level(picked.$2);
  final change = before == 0 ? 0.0 : (after / before - 1) * 100;
  final misses = regular.reversed.take(3).where((h) => !h.$2.succeeded).length;
  return (change > 2 ? Trend.up : misses >= 2 ? Trend.stuck : change < -2 ? Trend.down : Trend.flat, change);
}

int weekStreak(Iterable<DateTime> dates, DateTime now, {int perWeek = 1}) =>
    streakWeeks(dates, now, perWeek: perWeek).length;

String newId() => DateTime.now().microsecondsSinceEpoch.toString();

/// One exercise inside a workout plan, e.g. "Squat 3x5 @ 100 kg, +2.5 kg on success,
/// -5 kg after 3 failed sessions in a row".
class Exercise {
  String name;
  double weight;
  int sets;
  int reps;

  /// Added to the weight when every set hit [reps], if [up].
  double increment;
  bool up;

  /// Taken off after [failsToDeload] missed sessions in a row, if [down].
  double decrement;
  bool down;
  int failsToDeload;

  /// Missed sessions in a row so far; reset on success or deload.
  int fails;
  int restSeconds;

  /// Rest after a set that missed its target; null = [restSeconds].
  int? failRestSeconds;

  /// Weight per set when the sets differ (e.g. back-off sets); null = [weight] for all sets.
  /// All 0 = no weight (reps only).
  List<double>? setWeights;

  /// Reps per set when they differ (e.g. 10/8/6); null = [reps] for every set.
  List<int>? setReps;

  /// Rep range: each set aims for its reps up to [maxReps]; the weight only goes up once every
  /// set reaches [maxReps]. Null = fixed reps.
  int? maxReps;

  /// Cardio instead of strength: one "set", no weight. The goal is either a duration ([reps] minutes,
  /// [km] null) or a distance ([km], [reps] 0).
  bool cardio;
  double? km;

  /// Held or carried for a time instead of repeated (plank, farmer's walk): [reps] are seconds, with or
  /// without weight.
  bool timed;

  /// Auto mode uses the last set’s reserve to decide whether to add weight or bridge with reps.
  bool auto;

  /// The auto mode's memory; null in the fixed mode.
  AutoState? state;

  /// Smallest change in total weight, stored in kg. Null uses the suggested step.
  double? loadStep;

  /// The weights there are, for a machine with uneven steps (5, 7, 12.5 …), in kg, lightest first ([cleanLoads]). Not
  /// empty, every step goes to the next of them and [loadStep] and the plates don't count.
  List<double> loads;

  /// Bar and available plates for this exercise, in each unit's own denominations.
  Map<WeightUnit, BarbellSetup> barbellSetups;

  /// Loaded with a bar and plates (true) or not (false: a machine, dumbbells, a cable); null = by the name.
  bool? barbell;

  /// Plates per side and their step make sense: chosen for the exercise, else a barbell lift by its name.
  bool get usesPlates => !cardio && !timed && (barbell ?? isBarbell(name));

  /// Smart rests (rest_learning.dart): the rests are starting values, the recap suggests tests of shorter
  /// or longer rests before each set, and confirmed ones apply. Off: the fixed rests apply as set.
  bool learnRest;

  /// With a heart rate sensor, extend the rest while the pulse is high (pulse_rest.dart).
  bool restPulse;

  /// Learned rests: seconds before a set (by index) instead of [restSeconds], confirmed after tests.
  Map<int, int> setRests;

  /// A longer rest the user agreed to test once, see rest_learning.dart; null when none is pending.
  RestTrial? restTrial;

  /// When a rest suggestion was last turned down: the same one waits for newer trainings.
  DateTime? restDeclined;

  /// Moves its weight and misses together with the same exercise in the other workouts that share it (the squat of
  /// StrongLifts A and B): see [Store.sharersOf].
  bool shared;

  /// A short cue for this exercise in this workout ("Schulterblätter zusammen"), shown on its card while training;
  /// at most [cueMaxLength] characters, null without one. Belongs to the workout: the same exercise in another
  /// workout has its own. Not a training note, nothing per set. Stored clean, see [cleanCue].
  String? get cue => _cue;
  set cue(String? text) => _cue = cleanCue(text);
  String? _cue;

  Exercise({
    required this.name,
    this.weight = 20,
    this.sets = 3,
    this.reps = 8,
    this.increment = 2.5,
    this.up = true,
    this.decrement = 2.5,
    this.down = false,
    this.failsToDeload = 3,
    this.fails = 0,
    this.restSeconds = 120,
    this.failRestSeconds,
    this.setWeights,
    this.setReps,
    this.maxReps,
    this.cardio = false,
    this.km,
    this.timed = false,
    this.auto = false,
    this.state,
    this.loadStep,
    this.loads = const [],
    this.barbellSetups = const {},
    this.barbell,
    this.learnRest = false,
    this.restPulse = true,
    this.shared = false,
    Map<int, int>? setRests,
    this.restTrial,
    this.restDeclined,
    String? cue,
  })  : setRests = setRests ?? {},
        _cue = cleanCue(cue) {
    _dropEmptyRange();
  }

  /// A range without room above any set (5–5) is a fixed target, rep bridge included.
  void _dropEmptyRange() {
    if (maxReps case final top? when repsPerSet.every((r) => r >= top)) maxReps = null;
  }

  /// A cardio exercise with a distance goal ([km]) or else a duration goal ([minutes]).
  Exercise.cardio({required this.name, required int minutes, this.km})
      : barbellSetups = const {},
        loads = const [],
        learnRest = false,
        restPulse = true,
        shared = false,
        setRests = {},
        weight = 0,
        sets = 1,
        reps = km == null ? minutes : 0,
        increment = 2.5,
        up = false,
        decrement = 2.5,
        down = false,
        failsToDeload = 3,
        fails = 0,
        restSeconds = 0,
        cardio = true,
        timed = false,
        auto = false;

  /// Next session's weights from what was lifted: up on success, down after enough misses in a row.
  /// A set done lighter than planned holds the plan: the new weight was trained, just not every set
  /// (e.g. the last set dropped back), so neither an increase nor a miss towards a deload.
  /// In [auto] mode see [_auto]; it returns what it did (null in the fixed mode).
  Progression? applyResult(ExerciseLog log,
      {bool badDay = false, bool pain = false, double grid = 2.5, BarbellSetup? bar}) {
    final why = decide(log, badDay: badDay, pain: pain, grid: grid, bar: bar);
    return auto ? why : null;
  }

  /// Like [applyResult], but says why in the fixed mode too (for [PlanDecision]): [Progression.up] when
  /// it went up, [Progression.limit] when "up" is off, [Progression.stepTooLarge] when the increment doesn't
  /// fit the load step, [Progression.range], [Progression.miss], [Progression.deload], [Progression.lighter]
  /// and [Progression.fewer] as in the auto mode. Null for cardio. Only the planned sets count: sets added in the
  /// training are extra work, neither a miss nor a reason to go up. [bar]: the plates [grid] comes from, if it does.
  Progression? decide(ExerciseLog log,
      {bool badDay = false, bool pain = false, double grid = 2.5, BarbellSetup? bar}) {
    if (cardio) return null; // cardio stays as planned
    _dropEmptyRange();
    final planned = weights;
    final lighter = [
      for (final (i, r) in log.reps.indexed)
        if (r != null && i < planned.length && log.weights[i] < planned[i]) i,
    ].isNotEmpty;
    // Skipped, removed or swapped sets hold the plan just like lighter sets do.
    if (lighter) {
      return auto && log.backoff != null && !log.incomplete ? _comeback(log, badDay: badDay || pain) : Progression.lighter;
    }
    if (log.reps.take(sets).whereType<int>().length < sets) return Progression.fewer;
    final configuredStep = loads.isNotEmpty ? null : validLoadStep(loadStep) ?? validLoadStep(log.loadStep);
    final step = configuredStep ?? validLoadStep(grid) ?? 2.5;
    var delta = 0.0;
    Progression? done, why; // done: the auto mode's outcome, which also steers the weight below
    final completed = log.reps.indexed.take(sets); // all done, see above
    // Every set heavier than planned, at the original goal: the step the bridge led up to is taken.
    bool heavierAt(int Function(int set) goal) => completed.every((entry) =>
        log.weights[entry.$1] > planned[entry.$1] && entry.$2! >= goal(entry.$1));
    if (switch (state) {
      AutoState(:final bridgeFrom?) => heavierAt((i) => repsPerSet[i] - (reps - bridgeFrom)),
      AutoState(:final topFrom?) => heavierAt((_) => topFrom),
      _ => false,
    }) {
      endBridge();
    }
    final plannedReps = repsPerSet;
    final succeeded = completed.every((entry) => entry.$2! >= plannedReps[entry.$1]);
    final top = maxReps;
    final reached = top == null ? succeeded : completed.every((entry) => entry.$2! >= top);
    if (auto) {
      (delta, done) = _auto(log, reached, succeeded: succeeded, badDay: badDay, pain: pain, grid: step);
      if (done == Progression.pain || (!reached && done != Progression.deload)) return done;
    } else if (reached) {
      if (up && (configuredStep == null || fitsLoadStep(increment, step))) delta = increment;
      if (loads.isNotEmpty && log.weights.take(sets).every((w) => nextUp(w, step) == w)) delta = 0; // the last weight
      why = delta > 0 ? Progression.up : loads.isNotEmpty ? Progression.limit : up && increment > 0 ? Progression.stepTooLarge : Progression.limit;
      fails = 0;
    } else if (succeeded) {
      fails = 0; // within the range: same weight, go for more reps
      why = Progression.range;
    } else if (++fails >= failsToDeload && down) {
      if (configuredStep == null || fitsLoadStep(decrement, step)) delta = -decrement;
      fails = 0;
      why = Progression.deload;
    } else {
      why = Progression.miss;
    }
    double nextWeight(double kg) {
      if (loads.isNotEmpty && (delta != 0 || done == Progression.deload)) {
        if (delta > 0) return nextUp(kg, step);
        if (kg <= 0) return kg == 0 ? kg : nextLoad(kg, loads, -1) ?? kg;
        return done == Progression.deload ? deloadTo(kg, step, loads: loads) : lighterLoad(kg, kg + delta, loads);
      }
      if (done == Progression.deload) {
        return kg < 0 ? (kg - step >= minWeight ? kg - step : kg) : deloadTo(kg, step, bar: configuredStep == null ? bar : null);
      }
      if (configuredStep != null && delta != 0) {
        if (kg > 0 && kg + delta <= 0) return kg;
        if (kg + delta < minWeight || kg + delta > 1000) return kg;
      }
      return _next(kg, delta);
    }
    final useLifted = !auto || reached;
    if (setWeights != null) {
      // Keep the per-set shape; take what was lifted.
      final base = useLifted ? log.weights.take(sets) : setWeights!;
      setWeights = [for (final w in base) nextWeight(w)];
      weight = setWeights!.reduce(max);
    } else {
      final lifted = completed.map((entry) => log.weights[entry.$1]).reduce(max);
      weight = nextWeight(useLifted ? lifted : weight);
    }
    return done ?? why;
  }

  /// A lighter training after a break doesn't move the plan, but one that misses its goal counts, and the [autoFails]th
  /// in a row makes its weight the plan: the old one is out of reach for now.
  Progression _comeback(ExerciseLog log, {required bool badDay}) {
    if (log.succeeded) {
      fails = 0;
    } else if (!badDay && ++fails >= autoFails) {
      fails = 0;
      endBridge();
      setPlanWeights({for (var i = 0; i < sets; i++) i: log.weights[i]});
      return Progression.deload;
    }
    return Progression.lighter;
  }

  /// Advance one available step, using the last set’s reported reserve.
  (double, Progression) _auto(ExerciseLog log, bool reached,
      {required bool succeeded, required bool badDay, required bool pain, required double grid}) {
    final a = state ??= AutoState();
    if (pain) return (0, Progression.pain);
    if (!reached && succeeded) {
      fails = a.excused = 0;
      return (0, Progression.range);
    }
    if (!reached) {
      if (badDay && a.excused < 2) {
        a.excused++;
        return (0, Progression.badDay);
      }
      a.excused = 0;
      if (++fails >= autoFails) {
        fails = 0;
        endBridge();
        return (0, Progression.deload);
      }
      if (fails == 2 && a.bridgeFrom != null) {
        endBridge();
        return (0, Progression.reset);
      }
      return (0, Progression.miss);
    }

    fails = a.excused = 0;
    if (noWeight) return (0, _autoBodyweight(log));
    if (timed) return _autoTimed(log, grid);

    if (log.assisted) {
      // Assistance does not tell us the total load on the exercise, but nothing left in reserve means no less help yet.
      if (log.rir == 0) return (0, Progression.limit);
      return log.weights.take(sets).every((w) => nextUp(w, grid) <= 0 && nextUp(w, grid) > w) ? (grid, Progression.up) : (0, Progression.limit);
    }

    final reserve = log.rir;
    if (reserve == null) return (0, Progression.reserveNeeded);
    final base = a.bridgeFrom ?? reps;
    final targets = repsPerSet;
    final top = maxReps;
    final extra = top == null ? reps - base : top - (a.topFrom ?? top);
    bool carries({int slack = 0}) {
      final estimates = supportedLoads(log, reserve, slack: slack);
      return estimates.indexed.every((entry) {
        final (i, estimate) = entry;
        final kg = log.weights[i];
        final next = nextUp(kg, grid);
        return kg > 0 && next > kg && next <= min(1000, estimate + 1e-8);
      });
    }

    // With nothing in reserve only the reps done count ([supportedLoads]), and must carry a rep more than needed: right
    // at the limit every second try would miss. A range taken to its limit gets the next
    // weight even when it starts a little below the range: light weights with coarse steps would never move.
    if (carries(slack: reserve == 0 ? -1 : 0) || (top != null && reserve > 0 && extra >= maxBridgeReps && carries(slack: rangeSlackReps))) {
      endBridge();
      return (grid, Progression.up);
    }
    if (reserve == 0) return (0, Progression.limit);
    if (extra >= maxBridgeReps || targets.any((target) => (top ?? target) >= 50)) {
      final last = log.weights.take(sets).any((w) => nextUp(w, grid) == w); // of the machine's weights
      return (0, last ? Progression.limit : Progression.stepTooLarge);
    }
    if (!log.weights.take(sets).every((w) => w > 0)) return (0, Progression.limit);
    if (reserve == 1 &&
        targets.indexed.any((set) => !_coveredByReserve(log, set.$1) && log.reps[set.$1]! <= (top ?? set.$2))) {
      return (0, Progression.limit);
    }
    if (top != null) {
      a.topFrom ??= top;
      maxReps = top + 1;
      return (0, Progression.bridge);
    }
    a.bridgeFrom = base;
    reps++;
    if (setReps case final perSet?) setReps = [for (final target in perSet) target + 1];
    return (0, Progression.bridge);
  }

  /// Without weight only the goal can grow: a rep more per set (seconds for holding times) with something in reserve.
  /// A range's top is the limit, else [maxBodyweightReps] or [maxBodyweightSeconds]; there added weight is
  /// suggested, never planned: not everyone has a belt. With weight added on the day the plan takes that weight.
  Progression _autoBodyweight(ExerciseLog log) {
    if (log.weights.take(sets).any((w) => w != 0)) return Progression.limit;
    if (!timed) {
      if (log.rir == null) return Progression.reserveNeeded;
      if (log.rir == 0) return Progression.limit;
    }
    if (maxReps != null || repsPerSet.reduce(max) >= (timed ? maxBodyweightSeconds : maxBodyweightReps)) {
      return Progression.addWeight;
    }
    // The goal itself moves, there is nothing to go back to as after a bridge.
    state?.bridgeFrom = null;
    final add = timed ? timedBridgeSeconds : 1;
    reps += add;
    if (setReps case final perSet?) setReps = [for (final target in perSet) target + add];
    return Progression.moreReps;
  }

  /// [kg] one step up: by [step], or the next of the machine's weights ([loads]), [kg] itself after the last.
  double nextUp(double kg, double step) => loads.isEmpty ? kg + step : nextLoad(kg, loads, 1) ?? kg;

  /// The report belongs to the last set done, an extra one included. It also covers sets no harder than that one
  /// (same or less weight and target); a heavier set counts with no reserve, so only its own extra reps can carry the
  /// shared step (a heavy triple is not raised on the reserve of a light set of eight after it).
  bool _coveredByReserve(ExerciseLog log, int i) {
    final targets = repsPerSet, last = log.reps.lastIndexWhere((r) => r != null);
    final lastTarget = last < targets.length ? targets[last] : log.targets[last];
    return log.weights[i] <= log.weights[last] && targets[i] <= lastTarget;
  }

  /// The auto mode's estimate, per set: the load each recorded result supports for the goal the next weight must
  /// carry (a range starts again at its bottom, a bridge at its original reps), kg × (30 + reps + reserve) /
  /// (30 + goal), the reserve only where it covers the set. Every set done; strength with a load. [slack]: for a goal
  /// this many reps lower.
  List<double> supportedLoads(ExerciseLog log, int reserve, {int slack = 0}) {
    final extra = reps - (state?.bridgeFrom ?? reps);
    return [
      for (final (i, target) in repsPerSet.indexed)
        log.weights[i] * (30 + log.reps[i]! + (_coveredByReserve(log, i) ? reserve : 0)) / (30 + max(1, target - extra - slack)),
    ];
  }

  /// Holding times: seconds don't fit the rep formula, so the time held over the original goal pays for the
  /// step (40 s instead of 30 s carry about a third more). A step of up to 2.5 % needs no extra time. If
  /// the step needs more, the goal grows by [timedBridgeSeconds] up to half the original goal; a range
  /// of seconds keeps its bounds.
  (double, Progression) _autoTimed(ExerciseLog log, double grid) {
    final a = state!;
    final base = a.bridgeFrom ?? reps;
    final extra = reps - base;
    final targets = repsPerSet;
    final canRaise = targets.indexed.every((entry) {
      final (i, target) = entry;
      final kg = log.weights[i];
      final held = log.reps[i]! / (target - extra) - 1;
      final step = nextUp(kg, grid) - kg;
      return kg > 0 && step > 0 && step <= kg * max(.025, held) + 1e-8;
    });
    if (canRaise) {
      endBridge();
      return (grid, Progression.up);
    }
    if (maxReps != null || (extra + timedBridgeSeconds) * 2 > base) return (0, Progression.stepTooLarge);
    a.bridgeFrom = base;
    reps += timedBridgeSeconds;
    if (setReps case final perSet?) setReps = [for (final target in perSet) target + timedBridgeSeconds];
    return (0, Progression.bridge);
  }

  /// What changing [o] during a training carries over to this exercise in every workout: how the weight
  /// moves and the rests. Sets, reps and learned rests per set stay with each workout.
  void takeSettings(Exercise o) {
    auto = o.auto;
    up = o.up;
    increment = o.increment;
    down = o.down;
    decrement = o.decrement;
    failsToDeload = o.failsToDeload;
    loadStep = o.loadStep;
    loads = o.loads;
    barbellSetups = o.barbellSetups;
    barbell = o.barbell;
    restSeconds = o.restSeconds;
    failRestSeconds = o.failRestSeconds;
    learnRest = o.learnRest;
    restPulse = o.restPulse;
    if (!auto) endBridge();
  }

  /// A weight corrected during a training: the sets by index take it; when all end up the same, one weight.
  /// Raised by hand, it ends a rep bridge ([raisedFrom]).
  void setPlanWeights(Map<int, double> bySet) {
    if (cardio || bySet.isEmpty) return;
    final before = weights;
    final all = [for (var i = 0; i < sets; i++) bySet[i] ?? setWeights?[min(i, setWeights!.length - 1)] ?? weight];
    weight = all.reduce(max);
    setWeights = all.toSet().length == 1 ? null : all;
    if (raisedFrom(before)) endBridge();
  }

  /// Whether [o] asks for the same sets: kind, mode, sets, reps and range, a bridge of the auto mode aside.
  bool sameScheme(Exercise o) {
    List<int> base(Exercise e) => [for (final r in e.repsPerSet) r - (e.reps - (e.state?.bridgeFrom ?? e.reps))];
    int? top(Exercise e) => e.maxReps == null ? null : e.state?.topFrom ?? e.maxReps;
    return cardio == o.cardio && timed == o.timed && auto == o.auto && sets == o.sets && top(this) == top(o) &&
        listEquals(base(this), base(o));
  }

  /// Takes the weights and misses of [o], the same exercise in another workout ([shared]). With [goal] (the same
  /// scheme) its reps and the auto mode's memory too, so a bridge goes on in either; else a bridge ends with the
  /// weight it was for. Weights that agree set by set stay as they are, however many sets each has.
  void takeLoad(Exercise o, {required bool goal}) {
    final mine = weights, theirs = o.weights;
    final changed = [for (var i = 0; i < min(sets, o.sets); i++) mine[i] != theirs[i]].contains(true);
    fails = o.fails;
    if (goal) {
      reps = o.reps;
      setReps = o.setReps == null ? null : List.of(o.setReps!);
      maxReps = o.maxReps;
      state = o.state == null ? null : AutoState.fromJson(o.state!.toJson());
    } else if (changed) {
      endBridge();
    }
    if (!changed) return;
    final all = [for (var i = 0; i < sets; i++) theirs[min(i, theirs.length - 1)]];
    weight = all.reduce(max);
    setWeights = all.toSet().length == 1 ? null : all;
  }

  /// Whether the weights went up from [before] (as many sets, none lighter): the step a rep bridge led up to is taken.
  bool raisedFrom(List<double> before) {
    final now = weights;
    return now.length == before.length &&
        now.indexed.every((w) => w.$2 >= before[w.$1]) &&
        now.indexed.any((w) => w.$2 > before[w.$1]);
  }

  /// Back to the reps, or the range's top, from before a bridge.
  void endBridge() {
    final a = state;
    if (a?.bridgeFrom case final base?) {
      final add = reps - base;
      reps = base;
      if (setReps case final r?) setReps = [for (final x in r) x - add];
    }
    a?.bridgeFrom = null;
    if (a?.topFrom case final from? when maxReps != null && maxReps! > from) maxReps = from;
    a?.topFrom = null;
  }

  /// [w] moved by [delta]: added weight never drops below none, assistance (negative) moves freely, so
  /// "more weight" means less help: −20 → −17,5.
  static double _next(double w, double delta) => w < 0 ? w + delta : max(0.0, w + delta);

  /// The planned weight of each set.
  List<double> get weights => setWeights ?? List.filled(sets, weight);

  /// The planned reps of each set.
  List<int> get repsPerSet => setReps ?? List.filled(sets, reps);

  /// Reps only, no weight.
  bool get noWeight => !cardio && weights.every((w) => w == 0);

  Exercise copy() => Exercise.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'name': name,
        'weight': weight,
        'sets': sets,
        'reps': reps,
        'increment': increment,
        'up': up,
        'decrement': decrement,
        'down': down,
        'failsToDeload': failsToDeload,
        'fails': fails,
        'restSeconds': restSeconds,
        if (failRestSeconds != null) 'failRestSeconds': failRestSeconds,
        if (setWeights != null) 'setWeights': setWeights,
        if (setReps != null) 'setReps': setReps,
        if (maxReps != null) 'maxReps': maxReps,
        if (cardio) 'type': 'cardio',
        if (timed) 'type': 'timed',
        if (km != null) 'km': km,
        if (auto) 'auto': true,
        if (auto && state != null) 'autoState': state!.toJson(),
        'loadStep': ?validLoadStep(loadStep),
        if (loads.isNotEmpty) 'loads': loads,
        if (barbellSetups.isNotEmpty) 'barbellSetups': barbellSetupsToJson(barbellSetups),
        'barbell': ?barbell,
        if (learnRest) 'learnRest': true,
        if (!restPulse) 'restPulse': false,
        if (shared) 'shareWeight': true,
        if (setRests.isNotEmpty) 'setRests': {for (final MapEntry(:key, :value) in setRests.entries) '$key': value},
        if (restTrial case final t?) 'restTrial': restTrialToJson(t),
        if (restDeclined case final d?) 'restDeclined': d.toIso8601String(),
        'cue': ?cue,
      };

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        name: j['name'],
        weight: (j['weight'] as num).toDouble(),
        sets: j['sets'],
        reps: j['reps'],
        // Older files had no flags: a step of 0 meant off.
        increment: switch ((j['increment'] as num).toDouble()) { 0 => 2.5, final v => v },
        up: j['up'] ?? (j['increment'] as num) > 0,
        decrement: switch ((j['decrement'] as num?)?.toDouble()) { null || 0 => 2.5, final v => v },
        down: j['down'] ?? ((j['decrement'] as num?) ?? 0) > 0,
        failsToDeload: j['failsToDeload'] ?? 3,
        fails: j['fails'] ?? 0,
        restSeconds: j['restSeconds'] ?? 120,
        failRestSeconds: j['failRestSeconds'],
        setWeights: j['setWeights'] == null ? null : [for (final w in j['setWeights']) (w as num).toDouble()],
        setReps: j['setReps'] == null ? null : List<int>.from(j['setReps']),
        maxReps: j['maxReps'],
        cardio: j['type'] == 'cardio',
        km: (j['km'] as num?)?.toDouble(),
        timed: j['type'] == 'timed',
        auto: j['auto'] == true,
        state: j['autoState'] == null ? null : AutoState.fromJson(j['autoState']),
        loadStep: validLoadStep((j['loadStep'] as num?)?.toDouble()),
        loads: cleanLoads([for (final kg in (j['loads'] as List?) ?? const []) (kg as num).toDouble()]),
        barbellSetups: barbellSetupsFromJson(j['barbellSetups']),
        barbell: j['barbell'] is bool ? j['barbell'] : null,
        learnRest: j['learnRest'] == true,
        restPulse: j['restPulse'] != false,
        shared: j['shareWeight'] == true,
        setRests: {
          for (final MapEntry(:key, :value) in ((j['setRests'] as Map?) ?? const {}).entries)
            int.parse(key as String): value as int,
        },
        restTrial: restTrialFromJson(j['restTrial']),
        restDeclined: j['restDeclined'] == null ? null : DateTime.parse(j['restDeclined']),
        cue: j['cue'] is String ? j['cue'] : null,
      );
}

/// The longest cue an exercise can have, so its line on the card stays short.
const cueMaxLength = 240;

/// A cue as stored: trimmed, at most [cueMaxLength] characters, null when empty.
String? cleanCue(String? text) {
  final t = text?.trim() ?? '';
  if (t.isEmpty) return null;
  return t.length > cueMaxLength ? t.substring(0, cueMaxLength).trimRight() : t;
}

/// What the progression of one exercise goes by, resolved as finishing does, see [Store.progressionInputs].
/// [bar]: the plates the step comes from ([LoadSource.plates]), else null.
typedef ProgressionInputs = ({bool badDay, bool pain, double step, LoadSource source, BarbellSetup? bar});

/// A worked-out preview: the plan entry as it stands, a copy of it as finishing would leave it, the decision that
/// finishing would record, and the (scenario) log it went by. See [Store.previewProgression].
typedef ProgressionPreview = ({Exercise plan, Exercise next, PlanDecision decision, ExerciseLog log});

/// The one calculation finishing and every preview share: what [log] makes of [e], recorded as a [PlanDecision].
/// Changes [e] (and nothing else: not [log], not the store); a preview passes a copy. A change of the plan made on
/// purpose in the training applies once, a weight for today only holds it, else [Exercise.decide]. Null for cardio.
PlanDecision? decideExercise(Exercise e, ExerciseLog log, ProgressionInputs inputs) {
  if (e.cardio) return null;
  final before = planTargetOf(e);
  final set = e.loads.isNotEmpty ? null : validLoadStep(e.loadStep) ?? validLoadStep(log.loadStep);
  final Progression? why;
  if (log.planWeights case final staged? when staged.length == e.sets) {
    // Changed on purpose: that change, once, and no step on top of it this time.
    e.setPlanWeights({for (final (i, kg) in staged.indexed) i: kg});
    why = Progression.planEdited;
  } else if (log.weightOverride) {
    why = Progression.override; // today only: the plan stays as it was
  } else {
    why = e.decide(log, badDay: inputs.badDay, pain: inputs.pain, grid: inputs.step, bar: inputs.bar);
  }
  return PlanDecision(
    before: before,
    after: planTargetOf(e),
    // The step the result went by: one set for the exercise or the training counts first, see [Exercise.decide].
    step: set ?? validLoadStep(inputs.step) ?? 2.5,
    stepSource: set != null ? LoadSource.set : inputs.source,
    outcome: why,
  );
}

/// What the auto mode remembers of an exercise between trainings.
class AutoState {
  /// Misses in a row excused as a bad day; at most 2.
  int excused;

  /// The original target before a rep bridge.
  int? bridgeFrom;

  /// The top of a rep range before a bridge took it further.
  int? topFrom;

  AutoState({this.excused = 0, this.bridgeFrom, this.topFrom});

  Map<String, dynamic> toJson() => {
        if (excused > 0) 'excused': excused,
        'bridgeFrom': ?bridgeFrom,
        'topFrom': ?topFrom,
      };

  factory AutoState.fromJson(Map<String, dynamic> j) => AutoState(
        excused: j['excused'] ?? 0,
        bridgeFrom: j['bridgeFrom'],
        topFrom: j['topFrom'],
      );
}

const autoFails = 3;
const maxBridgeReps = 3;

/// How far below its bottom a range may start with the next weight once its top was raised by [maxBridgeReps].
const rangeSlackReps = 1;

/// How much a holding time's bridge adds per step, in seconds.
const timedBridgeSeconds = 5;

/// Up to where the auto mode raises an exercise without weight and without a range.
const maxBodyweightReps = 20, maxBodyweightSeconds = 120;

double? validLoadStep(double? kg) => kg != null && kg.isFinite && kg > 0 && kg <= 1000 ? kg : null;

bool fitsLoadStep(double delta, double step) {
  if (validLoadStep(delta) == null || validLoadStep(step) == null) return false;
  final count = delta / step;
  return count >= 1 - 1e-8 && (count - count.round()).abs() < 1e-8;
}

/// Move a whole step from the current weight without snapping it to an unrelated grid, or to the next of [loads].
double nudgeWeight(double kg, double step, int direction, {List<double> loads = const []}) {
  if (loads.isNotEmpty) return nextLoad(kg, loads, direction) ?? kg;
  final next = kg + direction * step;
  return next >= minWeight && next <= 1000 ? next : kg;
}

/// The load closest to [share] of [kg] (the lighter of two equally close), always at least one step lighter and never
/// turning a weighted exercise into bodyweight: whole steps of [grid] off the current load, with [bar] what its
/// plates can load, or one of [loads].
double deloadTo(double kg, double grid, {double share = .9, BarbellSetup? bar, List<double> loads = const []}) {
  if (kg <= 0) return kg;
  if (loads.isNotEmpty) return lighterLoad(kg, kg * share, loads);
  if (bar != null && shown(kg) > bar.bar) {
    final goal = shown(kg) * share;
    final lighter = loadableTotals(bar, shown(kg)).where((t) => t < shown(kg) - 1e-3);
    return toKg(lighter.reduce((a, b) => (b - goal).abs() < (a - goal).abs() - 1e-6 ? b : a));
  }
  final steps = max(1, (kg * (1 - share) / grid + .5 + 1e-8).floor());
  final available = ((kg - 1e-8) / grid).floor();
  return kg - max(0, min(steps, available)) * grid;
}

/// Where a load step comes from, see [Store.loadStepOf].
enum LoadSource { set, plates, learned, guess, list }

/// What the auto mode did with an exercise after a training, kept on its log for the recap and the export.
/// A longer rest before [set] (index) the user agreed to test once, at the load and target it was
/// suggested for; [since] is when, so the next training after it runs the test.
typedef RestTrial = ({int set, int seconds, double kg, int target, DateTime since});

Map<String, dynamic> restTrialToJson(RestTrial t) =>
    {'set': t.set, 'seconds': t.seconds, 'kg': t.kg, 'target': t.target, 'since': t.since.toIso8601String()};

RestTrial? restTrialFromJson(Object? j) => j is Map
    ? (
        set: j['set'] as int,
        seconds: j['seconds'] as int,
        kg: (j['kg'] as num).toDouble(),
        target: j['target'] as int,
        since: DateTime.parse(j['since']),
      )
    : null;

enum Progression {
  up, up2, half, limit, bridge, range, miss, reset, badDay, pain, deload, lighter, fewer, reserveNeeded, stepTooLarge,

  /// The weight was changed for today only ([ExerciseLog.weightOverride]): the plan stays as it was, misses,
  /// fails and rep bridges included.
  override,

  /// The plan was changed on purpose in the training ([ExerciseLog.planWeights]): that change instead of a step.
  planEdited,

  /// Without weight: the goal went up by a rep per set, or by seconds.
  moreReps,

  /// Without weight, at the top: the plan holds, added weight would be next.
  addWeight,
}

/// "Rep bridge: goal 7, original goal 5 reps", in seconds for a holding time.
String bridgeLabel(int target, int base, {bool timed = false}) =>
    timed ? tr.progBridgeSeconds(target, base) : tr.progBridgeTarget(target, base);

/// For the recap, after next time's weight: "↑ 102,5 kg · viel Reserve". [e] is the plan after the training,
/// for a bridge's reps.
String progressionLabel(Progression p, [Exercise? e, PlanTarget? after]) => switch (p) {
      Progression.up => tr.progUp,
      Progression.up2 => tr.progUp2,
      Progression.half => tr.progHalf,
      Progression.limit => tr.progLimit,
      Progression.bridge => switch (after?.bridgeFrom ?? e?.state?.bridgeFrom) {
          final base? => bridgeLabel(after?.reps ?? e!.reps, base, timed: e?.timed ?? false),
          null => switch (after?.maxReps ?? e?.maxReps) {
              final top? => tr.progBridgeRange(top),
              null => tr.progBridge,
            },
        },
      Progression.reserveNeeded => tr.progReserveNeeded,
      Progression.stepTooLarge => tr.progStepTooLarge,
      Progression.range => tr.progRange,
      Progression.miss => tr.progMiss,
      Progression.reset => tr.progReset,
      Progression.badDay => tr.progBadDay,
      Progression.pain => tr.progPain,
      Progression.deload => tr.progDeload(autoFails),
      Progression.lighter => tr.progLighter,
      Progression.fewer => tr.progFewer,
      Progression.override => tr.progOverride,
      Progression.planEdited => tr.progPlanEdited,
      Progression.moreReps => tr.progMoreReps,
      Progression.addWeight => tr.progAddWeight,
    };

/// Tags after a training that excuse a miss in the auto mode (twice in a row at most). The mood doesn't:
/// it comes after the training, and a miss makes it bad.
const badDayTags = {'Krank', 'Schlecht geschlafen', 'Wenig gegessen', 'Stress'};

/// The tag that holds the weight in the auto mode, whatever happened.
const painTag = 'Schmerzen';

bool isBadDay(Session s) => s.tags.any(badDayTags.contains);

/// What the progression reads from [tags]; the other tags change nothing about the plan.
({bool badDay, bool pain}) circumstancesOf(Iterable<String> tags) =>
    (badDay: tags.any(badDayTags.contains), pain: tags.contains(painTag));


/// Big barbell lifts (squat, bench, deadlift, press, row, …), not their dumbbell or machine variants: the
/// plates per side are shown for these lifts.
bool isBarbell(String name) {
  final k = searchKey(name);
  const big = ['kniebeuge', 'squat', 'kreuzheb', 'deadlift', 'bankdrueck', 'benchpress', 'schulterdrueck',
      'overheadpress', 'langhantelrudern', 'barbellrow', 'rackpull', 'goodmorning', 'pushpress', 'umsetzen', 'reissen'];
  const not = ['kurzhantel', 'dumbbell', 'maschine', 'machine', 'goblet', 'split', 'bulgarian', 'einbeinig', 'single'];
  return big.any(k.contains) && !not.any(k.contains);
}

class Workout {
  final String id;
  String name;
  List<Exercise> exercises;

  Workout({String? id, required this.name, List<Exercise>? exercises})
      : id = id ?? newId(),
        exercises = exercises ?? [];

  Workout copy() => Workout.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
        id: j['id'],
        name: j['name'],
        exercises: [for (final e in j['exercises']) Exercise.fromJson(e)],
      );
}

/// A set actually done: its index, reps (or seconds) and load in kg.
typedef LiftedSet = ({int index, int reps, double kg});

/// What actually happened for one exercise in a session.
/// `reps[i] == null` means set i was not done.
class ExerciseLog {
  final String name;

  /// Target reps per set, same length as [reps].
  final List<int> targets;
  final List<int?> reps;

  /// Top of the rep range, if the plan has one.
  final int? maxReps;

  /// Weight per set, same length as [reps].
  final List<double> weights;

  /// Cardio: one "set", [reps] holds the minutes done and [targetReps] the planned minutes
  /// (0 with a distance goal, [targetKm]).
  final bool cardio;
  double? km;
  final double? targetKm;

  /// Held or carried: [reps] and [targets] are seconds.
  final bool timed;

  /// Cardio stopwatch: when it was started, while it runs.
  DateTime? startedAt;

  /// When each set was logged, same length as [reps]; null = not done, or logged before this was
  /// recorded. The base for how long an exercise takes, see timing.dart.
  final List<DateTime?> doneAt;

  /// Rest, rest after a missed set and weight step, copied from the exercise it was made from. The
  /// page prefers the plan; these count for an exercise that isn't in it (swapped in or added).
  final int? restSeconds, failRestSeconds;
  final double? increment, loadStep;

  /// The setup this exercise started with, including any edits made during the session.
  final Map<WeightUnit, BarbellSetup> barbellSetups;

  /// As [Exercise.barbell].
  final bool? barbell;
  bool get usesPlates => !cardio && !timed && (barbell ?? isBarbell(name));

  /// Changed during the training: the planned exercise this one stood in for, or added on top of
  /// the plan. Only for the export, the logic doesn't read them.
  final String? replaces;
  final bool added;

  /// Reps in reserve after the last set, as the user answered: 0 (at the limit) to 4 (four or more).
  /// Null when not asked or not answered. Read by the plateau finding, never by the 1RM.
  int? rir;

  /// Percent the auto mode took off at the start after a break, see [Store.comebackOf].
  final int? backoff;

  /// What the auto mode did after this training; null for a plan without it.
  Progression? progression;

  /// What the progression decided after this training, recorded when it ran; null for cardio, for an
  /// exercise not in the plan or skipped entirely, and for trainings from before this was recorded.
  PlanDecision? decision;

  /// A rest test ran in this training: [trialSeconds] before set [trialSet] (index), see [RestTrial].
  int? trialSet, trialSeconds;

  /// A weight was changed in the training for today only: finishing holds the plan ([Progression.override]),
  /// so a heavier or lighter one-off never moves it. Kept with the running training, so it survives a restart.
  bool weightOverride;

  /// The plan's set weights as changed on purpose in the training ("Update this workout plan"), staged: written to
  /// this workout's plan once, when the training is finished, instead of its progression ([Progression.planEdited]).
  /// Discarding the training drops it. Null without such a change.
  List<double>? planWeights;

  ExerciseLog({
    required this.name,
    required double weight,
    required int targetReps,
    required this.reps,
    List<int>? targets,
    this.maxReps,
    List<double>? weights,
    this.cardio = false,
    this.km,
    this.targetKm,
    this.timed = false,
    this.startedAt,
    List<DateTime?>? doneAt,
    this.restSeconds,
    this.failRestSeconds,
    this.increment,
    this.loadStep,
    this.barbellSetups = const {},
    this.barbell,
    this.replaces,
    this.added = false,
    this.rir,
    this.backoff,
    this.progression,
    this.decision,
    this.trialSet,
    this.trialSeconds,
    this.weightOverride = false,
    this.planWeights,
  })  : weights = weights ?? List.filled(reps.length, weight),
        doneAt = doneAt ?? List.filled(reps.length, null),
        targets = targets ?? List.filled(reps.length, targetReps);

  /// A fresh log for training [e]: every set open.
  factory ExerciseLog.fromPlan(Exercise e, {String? replaces, bool added = false, int? backoff}) => ExerciseLog(
        name: e.name,
        weight: e.weight,
        weights: List.of(e.weights),
        targetReps: e.reps,
        targets: List.of(e.repsPerSet),
        maxReps: e.maxReps,
        reps: List.filled(e.sets, null, growable: true),
        cardio: e.cardio,
        targetKm: e.km,
        timed: e.timed,
        restSeconds: e.restSeconds,
        failRestSeconds: e.failRestSeconds,
        increment: e.increment,
        loadStep: e.loadStep,
        barbellSetups: Map.unmodifiable(e.barbellSetups),
        barbell: e.barbell,
        replaces: replaces,
        added: added,
        backoff: backoff,
      );

  /// This exercise reshaped to [e] as edited during the training: its sets, reps per set, rep range and
  /// weights. Logged sets stay as they were and where they were (so there are never fewer sets than the
  /// last logged one); the open ones take [e]'s. For cardio [e]'s goal. The plan isn't touched.
  ExerciseLog reshaped(Exercise e) {
    final done = [for (final (i, r) in reps.indexed) if (r != null) i];
    final n = max(e.cardio ? 1 : e.sets, done.isEmpty ? 0 : done.last + 1);
    T at<T>(List<T> l, int i) => l[min(i, l.length - 1)];
    bool kept(int i) => i < reps.length && reps[i] != null;
    return ExerciseLog(
      name: name,
      weight: e.weight,
      targetReps: at(e.repsPerSet, 0),
      reps: [for (var i = 0; i < n; i++) kept(i) ? reps[i] : null],
      targets: [for (var i = 0; i < n; i++) kept(i) ? targets[i] : at(e.repsPerSet, i)],
      weights: [for (var i = 0; i < n; i++) kept(i) ? weights[i] : at(e.weights, i)],
      doneAt: [for (var i = 0; i < n; i++) kept(i) ? doneAt[i] : null],
      maxReps: e.maxReps,
      cardio: cardio,
      km: km,
      targetKm: cardio ? e.km : targetKm,
      timed: timed,
      startedAt: startedAt,
      restSeconds: e.restSeconds,
      failRestSeconds: e.failRestSeconds,
      increment: e.increment,
      loadStep: e.loadStep,
      barbellSetups: Map.unmodifiable(e.barbellSetups),
        barbell: e.barbell,
      replaces: replaces,
      added: added,
      rir: n == done.length ? rir : null, // asked after the last set: open sets again, the answer goes
      backoff: backoff,
      trialSet: trialSet,
      trialSeconds: trialSeconds,
      weightOverride: weightOverride,
      planWeights: planWeights?.length == n ? planWeights : null, // another set count: the staged shape no longer fits
    );
  }

  /// The same exercise with other sets; the lists are final, so a set more or less is a new log.
  ExerciseLog withSets({
    required List<int?> reps,
    required List<int> targets,
    required List<double> weights,
    required List<DateTime?> doneAt,
  }) =>
      ExerciseLog(
        name: name,
        weight: weight,
        targetReps: targets.first,
        reps: reps,
        targets: targets,
        maxReps: maxReps,
        weights: weights,
        cardio: cardio,
        km: km,
        targetKm: targetKm,
        timed: timed,
        startedAt: startedAt,
        doneAt: doneAt,
        restSeconds: restSeconds,
        failRestSeconds: failRestSeconds,
        increment: increment,
        loadStep: loadStep,
        barbellSetups: barbellSetups,
        barbell: barbell,
        replaces: replaces,
        added: added,
        rir: reps.every((r) => r != null) ? rir : null, // asked after the last set
        backoff: backoff,
        progression: progression,
        decision: decision,
        trialSet: trialSet,
        trialSeconds: trialSeconds,
        weightOverride: weightOverride,
        planWeights: planWeights?.length == reps.length ? planWeights : null,
      );

  /// Target reps of the first set; for cardio the planned minutes.
  int get targetReps => targets.first;

  /// Configured weight: the heaviest set as planned or edited, done or not. For editing and progression;
  /// records and statistics read [liftedSets] instead.
  double get weight => weights.isEmpty ? 0 : weights.reduce(max); // negative: assistance

  /// The sets actually done: reps logged and above 0, at a finite load. The one place statistics take sets from.
  Iterable<LiftedSet> get liftedSets sync* {
    for (final (i, r) in reps.indexed) {
      if (r == null || r <= 0 || i >= weights.length || !weights[i].isFinite) continue;
      yield (index: i, reps: r, kg: weights[i]);
    }
  }

  /// The heaviest load of a set actually done (negative: assistance); null without one.
  double? get liftedWeight => liftedSets.fold<double?>(null, (m, s) => m == null || s.kg > m ? s.kg : m);

  /// The heaviest positive load actually done, 0 without one: what load records compare.
  double get topLoad => liftedSets.fold(0.0, (m, s) => s.kg > m ? s.kg : m);
  bool get assisted => reps.indexed.any((entry) => entry.$2 != null && weights[entry.$1] < 0);

  bool get succeeded => cardio && targetKm != null
      ? reps.first != null && (km ?? 0) >= targetKm!
      : [for (final (i, r) in reps.indexed) r != null && r >= targets[i]].every((ok) => ok);
  int get setsDone => reps.where((r) => r != null).length;

  /// Older logs can record fewer sets only in the progression outcome.
  bool get incomplete =>
      reps.isEmpty ||
      reps.contains(null) ||
      reps.length < (decision?.before.sets ?? 0) ||
      (decision == null && progression == Progression.fewer);

  /// Weight × reps; nothing for holds, whose seconds aren't reps.
  double get volume => timed ? 0 : liftedSets.fold(0.0, (v, s) => v + s.reps * max(0.0, s.kg));

  Map<String, dynamic> toJson() => {
        'name': name,
        'weight': weight,
        'weights': weights,
        'targetReps': targetReps,
        if (targets.any((t) => t != targetReps)) 'targets': targets,
        if (maxReps != null) 'maxReps': maxReps,
        'reps': reps,
        if (cardio) 'type': 'cardio',
        if (timed) 'type': 'timed',
        if (km != null) 'km': km,
        if (targetKm != null) 'targetKm': targetKm,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        if (doneAt.any((t) => t != null)) 'doneAt': [for (final t in doneAt) t?.toIso8601String()],
        if (replaces != null) 'replaces': replaces,
        if (added) 'added': true,
        'rir': ?rir,
        'backoff': ?backoff,
        'loadStep': ?validLoadStep(loadStep),
        'progression': ?progression?.name,
        'decision': ?decision?.toJson(),
        if ((trialSet, trialSeconds) case (final set?, final seconds?)) 'restTrial': {'set': set, 'seconds': seconds},
        if (weightOverride) 'weightOverride': true,
        'planWeights': ?planWeights,
        if (barbellSetups.isNotEmpty) 'barbellSetups': barbellSetupsToJson(barbellSetups),
        'barbell': ?barbell,
        // A planned exercise has these in the plan; one from outside it keeps them for the running training.
        if (replaces != null || added) ...{
          if (restSeconds != null) 'restSeconds': restSeconds,
          if (failRestSeconds != null) 'failRestSeconds': failRestSeconds,
          if (increment != null) 'increment': increment,
        },
      };

  // Older data has only "weight"; it then applies to every set.
  factory ExerciseLog.fromJson(Map<String, dynamic> j) => ExerciseLog(
        name: j['name'],
        weight: (j['weight'] as num).toDouble(),
        weights: j['weights'] == null ? null : [for (final w in j['weights']) (w as num).toDouble()],
        targetReps: j['targetReps'],
        targets: j['targets'] == null ? null : List<int>.from(j['targets']),
        maxReps: j['maxReps'],
        reps: List<int?>.from(j['reps']),
        cardio: j['type'] == 'cardio',
        km: (j['km'] as num?)?.toDouble(),
        targetKm: (j['targetKm'] as num?)?.toDouble(),
        timed: j['type'] == 'timed',
        startedAt: j['startedAt'] == null ? null : DateTime.parse(j['startedAt']),
        doneAt: j['doneAt'] == null ? null : [for (final t in j['doneAt']) t == null ? null : DateTime.parse(t)],
        restSeconds: j['restSeconds'],
        failRestSeconds: j['failRestSeconds'],
        increment: (j['increment'] as num?)?.toDouble(),
        loadStep: validLoadStep((j['loadStep'] as num?)?.toDouble()),
        barbellSetups: barbellSetupsFromJson(j['barbellSetups']),
        barbell: j['barbell'] is bool ? j['barbell'] : null,
        replaces: j['replaces'],
        added: j['added'] == true,
        rir: j['rir'],
        backoff: j['backoff'],
        progression: Progression.values.asNameMap()[j['progression']],
        decision: PlanDecision.fromJson(j['decision']),
        trialSet: (j['restTrial'] as Map?)?['set'],
        trialSeconds: (j['restTrial'] as Map?)?['seconds'],
        weightOverride: j['weightOverride'] == true,
        planWeights: j['planWeights'] == null ? null : [for (final w in j['planWeights']) (w as num).toDouble()],
      );
}

/// Circumstances to tap after a training, with their emoji: body, energy, food, surroundings.
/// Stored by label, so keep existing labels when changing the list.
const noteTags = {
  'Schlecht geschlafen': '😴',
  'Gut erholt': '🛌',
  'Muskelkater': '🦵',
  'Schmerzen': '🤕',
  'Krank': '🤒',
  'Stress': '😓',
  'Unmotiviert': '🥱',
  'Voller Energie': '⚡',
  'Wenig gegessen': '🍽️',
  'Alkohol': '🍺',
  'Koffein': '☕',
  'Wenig Zeit': '⏱️',
  'Studio voll': '👥',
  'Unterwegs': '🧳',
  'Technik-Fokus': '🎯',
};

/// A tag of [noteTags] in the app's language; they stay stored by their German label.
String tagLabel(String tag) => switch (tag) {
      'Schlecht geschlafen' => tr.tagSleptBadly,
      'Gut erholt' => tr.tagWellRested,
      'Muskelkater' => tr.tagSore,
      'Schmerzen' => tr.tagPain,
      'Krank' => tr.tagSick,
      'Stress' => tr.tagStress,
      'Unmotiviert' => tr.tagUnmotivated,
      'Voller Energie' => tr.tagEnergetic,
      'Wenig gegessen' => tr.tagAteLittle,
      'Alkohol' => tr.tagAlcohol,
      'Koffein' => tr.tagCaffeine,
      'Wenig Zeit' => tr.tagLittleTime,
      'Studio voll' => tr.tagGymBusy,
      'Unterwegs' => tr.tagTravelling,
      'Technik-Fokus' => tr.tagTechnique,
      _ => tag,
    };

/// What progression changes on a planned exercise, as it was before a training.
/// [auto] is the auto mode's part: reps, setReps and [AutoState], as JSON; null in the fixed mode.
/// [rests]: the learned rests and when smart rests last changed one ('setRests', 'declined'); null in data from
/// before it was kept, then the rests stay as they are.
typedef PlanState = ({double weight, List<double>? setWeights, int fails, Map<String, dynamic>? auto, Map<String, dynamic>? rests});

/// What the plan asks of an exercise: sets, weight and reps, per set when they differ ([setWeights],
/// [setReps]), the top of a rep range, the misses in a row and, in the auto mode, the reps a bridge started
/// from. Taken from the plan before and right after a training's progression, see [PlanDecision].
typedef PlanTarget = ({
  int sets,
  double weight,
  List<double>? setWeights,
  int reps,
  List<int>? setReps,
  int? maxReps,
  int fails,
  int? bridgeFrom,
});

PlanTarget planTargetOf(Exercise e) => (
      sets: e.sets,
      weight: e.weight,
      setWeights: e.setWeights == null ? null : List.unmodifiable(e.setWeights!),
      reps: e.reps,
      setReps: e.setReps == null ? null : List.unmodifiable(e.setReps!),
      maxReps: e.maxReps,
      fails: e.fails,
      bridgeFrom: e.auto ? e.state?.bridgeFrom : null,
    );

Map<String, dynamic> planTargetToJson(PlanTarget t) => {
      'sets': t.sets,
      'weight': t.weight,
      'setWeights': ?t.setWeights,
      'reps': t.reps,
      'setReps': ?t.setReps,
      'maxReps': ?t.maxReps,
      'fails': t.fails,
      'bridgeFrom': ?t.bridgeFrom,
    };

PlanTarget planTargetFromJson(Map j) => (
      sets: j['sets'] as int,
      weight: (j['weight'] as num).toDouble(),
      setWeights: j['setWeights'] == null ? null : [for (final w in j['setWeights']) (w as num).toDouble()],
      reps: j['reps'] as int,
      setReps: j['setReps'] == null ? null : List<int>.from(j['setReps']),
      maxReps: j['maxReps'] as int?,
      fails: j['fails'] as int? ?? 0,
      bridgeFrom: j['bridgeFrom'] as int?,
    );

/// What FerroLog decided for an exercise when a training was finished, recorded at that moment (and again
/// when the newest training is edited and its progression redone), so it stays readable after the plan has
/// been changed by hand: the plan before, the load step used and where it came from, the outcome and why
/// ([Exercise.decide], also in the fixed mode) and the plan right after. Kept on the [ExerciseLog] and exported.
class PlanDecision {
  final PlanTarget before, after;
  final double step;
  final LoadSource stepSource;
  final Progression? outcome;

  const PlanDecision({required this.before, required this.after, required this.step, required this.stepSource, this.outcome});

  Map<String, dynamic> toJson() => {
        'before': planTargetToJson(before),
        'loadStep': step,
        'loadStepSource': stepSource.name,
        'outcome': ?outcome?.name,
        'after': planTargetToJson(after),
      };

  static PlanDecision? fromJson(Object? j) => j is Map
      ? PlanDecision(
          before: planTargetFromJson(j['before']),
          after: planTargetFromJson(j['after']),
          step: (j['loadStep'] as num).toDouble(),
          stepSource: LoadSource.values.asNameMap()[j['loadStepSource']] ?? LoadSource.guess,
          outcome: Progression.values.asNameMap()[j['outcome']],
        )
      : null;
}

class Session {
  final String id;
  final String workoutId;
  final String workoutName;

  /// Start of the training; changes only when a past training is edited.
  DateTime date;
  final List<ExerciseLog> exercises;

  /// Last change while training (a set logged, a weight edited); decides when an abandoned
  /// training ends on its own, see [Store.autoFinish].
  DateTime? lastActivity;

  /// When it ended; null for trainings logged before this was recorded.
  DateTime? finishedAt;

  /// Entered on the recap after training: body weight in kg and a free note.
  double? bodyWeight;
  String? note;

  /// How the training felt: 1 schlecht, 2 okay, 3 gut.
  int? mood;

  /// Circumstances picked after it instead of typing, e.g. "Schlecht geschlafen"; see [noteTags].
  List<String> tags;

  /// The rest between sets while training: when it started (shifted forward by pauses), its length
  /// in seconds and, while paused, since when. Stored with the running training so leaving the page
  /// or the app being killed doesn't lose it; cleared on finish, so never in the history.
  DateTime? restStartedAt, restPausedAt;
  int? restSeconds;
  PulseRest? pulseRest; // Live Bluetooth state, kept only while this session is in memory.

  /// Heart rate while training from a Bluetooth sensor: (seconds since [date], bpm), one about every
  /// [pulseSampleSeconds]. Gaps where the sensor had no signal stay gaps. Empty without a sensor.
  List<(int, int)> pulse;

  /// The sensors [pulse] came from, each with the second it took over: its name (empty if it sent none)
  /// and the end of its Bluetooth address, enough to tell two of the same kind apart.
  List<({int at, String name, String id})> pulseSensors;

  /// The plan of each exercise just before this training's progression, by name, so editing or deleting
  /// the training can undo and redo it. Only on the newest training of a workout (an older one's plan has
  /// moved on since); null on trainings from before this was recorded. Stored, not exported.
  Map<String, PlanState>? planBefore;

  Session({
    String? id,
    required this.workoutId,
    required this.workoutName,
    DateTime? date,
    required this.exercises,
    this.lastActivity,
    this.finishedAt,
    this.bodyWeight,
    this.note,
    this.mood,
    List<String>? tags,
    this.restStartedAt,
    this.restSeconds,
    this.restPausedAt,
    this.planBefore,
    List<(int, int)>? pulse,
    List<({int at, String name, String id})>? pulseSensors,
  })  : id = id ?? newId(),
        tags = tags ?? [],
        pulse = pulse ?? [],
        pulseSensors = pulseSensors ?? [],
        date = date ?? DateTime.now();

  int get setsDone => exercises.fold(0, (n, e) => n + e.setsDone);

  Duration? get duration => finishedAt?.difference(date);

  /// Seconds of rest left at [now]; negative once it's over, null without a rest.
  int? restLeft(DateTime now) => restStartedAt == null
      ? null
      : (restSeconds ?? 0) - (restPausedAt ?? now).difference(restStartedAt!).inSeconds;

  /// When the planned rest ends, in seconds since the training started; null without a rest. The same
  /// at any moment while it runs (adding [restLeft] to a rounded elapsed time flickers by a second),
  /// and moving on with the clock while it's paused.
  int? restEndsAt(DateTime now) => restStartedAt == null
      ? null
      : restPausedAt == null
          ? restStartedAt!.difference(date).inSeconds + (restSeconds ?? 0)
          : now.difference(date).inSeconds + restLeft(now)!;

  /// Moves the training in time; set times move along, so their gaps stay.
  void shift(Duration d) {
    DateTime? by(DateTime? t) => t?.add(d);
    date = date.add(d);
    finishedAt = by(finishedAt);
    lastActivity = by(lastActivity);
    for (final e in exercises) {
      e.startedAt = by(e.startedAt);
      for (var i = 0; i < e.doneAt.length; i++) {
        e.doneAt[i] = by(e.doneAt[i]);
      }
    }
  }

  Session copy() => Session.fromJson(toJson());

  factory Session.start(Workout w) => Session(
        workoutId: w.id,
        workoutName: w.name,
        exercises: [for (final e in w.exercises) ExerciseLog.fromPlan(e)],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'workoutId': workoutId,
        'workoutName': workoutName,
        'date': date.toIso8601String(),
        if (lastActivity != null) 'lastActivity': lastActivity!.toIso8601String(),
        if (finishedAt != null) 'finishedAt': finishedAt!.toIso8601String(),
        if (bodyWeight != null) 'bodyWeight': bodyWeight,
        if (note != null) 'note': note,
        if (mood != null) 'mood': mood,
        if (tags.isNotEmpty) 'tags': tags,
        if (restStartedAt != null) 'restStartedAt': restStartedAt!.toIso8601String(),
        if (restSeconds != null) 'restSeconds': restSeconds,
        if (restPausedAt != null) 'restPausedAt': restPausedAt!.toIso8601String(),
        if (planBefore case final p?)
          'planBefore': {
            for (final MapEntry(:key, :value) in p.entries)
              key: {'weight': value.weight, 'setWeights': ?value.setWeights, 'fails': value.fails, 'auto': ?value.auto, 'learned': ?value.rests},
          },
        if (pulse.isNotEmpty) 'pulse': [for (final (t, bpm) in pulse) [t, bpm]],
        if (pulseSensors.isNotEmpty) 'pulseSensors': [for (final p in pulseSensors) {'at': p.at, 'name': p.name, 'id': p.id}],
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  /// Records [bpm] at [now] unless the last sample is younger than [pulseSampleSeconds].
  /// Returns whether it was recorded.
  bool recordPulse(int bpm, DateTime now) {
    final t = now.difference(date).inSeconds;
    if (t < 0 || (pulse.isNotEmpty && t - pulse.last.$1 < pulseSampleSeconds)) return false;
    pulse.add((t, bpm));
    return true;
  }

  /// Notes that the readings from [now] on come from the sensor [deviceId], unless they already do.
  void recordPulseSensor(String name, String deviceId, DateTime now) {
    final id = deviceId.length > 5 ? deviceId.substring(deviceId.length - 5) : deviceId;
    final t = now.difference(date).inSeconds;
    final last = pulseSensors.lastOrNull;
    if (t < 0 || (last != null && last.id == id && last.name == name)) return;
    pulseSensors.add((at: t, name: name, id: id));
  }

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'],
        workoutId: j['workoutId'],
        workoutName: j['workoutName'],
        date: DateTime.parse(j['date']),
        lastActivity: j['lastActivity'] == null ? null : DateTime.parse(j['lastActivity']),
        finishedAt: j['finishedAt'] == null ? null : DateTime.parse(j['finishedAt']),
        bodyWeight: (j['bodyWeight'] as num?)?.toDouble(),
        note: j['note'],
        mood: j['mood'],
        tags: j['tags'] == null ? null : List<String>.from(j['tags']),
        restStartedAt: j['restStartedAt'] == null ? null : DateTime.parse(j['restStartedAt']),
        restSeconds: j['restSeconds'],
        restPausedAt: j['restPausedAt'] == null ? null : DateTime.parse(j['restPausedAt']),
        planBefore: switch (j['planBefore']) {
          final Map<String, dynamic> p => {
              for (final MapEntry(:key, :value) in p.entries)
                key: (
                  weight: (value['weight'] as num).toDouble(),
                  setWeights: value['setWeights'] == null ? null : [for (final w in value['setWeights']) (w as num).toDouble()],
                  fails: value['fails'] as int? ?? 0,
                  auto: value['auto'],
                  rests: value['learned'],
                ),
            },
          _ => null,
        },
        pulse: [for (final p in j['pulse'] ?? const []) ((p[0] as num).toInt(), (p[1] as num).toInt())],
        pulseSensors: [
          for (final p in j['pulseSensors'] ?? const [])
            (at: (p['at'] as num).toInt(), name: p['name'] as String? ?? '', id: p['id'] as String? ?? ''),
        ],
        exercises: [for (final e in j['exercises']) ExerciseLog.fromJson(e)],
      );
}

/// Seconds between two stored heart-rate samples: fine enough for the peak after a set, small in the export.
const pulseSampleSeconds = 5;

/// Version of the stored JSON (and of the export) this app writes and reads.
const dataVersion = 1;

/// The one entry point for reading FerroLog JSON that didn't come from this install's own save: checks
/// it's ours and brings an older version up to [dataVersion], step by step as versions are added.
/// Throws a [FormatException] with a message for the user, before anything is changed.
Map<String, dynamic> migrate(Object? j) {
  if (j is! Map<String, dynamic> || j['app'] != 'ferrolog') {
    throw FormatException(tr.fileNotFerrolog);
  }
  final version = j['version'];
  if (version is! int || version < 1) throw FormatException(tr.fileNoVersion);
  if (version > dataVersion) {
    throw FormatException(tr.fileTooNew(version, dataVersion));
  }
  // Steps go here: if (j['version'] == 1) j = _v1to2(j); ...
  if (j['workouts'] is! List || j['sessions'] is! List) throw FormatException(tr.fileNoData);
  return j;
}

/// The plan entry [log] trains in [w]. Replacements and additions have no plan entry. An exercise
/// planned twice (only in older data) gets one result per entry, in the order of its planned logs.
Exercise? planEntryOf(Workout? w, List<ExerciseLog> logs, ExerciseLog log) {
  if (log.added || log.replaces != null) return null;
  final n = logs.takeWhile((l) => !identical(l, log)).where((l) => l.name == log.name && !l.added && l.replaces == null).length;
  return w?.exercises.where((e) => e.name == log.name).elementAtOrNull(n);
}

/// What a backup file holds, checked and ready to replace this device's data.
typedef RestorePreview = ({Map<String, dynamic> data, int workouts, int sessions, DateTime? first, DateTime? last});

/// All app data, persisted as one JSON blob. The same JSON is what gets exported for AI analysis.
// ponytail: whole-blob save on every change, move to a DB if history grows past a few MB.
class Store extends ChangeNotifier {
  static const _key = 'ferrolog';
  final SharedPreferences _prefs;
  List<Workout> workouts = [];
  List<Session> sessions = []; // newest first

  /// Muscle groups the user picked for an exercise, by name: {"primary": [...], "secondary": [...]}.
  /// Read through musclesOf in muscles.dart.
  Map<String, dynamic> muscles = {};

  /// The session currently being trained, persisted so it survives the app being killed.
  Session? active;

  Store._empty(this._prefs);

  Store(this._prefs) {
    final raw = _prefs.getString(_key);
    if (raw != null) {
      final j = jsonDecode(raw);
      _load(j['version'] == dataVersion ? j : migrate(j)); // an update may find data of an older version
    }
    final a = _prefs.getString('$_key.active');
    if (a != null) active = Session.fromJson(jsonDecode(a));
    // Killed right after the finished training was saved: it's in the history already.
    if (active case final s? when sessions.any((x) => x.id == s.id)) {
      active = null;
      _prefs.remove('$_key.active');
    }
  }

  Future<void> saveActive(Session? s) async {
    s?.lastActivity = DateTime.now();
    active = s;
    notifyListeners();
    s == null ? await _prefs.remove('$_key.active') : await _prefs.setString('$_key.active', jsonEncode(s.toJson()));
  }

  /// Save samples without marking them as user activity or touching the native pause timer.
  Future<void> recordActivePulse(Session s, int bpm, DateTime now) async {
    if (active != s || !s.recordPulse(bpm, now)) return;
    if (s.pulse.length % 6 == 0) {
      await _prefs.setString('$_key.active', jsonEncode(s.toJson()));
    }
  }

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  void _load(Map<String, dynamic> j) {
    workouts = [for (final w in j['workouts']) Workout.fromJson(w)];
    sessions = [for (final s in j['sessions']) Session.fromJson(s)];
    muscles = Map.of(j['muscles'] ?? const {});
  }

  /// Takes the data of a file from elsewhere (the GitHub copy): only plans, trainings and muscles, never
  /// the export-only blocks or the running training. [merge] keeps what's only here: trainings join by id
  /// (ours win, they're the same training), plans by id (the side with the newer training of that plan wins, its
  /// weights carry the progression; else theirs, see [planSides]), muscles by name (theirs win). Without [merge] the three are replaced.
  /// Nothing changes if the file is refused. [beforeSave] runs once the file is accepted, before the save
  /// triggers [onSaved]: sync takes the file as its own there, so the push after it isn't a conflict.
  Future<void> importJson(Object? json, {required bool merge, Future<void> Function()? beforeSave}) async {
    final j = migrate(json);
    final before = (workouts, sessions, muscles);
    final Store other;
    try {
      other = Store._empty(_prefs).._load(j);
    } catch (e) {
      throw FormatException(tr.fileBroken(e));
    }
    try {
      await beforeSave?.call();
      if (merge) {
        final ids = {for (final s in sessions) s.id};
        final ours = {for (final w in workouts) if (_oursIsNewer(w.id, other)) w.id: w};
        sessions = [...sessions, ...other.sessions.where((s) => !ids.contains(s.id))]..sort((a, b) => b.date.compareTo(a.date));
        final theirs = {for (final w in other.workouts) w.id};
        workouts = [for (final w in other.workouts) ours[w.id] ?? w, ...workouts.where((w) => !theirs.contains(w.id))];
        // Only the newest training of a workout keeps the plan before it.
        final newest = <String>{};
        for (final s in sessions) {
          if (!newest.add(s.workoutId)) s.planBefore = null;
        }
        alignShared();
        muscles = {...muscles, ...other.muscles};
      } else {
        workouts = other.workouts;
        sessions = other.sessions..sort((a, b) => b.date.compareTo(a.date)); // files needn't be in order
        muscles = other.muscles;
      }
      if (!await _prefs.setString(_key, jsonEncode(toJson()))) {
        throw StateError('Storage rejected the write');
      }
    } catch (e) {
      // SharedPreferences also caches rejected writes. Reload it from disk before reporting failure.
      try {
        await _prefs.reload();
      } catch (_) {
        // The in-memory training still has to be restored if the backend is unavailable.
      }
      workouts = before.$1;
      sessions = before.$2;
      muscles = before.$3;
      notifyListeners();
      throw FormatException(tr.restoreSaveFailed(e));
    }
    revision++;
    notifyListeners();
    onSaved?.call();
  }

  /// Whether the plan [id] was trained here after its last training in [other].
  bool _oursIsNewer(String id, Store other) {
    DateTime? last(Store st) => st.sessions
        .where((s) => s.workoutId == id)
        .fold<DateTime?>(null, (a, s) => a == null || s.date.isAfter(a) ? s.date : a);
    final (here, there) = (last(this), last(other));
    return here != null && (there == null || here.isAfter(there));
  }

  /// The plans that differ between here and [json] (a FerroLog file), by whose version a merge keeps, as names.
  ({List<String> here, List<String> there}) planSides(Map<String, dynamic> json) {
    final here = <String>[], there = <String>[];
    try {
      final other = Store._empty(_prefs).._load(json);
      for (final w in other.workouts) {
        final mine = workouts.where((x) => x.id == w.id).firstOrNull;
        if (mine == null || jsonEncode(mine.toJson()) == jsonEncode(w.toJson())) continue;
        _oursIsNewer(w.id, other) ? here.add(mine.name) : there.add(w.name);
      }
    } catch (_) {
      // Broken: importing it will say so.
    }
    return (here: here, there: there);
  }

  /// A backup file (the export) checked in full before anything is written: what restoring it brings.
  /// Throws a [FormatException] for anything that isn't a readable FerroLog file of a known version.
  RestorePreview stageRestore(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw FormatException(tr.fileNotFerrolog);
    }
    final j = migrate(json);
    final Store other;
    try {
      other = Store._empty(_prefs).._load(j);
      // Parsing checks the field types, not the matching lengths required by the UI.
      // Refuse the file before replacing data if a set could index a missing value.
      for (final w in other.workouts) {
        for (final e in w.exercises) {
          if (e.sets < 1 ||
              (e.cardio && e.sets != 1) ||
              (e.setWeights != null && e.setWeights!.length != e.sets) ||
              (e.setReps != null && e.setReps!.length != e.sets)) {
            throw FormatException(e.name);
          }
        }
      }
      for (final session in other.sessions) {
        for (final l in session.exercises) {
          if ((l.cardio && l.reps.length != 1) ||
              l.targets.length != l.reps.length ||
              l.weights.length != l.reps.length ||
              l.doneAt.length != l.reps.length) {
            throw FormatException(l.name);
          }
        }
      }
    } catch (e) {
      throw FormatException(tr.fileBroken(e));
    }
    final dates = [for (final s in other.sessions) s.date]..sort();
    return (
      data: j,
      workouts: other.workouts.length,
      sessions: other.sessions.length,
      first: dates.firstOrNull,
      last: dates.lastOrNull,
    );
  }

  /// Replaces plans, trainings and muscles with a staged backup; refused while a training runs.
  /// The backup has no `planBefore`, so its trainings can't rewind the plan when deleted later.
  Future<void> restoreBackup(RestorePreview p, {Future<void> Function()? beforeSave}) {
    if (active != null) throw FormatException(tr.restoreFileBusy);
    return importJson(p.data, merge: false, beforeSave: beforeSave);
  }

  /// True if this device has trainings and [json] (a FerroLog file) holds no training or plan that isn't
  /// here too, so overwriting it loses nothing. Unreadable counts as false.
  bool covers(String json) {
    try {
      final j = migrate(jsonDecode(json));
      bool all(String key, Iterable<String> mine) => {for (final x in j[key]) x['id']}.difference(mine.toSet()).isEmpty;
      return sessions.isNotEmpty && all('sessions', sessions.map((s) => s.id)) && all('workouts', workouts.map((w) => w.id));
    } catch (_) {
      return false;
    }
  }

  /// Saves [muscles] after a change.
  Future<void> saveMuscles() => _save();

  Map<String, dynamic> toJson() => {
        'app': 'ferrolog',
        'version': dataVersion,
        'exportedAt': DateTime.now().toIso8601String(),
        'units': 'kg',
        'format': 'workouts = plans; exercise.weight is the weight for the NEXT session (setWeights, if '
            'present, per set; all 0 = no weight) and rises by "increment" when all sets hit "reps" (setReps, if present, '
            'per set; with "maxReps" a rep range whose top every set must reach) and "up" is true (progressive overload); '
            'after "failsToDeload" missed sessions in a row it drops by "decrement" if "down" is true; a set done lighter than '
            'planned holds the weight (no increase, no miss), an exercise skipped entirely changes nothing, sets done on top of the planned ones don\'t count for it. "auto": true = auto mode '
            'instead of increment/up/down/failsToDeload. "loadStep" is the smallest available change in total weight '
            'in kg for both modes. A step set in the plan takes precedence. A step set only in the training applies '
            'to that result when the plan has no step. "loads" = the weights a machine with uneven steps has, in kg: every change goes to the next of them, loadStep and increment don\'t count. "barbell": true = loaded with a bar and plates, false = not (machine, dumbbells, cable), missing = by the name. Fixed changes must be whole multiples of an explicitly configured step. Auto checks '
            'whether recorded reps and the last set’s repetitions in reserve support the next available weight at the '
            'original rep goal (the bottom of a rep range). A missing reserve holds the current weight and rep goal, a reserve of zero too unless the reps done alone support the next weight with a rep to spare; '
            'with assistance only a reserve of zero holds. A weight raised by hand ends a rep bridge. '
            'If the step is too large, Auto can add one rep per set. With exactly one rep in reserve, each set heavier '
            'or with a higher target than the last must already have exceeded its target. The rep goal can rise '
            'up to three above the original goal (autoState.bridgeFrom); in a rep range its top rises instead (autoState.topFrom = the original top) and the '
            'next weight then may start $rangeSlackReps rep below the range. Holding times '
            'go up at once by a step of up to 2.5 %; a larger step needs proportionally more seconds over the original goal, '
            'so the goal grows by $timedBridgeSeconds s at a time up to half the original goal (also autoState.bridgeFrom). Two misses end a bridge, $autoFails in a row '
            'reduce the weight by about 10 percent in available steps. Tags '
            '${badDayTags.map((t) => '"$t"').join(', ')} excuse a miss (2 in a row at most), "$painTag" holds everything. '
            'After 14 days without the exercise a training starts 5 % lighter, 28 days 10 %, 56 days 20 % and the one after it 10 % '
            '(exercises[].backoff), without reducing the plan or changing the rep targets; a lighter training that missed its goal is '
            'repeated, and the ${autoFails}rd miss makes its weight the plan; exercises[].progression describes the outcome. '
            'exercises[].decision = what FerroLog decided for the next training when this one was finished (recorded '
            'then, not taken from today\'s plan, which may have been edited since): "before" and "after" = the plan '
            'right before and right after (sets, weight, setWeights/setReps per set if they differ, reps, maxReps, '
            'fails = misses in a row, bridgeFrom = auto mode rep bridge), "loadStep" = the step in kg it went by and '
            '"loadStepSource" where that came from (set = set for the exercise or training, plates = next load the plates can make on '
            'the barbell setup, learned = from the weights used so far, list = next of "loads", guess = default), "outcome" = the reason, '
            'the same values as progression but also in the fixed mode. "limit" means no progression increase was applied. '
            'In fixed mode an increase may be disabled or zero. In Auto, the next weight or an extra rep may not fit '
            'the recorded performance and reserve, or the exercise may have reached a load or assistance limit. Other outcomes '
            'include up, stepTooLarge, range, miss, deload, lighter, fewer, reserveNeeded, bridge, override and planEdited; absent for cardio, '
            'exercises skipped entirely or outside the plan, and older trainings. '
            'sessions = completed trainings, '
            'newest first; exercises[].reps holds reps done per set, null = set skipped (targets = target per set when '
            'they differ); "failRestSeconds" = rest after a missed set; exercises[].replaces = the planned exercise this '
            'one was swapped in for during the training, exercises[].added = added on top of the plan (both change '
            'nothing in the plan); fewer completed sets than planned, including skipped sets, hold the weight '
            '(no increase, no miss). finishedAt = end of the training; bodyWeight (kg), note, mood (1 bad, 2 okay, 3 good) and tags (circumstances like "Schlecht geschlafen", "Alkohol") as entered after it; exercises[].weights '
            'the weight per set, exercises[].weight the heaviest of them. type "cardio": one set whose reps are '
            'minutes (targetReps = planned minutes, 0 when the goal is targetKm), km/targetKm = distance in km, no weight. '
            'type "timed" (held or carried, e.g. plank, farmer\'s walk): reps and targets are seconds, weight optional. '
            'exercises[].doneAt = when each set was logged (null = not done or not recorded); date = start of the training. '
            'pulse = heart rate from a Bluetooth sensor while training, [seconds since date, bpm] about every '
            '$pulseSampleSeconds s, gaps = no signal; absent without a sensor. '
            'pulseUnsure = stretches of pulse [first second, last second] that look like a measuring error (a sudden '
            'fall no heart makes), leave them out. pulseSensors = the sensors it came from: "at" = second it took over, '
            '"name", "id" = end of its Bluetooth address. '
            'exercises[].weightOverride = a weight was changed in the training for today only: the plan was held '
            '(outcome "override", no step, misses, fails and rep bridges unchanged). exercises[].planWeights = the plan\'s set '
            'weights as the user changed them on purpose in the training, applied to this workout only when it was finished '
            '(outcome "planEdited", no step on top). '
            'workouts[].exercises[].shareWeight = true: its weight and misses in a row move together with the same exercise in '
            'the other workouts that have it too (same sets and reps: also the auto mode\'s goal); such a "planEdited" weight holds there too. '
            'workouts[].exercises[].cue = a short cue the user wrote for the exercise in that workout, shown while '
            'training (setup or technique reminder; up to $cueMaxLength characters, absent without one). '
            'exercises[].rir = reps in reserve after the last set as the user answered (0 = at the limit, 4 = four or more; '
            'only asked if switched on, missing = not answered). '
            'muscles = muscle groups the user set for an exercise (primary; secondary count half); other exercises '
            'use a built-in list.',
        'workouts': workouts.map((w) => w.toJson()).toList(),
        'sessions': sessions.map((s) => s.toJson()).toList(),
        if (muscles.isNotEmpty) 'muscles': muscles,
      };

  /// Added to the export only (not to what's stored): statistics and the like, computed fresh each time.
  /// A failure there must not stop the export or sync of the data itself.
  Map<String, dynamic> Function()? exportExtras;

  /// The extras come right after the header, before the raw data: an AI reads the instructions in them
  /// first instead of finding them after hundreds of sessions.
  String exportJson() {
    final data = toJson();
    for (final (i, s) in (data['sessions'] as List).indexed) {
      s.remove('planBefore'); // undo state of the app, not training data
      final unsure = unsurePulseRanges(sessions[i].pulse);
      if (unsure.isNotEmpty) s['pulseUnsure'] = [for (final (from, to) in unsure) [from, to]];
    }
    final j = {for (final k in const ['app', 'version', 'exportedAt', 'units']) k: data.remove(k)};
    if (exportExtras case final extras?) {
      try {
        j.addAll(extras());
      } catch (e) {
        j['derivedError'] = '$e';
      }
    }
    return const JsonEncoder.withIndent('  ').convert({...j, ...data});
  }

  /// Called after every saved change (used for GitHub sync, which then builds the export).
  void Function()? onSaved;

  /// Counts saves of plans and trainings (not of the running training): views built from the history
  /// rebuild only when it changed, never on a timer tick or a pulse sample.
  int revision = 0;

  /// Whether the storage took it.
  Future<bool> _save() async {
    revision++;
    notifyListeners();
    final saved = await _prefs.setString(_key, jsonEncode(toJson()));
    onSaved?.call();
    return saved;
  }

  /// A change made during a training that holds for the exercise everywhere: [change] runs on [name] in
  /// every workout.
  Future<void> updateExercise(String name, void Function(Exercise) change) {
    for (final w in workouts) {
      for (final e in w.exercises) {
        if (e.name == name) change(e);
      }
    }
    return _save();
  }

  /// A shared exercise ([Exercise.shared]) hands its weight on to the other workouts. Switched on in a stored workout,
  /// the exercise is shared in all of them ([enlists]); switched off, only this workout leaves.
  Future<void> saveWorkout(Workout w) {
    final i = workouts.indexWhere((x) => x.id == w.id);
    final old = i < 0 ? null : workouts[i];
    i < 0 ? workouts.add(w) : workouts[i] = w;
    for (final e in w.exercises) {
      final before = old?.exercises.where((x) => x.name == e.name).firstOrNull;
      if (e.shared && _enlists(old, e.name)) {
        for (final (_, x) in _sameElsewhere(w, e)) {
          x.shared = true;
        }
      } else if (!e.shared && (before?.shared ?? false)) {
        declineSharing(e.name); // on purpose: don't offer it again
      }
      _handOn(w, e);
    }
    return _save();
  }

  /// Whether switching sharing on for [name] in [w] shares it in the other workouts too: not for a workout that's new
  /// (a template joins those that share already) nor where it was on before.
  bool enlists(Workout w, String name) => _enlists(workouts.where((x) => x.id == w.id).firstOrNull, name);

  static bool _enlists(Workout? stored, String name) =>
      stored != null && !stored.exercises.any((x) => x.name == name && x.shared);

  /// The same exercise as [e] of [w] in the other workouts.
  Iterable<(Workout, Exercise)> _sameElsewhere(Workout w, Exercise e) sync* {
    if (e.cardio) return;
    for (final x in workouts) {
      if (x.id == w.id) continue;
      for (final o in x.exercises) {
        if (o.name == e.name && !o.cardio && o.timed == e.timed) yield (x, o);
      }
    }
  }

  /// The exercises [e] of [w] shares its weight and misses with, by workout.
  List<(Workout, Exercise)> sharersOf(Workout w, Exercise e) =>
      e.shared ? [for (final x in _sameElsewhere(w, e)) if (x.$2.shared) x] : const [];

  /// Gives the weight and misses of [e] in [w] to the exercises it shares them with. [alike]: those that had the same
  /// scheme before [e] changed; left out, as they are now.
  void _handOn(Workout w, Exercise e, {Set<Exercise>? alike}) {
    for (final (_, x) in sharersOf(w, e)) {
      x.takeLoad(e, goal: alike?.contains(x) ?? x.sameScheme(e));
    }
  }

  Set<Exercise> _alike(Workout w, Exercise e) => {for (final (_, x) in sharersOf(w, e)) if (x.sameScheme(e)) x};

  /// The plan entry of [name] where it was trained last, else the first; [only]: which entries count.
  (Workout, Exercise)? newestPlanOf(String name, {bool Function(Exercise e)? only}) {
    final all = [
      for (final w in workouts)
        for (final e in w.exercises)
          if (e.name == name && !e.cardio && (only == null || only(e))) (w, e),
    ];
    for (final s in sessions) {
      if (!s.exercises.any((l) => l.name == name && l.setsDone > 0)) continue;
      if (all.where((x) => x.$1.id == s.workoutId).firstOrNull case final found?) return found;
    }
    return all.firstOrNull;
  }

  /// Where shared weights drifted apart (a merge, a rename), the one trained last counts. Doesn't save.
  void alignShared({Set<String> except = const {}}) {
    final names = {for (final w in workouts) for (final e in w.exercises) if (e.shared) e.name}.difference(except);
    for (final name in names) {
      if (newestPlanOf(name, only: (e) => e.shared) case (final w, final e)) _handOn(w, e);
    }
  }

  static const _shareDeclined = 'share.declined';

  /// An exercise planned alike in several workouts that don't share its weight yet, to ask about once each.
  ({String name, List<Workout> workouts, double weight})? get shareOffer {
    final declined = _prefs.getStringList(_shareDeclined) ?? const [];
    for (final w in workouts) {
      for (final e in w.exercises) {
        if (e.cardio || e.noWeight || declined.contains(e.name)) continue;
        final alike = [for (final (x, o) in _sameElsewhere(w, e)) if (o.sameScheme(e) && !(o.shared && e.shared)) x];
        if (alike.isEmpty) continue;
        final all = [w, ...alike];
        final newest = newestPlanOf(e.name, only: (o) => all.any((x) => x.exercises.contains(o)))!.$2;
        return (name: e.name, workouts: all, weight: newest.weight);
      }
    }
    return null;
  }

  /// Shares the weight of [name] in [among], starting from where it was trained last.
  Future<void> shareWeight(String name, List<Workout> among) {
    final entries = [for (final w in among) for (final e in w.exercises) if (e.name == name && !e.cardio) e];
    for (final e in entries) {
      e.shared = true;
    }
    if (newestPlanOf(name, only: entries.contains) case (final w, final e)) _handOn(w, e);
    return _save();
  }

  Future<void> declineSharing(String name) async {
    final declined = _prefs.getStringList(_shareDeclined) ?? const [];
    if (!declined.contains(name)) await _prefs.setStringList(_shareDeclined, [...declined, name]);
    notifyListeners();
  }

  /// Replaces all plans at once (a plan from the AI, or undoing one); the trainings stay.
  Future<void> replacePlans(List<Workout> plans, {required Map<String, dynamic> muscles}) {
    final before = {for (final w in workouts) w.id: w};
    workouts = plans;
    this.muscles = muscles;
    // A weight the new plan changes holds in every workout that shares it, also when it names only one.
    final changed = [
      for (final w in plans)
        for (final e in w.exercises)
          if (before[w.id]?.exercises.where((x) => x.name == e.name).firstOrNull case final old?
              when e.shared && !listEquals(old.weights, e.weights))
            (w, e),
    ];
    alignShared(except: {for (final (_, e) in changed) e.name});
    for (final (w, e) in changed) {
      _handOn(w, e);
    }
    return _save();
  }

  Future<void> deleteWorkout(Workout w) {
    workouts.removeWhere((x) => x.id == w.id);
    return _save();
  }

  /// No activity for this long and the training counts as over.
  static const idleLimit = Duration(minutes: 30);

  /// Ends the running training if nothing happened for [idleLimit], dated at its last activity, so
  /// a forgotten "Beenden" doesn't stretch it over hours. Trainings without a logged set stay open.
  /// Can be switched off in the settings.
  Future<bool> autoFinish([DateTime? now]) async {
    if (!(_prefs.getBool('session.autoFinish') ?? true)) return false;
    final s = active;
    final last = s?.lastActivity ?? s?.date;
    if (s == null || last == null || s.setsDone == 0) return false;
    if ((now ?? DateTime.now()).difference(last) < idleLimit) return false;
    await finishSession(s, at: last);
    return true;
  }

  /// Stores the session and adjusts next time's weights: every exercise where all sets hit the
  /// target gets `increment` added; after `failsToDeload` misses in a row it drops by `decrement`.
  /// Exercises skipped entirely stay as they are. The plan before is kept on the session, see [Session.planBefore].
  Future<void> finishSession(Session s, {DateTime? at}) async {
    s.finishedAt = at ?? DateTime.now();
    s.restStartedAt = s.restPausedAt = s.restSeconds = null; // only for the running training
    s.pulseRest = null;
    final w = _workoutOf(s);
    if (w != null) {
      lastSessionOf(w)?.planBefore = null;
      s.planBefore = {
        for (final e in w.exercises)
          if (s.exercises.any((log) => log.name == e.name))
            e.name: (
              weight: e.weight,
              setWeights: e.setWeights == null ? null : List.of(e.setWeights!),
              fails: e.fails,
              auto: e.auto ? {'reps': e.reps, 'setReps': ?e.setReps, 'maxReps': e.maxReps, 'state': ?e.state?.toJson()} : null,
              rests: {
                'setRests': {for (final MapEntry(:key, :value) in e.setRests.entries) '$key': value},
                'declined': ?e.restDeclined?.toIso8601String(),
              },
            ),
      };
      // A shared exercise moves with this training now: an older one of another workout can't take it back anymore.
      for (final e in w.exercises) {
        if (!s.exercises.any((l) => l.name == e.name && l.setsDone > 0)) continue;
        for (final (x, _) in sharersOf(w, e)) {
          lastSessionOf(x)?.planBefore?.remove(e.name);
        }
      }
      _progress(w, s);
    }
    sessions.insert(0, s);
    active = null;
    // The running training goes only once the history holds it, so being killed in between loses nothing.
    if (await _save() && active == null) await _prefs.remove('$_key.active');
  }

  Workout? _workoutOf(Session s) => workouts.where((x) => x.id == s.workoutId).firstOrNull;

  /// [only]: these exercises, the others keep their plan and decision.
  void _progress(Workout w, Session s, {Set<String>? only}) {
    for (final log in s.exercises) {
      final e = planEntryOf(w, s.exercises, log);
      if (only != null && e != null && !only.contains(e.name)) continue;
      log.progression = null;
      log.decision = null;
      // Skipped entirely (no time, no bar): not a miss, the plan stays.
      if (e == null || log.setsDone == 0) continue;
      final alike = _alike(w, e);
      final d = decideExercise(e, log, progressionInputs(s, e, log));
      _handOn(w, e, alike: alike);
      log.progression = e.auto ? d?.outcome : null;
      log.decision = d;
    }
  }

  /// What the progression of [e] goes by in [s], resolved as finishing does: a bad day and pain from the tags, the
  /// load step from the weights lifted in [log] and where it comes from ([loadStepOf]).
  ProgressionInputs progressionInputs(Session s, Exercise e, ExerciseLog log) {
    final (step, source) = loadStepOf(e, from: log.weights.take(e.sets));
    return (badDay: isBadDay(s), pain: s.tags.contains(painTag), step: step, source: source, bar: _barOf(e, source));
  }

  /// What finishing [s] would make of [log]'s plan entry right now, worked out on deep copies by the same
  /// calculation finishing runs ([decideExercise]) with the same inputs ([progressionInputs]). Nothing here changes:
  /// no plan, no misses, no auto memory, no rest test, no save, no sync. [reps] and [rir] replace the log's for a
  /// scenario ([rir] only with [setRir]); [plan] stands in for the plan entry (equipment previews). Null for an
  /// exercise outside the plan and for cardio.
  ProgressionPreview? previewProgression(Session s, ExerciseLog log,
      {List<int?>? reps, int? rir, bool setRir = false, Exercise? plan, bool keepSessionStep = true}) {
    final entry = planEntryOf(_workoutOf(s), s.exercises, log);
    if (entry == null || entry.cardio || log.cardio) return null;
    final next = (plan ?? entry).copy();
    final j = log.toJson();
    if (!keepSessionStep) j.remove('loadStep');
    final scenario = ExerciseLog.fromJson(j);
    if (reps != null) scenario.reps.setAll(0, reps.take(scenario.reps.length));
    if (setRir) scenario.rir = rir;
    if (scenario.setsDone == 0) return null;
    final decision = decideExercise(next, scenario, progressionInputs(s, next, scenario));
    if (decision == null) return null;
    return (plan: entry, next: next, decision: decision, log: scenario);
  }

  /// The smallest step [e]'s weight can change by, in kg, and where it comes from: to the next of a
  /// machine's weights ([Exercise.loads]); as set for the exercise ([Exercise.loadStep]); for a barbell lift the next load its picked plates can make ([platesStep]) above the
  /// weights [from] (default: the plan's); else learned from the weights used ([_learnedStep]); else a start value by
  /// kind: dumbbells 2 kg, machines and cables 2,5 kg (5 lb each), which is also the general default.
  (double, LoadSource) loadStepOf(Exercise e, {Iterable<double>? from}) {
    final lb = unit.value == WeightUnit.lb;
    if (e.loads.isNotEmpty) {
      final now = (from ?? e.weights).fold<double>(-double.infinity, max);
      final next = nextLoad(now, e.loads, 1);
      final step = next != null ? next - now : now - (nextLoad(now, e.loads, -1) ?? now); // after the last: the gap below
      if (validLoadStep(step) case final step?) return (step, LoadSource.list);
    }
    if (validLoadStep(e.loadStep) case final step?) return (step, LoadSource.set);
    if (e.usesPlates) {
      if (platesStep(e.barbellSetups[unit.value], from ?? e.weights) case final step?) return (step, LoadSource.plates);
    }
    final dumbbell = const ['kurzhantel', 'dumbbell'].any(searchKey(e.name).contains);
    final guess = lb ? 5.0 : dumbbell ? 2.0 : 2.5;
    return switch (_learnedStep(e, guess)) {
      final step? => (toKg(step), LoadSource.learned),
      null => (toKg(guess), LoadSource.guess),
    };
  }

  /// The plates a step comes from, for loads other than one step up.
  BarbellSetup? _barOf(Exercise e, LoadSource source) =>
      source == LoadSource.plates ? e.barbellSetups[unit.value] : null;

  /// The coarsest usual step (shown unit) all weights used of [e] fit, once there are 3 different ones; help counts
  /// like weight, for an exercise done with help. One odd weight from a single training (61 between 60 and 62.5) doesn't
  /// count when it makes the step more than twice as fine as all the others say; then never coarser than [guess].
  double? _learnedStep(Exercise e, double guess) {
    final help = e.weight < 0;
    Set<double> loads(Iterable<double> weights) =>
        {for (final w in weights) if (help ? w < 0 : w > 0) shown(w.abs())};
    final planned = loads(e.weights);
    final trainings = <double, int>{};
    for (final (_, l) in historyOf(e.name)) {
      for (final w in loads(l.weights)) {
        trainings[w] = (trainings[w] ?? 0) + 1;
      }
    }
    final used = {...planned, ...trainings.keys};
    if (used.length < 3) return null;
    bool fits(double w, double g) => ((w / g) - (w / g).round()).abs() < 1e-3;
    double? stepOf(Set<double> weights) =>
        (unit.value == WeightUnit.lb ? const [10.0, 5.0, 2.5, 1.0] : const [5.0, 2.5, 2.0, 1.25, 1.0, .5])
            .where((g) => weights.every((w) => fits(w, g)))
            .firstOrNull;
    final all = stepOf(used);
    final usual = {for (final w in used) if (planned.contains(w) || trainings[w]! > 1) w};
    if (usual.length >= 2 && usual.length == used.length - 1) {
      if (stepOf(usual) case final step? when all == null || step > 2 * all + 1e-6) return min(step, guess);
    }
    return all;
  }

  /// Percent an auto exercise starts lighter after a break: 5 from 14 days without it, 10 from 4 weeks,
  /// 20 from 8 weeks, then once more 10. A lighter training that missed its goal is repeated as light. Null when
  /// trained lately, never trained, or not in auto mode.
  int? comebackOf(Exercise e, [DateTime? now]) {
    if (!e.auto || e.cardio || e.weight <= 0) return null;
    final last = sessions.where((s) => s.exercises.any((l) => l.name == e.name && l.setsDone > 0)).firstOrNull;
    if (last == null) return null;
    final days = (now ?? DateTime.now()).difference(last.date).inDays;
    final pause = days >= 56 ? 20 : days >= 28 ? 10 : days >= 14 ? 5 : 0;
    final log = last.exercises.firstWhere((l) => l.name == e.name && l.setsDone > 0);
    final next = switch (log.backoff) {
      final pct? when log.topLoad < e.weight - 1e-6 => !log.succeeded ? pct : pct >= 20 ? 10 : 0,
      _ => 0,
    };
    final pct = max(pause, next);
    return pct == 0 ? null : pct;
  }

  /// [e]'s planned weights [pct] percent lighter, down to what can be loaded.
  List<double> comebackWeights(Exercise e, int pct) {
    final (grid, source) = loadStepOf(e);
    return [
      for (final w in e.weights) w <= 0 ? w : deloadTo(w, grid, share: 1 - pct / 100, bar: _barOf(e, source), loads: e.loads),
    ];
  }

  /// A fresh training of [w]; auto exercises back after a break start lighter ([comebackOf]). Not saved.
  Session startSession(Workout w, [DateTime? now]) {
    final s = Session.start(w);
    for (final (i, e) in w.exercises.indexed) {
      if (comebackOf(e, now) case final pct?) {
        final log = s.exercises[i] = ExerciseLog.fromPlan(e, backoff: pct);
        log.weights.setAll(0, comebackWeights(e, pct));
        continue; // a comeback is no training to test a rest on
      }
      if (pendingTrial(sessions, e) case final t?) {
        s.exercises[i]
          ..trialSet = t.set
          ..trialSeconds = t.seconds;
      }
    }
    return s;
  }

  /// True if editing or deleting [s] moves the plan: it's the newest training of its workout and knows
  /// the plan before it.
  bool movesPlan(Session s) => switch (_workoutOf(s)) {
        final w? => (s.planBefore?.isNotEmpty ?? false) && lastSessionOf(w)?.id == s.id,
        null => false,
      };

  /// Puts the plan back to before [s] (see [movesPlan]). An exercise whose per-set weights were changed
  /// in the plan since (another count, or uniform now) stays as it is. With [rests], a rest smart rests
  /// changed after [s] goes back too. Doesn't save.
  void revertProgression(Session s, {bool rests = true}) {
    final w = _workoutOf(s);
    if (w == null || !movesPlan(s)) return;
    if (rests) {
      for (final e in w.exercises) {
        if (_restsBefore(s, e) case final before?) _putRestsBack(e, before);
      }
    }
    for (final MapEntry(key: name, value: before) in s.planBefore!.entries) {
      final e = w.exercises.where((x) => x.name == name).firstOrNull;
      // A plan changed on purpose in the training may have changed its shape; that change goes back too.
      final staged = s.exercises.any((l) => l.name == name && l.planWeights != null);
      if (e == null || (!staged && before.setWeights?.length != e.setWeights?.length)) continue;
      final alike = _alike(w, e);
      e
        ..weight = before.weight
        ..setWeights = before.setWeights == null ? null : List.of(before.setWeights!)
        ..fails = before.fails;
      // The auto mode's reps and memory, unless the mode or the sets were changed in the plan since.
      if (before.auto case final a? when e.auto && (a['setReps'] as List?)?.length == e.setReps?.length) {
        e
          ..reps = a['reps']
          ..setReps = a['setReps'] == null ? null : List<int>.from(a['setReps'])
          ..state = a['state'] == null ? null : AutoState.fromJson(a['state']);
        // Older snapshots don't have it. A range switched on or off in the plan since stays.
        if (a['maxReps'] case final int top when e.maxReps != null) e.maxReps = top;
      }
      _handOn(w, e, alike: alike);
    }
  }

  /// The plan as if [s] had been finished as it is now: back to before it, then its progression again.
  /// A rest smart rests changed after it is worked out again too, unless that change was undone.
  /// Doesn't save.
  void reapplyProgression(Session s) {
    if (!movesPlan(s)) return;
    revertProgression(s, rests: false);
    final w = _workoutOf(s)!;
    _progress(w, s, only: s.planBefore!.keys.toSet()); // a shared one trained elsewhere since isn't this training's
    for (final e in w.exercises) {
      final before = _restsBefore(s, e);
      if (before == null || mapEquals(before.setRests, e.setRests)) continue;
      _putRestsBack(e, before);
      autoRestStep(sessions, e, s.date);
    }
  }

  /// The rests of [e] before [s], if [s] is where smart rests last changed one (null otherwise, or unknown).
  ({Map<int, int> setRests, DateTime? declined})? _restsBefore(Session s, Exercise e) {
    final r = s.planBefore?[e.name]?.rests;
    if (r == null) return null;
    final declined = r['declined'] == null ? null : DateTime.parse(r['declined']);
    if (e.restDeclined == declined) return null; // nothing changed after it
    return (
      setRests: {for (final MapEntry(:key, :value) in ((r['setRests'] as Map?) ?? const {}).entries) int.parse(key): value as int},
      declined: declined,
    );
  }

  void _putRestsBack(Exercise e, ({Map<int, int> setRests, DateTime? declined}) before) => e
    ..setRests = Map.of(before.setRests)
    ..restDeclined = before.declined
    ..restTrial = null;

  /// Saves changes made in place to a stored session (body weight, note). With [replan] (a tag that counts changed,
  /// see [circumstancesOf]) the auto mode looks at the training again: a bad day doesn't count a miss. An exercise
  /// whose plan was changed by hand since stays as it is ([planAsLeftBy]).
  Future<void> updateSession(Session s, {bool replan = false}) {
    final w = _workoutOf(s);
    if (replan && w != null && w.exercises.any((e) => e.auto)) {
      _redo(s, [for (final e in w.exercises) if (planAsLeftBy(s, only: e.name)) e.name]);
    }
    return _save();
  }

  /// Redoes the progression of [names] alone from the plan before [s], worked out on copies as [previewReplan] does:
  /// only their plan entries and decisions are taken over. [s] may be an edited copy of the stored training.
  void _redo(Session s, List<String> names) {
    if (names.isEmpty) return;
    final scratch = Store._empty(_prefs)
      ..workouts = [for (final w in workouts) w.copy()]
      ..sessions = [for (final x in sessions) x.id == s.id ? s.copy() : x]
      ..muscles = muscles;
    final copy = scratch.sessions.firstWhere((x) => x.id == s.id);
    scratch.reapplyProgression(copy);
    final w = _workoutOf(s)!;
    for (final name in names) {
      final log = s.exercises.firstWhere((l) => l.name == name);
      final redone = copy.exercises.firstWhere((l) => l.name == name);
      final planned = planEntryOf(w, s.exercises, log);
      final next = planEntryOf(scratch._workoutOf(copy), copy.exercises, redone);
      if (planned != null && next != null) {
        final alike = _alike(w, planned);
        w.exercises[w.exercises.indexOf(planned)] = next;
        _handOn(w, next, alike: alike);
      }
      log
        ..decision = redone.decision
        ..progression = redone.progression;
    }
  }

  /// Takes an edited copy of a stored training (same id): the history re-sorted by date and, for the
  /// newest training of its workout, the plan recomputed. A training moved behind another of its workout
  /// leaves the plan as it is and no longer moves it. Without [replan] only the history changes.
  Future<void> replaceSession(Session edited, {bool replan = true}) {
    final i = sessions.indexWhere((x) => x.id == edited.id);
    if (i < 0) return Future.value();
    final moves = movesPlan(sessions[i]);
    sessions[i] = edited;
    sessions.sort((a, b) => b.date.compareTo(a.date));
    if (moves && movesPlan(edited)) {
      if (replan) reapplyProgression(edited);
    } else {
      // Only the newest training of a workout keeps the plan before it.
      for (final s in sessions.where((x) => x.workoutId == edited.workoutId).skip(moves ? 0 : 1)) {
        s.planBefore = null;
      }
    }
    return _save();
  }

  /// Whether redoing [s]'s progression can be trusted: it's the newest training of its workout, knows the plan
  /// before it ([movesPlan]), and the plan is still exactly what finishing it left (every recorded decision's
  /// "after", or [only] that exercise's), so no change by hand since would be undone.
  bool planAsLeftBy(Session s, {String? only}) {
    final w = _workoutOf(s);
    if (w == null || !movesPlan(s)) return false;
    if (only != null) {
      // The old snapshot is keyed by name, not by exercise slot, so a duplicate
      // (or a missing recorded target) can only be corrected in history.
      final logs = s.exercises.where((l) => l.name == only).toList();
      if (logs.length != 1 ||
          logs.single.decision == null ||
          !s.planBefore!.containsKey(only) ||
          w.exercises.where((e) => e.name == only).length != 1) {
        return false;
      }
    }
    for (final log in s.exercises) {
      final d = log.decision;
      if (d == null || (only != null && log.name != only)) continue;
      final e = planEntryOf(w, s.exercises, log);
      if (e == null || jsonEncode(planTargetToJson(planTargetOf(e))) != jsonEncode(planTargetToJson(d.after))) return false;
    }
    return true;
  }

  /// What redoing the progression of [edited] (an edited copy of a stored training) would make of [name]'s plan
  /// and why, worked out on copies: nothing here changes. Null when it isn't in the plan.
  ({PlanTarget target, Progression? outcome})? previewReplan(Session edited, String name) {
    final scratch = Store._empty(_prefs)
      ..workouts = [for (final w in workouts) w.copy()]
      ..sessions = [for (final x in sessions) x.id == edited.id ? edited.copy() : x]
      ..muscles = muscles;
    final copy = scratch.sessions.firstWhere((x) => x.id == edited.id);
    scratch.reapplyProgression(copy);
    final log = copy.exercises.where((l) => l.name == name).firstOrNull;
    final e = log == null ? null : planEntryOf(scratch._workoutOf(copy), copy.exercises, log);
    if (log == null || e == null) return null;
    return (target: planTargetOf(e), outcome: log.decision?.outcome);
  }

  /// Saves [edited] (an edited copy of a stored training) and redoes the progression of [name] alone, once, from
  /// the plan before the training: worked out as [previewReplan] does, then only that exercise's plan entry and
  /// its decision are taken over. Every other exercise keeps its plan and its recorded decision. Falls back to
  /// the history only when that can't be trusted ([planAsLeftBy]).
  Future<void> replanExercise(Session edited, String name) {
    final i = sessions.indexWhere((x) => x.id == edited.id);
    if (i < 0) return Future.value();
    final stored = sessions[i];
    if (!planAsLeftBy(stored, only: name)) return replaceSession(edited, replan: false);
    _redo(edited, [name]);
    sessions[i] = edited;
    return _save();
  }

  /// Removes a training; the newest of its workout takes its progression back with it.
  Future<void> deleteSession(Session s) {
    revertProgression(s);
    sessions.removeWhere((x) => x.id == s.id);
    return _save();
  }

  /// Names that can't merge into each other: both in one workout, which would then hold one twice.
  bool shareAWorkout(String a, String b) =>
      workouts.any((w) => w.exercises.any((e) => e.name == a) && w.exercises.any((e) => e.name == b));

  /// Renames an exercise everywhere in one save: plans, trainings (also where it was swapped out), the
  /// running training, its muscles and the findings put off for it. If [to] has a history already, the two
  /// become one, ordered by date as before; that's how a split history is repaired.
  Future<void> renameExercise(String from, String to) async {
    if (from == to) return;
    if (shareAWorkout(from, to)) throw StateError('„$from“ und „$to“ stehen im selben Workout.');
    for (final w in workouts) {
      for (final e in w.exercises) {
        if (e.name == from) e.name = to;
      }
    }
    void renameIn(Session s) {
      for (var i = 0; i < s.exercises.length; i++) {
        final log = s.exercises[i];
        if (log.name != from && log.replaces != from) continue;
        // The name is final: rebuilt through JSON. Swapped in for itself is no swap.
        final j = log.toJson();
        if (log.name == from) j['name'] = to;
        if (log.replaces == from) j['replaces'] = to;
        if (j['replaces'] == j['name']) j.remove('replaces');
        s.exercises[i] = ExerciseLog.fromJson(j);
      }
      if (s.planBefore?.remove(from) case final before?) s.planBefore![to] = before;
    }

    sessions.forEach(renameIn);
    alignShared();
    if (active case final a?) {
      renameIn(a);
      await saveActive(a);
    }
    final fromKey = searchKey(from), toKey = searchKey(to);
    final own = muscles.keys.where((k) => searchKey(k) == fromKey).toList();
    for (final k in own) {
      final m = muscles.remove(k);
      if (!muscles.keys.any((x) => searchKey(x) == toKey)) muscles[to] = m;
    }
    // Finding ids are "kind:exercise[:date]", see findings.dart; stored by training_card.dart.
    if (_prefs.getString('tasks.snoozed') case final raw?) {
      final snoozed = jsonDecode(raw) as Map<String, dynamic>;
      await _prefs.setString('tasks.snoozed', jsonEncode({
        for (final MapEntry(:key, :value) in snoozed.entries)
          switch (key.split(':')) {
            [final kind, final name, ...final rest] when name == from => [kind, to, ...rest].join(':'),
            _ => key,
          }: value,
      }));
    }
    await _save();
  }

  Session? lastSessionOf(Workout w) => sessions.where((s) => s.workoutId == w.id).firstOrNull;

  /// Every logged set of an exercise, oldest first: (date, log).
  ExerciseHistory historyOf(String exercise) => [
        for (final s in sessions.reversed)
          for (final e in s.exercises)
            if (e.name == exercise && e.setsDone > 0) (s.date, e),
      ];

  /// Histories by exercise when several are needed at once. Each list has the same order as [historyOf].
  /// [excludeSession]: leave out the training with this id (the one being looked at).
  Map<String, ExerciseHistory> exerciseHistories({String? excludeSession}) {
    final histories = <String, ExerciseHistory>{};
    for (final s in sessions.reversed) {
      if (s.id == excludeSession) continue;
      for (final e in s.exercises) {
        if (e.setsDone > 0) (histories[e.name] ??= []).add((s.date, e));
      }
    }
    return histories;
  }

  (Trend, double)? exerciseTrend(List<(DateTime, ExerciseLog)> history, DateTime now) {
    return trendOf(history, now,
        bodyWeightOf: (log) => sessions.where((s) => s.exercises.contains(log)).firstOrNull?.bodyWeight);
  }

  List<String> get loggedExercises => {for (final s in sessions) for (final e in s.exercises) e.name}.toList()..sort();
}

typedef ExerciseHistory = List<(DateTime, ExerciseLog)>;

/// Catalogue for the "add exercise" helper: name -> defaults (sets, reps, weight kg, increment kg, rest s).
/// Rests kept short on purpose: 1:30 for heavy compound lifts, 1 min for everything else.
/// Bodyweight exercises start at 0 kg extra; for [timedExercises] the reps are seconds.
const exerciseCatalogue = <String, (int, int, double, double, int)>{
  'Kniebeuge': (3, 5, 60.0, 2.5, 90),
  'Kreuzheben': (1, 5, 80.0, 5.0, 90),
  'Rumänisches Kreuzheben': (3, 8, 50.0, 2.5, 90),
  'Bankdrücken': (3, 5, 50.0, 2.5, 90),
  'Schrägbankdrücken': (3, 8, 40.0, 2.5, 90),
  'Kurzhantel-Bankdrücken': (3, 10, 20.0, 2.0, 60),
  'Schulterdrücken': (3, 5, 30.0, 1.25, 90),
  'Kurzhantel-Schulterdrücken': (3, 10, 14.0, 2.0, 60),
  'Langhantelrudern': (3, 8, 40.0, 2.5, 60),
  'Kurzhantelrudern': (3, 10, 20.0, 2.0, 60),
  'Kabelrudern': (3, 10, 40.0, 5.0, 60),
  'Klimmzüge': (3, 8, 0.0, 1.25, 60),
  'Latzug': (3, 10, 40.0, 5.0, 60),
  'Dips': (3, 10, 0.0, 1.25, 60),
  'Beinpresse': (3, 10, 100.0, 10.0, 90),
  'Ausfallschritte': (3, 10, 20.0, 2.0, 60),
  'Bulgarian Split Squat': (3, 10, 16.0, 2.0, 60),
  'Beinstrecker': (3, 12, 30.0, 5.0, 60),
  'Beinbeuger': (3, 12, 30.0, 5.0, 60),
  'Nordic Curls': (3, 5, 0.0, 1.25, 90),
  'Hip Thrust': (3, 10, 60.0, 5.0, 90),
  'Wadenheben': (3, 15, 40.0, 5.0, 60),
  'Bizepscurls': (3, 10, 20.0, 1.0, 60),
  'Hammercurls': (3, 10, 12.0, 1.0, 60),
  'Trizepsdrücken am Kabel': (3, 12, 20.0, 2.5, 60),
  'French Press': (3, 10, 20.0, 1.25, 60),
  'Seitheben': (3, 15, 8.0, 1.0, 60),
  'Face Pulls': (3, 15, 15.0, 2.5, 60),
  'Butterfly': (3, 12, 30.0, 5.0, 60),
  'Crunches': (3, 15, 0.0, 1.25, 60),
  'Enges Bankdrücken': (3, 8, 40.0, 2.5, 90),
  'Negativbankdrücken': (3, 8, 50.0, 2.5, 90),
  'Kurzhantel-Schrägbankdrücken': (3, 10, 18.0, 2.0, 60),
  'Kurzhantel-Fliegende': (3, 12, 10.0, 1.0, 60),
  'Kabelzug-Crossover': (3, 12, 15.0, 2.5, 60),
  'Brustpresse': (3, 10, 40.0, 5.0, 60),
  'Liegestütze': (3, 15, 0.0, 1.25, 60),
  'Überzüge': (3, 12, 16.0, 2.0, 60),
  'Arnold Press': (3, 10, 12.0, 2.0, 60),
  'Push Press': (3, 5, 40.0, 2.5, 90),
  'Maschinen-Schulterdrücken': (3, 10, 30.0, 5.0, 60),
  'Frontheben': (3, 12, 8.0, 1.0, 60),
  'Reverse Butterfly': (3, 15, 20.0, 2.5, 60),
  'Aufrechtes Rudern': (3, 10, 25.0, 2.5, 60),
  'Shrugs': (3, 12, 60.0, 5.0, 60),
  'T-Bar-Rudern': (3, 8, 40.0, 2.5, 60),
  'Maschinenrudern': (3, 10, 40.0, 5.0, 60),
  'Umgekehrtes Rudern': (3, 10, 0.0, 1.25, 60),
  'Klimmzüge im Untergriff': (3, 8, 0.0, 1.25, 60),
  'Latzug eng': (3, 10, 40.0, 5.0, 60),
  'Überzüge am Kabel': (3, 12, 20.0, 2.5, 60),
  'Rückenstrecker': (3, 12, 0.0, 2.5, 60),
  'Good Mornings': (3, 8, 30.0, 2.5, 60),
  'Rack Pulls': (3, 5, 100.0, 5.0, 90),
  'Frontkniebeuge': (3, 5, 40.0, 2.5, 90),
  'Goblet Squat': (3, 10, 16.0, 2.0, 60),
  'Hackenschmidt-Kniebeuge': (3, 10, 40.0, 5.0, 90),
  'Sumo-Kreuzheben': (1, 5, 80.0, 5.0, 90),
  'Trap-Bar-Kreuzheben': (1, 5, 80.0, 5.0, 90),
  'Kreuzheben mit gestreckten Beinen': (3, 8, 50.0, 2.5, 90),
  'Einbeiniges Kreuzheben': (3, 10, 12.0, 2.0, 60),
  'Step-ups': (3, 10, 12.0, 2.0, 60),
  'Ausfallschritte gehend': (3, 12, 12.0, 2.0, 60),
  'Adduktorenmaschine': (3, 12, 40.0, 5.0, 60),
  'Abduktorenmaschine': (3, 12, 40.0, 5.0, 60),
  'Wadenheben sitzend': (3, 15, 30.0, 5.0, 60),
  'SZ-Curls': (3, 10, 20.0, 1.25, 60),
  'Langhantelcurls': (3, 10, 25.0, 1.25, 60),
  'Konzentrationscurls': (3, 12, 10.0, 1.0, 60),
  'Scottcurls': (3, 10, 20.0, 1.25, 60),
  'Kabelcurls': (3, 12, 15.0, 2.5, 60),
  'Trizeps-Überkopfdrücken': (3, 12, 15.0, 1.25, 60),
  'Trizeps-Kickbacks': (3, 12, 6.0, 1.0, 60),
  'Bankdips': (3, 12, 0.0, 1.25, 60),
  'Handgelenkcurls': (3, 15, 10.0, 1.0, 60),
  'Plank': (3, 30, 0.0, 1.25, 60),
  'Seitstütz': (3, 30, 0.0, 1.25, 60),
  'Beinheben hängend': (3, 10, 0.0, 1.25, 60),
  'Beinheben liegend': (3, 15, 0.0, 1.25, 60),
  'Sit-ups': (3, 15, 0.0, 1.25, 60),
  'Russian Twists': (3, 20, 5.0, 1.0, 60),
  'Kabel-Crunches': (3, 12, 30.0, 2.5, 60),
  'Ab Wheel': (3, 10, 0.0, 1.25, 60),
  'Pallof Press': (3, 12, 10.0, 2.5, 60),
  'Dead Bug': (3, 10, 0.0, 1.25, 60),
  'Farmers Walk': (3, 30, 24.0, 2.0, 60),
  'Suitcase Carry': (3, 30, 20.0, 2.0, 60),
  'Kettlebell Swings': (3, 15, 16.0, 4.0, 60),
  'Turkish Get-up': (3, 3, 12.0, 4.0, 60),
  'Thruster': (3, 8, 30.0, 2.5, 90),
  'Burpees': (3, 10, 0.0, 1.25, 60),
  'Umsetzen': (3, 3, 40.0, 2.5, 90),
  'Reißen': (3, 3, 30.0, 2.5, 90),
};

/// Heavy barbell lifts: after a missed set they get a longer rest (2 min) than their usual 1:30.
const heavyLifts = {'Kniebeuge', 'Frontkniebeuge', 'Bankdrücken', 'Schulterdrücken', 'Kreuzheben', 'Sumo-Kreuzheben',
    'Trap-Bar-Kreuzheben'};

/// The top of a range as suggested for a new accessory: three reps more, or half as long again for
/// a hold (30 s → 30–45 s). The [heavyLifts] keep fixed reps.
int rangeTop(int reps, {bool seconds = false}) => seconds ? max(reps + 5, (reps * 1.5 / 5).round() * 5) : reps + 3;

/// Held or carried for a time: their reps are seconds.
const timedExercises = {'Plank', 'Seitstütz', 'Farmers Walk', 'Suitcase Carry'};

/// Cardio catalogue: name -> default minutes and distance in km (null = no distance).
/// Cardio defaults: (minutes, km); with km the goal is the distance.
const cardioCatalogue = <String, (int, double?)>{
  'Laufen': (30, 5.0),
  'Laufband': (20, null),
  'Radfahren': (45, null),
  'Ergometer-Rudern': (10, 2.0),
  'Crosstrainer': (20, null),
  'Seilspringen': (10, null),
  'Treppensteiger': (15, null),
};

/// Typical minutes per km, for a distance goal without own trainings yet; anything else counts as running.
const cardioPace = <String, double>{'Laufen': 6, 'Laufband': 6, 'Radfahren': 3, 'Ergometer-Rudern': 5, 'Crosstrainer': 7};

/// Other names a catalogue exercise is found by: English and common spellings.
const exerciseAliases = <String, List<String>>{
  'Kniebeuge': ['Squat', 'Back Squat', 'Low Bar Squat'],
  'Kreuzheben': ['Deadlift', 'Conventional Deadlift'],
  'Rumänisches Kreuzheben': ['Romanian Deadlift', 'RDL'],
  'Bankdrücken': ['Bench Press', 'Bench'],
  'Schrägbankdrücken': ['Incline Bench Press', 'Incline Bench'],
  'Kurzhantel-Bankdrücken': ['Dumbbell Bench Press', 'DB Bench'],
  'Schulterdrücken': ['Overhead Press', 'OHP', 'Military Press', 'Press'],
  'Kurzhantel-Schulterdrücken': ['Dumbbell Shoulder Press', 'DB Press'],
  'Langhantelrudern': ['Barbell Row', 'Bent Over Row', 'Pendlay Row'],
  'Kurzhantelrudern': ['Dumbbell Row', 'DB Row'],
  'Kabelrudern': ['Cable Row', 'Seated Row'],
  'Klimmzüge': ['Pull-ups', 'Pullups', 'Pull Up'],
  'Latzug': ['Lat Pulldown', 'Pulldown'],
  'Dips': ['Dips'],
  'Beinpresse': ['Leg Press'],
  'Ausfallschritte': ['Lunges'],
  'Bulgarian Split Squat': ['Bulgarische Kniebeuge', 'Split Squat'],
  'Beinstrecker': ['Leg Extension'],
  'Beinbeuger': ['Leg Curl'],
  'Nordic Curls': ['Nordic Hamstring Curl', 'Nordics'],
  'Crunches': ['Crunch'],
  'Enges Bankdrücken': ['Close Grip Bench Press', 'Close-Grip Bench'],
  'Negativbankdrücken': ['Decline Bench Press', 'Decline Bench'],
  'Kurzhantel-Schrägbankdrücken': ['Incline Dumbbell Press', 'Incline DB Press'],
  'Kurzhantel-Fliegende': ['Dumbbell Fly', 'Dumbbell Flyes'],
  'Kabelzug-Crossover': ['Cable Crossover', 'Cable Fly'],
  'Brustpresse': ['Chest Press', 'Machine Chest Press'],
  'Liegestütze': ['Push-ups', 'Pushups', 'Push Up'],
  'Überzüge': ['Pullover', 'Dumbbell Pullover'],
  'Arnold Press': ['Arnold-Drücken'],
  'Maschinen-Schulterdrücken': ['Machine Shoulder Press'],
  'Frontheben': ['Front Raise'],
  'Reverse Butterfly': ['Reverse Fly', 'Rear Delt Fly', 'Vorgebeugtes Seitheben'],
  'Aufrechtes Rudern': ['Upright Row'],
  'Shrugs': ['Schulterheben', 'Shrug'],
  'T-Bar-Rudern': ['T-Bar Row'],
  'Maschinenrudern': ['Machine Row'],
  'Umgekehrtes Rudern': ['Inverted Row', 'Australian Pull-up'],
  'Klimmzüge im Untergriff': ['Chin-ups', 'Chinups', 'Chin Up'],
  'Latzug eng': ['Close Grip Lat Pulldown', 'V-Bar Pulldown'],
  'Überzüge am Kabel': ['Straight Arm Pulldown', 'Cable Pullover'],
  'Rückenstrecker': ['Hyperextensions', 'Hyperextension', 'Back Extension'],
  'Good Mornings': ['Good Morning'],
  'Rack Pulls': ['Rack Pull'],
  'Frontkniebeuge': ['Front Squat'],
  'Goblet Squat': ['Kelchkniebeuge'],
  'Hackenschmidt-Kniebeuge': ['Hack Squat'],
  'Sumo-Kreuzheben': ['Sumo Deadlift'],
  'Trap-Bar-Kreuzheben': ['Trap Bar Deadlift', 'Hex Bar Deadlift'],
  'Kreuzheben mit gestreckten Beinen': ['Stiff Leg Deadlift', 'Stiff-Legged Deadlift'],
  'Einbeiniges Kreuzheben': ['Single Leg Romanian Deadlift', 'Single-Leg RDL'],
  'Step-ups': ['Aufsteiger', 'Step Up'],
  'Ausfallschritte gehend': ['Walking Lunges'],
  'Adduktorenmaschine': ['Hip Adduction', 'Adductor Machine'],
  'Abduktorenmaschine': ['Hip Abduction', 'Abductor Machine'],
  'Wadenheben sitzend': ['Seated Calf Raise'],
  'SZ-Curls': ['EZ Bar Curl'],
  'Langhantelcurls': ['Barbell Curl'],
  'Konzentrationscurls': ['Concentration Curl'],
  'Scottcurls': ['Preacher Curl'],
  'Kabelcurls': ['Cable Curl'],
  'Trizeps-Überkopfdrücken': ['Overhead Triceps Extension', 'Overhead Tricep Extension'],
  'Trizeps-Kickbacks': ['Triceps Kickback', 'Kickbacks'],
  'Bankdips': ['Bench Dips'],
  'Handgelenkcurls': ['Wrist Curl'],
  'Plank': ['Unterarmstütz', 'Planke'],
  'Seitstütz': ['Side Plank'],
  'Beinheben hängend': ['Hanging Leg Raise', 'Hängendes Beinheben'],
  'Beinheben liegend': ['Lying Leg Raise', 'Leg Raises'],
  'Sit-ups': ['Situps'],
  'Russian Twists': ['Russian Twist'],
  'Kabel-Crunches': ['Cable Crunch'],
  'Ab Wheel': ['Bauchroller', 'Ab Rollout'],
  'Dead Bug': ['Dead Bugs'],
  'Farmers Walk': ["Farmer's Walk", 'Farmers Carry', "Farmer's Carry", 'Bauernlauf'],
  'Suitcase Carry': ['Koffertragen'],
  'Kettlebell Swings': ['Kettlebell Swing', 'KB Swing'],
  'Turkish Get-up': ['Türkisches Aufstehen', 'TGU'],
  'Thruster': ['Thrusters'],
  'Burpees': ['Burpee'],
  'Umsetzen': ['Power Clean', 'Clean'],
  'Reißen': ['Snatch', 'Power Snatch'],
  'Hip Thrust': ['Hüftstoßen', 'Glute Bridge'],
  'Wadenheben': ['Calf Raise'],
  'Bizepscurls': ['Biceps Curl', 'Bicep Curl', 'Curls'],
  'Hammercurls': ['Hammer Curl'],
  'Trizepsdrücken am Kabel': ['Triceps Pushdown', 'Tricep Pushdown'],
  'French Press': ['Skull Crusher', 'Lying Triceps Extension'],
  'Seitheben': ['Lateral Raise', 'Side Raise'],
  'Face Pulls': ['Face Pull'],
  'Butterfly': ['Chest Fly', 'Pec Deck', 'Fly'],
  'Laufen': ['Running', 'Run', 'Joggen', 'Jogging'],
  'Laufband': ['Treadmill'],
  'Radfahren': ['Cycling', 'Bike', 'Fahrrad', 'Ergometer', 'Spinning'],
  'Ergometer-Rudern': ['Rowing', 'Rower', 'Rudergerät', 'Erg'],
  'Crosstrainer': ['Elliptical', 'Cross Trainer'],
  'Seilspringen': ['Jump Rope', 'Skipping', 'Springseil'],
  'Treppensteiger': ['Stair Climber', 'Stairmaster', 'Stepper'],
};

/// English names of the catalogue exercises; the rest (Plank, Face Pulls, …) are the same in both.
/// The catalogue stays keyed by the German name: that's what older data holds.
const exerciseNamesEn = <String, String>{
  'Kniebeuge': 'Squat',
  'Kreuzheben': 'Deadlift',
  'Rumänisches Kreuzheben': 'Romanian Deadlift',
  'Bankdrücken': 'Bench Press',
  'Schrägbankdrücken': 'Incline Bench Press',
  'Kurzhantel-Bankdrücken': 'Dumbbell Bench Press',
  'Schulterdrücken': 'Overhead Press',
  'Kurzhantel-Schulterdrücken': 'Dumbbell Shoulder Press',
  'Langhantelrudern': 'Barbell Row',
  'Kurzhantelrudern': 'Dumbbell Row',
  'Kabelrudern': 'Cable Row',
  'Klimmzüge': 'Pull-ups',
  'Latzug': 'Lat Pulldown',
  'Beinpresse': 'Leg Press',
  'Ausfallschritte': 'Lunges',
  'Beinstrecker': 'Leg Extension',
  'Beinbeuger': 'Leg Curl',
  'Wadenheben': 'Calf Raise',
  'Bizepscurls': 'Biceps Curl',
  'Hammercurls': 'Hammer Curl',
  'Trizepsdrücken am Kabel': 'Triceps Pushdown',
  'French Press': 'Skull Crusher',
  'Seitheben': 'Lateral Raise',
  'Butterfly': 'Chest Fly',
  'Enges Bankdrücken': 'Close-Grip Bench Press',
  'Negativbankdrücken': 'Decline Bench Press',
  'Kurzhantel-Schrägbankdrücken': 'Incline Dumbbell Press',
  'Kurzhantel-Fliegende': 'Dumbbell Fly',
  'Kabelzug-Crossover': 'Cable Crossover',
  'Brustpresse': 'Chest Press',
  'Liegestütze': 'Push-ups',
  'Überzüge': 'Pullover',
  'Maschinen-Schulterdrücken': 'Machine Shoulder Press',
  'Frontheben': 'Front Raise',
  'Reverse Butterfly': 'Reverse Fly',
  'Aufrechtes Rudern': 'Upright Row',
  'T-Bar-Rudern': 'T-Bar Row',
  'Maschinenrudern': 'Machine Row',
  'Umgekehrtes Rudern': 'Inverted Row',
  'Klimmzüge im Untergriff': 'Chin-ups',
  'Latzug eng': 'Close-Grip Lat Pulldown',
  'Überzüge am Kabel': 'Straight-Arm Pulldown',
  'Rückenstrecker': 'Back Extension',
  'Frontkniebeuge': 'Front Squat',
  'Hackenschmidt-Kniebeuge': 'Hack Squat',
  'Sumo-Kreuzheben': 'Sumo Deadlift',
  'Trap-Bar-Kreuzheben': 'Trap Bar Deadlift',
  'Kreuzheben mit gestreckten Beinen': 'Stiff-Leg Deadlift',
  'Einbeiniges Kreuzheben': 'Single-Leg Romanian Deadlift',
  'Ausfallschritte gehend': 'Walking Lunges',
  'Adduktorenmaschine': 'Hip Adduction',
  'Abduktorenmaschine': 'Hip Abduction',
  'Wadenheben sitzend': 'Seated Calf Raise',
  'SZ-Curls': 'EZ-Bar Curl',
  'Langhantelcurls': 'Barbell Curl',
  'Konzentrationscurls': 'Concentration Curl',
  'Scottcurls': 'Preacher Curl',
  'Kabelcurls': 'Cable Curl',
  'Trizeps-Überkopfdrücken': 'Overhead Triceps Extension',
  'Trizeps-Kickbacks': 'Triceps Kickback',
  'Bankdips': 'Bench Dips',
  'Handgelenkcurls': 'Wrist Curl',
  'Seitstütz': 'Side Plank',
  'Beinheben hängend': 'Hanging Leg Raise',
  'Beinheben liegend': 'Lying Leg Raise',
  'Kabel-Crunches': 'Cable Crunch',
  'Umsetzen': 'Power Clean',
  'Reißen': 'Snatch',
  'Laufen': 'Running',
  'Laufband': 'Treadmill',
  'Radfahren': 'Cycling',
  'Ergometer-Rudern': 'Rowing',
  'Crosstrainer': 'Elliptical',
  'Seilspringen': 'Jump Rope',
  'Treppensteiger': 'Stair Climber',
};

/// A catalogue exercise ([exerciseCatalogue], [cardioCatalogue]) under its name in the app's language,
/// for templates and suggestions. Other names come back as they are.
String exerciseLabel(String name) => appLocale.languageCode == 'de' ? name : exerciseNamesEn[name] ?? name;

final _catalogueNames = <String, String>{
  for (final name in [...exerciseCatalogue.keys, ...cardioCatalogue.keys])
    for (final n in [name, ?exerciseNamesEn[name], ...?exerciseAliases[name]]) searchKey(n): name,
};

/// The catalogue's (German) name of [name], whatever language or spelling it's in: "Bench Press" →
/// "Bankdrücken". Own exercises come back as they are.
String catalogueName(String name) => _catalogueNames[searchKey(name)] ?? name;

/// Lower case, umlauts spelled out, only letters and digits: "Bench-Press" and "bench press"
/// both become "benchpress", "Bankdrücken" and "bankdruecken" both "bankdruecken".
String searchKey(String s) => s
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss')
    .replaceAll(RegExp('[^a-z0-9]'), '');

/// Known names matching [query] in German or English, best matches first.
List<String> searchExercises(String query, Iterable<String> names) {
  final q = searchKey(query);
  if (q.isEmpty) return [];
  int score(String name) {
    final c = catalogueName(name);
    final keys = [name, c, ?exerciseNamesEn[c], ...?exerciseAliases[c]].map(searchKey);
    if (keys.any((k) => k.startsWith(q))) return 0;
    if (keys.any((k) => k.contains(q))) return 1;
    return 2;
  }

  return (names.where((n) => score(n) < 2).toList()..sort((a, b) => score(a).compareTo(score(b)))).toList();
}

/// Planned sets and reps: "3×5", "3×5–8", "10/8/6"; with [seconds] "3×30 s".
/// The answer after the last set; timed data uses a unit-neutral label.
String rirLabel(int rir, {bool timed = false}) => rir == 0
    ? tr.rirLimit
    : timed
        ? tr.rirTimedLeft(rir >= 4 ? '4+' : '$rir')
        : rir == 1
            ? tr.rirLeftOne
            : tr.rirLeft(rir >= 4 ? '4+' : '$rir');

String setsLabel(List<int> reps, int? maxReps, {bool seconds = false}) {
  final range = maxReps == null ? '' : '–$maxReps';
  final unit = seconds ? ' s' : '';
  return reps.toSet().length == 1 ? '${reps.length}×${reps.first}$range$unit' : '${reps.join('/')}$range$unit';
}

/// The weeks a per-week average over the last [days] (null = all) divides by: the whole period, breaks included, or
/// the time since the very first training when that's shorter; at least 1. [sessions]: all of them, not only the
/// period's, else a break at its start would look like a beginning.
double weeksCoveredBy(Iterable<Session> sessions, DateTime now, {int? days}) {
  DateTime? first;
  for (final session in sessions) {
    if (first == null || session.date.isBefore(first)) first = session.date;
  }
  if (first == null) return 1.0;
  final since = now.difference(first).inHours / (24 * 7);
  return max(1.0, days == null ? since : min(since, days / 7));
}

/// Key figures for the trainings of the last [days] days (null = all): trainings, training days per week,
/// weeks covered, total volume and that of the period before (null for all, or when that one can't be compared: it
/// began before the very first training or has fewer than half as many training days), the median duration (so one
/// training saved in parts or left running doesn't move it) and records: of the [lifts] trained with weight in the period, how many got heavier than
/// ever before ([recordLifts], not counting their first training), and the latest such record. Weeks count
/// from the very first training if that's later, so a new user isn't averaged down ([weeksCoveredBy]).
PeriodStats periodStats(List<Session> sessions, DateTime now, {int? days}) {
  final from = days == null ? null : now.subtract(Duration(days: days));
  final inPeriod = [for (final s in sessions) if (from == null || s.date.isAfter(from)) s];
  final weeks = weeksCoveredBy(sessions, now, days: days);
  final durations = inPeriod.map((s) => s.duration).nonNulls.where((d) => d > Duration.zero).toList();
  double volumeOf(Iterable<Session> ss) => ss.fold(0.0, (v, s) => v + s.exercises.fold(0.0, (v, e) => v + e.volume));
  final before = from == null
      ? const <Session>[]
      : [for (final s in sessions) if (!s.date.isAfter(from) && s.date.isAfter(from.subtract(Duration(days: days!)))) s];
  int daysIn(Iterable<Session> ss) => trainingDays(ss.map((s) => s.date)).length;
  final comparable = before.isNotEmpty &&
      sessions.any((s) => !s.date.isAfter(from!.subtract(Duration(days: days!)))) &&
      daysIn(before) * 2 >= daysIn(inPeriod);
  final best = <String, double>{};
  final lifts = <String>{}, recordLifts = <String>{};
  (String, double, DateTime)? lastRecord;
  for (final s in sessions.reversed) {
    final inside = from == null || s.date.isAfter(from);
    for (final e in s.exercises) {
      final kg = e.topLoad; // the heaviest set done; a skipped heavier one sets nothing
      if (e.cardio || kg <= 0) continue;
      if (inside) lifts.add(e.name);
      final b = best[e.name];
      if (b != null && kg > b && inside) {
        recordLifts.add(e.name);
        lastRecord = (e.name, kg, s.date);
      }
      if (b == null || kg > b) best[e.name] = kg;
    }
  }
  return (
    trainings: inPeriod.length,
    perWeek: daysIn(inPeriod) / weeks,
    weeks: weeks,
    volume: volumeOf(inPeriod),
    volumeBefore: comparable ? volumeOf(before) : null,
    typicalDuration: durations.isEmpty
        ? null
        : Duration(seconds: median([for (final d in durations) d.inSeconds.toDouble()]).round()),
    lifts: lifts.length,
    recordLifts: recordLifts.length,
    lastRecord: lastRecord,
  );
}

typedef PeriodStats = ({
  int trainings,
  double perWeek,
  double weeks,
  double volume,
  double? volumeBefore,
  Duration? typicalDuration,
  int lifts,
  int recordLifts,
  (String, double, DateTime)? lastRecord,
});

/// Numbers for the recap after a training. [sessions] newest first, may contain [s]; only those
/// before it count as history.
/// - [volumeBefore]: volume of the previous training of the same workout,
/// - [succeeded]: exercises where every set hit its target,
/// - [records]: exercises lifted heavier than ever before (not on their first training).
({int setsDone, int sets, double volume, double? volumeBefore, int succeeded, List<(String, double)> records}) sessionRecap(
    Session s, List<Session> sessions) {
  final before = sessions.where((x) => x.date.isBefore(s.date)).toList();
  double volumeOf(Session x) => x.exercises.fold(0.0, (v, e) => v + e.volume);
  final previous = before.where((x) => x.workoutId == s.workoutId).firstOrNull;
  return (
    setsDone: s.setsDone,
    sets: s.exercises.fold(0, (n, e) => n + e.reps.length),
    volume: volumeOf(s),
    volumeBefore: previous == null ? null : volumeOf(previous),
    succeeded: s.exercises.where((e) => e.succeeded).length,
    records: [
      for (final l in s.exercises)
        if (!l.cardio && l.topLoad > 0)
          if ([for (final x in before) for (final e in x.exercises) if (e.name == l.name && e.topLoad > 0) e.topLoad]
              case final w when w.isNotEmpty && l.topLoad > w.reduce(max))
            (l.name, l.topLoad),
    ],
  );
}
