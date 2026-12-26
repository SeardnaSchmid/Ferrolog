import 'dart:math';

import 'package:intl/intl.dart' show DateFormat;

import 'language.dart';
import 'model.dart';
import 'muscles.dart';
import 'units.dart';

/// What the statistics found, for the home card "Dein Training": something to act on, or something
/// that went well. Every finding says where in the statistics it comes from.
enum FindingKind { action, positive }

/// The kinds of findings; for actions the order is their rank, the first wins the top of the card.
enum FindingType {
  weekGoal(FindingKind.action),
  skipped(FindingKind.action),
  balance(FindingKind.action),
  plateau(FindingKind.action),
  record(FindingKind.positive),
  gain(FindingKind.positive),
  milestone(FindingKind.positive),
  month(FindingKind.positive);

  final FindingKind kind;
  const FindingType(this.kind);
}

/// What the button in a finding's sheet does: never more work, at most the same.
enum Fix {
  /// Moves [Finding.exercise] up in [Finding.workout], before the accessories, so it isn't the one left out.
  moveUp,

  /// One set less of [Finding.exercise] in [Finding.workout], an accessory on the side that's ahead.
  dropSet,
}

/// Where the statistics show a finding.
enum StatsView { balance, weeks, exercise, history }

/// A place in the statistics: the view, and in it the pair, the exercise or the trainings to mark.
typedef StatsTarget = ({StatsView view, Pair? pair, String? exercise, List<DateTime> dates});

StatsTarget statsAt(StatsView view, {Pair? pair, String? exercise, List<DateTime> dates = const []}) =>
    (view: view, pair: pair, exercise: exercise, dates: dates);

/// One finding. [title] and [evidence] are the two lines on the home card; [why] and [advice] are for
/// the sheet that actions open (positives go straight to [source]). [id] stays the same while the
/// reason does, so the finding can be put off.
class Finding {
  final String id, title, evidence;
  final FindingType type;
  final String? why, advice;
  final StatsTarget source;

  /// The sheet's button: [fix] for [exercise] in [workout]; none = advice only.
  final Workout? workout;
  final String? exercise;
  final Fix? fix;

  /// How far off within its type, to rank findings of the same type.
  final double weight;

  const Finding(this.id, this.type, this.title, this.evidence,
      {required this.source, this.why, this.advice, this.workout, this.exercise, this.fix, this.weight = 0});

  FindingKind get kind => type.kind;
}

/// Training advice (skipped, balance, plateau) waits for a baseline: this many trainings over at
/// least two weeks, so a first week doesn't flood a new user.
const baselineTrainings = 6;

/// At most one piece of training advice at a time, and a new one at most every [advicePause] after
/// the last was acted on or put off. The weekly goal and positives don't count.
const advicePause = Duration(days: 7);

/// Ids of findings that count as training advice, for [advicePause].
bool isAdvice(String id) => id.startsWith('skipped:') || id.startsWith('balance:') || id.startsWith('plateau:');

/// Everything the statistics found right now, ranked: actions first (weekly goal, then at most one
/// piece of advice: skipped before balance before plateau, the furthest off first), then positives of
/// the last training. [sessions] newest first; [snoozed]: id → put off until; [lastAdvice]: when the
/// last advice was acted on or put off. Nothing while a training runs is the caller's business.
List<Finding> findings(List<Session> sessions, List<Workout> workouts, DateTime now,
    {int perWeek = 3, Map<String, DateTime> snoozed = const {}, DateTime? lastAdvice}) {
  if (sessions.isEmpty) return [];
  bool off(Finding f) => snoozed[f.id]?.isAfter(now) ?? false;
  final result = <Finding>[];

  if (_weekGoal(sessions, now, perWeek) case final f? when !off(f)) result.add(f);

  if (lastAdvice == null || now.difference(lastAdvice) >= advicePause) {
    final recent = [for (final s in sessions) if (now.difference(s.date).inDays < balanceDays) s];
    final baseline = sessions.length >= baselineTrainings && now.difference(sessions.last.date).inDays >= 14;
    // The balance over the same four weeks as the balance card, so the numbers match there.
    final balance =
        baseline ? _balance(recent, workouts, weeksCoveredBy(sessions, now, days: balanceDays)) : <Finding>[];
    final advice = [
      ..._skipped(recent, workouts),
      ...balance,
      ..._plateaus(sessions, workouts),
    ]..sort((a, b) => a.type != b.type ? a.type.index.compareTo(b.type.index) : b.weight.compareTo(a.weight));
    if (advice.where((f) => !off(f)).firstOrNull case final f?) result.add(f);
  }

  result.addAll(_positives(sessions, now).where((f) => !off(f)));
  return result;
}

