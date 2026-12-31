import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;

import 'language.dart';
import 'main.dart';
import 'model.dart';
import 'muscles.dart';
import 'units.dart';

/// What a plan in FerroLog can and can't express, for the AI proposing changes. Exported only.
/// Keep it in step with [Exercise] and the editor: a feature here the app doesn't have makes the AI
/// suggest things that can't be entered.
final capabilities = {
  'about':
      'What a FerroLog plan can express. Only suggest changes within "can"; for anything in "cannot", '
      'say so and give the closest version that fits, or leave it out.',
  'can': [
    'Several workouts (plans), each an ordered list of exercises; the order is the order they are trained in.',
    'The user picks the workout each time; there is no schedule or rotation, only a goal of trainings per week.',
    'Strength: sets × reps at a weight (weight). Per set different weights (setWeights, e.g. back-off sets) '
        'or reps (setReps, e.g. 10/8/6).',
    'Rep range: reps up to maxReps; the weight only rises once every set reaches maxReps.',
    'No weight (bodyweight): weight 0. Assistance (machine taking weight off): negative weight, -20 = 20 kg help; '
        'increment then means less help.',
    'Held or carried for time (type "timed", e.g. plank, farmer\'s walk): reps are seconds, weight optional.',
    'Cardio (type "cardio"): one set, a duration (reps = minutes) or a distance (km, reps 0), no progression.',
    'Automatic progression per exercise: +increment kg on the weight after a training where every set hit its '
        'reps (if up), -decrement kg after failsToDeload missed trainings in a row (if down). It always moves the '
        'weight, never reps or seconds: for bodyweight and held exercises without added weight set up false, '
        'unless weight should be added.',
    'loadStep (kg) is the smallest available total weight change for an exercise. Fixed increments and '
        'decrements must be multiples of a configured step.',
    'Auto mode (auto true) grows the goal by a small percentage of the volume done (weight × reps): as the next weight '
        'where it fits, else as single reps in between. For a new goal set sets, reps, setReps and maxReps to the base goal; unchanged reps keep the current goal. Leave autoState out.',
    'Rest per exercise in seconds (restSeconds), optionally a different rest after a missed set (failRestSeconds).',
    'Own exercises with their muscles (muscles: primary, secondary), for names the app doesn\'t know.',
    'During a training the user can swap an exercise (machine taken), add one, add or take off sets and change '
        'the order; that changes only that training, not the plan (see replaces, added in the sessions).',
    'Auto mode asks after the last set how many reps were left (rir, 0 = at the limit, 4 = four or more). '
        'For other strength exercises the question is optional. The answer is recorded in the training.',
    'Barbell lifts can show plates per side when a matching bar and plate setup is known.',
    'The same exercise in several workouts can move its weight and misses together (shareWeight true in each of them); '
        'give it the same weight there.',
    'A short cue per exercise in a workout (cue, at most $cueMaxLength characters, e.g. a setup or technique '
        'reminder), shown on the exercise during training. It belongs to that workout only.',
  ],
  'cannot': [
    'Supersets, circuits or giant sets: exercises are done one after the other; the rest timer runs per exercise.',
    'Planned RPE / RIR targets, percentages of the 1RM, tempo, notes per set or per training in the plan.',
    'Periodisation over weeks (waves, deload weeks, blocks): only the automatic steps above; a planned change '
        'has to be made by hand when it is due.',
    'A schedule (which workout on which day) or optional exercises: an exercise in the plan is planned every time.',
    'More reps or seconds automatically, except in auto mode: single reps (or $timedGoalStep s) on the way to the next weight, and '
        'without weight, where they keep growing; a range keeps its top.',
    'Distance or steps for carries: only seconds.',
  ],
};

