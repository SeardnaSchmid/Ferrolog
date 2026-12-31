import 'dart:math';

import 'language.dart';
import 'live_logging.dart' show lastSummary;
import 'loading.dart' show isLoadable, platesStep;
import 'model.dart';
import 'units.dart';

/// 0.13 switches, each on its own: the line "Nächstes Mal" on the workout card with its sheet, and the hint about a
/// load step that keeps holding an exercise ("Ausrüstung prüfen"). Off = the card looks as before 0.13; finishing
/// never depended on either.
const nextTargetEnabled = true;
const stepHintEnabled = true;

/// A plan target in a few words: only what moves where the rest stays ("82,5 kg", "3×6", "10 kg Unterstützung"),
/// else all of it ("3×5 mit 80 kg"). Seconds for holds. With [full] always all of it.
String planTargetLabel(PlanTarget t, {required bool timed, PlanTarget? from, bool full = false}) {
  final sets = setsLabel(t.setReps ?? List.filled(t.sets, t.reps), t.maxReps, seconds: timed);
  final kg = t.setWeights ?? [t.weight];
  if (kg.every((w) => w == 0)) return sets;
  final load = kg.every((w) => w < 0) && kg.toSet().length == 1
      ? tr.withAssistance(weightLabel(-kg.first))
      : kg.toSet().length == 1
          ? weightLabel(kg.first)
          : '${kg.map(weightNum).join('/')} $unitLabel';
  if (!full && from != null) {
    final sameSets = from.sets == t.sets &&
        from.reps == t.reps &&
        '${from.setReps}' == '${t.setReps}' &&
        from.maxReps == t.maxReps;
    final sameLoad = from.weight == t.weight && '${from.setWeights}' == '${t.setWeights}';
    if (sameSets) return load;
    if (sameLoad) return sets;
  }
  return kg.every((w) => w < 0) ? '$sets · $load' : tr.decisionTarget(sets, load);
}

/// Whether [a] and [b] ask the same (the misses in a row aside).
bool sameTarget(PlanTarget a, PlanTarget b) =>
    a.sets == b.sets &&
    a.weight == b.weight &&
    '${a.setWeights}' == '${b.setWeights}' &&
    a.reps == b.reps &&
    '${a.setReps}' == '${b.setReps}' &&
    a.maxReps == b.maxReps;

String loadSourceLabel(LoadSource source) => switch (source) {
      LoadSource.set => tr.loadSourceSet,
      LoadSource.plates => tr.loadSourcePlates,
      LoadSource.learned => tr.loadSourceLearned,
      LoadSource.guess => tr.loadSourceGuess,
      LoadSource.list => tr.loadSourceList,
    };

/// A load step that keeps an exercise where it is (0.13 C): the step and where it comes from, the trainings it held
/// in ([repeated]: the last two comparable decisions, both [Progression.stepTooLarge], within [stepHintDays]), and
/// what the saved equipment offers instead: the step of the plates ([platesStep], barbell lifts with a saved setup),
/// with [conflict] when a step set by hand can't be loaded with those plates. Never anything not configured.
typedef StepHint = ({
  double step,
  LoadSource source,
  List<DateTime> dates,
  bool repeated,
  double? platesStep,
  bool conflict,
});

const stepHintDays = 28;

/// The step of the plates saved for [e] from its planned weight, in kg; null without a barbell setup.
double? platesStepOf(Exercise e) =>
    e.usesPlates ? platesStep(e.barbellSetups[unit.value], e.weights) : null;

/// Whether the plates of [e] can't load the weight one [step] up; from a weight they can't load either, any step
/// that isn't a whole number of theirs counts.
bool _stepUnloadable(Exercise e, double step, double plates) {
  final setup = e.barbellSetups[unit.value]!;
  return e.weights.every((w) => isLoadable(w, setup))
      ? !e.weights.every((w) => isLoadable(w + step, setup))
      : !fitsLoadStep(step, plates);
}