/// What the home card shows: the top action, if any, and up to two lines below it, positives first.
(Finding?, List<Finding>) homeSelection(List<Finding> all) {
  final top = all.where((f) => f.kind == FindingKind.action).firstOrNull;
  final rest = [for (final f in all) if (f != top) f]
    ..sort((a, b) => a.kind == b.kind ? 0 : (a.kind == FindingKind.positive ? -1 : 1));
  return (top, rest.take(2).toList());
}

/// "6", "6,5" / "6.5": a number with at most one decimal.
String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : decimal(v.toStringAsFixed(1));

/// "2.11." / "11/2"
String _date(DateTime d) => DateFormat.Md(appLocale.languageCode).format(d);

// ---------------------------------------------------------------------------------------------------
// Actions

/// The weekly goal, only when the days left get tight and it can still be made, one training a day.
/// Not in the week of the very first training, and today counts no more once trained.
Finding? _weekGoal(List<Session> sessions, DateTime now, int perWeek) {
  final monday = mondayOf(now);
  final done = trainingDays([for (final s in sessions) if (!s.date.isBefore(monday)) s.date]).length;
  final needed = perWeek - done;
  final trainedToday = sessions.any((s) => !s.date.isBefore(DateTime(now.year, now.month, now.day)));
  final daysLeft = 8 - now.weekday - (trainedToday ? 1 : 0);
  final firstWeek = !sessions.last.date.isBefore(monday);
  if (firstWeek || needed <= 0 || needed > daysLeft || needed < daysLeft - 1) return null;
  final when = daysLeft > 1
      ? tr.weekDaysLeft(daysLeft)
      : trainedToday
          ? tr.weekTomorrowLast
          : tr.weekTodayLast;
  return Finding('week:${monday.year}-${monday.month}-${monday.day}', FindingType.weekGoal,
      tr.weekTitle(needed),
      tr.weekEvidence(done, perWeek, when),
      why: tr.weekWhy(perWeek),
      advice: daysLeft > 1 ? tr.weekAdviceDays : trainedToday ? tr.weekAdviceTomorrow : tr.weekAdviceToday,
      source: statsAt(StatsView.weeks));
}

/// Where the exercise at [index] goes when moved up: an accessory after the warm-up and all main lifts, before the
/// first other accessory; a main lift right after the main lifts before it, so ahead of accessories it stands behind.
/// Not below [index] when there's nothing to gain.
int earlierSlot(Workout w, int index) {
  bool main(Exercise e) => !e.cardio && heavyLifts.contains(catalogueName(e.name));
  final lastMain = main(w.exercises[index])
      ? w.exercises.take(index).toList().lastIndexWhere(main)
      : w.exercises.lastIndexWhere(main);
  final i = w.exercises.indexWhere((e) => !e.cardio, lastMain + 1);
  return i < 0 ? w.exercises.length : i;
}