/// The format an AI answers in so its plan can be taken over (read by [parsePlanImport]). Exported only.
final planImport = {
  'about':
      'To change the plans, answer with exactly one JSON code block in this format (valid JSON, no comments, '
      'weights in kg). app "ferrolog", kind "plan", version 1; basedOn = exportedAt of the export you read; '
      'summary = one line what changes. workouts: each listed workout replaces the one with the same id as a whole '
      '(all its exercises, in the new order); without id it is a new workout; delete true (with id) removes one; '
      'workouts not listed stay as they are. Exercises use the fields of the plan format (see "format" and '
      '"capabilities"): name, weight, sets, reps, increment, up, decrement, down, failsToDeload, auto, restSeconds, and '
      'where needed loadStep (or loads, the weights in kg of a machine with uneven steps), failRestSeconds, setWeights, setReps, maxReps, type, km, cue. For an exercise the app already has, '
      'progression and rest left out (increment, up, decrement, down, failsToDeload, auto, loadStep, loads, restSeconds, failRestSeconds) '
      'stay as they are; setWeights, setReps, maxReps, type and km left out are gone. Leave out fails: the app '
      'keeps the count. cue left out keeps the cue this exercise has in this workout; "" or null removes it. Keep an exercise\'s name exactly to keep its history; a new name starts '
      'a new one. muscles (optional, only for an exercise the app doesn\'t know): primary and secondary as muscle '
      'ids from ${Muscle.values.map((m) => m.name).join(', ')}. why (optional) = one sentence, shown before taking '
      'the plan over, not stored. The user sees every change and confirms it; the trainings are never touched.',
  'example': {
    'app': 'ferrolog',
    'kind': 'plan',
    'version': 1,
    'basedOn': '2026-11-11T08:12:00.000',
    'summary': 'Rudern vor die Klimmzüge, Plank neu',
    'workouts': [
      {
        'id': '1730000000000000',
        'name': 'Full Body',
        'exercises': [
          {
            'name': 'Kniebeuge',
            'weight': 122.5,
            'sets': 3,
            'reps': 5,
            'increment': 2.5,
            'up': true,
            'decrement': 12.5,
            'down': true,
            'failsToDeload': 3,
            'restSeconds': 180,
            'why': '120 kg zweimal sauber geschafft, also das geplante Gewicht.',
          },
          {
            'name': 'Plank',
            'type': 'timed',
            'weight': 0,
            'sets': 2,
            'reps': 45,
            'increment': 2.5,
            'up': false,
            'decrement': 2.5,
            'down': false,
            'failsToDeload': 3,
            'restSeconds': 60,
            'why': 'Der Bauch bekommt bisher kein direktes Training.',
          },
        ],
      },
    ],
  },
};

enum Change { added, removed, changed, same }

/// One exercise of a workout before and after the import, as the preview shows it.
class ExerciseDiff {
  final String name;
  final Change change;

  /// What changed ("Gewicht: 120 → 122,5 kg"), or for a new exercise what it is.
  final List<String> details;

  /// New place in the workout (1-based) when the order changed, else null.
  final int? movedTo;
  final String? why;
  const ExerciseDiff(this.name, this.change, this.details, {this.movedTo, this.why});
}

class WorkoutDiff {
  final String name;
  final Change change;
  final List<ExerciseDiff> exercises;
  const WorkoutDiff(this.name, this.change, this.exercises);
}

/// A checked plan from the AI: the plans as they will be after taking it over, and what changes.
class PlanImport {
  final String summary;
  final DateTime? basedOn;

  /// All plans after the import, unlisted ones as they are; copies, the store isn't touched yet.
  final List<Workout> workouts;

  /// Muscles for exercises the app doesn't know, as stored in [Store.muscles].
  final Map<String, dynamic> muscles;
  final List<WorkoutDiff> diff;
  const PlanImport(this.summary, this.basedOn, this.workouts, this.muscles, this.diff);

  /// Trained since the export the AI read: the weights it planned from may be behind.
  bool get stale => basedOn != null && store.sessions.isNotEmpty && store.sessions.first.date.isAfter(basedOn!);

  bool get empty => diff.every((w) => w.change == Change.same);
}