/// The hint for [e], or null: shown when the same step held it twice in a row in a comparable situation (same
/// target, step and its source, so the same equipment), or when its step set by hand doesn't fit its plates. Not a
/// loss of strength, never read as one. [kept]: when the user chose to keep the plan; quiet for [stepHintDays].
StepHint? stepHintOf(Store store, Exercise e, {DateTime? now, DateTime? kept}) {
  if (!stepHintEnabled || e.cardio || e.noWeight) return null;
  final at = now ?? DateTime.now();
  if (kept != null && at.difference(kept).inDays < stepHintDays) return null;
  final decisions = [
    for (final s in store.sessions)
      for (final l in s.exercises)
        if (l.name == e.name && l.decision != null) (s.date, l.decision!),
  ]; // newest first
  bool comparable(PlanDecision a, PlanDecision b) =>
      a.outcome == Progression.stepTooLarge &&
      b.outcome == Progression.stepTooLarge &&
      a.step == b.step &&
      a.stepSource == b.stepSource &&
      sameTarget(a.before, b.before);
  final (stepNow, sourceNow) = store.loadStepOf(e);
  // The same equipment still: a step changed since (or plates saved) is a new situation, the old holds don't count.
  final repeated = decisions.length >= 2 &&
      comparable(decisions[0].$2, decisions[1].$2) &&
      (decisions[0].$2.step - stepNow).abs() < 1e-6 &&
      decisions[0].$2.stepSource == sourceNow &&
      at.difference(decisions[1].$1).inDays <= stepHintDays;
  final plates = platesStepOf(e);
  final set = validLoadStep(e.loadStep);
  final conflict = set != null && plates != null && _stepUnloadable(e, set, plates);
  if (!repeated && !conflict) return null;
  return (
    step: stepNow,
    source: sourceNow,
    dates: repeated ? [decisions[1].$1, decisions[0].$1] : const [],
    repeated: repeated,
    // Only a step that differs, and only from a step set by hand: the plates are already the step otherwise.
    platesStep: set != null && plates != null && (plates - set).abs() > 1e-6 ? plates : null,
    conflict: conflict,
  );
}

/// The line under an exercise on the workout card and what a tap on it explains (0.13 B): what finishing would
/// make of the plan, worked out by [Store.previewProgression] (the calculation finishing runs), never a promise of
/// a performance. [hold] when the plan stays. [scenario]: the reps the line assumes for open sets (null: as logged);
/// [needsReserve] when the auto mode waits for the reserve, so the sheet can try 0–4+ without saving an answer.
class NextTarget {
  /// The full sentence, for the sheet and screen readers; [short] for the card, one line.
  final String line;
  final String short;

  /// In a word or two for the card's field: the new target or that it holds.
  String get brief => moved ?? (hold ? tr.fieldHold : line);
  final String? moved;
  final bool hold;
  final List<String> details;
  final List<int?>? scenario;
  final bool needsReserve;
  final StepHint? stepHint;

  const NextTarget(this.line,
      {String? short, this.moved, required this.hold, this.details = const [], this.scenario, this.needsReserve = false, this.stepHint})
      : short = short ?? line;
}

/// A preview resolved for the line: the auto mode without a reserve tries 0–4+ and names the least that raises the
/// weight ([assumed]), else 4+; never silently.
typedef _Resolved = ({ProgressionPreview p, int? assumed});

_Resolved? _resolve(Store store, Session s, ExerciseLog log, List<int?>? reps) {
  final p = store.previewProgression(s, log, reps: reps);
  if (p == null) return null;
  if (p.decision.outcome != Progression.reserveNeeded) return (p: p, assumed: null);
  for (var r = 0; r <= 4; r++) {
    final q = store.previewProgression(s, log, reps: reps, rir: r, setRir: true);
    if (q != null && {Progression.up, Progression.moreReps}.contains(q.decision.outcome)) return (p: q, assumed: r);
  }
  return (p: store.previewProgression(s, log, reps: reps, rir: 4, setRir: true) ?? p, assumed: 4);
}

/// Why the plan holds, in a few words; null when it moves.
String? holdReason(ProgressionPreview p) {
  final d = p.decision, e = p.plan, log = p.log;
  if (!sameTarget(d.before, d.after)) return null;
  return switch (d.outcome) {
    Progression.stepTooLarge => tr.nextHoldStep(weightLabel(d.step)),
    Progression.limit when e.auto && log.rir == 0 => tr.nextHoldNoReserve,
    Progression.limit when log.assisted && !e.noWeight => tr.nextHoldAssistance,
    Progression.limit when !e.auto && !e.up => tr.nextHoldOff,
    Progression.range => tr.nextHoldRange(d.before.maxReps ?? d.before.reps),
    Progression.miss when e.auto => tr.nextHoldMissCount(d.after.fails, autoFails),
    Progression.miss when e.down => tr.nextHoldMissCount(d.after.fails, e.failsToDeload),
    Progression.miss => tr.nextHoldMiss,
    Progression.badDay => tr.nextHoldBadDay,
    Progression.pain => tr.nextHoldPain,
    Progression.lighter => log.weights.any((w) => w < 0) ? tr.progMoreAssistance : tr.nextHoldLighter,
    Progression.fewer => tr.nextHoldFewer,
    Progression.reserveNeeded => tr.nextHoldReserve,
    Progression.override => tr.nextHoldToday,
    Progression.addWeight => tr.nextHoldAddWeight,
    _ => tr.nextHoldLimit,
  };
}