/// Exercises with no logged sets at least twice in [recent] (four weeks) that are still planned.
/// An entry without the exercise says little when another entry of the same plan and day has it, and either this one
/// is sparse or the two share no logged exercise (one workout split over two entries). Ignore that omission, without
/// merging workouts or changing history.
List<Finding> _skipped(List<Session> recent, List<Workout> workouts) {
  final planned = {for (final w in workouts) for (final e in w.exercises) if (!e.cardio) e.name};
  DateTime day(Session s) => DateTime(s.date.year, s.date.month, s.date.day);
  Set<String> doneIn(Session s) => {for (final e in s.exercises) if (!e.cardio && e.setsDone > 0) e.name};
  final entries = <(String, DateTime), List<(Session, Set<String>)>>{};
  for (final s in recent) {
    (entries[(s.workoutId, day(s))] ??= []).add((s, doneIn(s)));
  }
  final skips = <String, List<Session>>{}, trained = <String, int>{};
  for (final s in recent) {
    final strength = s.exercises.where((e) => !e.cardio && !e.added).toList();
    final done = doneIn(s);
    final slotsDone = strength.where((e) => e.setsDone > 0).length;
    final sparse = slotsDone * 2 < strength.length;
    for (final name in strength.map((e) => e.name).toSet().where(planned.contains)) {
      final missing = !done.contains(name);
      final elsewhere = entries[(s.workoutId, day(s))]!.any((other) =>
          !identical(other.$1, s) && other.$2.contains(name) && (sparse || other.$2.intersection(done).isEmpty));
      if (missing && (done.isEmpty || elsewhere)) continue;
      trained[name] = (trained[name] ?? 0) + 1;
      if (missing) (skips[name] ??= []).add(s);
    }
  }
  final result = <Finding>[];
  for (final MapEntry(key: name, value: ss) in skips.entries) {
    if (ss.length < 2) continue;
    final n = ss.length, of = trained[name]!;
    bool lastIn(Session s) => s.exercises.lastWhere((e) => !e.cardio).name == name;
    final atEnd = ss.where(lastIn).length;
    final end = atEnd == n ? tr.skippedEndAlways : atEnd * 2 >= n ? tr.skippedEndMostly : '';
    // The observation belongs to the exercise. A reorder applies to one plan, so require a
    // repeated pattern in that plan and don't pick arbitrarily between eligible plans.
    final missesByPlan = <String, int>{};
    for (final s in ss) {
      missesByPlan.update(s.workoutId, (count) => count + 1, ifAbsent: () => 1);
    }
    final movable = workouts.where((w) {
      final i = w.exercises.indexWhere((e) => e.name == name);
      return i >= 0 && (missesByPlan[w.id] ?? 0) >= 2 && earlierSlot(w, i) < i;
    });
    final w = movable.length == 1 ? movable.single : null;
    result.add(Finding('skipped:$name', FindingType.skipped, tr.skippedTitle(name, n), tr.skippedEvidence(end),
        why: tr.skippedWhy(n, of, end),
        advice: w != null ? tr.skippedAdviceMove(name) : tr.skippedAdvice(name),
        source: statsAt(StatsView.exercise, exercise: name, dates: [for (final s in ss) s.date]),
        workout: w,
        exercise: name,
        fix: w != null ? Fix.moveUp : null,
        weight: n / of));
  }
  return result;
}