/// Reads the AI's answer: the JSON block, also with code fences or text around it. Checks it against
/// the current plans; a [FormatException] says in German what's wrong.
PlanImport parsePlanImport(String text) {
  final start = text.indexOf('{'), end = text.lastIndexOf('}');
  if (start < 0 || end < start) throw FormatException(tr.piNoJson);
  final Object? j;
  try {
    j = jsonDecode(text.substring(start, end + 1));
  } on FormatException catch (e) {
    throw FormatException(tr.piBrokenJson(e.message));
  }
  if (j is Map<String, dynamic> && j['app'] == 'ferrolog' && j['kind'] == null && j.containsKey('sessions')) {
    throw FormatException(tr.piIsExport);
  }
  if (j is! Map<String, dynamic> || j['app'] != 'ferrolog' || j['kind'] != 'plan') {
    throw FormatException(tr.piNotPlan);
  }
  if (j['version'] case final v? when v != 1) throw FormatException(tr.piVersion(v));
  final entries = j['workouts'];
  if (entries is! List || entries.isEmpty) throw FormatException(tr.piNoWorkouts);

  final current = {for (final w in store.workouts) w.id: w};
  final replaced = <String, Workout?>{}; // by id; null = deleted
  final added = <Workout>[];
  final muscles = <String, dynamic>{};
  final diff = <WorkoutDiff>[];
  for (final (i, raw) in entries.indexed) {
    if (raw is! Map<String, dynamic>) throw FormatException(tr.piWorkoutNotObject(i + 1));
    final id = raw['id']?.toString();
    final old = current[id];
    if (id != null && replaced.containsKey(id)) throw FormatException(tr.piWorkoutTwice(id));
    if (raw['delete'] == true) {
      if (old == null) throw FormatException(tr.piDeleteMissing(raw['name'] ?? id));
      replaced[id!] = null;
      diff.add(WorkoutDiff(old.name, Change.removed, [
        for (final e in old.exercises) ExerciseDiff(e.name, Change.removed, const []),
      ]));
      continue;
    }
    final name = raw['name'];
    if (name is! String || name.trim().isEmpty) throw FormatException(tr.piWorkoutNoName(i + 1));
    final list = raw['exercises'];
    if (list is! List || list.isEmpty) throw FormatException(tr.piNoExercises(name));
    final why = <String, String>{};
    final exercises = [
      for (final (k, e) in list.indexed) _exercise(e, tr.piExerciseWhere(name, k + 1), old, why, muscles),
    ];
    for (final (k, e) in exercises.indexed) {
      if (exercises.take(k).any((x) => searchKey(x.name) == searchKey(e.name))) {
        throw FormatException(tr.piExerciseTwice(name, e.name));
      }
    }
    final w = Workout(id: old?.id, name: name.trim(), exercises: exercises);
    old == null ? added.add(w) : replaced[old.id] = w;
    diff.add(_diff(old, w, why));
  }
  for (final w in store.workouts) {
    if (!replaced.containsKey(w.id)) diff.add(WorkoutDiff(w.name, Change.same, const []));
  }
  return PlanImport(
    (j['summary'] as String?)?.trim() ?? '',
    DateTime.tryParse('${j['basedOn']}'),
    [
      for (final w in store.workouts)
        if (replaced.containsKey(w.id)) ?replaced[w.id] else w.copy(),
      ...added,
    ],
    muscles,
    diff,
  );
}

/// Settings an exercise keeps when the AI leaves them out.
const _kept = ['increment', 'up', 'decrement', 'down', 'failsToDeload', 'auto', 'autoState', 'loadStep', 'loads', 'restSeconds', 'failRestSeconds', 'barbellSetups', 'barbell', 'restPulse'];