/// What moves ("82,5 kg") or why it holds, without the lead word.
String resultShort(ProgressionPreview p) =>
    holdReason(p) ?? planTargetLabel(p.decision.after, timed: p.log.timed, from: p.decision.before);

/// "Nächstes Mal · 82,5 kg" or "Halten · …" for a worked-out preview.
String resultLabel(ProgressionPreview p) => switch (holdReason(p)) {
      final why? => tr.nextHold(why),
      null => tr.nextLine(planTargetLabel(p.decision.after, timed: p.log.timed, from: p.decision.before)),
    };

/// The auto mode's estimate for the line's sheet: the load the weakest set supports for the goal of the next
/// weight, against the weight one step up. Only where it decided by it: strength with a load and a reserve.
String? estimateLabel(ProgressionPreview p) {
  final e = p.plan, log = p.log, d = p.decision;
  final rir = log.rir;
  if (!e.auto || e.timed || rir == null || log.assisted || log.incomplete) return null;
  if (d.outcome != Progression.up && d.outcome != Progression.stepTooLarge && d.outcome != Progression.bridge) return null;
  if (!log.weights.take(e.sets).every((w) => w > 0)) return null;
  var slack = 0;
  var estimates = e.supportedLoads(log, rir);
  double nextLoad(int i) => e.nextUp(log.weights[i], d.step);
  double headroom(int i) => min(1000, estimates[i]) - nextLoad(i);
  int weakest() => estimates.indexed.map((entry) => entry.$1).reduce((a, b) => headroom(a) <= headroom(b) ? a : b);
  if (d.outcome == Progression.up && headroom(weakest()) < -1e-8) {
    estimates = e.supportedLoads(log, rir, slack: slack = rangeSlackReps); // a range at its limit may start lower
  }
  final limiting = weakest();
  final est = min(1000.0, estimates[limiting]);
  final goal = e.repsPerSet[limiting] - (e.reps - (e.state?.bridgeFrom ?? e.reps)) - slack;
  final next = nextLoad(limiting);
  final rounded = (est * 100).round() / 100;
  return next <= est + 1e-8
      ? tr.nextEstimateFits(goal, weightLabel(rounded), weightLabel(next))
      : tr.nextEstimateAbove(goal, weightLabel(rounded), weightLabel(next));
}