/// What trains the side of a pair that falls behind (catalogue names), the exercise to suggest when none
/// is planned (shown as is, or in the app's language where it names two), and extra words for the advice
/// where one exercise covers more than its pair.
(List<String>, String, String) _remedy(Pair p, int side) => switch ((p, side)) {
      (Pair.pushPullFlat, 1) => (['Langhantelrudern', 'Kurzhantelrudern', 'Kabelrudern'], exerciseLabel('Kurzhantelrudern'), ''),
      (Pair.pushPullFlat, _) => (['Bankdrücken', 'Kurzhantel-Bankdrücken', 'Dips'], exerciseLabel('Kurzhantel-Bankdrücken'), ''),
      (Pair.pushPullOverhead, 0) => (['Schulterdrücken', 'Kurzhantel-Schulterdrücken'], exerciseLabel('Schulterdrücken'), ''),
      (Pair.pushPullOverhead, _) => (['Klimmzüge', 'Latzug'], exerciseLabel('Latzug'), ''),
      (Pair.rearDelts, 0) => (['Schulterdrücken', 'Frontheben'], exerciseLabel('Schulterdrücken'), ''),
      (Pair.rearDelts, _) => (['Face Pulls', 'Reverse Butterfly'], tr.remedyRearDelts, tr.remedyNoteRearDelts),
      (Pair.quadsHamstrings, 0) => (['Kniebeuge', 'Beinpresse', 'Bulgarian Split Squat'], exerciseLabel('Beinpresse'), ''),
      (Pair.quadsHamstrings, _) =>
        (['Rumänisches Kreuzheben', 'Nordic Curls', 'Beinbeuger'], exerciseLabel('Nordic Curls'), ''),
      (Pair.rotators, 0) => (['Bankdrücken', 'Schulterdrücken'], exerciseLabel('Bankdrücken'), ''),
      (Pair.rotators, _) => (['Face Pulls'], exerciseLabel('Face Pulls'), tr.remedyNoteExternal),
      (Pair.core, 0) => (['Crunches', 'Plank', 'Ab Wheel'], tr.remedyAbs, ''),
      (Pair.core, _) => (['Rückenstrecker', 'Kreuzheben'], exerciseLabel('Rückenstrecker'), ''),
    };

/// What to do about a pair off its guide, by cause, never adding work:
/// - planned evenly but sets left out on the side behind: plan it earlier;
/// - planned that way, with an accessory on the side ahead: one set less there ([Fix.dropSet]);
/// - else the main lifts stay as planned and the side behind is named, or suggested when nothing
///   in the plan trains it.
/// Null when the pair is balanced. Shared by the finding and the balance card, so both say the same.
({String advice, Workout? workout, String? exercise, Fix? fix})? balanceAdvice(
    Balance b, List<Session> recent, List<Workout> workouts) {
  final behind = b.laggingSide;
  if (behind == null) return null;
  final behindLabel = behind == 1 ? b.b : b.a;
  final planned = [0.0, 0.0], done = [0.0, 0.0];
  for (final s in recent) {
    for (final e in s.exercises) {
      if (e.cardio) continue;
      final (a, bb) = shareOf(b.pair, e.name);
      planned[0] += e.reps.length * a;
      planned[1] += e.reps.length * bb;
      done[0] += e.setsDone * a;
      done[1] += e.setsDone * bb;
    }
  }
  final plannedRatio = planned[0] == 0 ? double.infinity : planned[1] / planned[0];
  if (done[behind] < planned[behind] && plannedRatio >= b.low && plannedRatio <= b.high) {
    return (
      advice: tr.balanceAdviceEarlier(appLocale.languageCode == 'de'
          ? '${behindLabel[0].toUpperCase()}${behindLabel.substring(1)}'
          : behindLabel),
      workout: null, exercise: null, fix: null,
    );
  }
  final ahead = 1 - behind;
  // Only exercises that train just that side: a row is no lever for the core.
  bool only(String name, int side) => shareOf(b.pair, name) == (side == 0 ? (1.0, 0.0) : (0.0, 1.0));
  final accessory = [
    for (final w in workouts)
      for (final e in w.exercises)
        if (!e.cardio && e.sets > 1 && !heavyLifts.contains(catalogueName(e.name)) && only(e.name, ahead)) (w, e),
  ].firstOrNull;
  if (accessory case (final w, final e)?) {
    return (
      advice: tr.balanceAdviceDrop(e.name, w.name),
      workout: w, exercise: e.name, fix: Fix.dropSet,
    );
  }
  final (specific, suggest, note) = _remedy(b.pair, behind);
  final trains = [
    for (final w in workouts)
      for (final e in w.exercises)
        if (!e.cardio && (only(e.name, behind) || specific.contains(catalogueName(e.name)))) e.name,
  ];
  final group = behind == 1 ? b.pair.bObject : b.pair.aObject;
  return (
    advice: trains.isNotEmpty
        ? tr.balanceAdviceKeep(trains.first)
        : suggest.isEmpty
            ? tr.balanceAdviceNothing(group)
            : tr.balanceAdviceSuggest(group, suggest, note),
    workout: null, exercise: null, fix: null,
  );
}