/// One exercise from the AI: what it left out from the plan's exercise of that name ([_kept]) or the app's
/// defaults, and [Exercise.fails] kept. Its why and muscles go into [why] and [muscles].
Exercise _exercise(Object? raw, String where, Workout? old, Map<String, String> why, Map<String, dynamic> muscles) {
  if (raw is! Map<String, dynamic>) throw FormatException(tr.piNotObject(where));
  final name = raw['name'];
  if (name is! String || name.trim().isEmpty) throw FormatException(tr.piNoName(where));
  final label = tr.piQuoted(name.trim());
  for (final k in const ['sets', 'reps']) {
    if (raw[k] is! int) throw FormatException(tr.piNotInt(label, k));
  }
  if (raw['weight'] is! num && raw['type'] != 'cardio') throw FormatException(tr.piNoWeight(label));
  if (raw['type'] case final t? when t != 'cardio' && t != 'timed') throw FormatException(tr.piBadType(label, t));
  final k = searchKey(name);
  final here = old?.exercises.where((x) => searchKey(x.name) == k).firstOrNull;
  final prev = [...?old?.exercises, for (final w in store.workouts) ...w.exercises].where((x) => searchKey(x.name) == k).firstOrNull;
  final Exercise e;
  try {
    e = Exercise.fromJson({
      'weight': 0,
      'increment': 2.5,
      // Left out for an exercise the app has: its progression and rest stay, the app's defaults only for new ones.
      if (prev?.toJson() case final p?) for (final f in _kept) if (p.containsKey(f) && !(f == 'loads' && raw['loadStep'] != null)) f: p[f],
      ...raw,
      'name': name.trim(),
      'fails': prev?.fails ?? 0,
    });
  } catch (x) {
    throw FormatException('$label: $x');
  }
  // The auto mode's goal goes on while the plan asks for the same: its current goal, as the export shows it, or its base
  // goal. Other reps, another range or weights that end it are a new base goal.
  if (prev != null && prev.offBase && e.auto) {
    final goal = prev.repsPerSet, base = prev.baseReps, asked = e.repsPerSet;
    e.state = AutoState(excused: prev.state?.excused ?? 0);
    if (e.maxReps == prev.maxReps && (listEquals(asked, goal) || listEquals(asked, base))) {
      final sameWeight = !goalEnds(before: prev.weights, now: e.weights, goal: goal, base: base);
      e.setPlanReps(base);
      if (sameWeight) e.setGoal(goal);
    }
  }
  // The cue belongs to this workout: left out, it stays as it was here (never taken from another workout);
  // "" or null clears it.
  if (raw['cue'] case final c? when c is! String) throw FormatException('$label · ${tr.cue}');
  e.cue = raw.containsKey('cue') ? cleanCue(raw['cue'] as String?) : here?.cue;
  // Like the cue: left out, it stays as it was in this workout.
  if (!raw.containsKey('shareWeight')) e.shared = here?.shared ?? false;
  if (raw['loadStep'] != null && e.loadStep == null) {
    throw FormatException('$label · ${tr.loadStep}');
  }
  if (e.loadStep case final step? when !e.auto && !e.cardio && !e.noWeight) {
    if ((e.up && !fitsLoadStep(e.increment, step)) || (e.down && !fitsLoadStep(e.decrement, step))) {
      throw FormatException('$label · ${tr.fixedStepChoose(weightLabel(step))}');
    }
  }
  if (e.sets < 1 || e.reps < 0) throw FormatException(tr.piBadSets(label));
  if (e.setWeights case final w? when w.length != e.sets) throw FormatException(tr.piSetWeights(label, e.sets));
  if (e.setReps case final r? when r.length != e.sets) throw FormatException(tr.piSetReps(label, e.sets));
  if (e.maxReps case final m? when m <= e.reps) throw FormatException(tr.piMaxReps(label));
  if (e.weights.any((w) => w < minWeight)) throw FormatException(tr.piMinWeight(label, minWeight.round()));

  if (raw['why'] case final String w when w.trim().isNotEmpty) why[k] = w.trim();
  if (raw['muscles'] case final Map<String, dynamic> m when musclesOf(e.name) == null) {
    List<String> ids(Object? l) => [
          for (final n in l is List ? l : const [])
            if (Muscle.values.asNameMap().containsKey(n)) n as String
            else throw FormatException(tr.piBadMuscle(label, n)),
        ];
    muscles[e.name] = {'primary': ids(m['primary']), 'secondary': ids(m['secondary'])};
  }
  return e;
}