/// What [log] would do to the plan, for the workout card; null for cardio. See [NextTarget].
NextTarget? nextTargetOf(Store store, Session s, ExerciseLog log, {DateTime? now, DateTime? stepKept}) {
  if (!nextTargetEnabled || log.cardio || log.reps.isEmpty) return null;
  final w = store.workouts.where((x) => x.id == s.workoutId).firstOrNull;
  final plan = planEntryOf(w, s.exercises, log);
  if (plan == null) {
    return NextTarget(tr.nextNotInPlan, hold: true, details: [
      if (log.replaces case final r?) tr.insteadOf(r),
      tr.nextNotInPlanDetail,
    ]);
  }
  if (plan.cardio) return null;
  final current = planTargetOf(plan);
  final hint = stepHintOf(store, plan, now: now, kept: stepKept);
  final timed = log.timed;
  final head = [tr.nextDetailCurrent(planTargetLabel(current, timed: timed, full: true))];
  if (log.weightOverride && log.planWeights == null) {
    return NextTarget(tr.nextTodayOnly(planTargetLabel(current, timed: timed, full: true)),
        hold: true, details: [...head, tr.nextDetailTodayOnly, tr.nextDetailNoPromise], stepHint: hint);
  }

  final open = log.reps.contains(null);
  final bottom = open ? [for (final (i, r) in log.reps.indexed) r ?? log.targets[i]] : null;
  final top = open && log.maxReps != null
      ? [for (final (i, r) in log.reps.indexed) r ?? max(log.targets[i], log.maxReps!)]
      : null;
  final atBottom = _resolve(store, s, log, bottom);
  if (atBottom == null) return null;
  final atTop = top == null ? null : _resolve(store, s, log, top);
  // A range: the top when it moves the plan there, else what the bottom does.
  final main = atTop != null && holdReason(atTop.p) == null ? atTop : atBottom;
  final reps = identical(main, atTop) ? top : bottom;

  String condition(List<int?> scenario, int? assumed) {
    final open = [for (final (i, r) in log.reps.indexed) if (r == null) scenario[i]!];
    final goal = open.toSet().length == 1 ? tr.nextIfAll(open.first) : tr.nextIfTargets;
    return assumed == null ? goal : tr.nextWithReserve(goal, rirLabel(assumed, timed: timed));
  }

  final String line, short;
  final bool hold;
  final complete = !open;
  final reserveOpen = complete && main.assumed != null;
  if (reserveOpen) {
    // Done, the reserve not answered: the plan holds until it is; say what an answer would do, never pick one.
    final raises = holdReason(main.p) == null;
    final target = planTargetLabel(main.p.decision.after, timed: timed, from: main.p.decision.before);
    line = raises ? tr.nextReserveOpen(target, rirLabel(main.assumed!, timed: timed)) : tr.nextHold(tr.nextHoldReserve);
    short = raises ? tr.nextReserveOpenShort(target, tr.rirTimedLeft(main.assumed! >= 4 ? '4+' : '${main.assumed}')) : line;
    hold = true;
  } else {
    final base = resultLabel(main.p);
    hold = holdReason(main.p) != null;
    line = reps == null
        ? base
        : hold
            ? tr.nextEvenIf(base, condition(reps, main.assumed))
            : tr.nextIf(base, condition(reps, main.assumed));
    // The card: the hold's reason alone; a move with the sets it takes ("bei 3×8 · 3 Reserve"), the rest in the sheet.
    short = reps == null || hold
        ? base
        : [
            tr.nextShortAt(base, setsLabel([for (final r in reps) r], null, seconds: timed)),
            if (main.assumed case final r?) r == 0 ? rirLabel(0) : tr.rirTimedLeft(r >= 4 ? '4+' : '$r'),
          ].join(' · ');
  }

  final d = main.p.decision;
  final tags = [
    if (isBadDay(s)) ...s.tags.where(badDayTags.contains).map(tagLabel),
    if (s.tags.contains(painTag)) tagLabel(painTag),
  ];
  return NextTarget(
    line,
    short: short,
    moved: hold ? null : planTargetLabel(main.p.decision.after, timed: timed, from: main.p.decision.before),
    hold: hold,
    scenario: open ? reps : null,
    needsReserve: main.assumed != null,
    stepHint: hint,
    details: [
      ...head,
      if (open) top != null && identical(main, atTop) ? tr.nextDetailAssumedTop(log.maxReps!) : tr.nextDetailAssumed,
      tr.nextDetailInputs([
        // An assumed reserve is named as such below, not as if it had been answered.
        lastSummary(main.assumed == null ? main.p.log : ExerciseLog.fromJson(main.p.log.toJson()..remove('rir'))),
        if (main.assumed != null) tr.nextDetailReserveAssumed(rirLabel(main.assumed!, timed: timed)),
        ...tags,
      ].join(' · ')),
      if (!main.p.plan.noWeight) tr.decisionStep(weightLabel(d.step), loadSourceLabel(d.stepSource)),
      tr.nextDetailReason(switch (d.outcome) {
        final o? => progressionLabel(o, main.p.next, d.after),
        null => tr.nextHoldLimit,
      }),
      ?estimateLabel(main.p),
      if (d.outcome == Progression.stepTooLarge && !main.p.plan.auto)
        tr.nextIncrementNoFit(weightLabel(main.p.plan.increment), weightLabel(d.step)),
      if (atTop != null) ...[
        tr.nextDetailIf(setsLabel([for (final r in bottom!) r], null, seconds: timed), resultLabel(atBottom.p)),
        tr.nextDetailIf(setsLabel([for (final r in top!) r], null, seconds: timed), resultLabel(atTop.p)),
      ],
      tr.nextDetailNoPromise,
    ],
  );
}