/// Opposing pairs off their guide range over [recent] ([balanceDays], [weeks] long), with the advice of
/// [balanceAdvice].
List<Finding> _balance(List<Session> recent, List<Workout> workouts, double weeks) {
  final result = <Finding>[];
  for (final b in balances(recent, weeks: weeks)) {
    final lagging = b.lagging;
    if (lagging == null) continue;
    final advice = balanceAdvice(b, recent, workouts)!;
    final range = guideRange(b.low, b.high);
    // The ratio first, so a narrow screen cuts the counts, not it.
    final ratio = b.ratio.isFinite ? '${(b.ratio * 100).floor()} %' : '–';
    final evidence = tr.balanceEvidence(ratio, b.aGroup, _num(b.aValue), b.bGroup, _num(b.bValue));
    final why = tr.balanceWhy('${b.a[0].toUpperCase()}${b.a.substring(1)}', b.b, range,
        b.pair.note == null ? '' : ', ${b.pair.note}');
    final gap = b.ratio < b.low ? (b.ratio == 0 ? 99.0 : b.low / b.ratio) : b.ratio / b.high;
    result.add(Finding('balance:${b.pair.name}', FindingType.balance, tr.balanceTitle(lagging), evidence,
        why: why, advice: advice.advice, source: statsAt(StatsView.balance, pair: b.pair),
        workout: advice.workout, exercise: advice.exercise, fix: advice.fix, weight: gap));
  }
  return result;
}

/// What the recorded evidence says held an exercise at one weight, see [plateauCause].
enum PlateauCause { loadStep, reserveMissing, missed, increaseOff }

/// Why [e] stayed at [at] over [recent] (its last three complete logs, newest first), from what was recorded: the
/// load step held it at least twice ([Progression.stepTooLarge]), the auto mode waited for a reserve at least twice
/// ([Progression.reserveNeeded]), a set was missed or done lighter, or the increase is off in the fixed mode while
/// every target was met. Null when nothing recorded explains it (then there's no finding: a weight held on purpose
/// in the auto mode, say, is no plateau).
PlateauCause? plateauCause(Exercise e, List<ExerciseLog> recent, double at) {
  final outcomes = [for (final l in recent) l.decision?.outcome ?? l.progression];
  if (outcomes.where((o) => o == Progression.stepTooLarge).length >= 2) return PlateauCause.loadStep;
  if (outcomes.where((o) => o == Progression.reserveNeeded).length >= 2) return PlateauCause.reserveMissing;
  if (recent.any((l) => !l.succeeded || l.weights.any((kg) => kg < at))) return e.up || e.auto ? PlateauCause.missed : null;
  if (!e.up && !e.auto) return PlateauCause.increaseOff;
  return null;
}

/// "100–150 %" or "ab 60 %", the guide range as the card and the findings write it.
String guideRange(double low, double high) =>
    high.isFinite ? '${(low * 100).round()}–${(high * 100).round()} %' : tr.guideFrom((low * 100).round());