/// [old] against [neu], exercises matched by name.
WorkoutDiff _diff(Workout? old, Workout neu, Map<String, String> why) {
  if (old == null) {
    return WorkoutDiff(neu.name, Change.added, [
      for (final e in neu.exercises) ExerciseDiff(e.name, Change.added, [planLabel(e)], why: why[searchKey(e.name)]),
    ]);
  }
  final before = {for (final e in old.exercises) searchKey(e.name): e};
  final after = {for (final e in neu.exercises) searchKey(e.name): e};
  final oldOrder = [for (final k in before.keys) if (after.containsKey(k)) k];
  final newOrder = [for (final k in after.keys) if (before.containsKey(k)) k];
  final rows = <ExerciseDiff>[];
  for (final (i, e) in neu.exercises.indexed) {
    final k = searchKey(e.name);
    final was = before[k];
    if (was == null) {
      rows.add(ExerciseDiff(e.name, Change.added, [planLabel(e)], why: why[k]));
      continue;
    }
    final details = [
      for (final (label, f) in _aspects)
        if (f(was) != f(e)) '$label: ${_or(f(was))} → ${_or(f(e))}',
      if (was.name != e.name) '${tr.aspectName}: ${was.name} → ${e.name}',
    ];
    final moved = oldOrder.indexOf(k) != newOrder.indexOf(k) ? i + 1 : null;
    rows.add(ExerciseDiff(e.name, details.isEmpty && moved == null ? Change.same : Change.changed, details,
        movedTo: moved, why: why[k]));
  }
  for (final e in old.exercises) {
    if (!after.containsKey(searchKey(e.name))) rows.add(ExerciseDiff(e.name, Change.removed, const []));
  }
  final same = old.name == neu.name && rows.every((r) => r.change == Change.same);
  return WorkoutDiff(neu.name, same ? Change.same : Change.changed, rows);
}

String _or(String s) => s.isEmpty ? '–' : s;

/// "3×5 · 120 kg", what a plan exercise is in short.
String planLabel(Exercise e) => [_kind(e), _scheme(e), _load(e)].where((s) => s.isNotEmpty).join(' · ');

List<(String, String Function(Exercise))> get _aspects => [
  (tr.aspectKind, _kind),
  (tr.sets, _scheme),
  (tr.aspectWeight, _load),
  (tr.loadStep, (e) => e.loads.isNotEmpty ? loadsLabel(e.loads) : e.loadStep == null ? '' : weightLabel(e.loadStep!)),
  (tr.aspectIncrease, (e) => e.cardio ? '' : e.auto ? tr.auto : e.up ? '+${weightLabel(e.increment)}' : tr.off),
  (tr.aspectDeload, (e) => e.cardio || e.auto ? '' : e.down ? tr.deloadAfter(weightLabel(e.decrement), e.failsToDeload) : tr.off),
  (tr.rest, (e) => [if (e.restSeconds > 0) '${e.restSeconds} s', if (e.failRestSeconds case final f?) tr.restAfterMiss(f)].join(', ')),
  (tr.cue, (e) => e.cue ?? ''),
];

String _kind(Exercise e) => e.cardio ? tr.cardio : e.timed ? tr.timedKind : '';

String _scheme(Exercise e) {
  if (e.cardio) return cardioLabel(e.km == null ? e.reps : null, e.km);
  final s = e.timed ? ' s' : '';
  if (e.setReps case final r?) return '${r.join('/')}$s';
  return '${e.sets}×${e.reps}${e.maxReps == null ? '' : '–${e.maxReps}'}$s';
}

String _load(Exercise e) => e.cardio
    ? ''
    : e.noWeight
        ? tr.noWeightShort
        : e.setWeights != null
            ? '${e.setWeights!.map(weightNum).join('/')} $unitLabel'
            : weightLabel(e.weight);

/// Saves [plan]'s workouts (and muscles of new exercises); the trainings stay. Returns the undo.
Future<Future<void> Function()> applyPlanImport(PlanImport plan) async {
  final before = [for (final w in store.workouts) w.copy()];
  final muscles = Map<String, dynamic>.of(store.muscles);
  await store.replacePlans(plan.workouts, muscles: {...muscles, ...plan.muscles});
  return () => store.replacePlans(before, muscles: muscles);
}