/// Planned exercises with weight stuck: the last three complete logs at the same weight, no more reps at that weight
/// than three trainings ago (a range climbing in reps is no plateau), no increase planned, and a cause in the
/// recorded evidence ([PlateauCause]): a set missed or done lighter, the load step holding it twice (an equipment
/// limit, not a loss of strength), the reserve left unanswered in the auto mode, or the increase switched off on
/// purpose. Never a diagnosis of fatigue: a missed target or the pulse alone says nothing about why.
List<Finding> _plateaus(List<Session> sessions, List<Workout> workouts) {
  final result = <Finding>[];
  final seen = <String>{};
  for (final w in workouts) {
    for (final e in w.exercises) {
      if (e.cardio || e.timed || e.weight == 0 || !seen.add(e.name)) continue;
      final logs = [
        for (final s in sessions)
          for (final l in s.exercises)
            if (l.name == e.name && !l.incomplete) (s.date, l),
      ]; // newest first
      if (logs.length < 3) continue;
      final at = logs.first.$2.weight;
      final stuck = logs.takeWhile((x) => x.$2.weight == at).toList();
      if (stuck.length < 3 || e.weight > at) continue;
      final last3 = stuck.take(3).toList().reversed;
      // Reps at the full weight: a set dropped back doesn't count as more.
      int full(ExerciseLog l) => [for (final (i, r) in l.reps.indexed) if (l.weights[i] >= at) r ?? 0].fold(0, (a, b) => a + b);
      final cause = plateauCause(e, [for (final (_, l) in stuck.take(3)) l], at);
      if (cause == null) continue;
      if (cause == PlateauCause.missed && full(stuck.first.$2) > full(stuck[2].$2)) continue; // still more reps
      String sets(ExerciseLog l) => [
            for (final (i, r) in l.reps.indexed)
              r == null ? '–' : l.weights[i] < at ? '$r @ ${weightNum(l.weights[i])}' : '$r',
          ].join(' · ');
      final lighter = stuck.first.$2.weights.any((x) => x < at);
      // The reserve answered after the last set, where asked: reps left means the weight isn't the limit;
      // twice at the limit means it is.
      final reserve = stuck.first.$2.rir;
      final limit = stuck.take(2).every((x) => x.$2.rir == 0);
      final deload = e.down
          ? tr.plateauDeloadAfter(e.failsToDeload, e.fails)
          : tr.plateauDeloadOff;
      final outcomes = [for (final (_, l) in stuck.take(3)) l.decision?.outcome ?? l.progression];
      final heldByStep = outcomes.where((o) => o == Progression.stepTooLarge).length;
      final steps = [
        for (final (_, l) in stuck.take(3))
          if (l.decision?.outcome == Progression.stepTooLarge) l.decision!.step,
      ];
      final missed = stuck.take(3).where((x) => !x.$2.succeeded || x.$2.weights.any((kg) => kg < at)).length;
      result.add(Finding('plateau:${e.name}', FindingType.plateau,
          cause == PlateauCause.increaseOff ? tr.plateauTitleOff(e.name, weightLabel(at)) : tr.plateauTitle(e.name, weightLabel(at)),
          tr.plateauEvidence(stuck.length),
          why: [
            for (final (d, l) in last3) '${_date(d)}: ${sets(l)}',
            switch (cause) {
              PlateauCause.loadStep => steps.length == heldByStep && steps.toSet().length == 1
                  ? tr.plateauCauseStep(heldByStep, weightLabel(steps.first))
                  : tr.plateauCauseStepUnknown(heldByStep),
              PlateauCause.reserveMissing =>
                tr.plateauCauseReserve(outcomes.where((o) => o == Progression.reserveNeeded).length),
              PlateauCause.increaseOff => tr.plateauCauseOff,
              PlateauCause.missed => tr.plateauCauseMissed(missed),
            },
            if (cause == PlateauCause.missed) ...[
              if (lighter) tr.plateauLighter,
              if (reserve != null && reserve >= 2) tr.plateauReserve(reserve >= 4 ? tr.plateauReserveMany : '$reserve'),
              if (limit) tr.plateauLimit,
              deload,
            ],
          ].join('\n'),
          advice: switch (cause) {
            PlateauCause.loadStep => tr.plateauAdviceStep,
            PlateauCause.reserveMissing => tr.plateauAdviceReserve,
            PlateauCause.increaseOff => tr.plateauAdviceOff,
            PlateauCause.missed => reserve != null && reserve >= 2
                ? tr.plateauAdviceTechnique
                : limit
                    ? tr.plateauAdviceDeload
                    : tr.plateauAdviceHold,
          },
          source: statsAt(StatsView.exercise, exercise: e.name, dates: [for (final (d, _) in stuck) d]),
          exercise: e.name,
          // On purpose ranks last among plateaus.
          weight: cause == PlateauCause.increaseOff ? 0 : stuck.length.toDouble()));
    }
  }
  return result;
}

// ---------------------------------------------------------------------------------------------------
// Positives: what the last training brought; they stand until the next one.

List<Finding> _positives(List<Session> sessions, DateTime now) {
  final result = <Finding>[];
  final last = sessions.first;
  List<(DateTime, ExerciseLog)> logsOf(String name, Iterable<Session> from) => [
        for (final s in from)
          for (final e in s.exercises)
            if (e.name == name && e.setsDone > 0) (s.date, e),
      ];

  // A record: heavier than ever before (not on an exercise's first training); the heaviest one.
  (String, double)? record;
  for (final l in last.exercises) {
    final kg = l.topLoad; // heaviest set done, not planned
    if (l.cardio || kg <= 0) continue;
    final before = [for (final (_, x) in logsOf(l.name, sessions.skip(1))) if (x.topLoad > 0) x.topLoad];
    if (before.isNotEmpty && kg > before.reduce(max) && kg > (record?.$2 ?? 0)) {
      record = (l.name, kg);
    }
  }
  if (record case (final name, final kg)?) {
    result.add(Finding('record:$name:${last.date.toIso8601String()}', FindingType.record,
        tr.recordTitle(name, weightLabel(kg)), tr.recordEvidence,
        source: statsAt(StatsView.exercise, exercise: name, dates: [last.date])));
  }

  // Progress over 90 days, where the last training moved it: the biggest relative gain.
  final window = [for (final s in sessions) if (now.difference(s.date).inDays <= 90) s];
  (String, double, double, DateTime)? gain;
  for (final l in last.exercises) {
    final kg = l.topLoad;
    if (l.cardio || kg <= 0 || l.name == record?.$1) continue;
    final logs = [for (final x in logsOf(l.name, window)) if (x.$2.topLoad > 0) x];
    if (logs.isEmpty) continue;
    final (since, first) = logs.last;
    if (kg > first.topLoad && (gain == null || kg / first.topLoad > gain.$3 / gain.$2)) {
      gain = (l.name, first.topLoad, kg, since);
    }
  }
  if (gain case (final name, final from, final to, final since)?) {
    result.add(Finding('gain:$name:${last.date.toIso8601String()}', FindingType.gain,
        tr.gainTitle(name, weightNum(from), weightLabel(to)), tr.since(_date(since)),
        source: statsAt(StatsView.exercise, exercise: name, dates: [since, last.date])));
  }

  const marks = [10, 25, 50, 75, 100, 150, 200, 250, 300, 400, 500];
  if (marks.contains(sessions.length)) {
    result.add(Finding('milestone:${sessions.length}', FindingType.milestone, tr.milestoneTitle(sessions.length),
        tr.since(DateFormat.yMd(appLocale.languageCode).format(sessions.last.date)), source: statsAt(StatsView.history)));
  }

  // A record month, broken by the last training.
  final perMonth = <int, int>{};
  for (final s in sessions) {
    perMonth.update(s.date.year * 12 + s.date.month, (n) => n + 1, ifAbsent: () => 1);
  }
  final key = last.date.year * 12 + last.date.month;
  final thisMonth = perMonth.remove(key) ?? 0;
  if (perMonth.isNotEmpty && thisMonth == perMonth.values.reduce(max) + 1) {
    result.add(Finding('month:$key', FindingType.month, tr.monthTitle(thisMonth), tr.monthEvidence,
        source: statsAt(StatsView.history, dates: [last.date])));
  }
  return result;
}
