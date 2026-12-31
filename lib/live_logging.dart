import 'language.dart';
import 'main.dart' show dayLabel;
import 'model.dart';
import 'pulse_rest.dart';
import 'units.dart';

/// Whether the reps in reserve can be asked for [log] at all: strength sets only, all of them done. No cardio,
/// no holds. With assistance too (since 0.13): kept for the history and the plateau finding, while the
/// progression goes by the target alone there (less assistance once it's met). The one rule the live question,
/// the history editor and the recap share; whether it's asked is up to the setting and the auto mode.
bool rirEligible(ExerciseLog log) =>
    !log.cardio && !log.timed && log.reps.isNotEmpty && log.setsDone == log.reps.length;

/// An exercise's previous result: the training's date and what was logged.
typedef LastResult = ({DateTime date, ExerciseLog log});

/// For each exercise of [current], the most recent earlier training of the same exercise and kind (strength,
/// held or cardio) with at least one set done; [current] itself is left out by id. A swapped-in exercise has its
/// own history under its own name; a renamed one took its history along ([Store.renameExercise]).
Map<String, LastResult> lastResults(Store store, Session current) {
  final histories = store.exerciseHistories(excludeSession: current.id);
  return {
    for (final log in current.exercises)
      if (histories[log.name]?.reversed.where((h) => h.$2.cardio == log.cardio && h.$2.timed == log.timed).firstOrNull
          case (final date, final last))
        log.name: (date: date, log: last),
  };
}

/// One line of a previous result, quiet enough to tell apart from the targets: "80 kg · 5 / 5 / 4 · 1 Wdh.
/// Reserve". The load of the sets done (its span when they differ), the result per set with "–" where one was
/// skipped, seconds for holds; assistance says so.
String lastSummary(ExerciseLog log) {
  if (log.cardio) {
    return [
      if (log.reps.first case final m?) tr.minutes(m),
      if (log.km case final km?) '${distanceNum(km)} $distanceLabel',
    ].join(' · ');
  }
  final done = log.liftedSets.toList();
  final kg = [for (final s in done) s.kg];
  final load = kg.isEmpty || kg.every((w) => w == 0)
      ? null
      : kg.every((w) => w < 0)
          ? tr.withAssistance(_loads([for (final w in kg) -w]))
          : _loads(kg);
  final results = [for (final r in log.reps) r == null || r <= 0 ? '–' : '$r'].join(' / ');
  return [
    ?load,
    log.timed ? '$results s' : results,
    if (log.rir case final r?) rirLabel(r, timed: log.timed),
  ].join(' · ');
}

/// The previous result in a word or two for the small field: the load, without one the results per set.
String lastBrief(ExerciseLog log) {
  if (log.cardio) return lastSummary(log);
  final kg = [for (final s in log.liftedSets) s.kg];
  if (kg.any((w) => w != 0)) return _loads(kg);
  return '${[for (final r in log.reps) r == null || r <= 0 ? '–' : '$r'].join('/')}${log.timed ? ' s' : ''}';
}

/// What an exercise asks for, in one line: "70 kg · 5×5", "10 Min" for cardio.
String targetSummary(ExerciseLog log) => log.cardio
    ? cardioLabel(log.targetReps, log.targetKm)
    : [
        if (log.weights.any((w) => w != 0)) _loads(log.weights),
        setsLabel(log.targets, log.maxReps, seconds: log.timed),
      ].join(' · ');

/// One load, or the span of them when the sets differed ("75–80 kg"); the single sets are in [lastDetail].
String _loads(List<double> kg) {
  final lo = kg.reduce((a, b) => a < b ? a : b), hi = kg.reduce((a, b) => a > b ? a : b);
  return lo == hi ? weightLabel(lo) : '${weightNum(lo)}–${weightLabel(hi)}';
}

/// The previous result in full: its date, then each set at its own position (a skipped set stays where it
/// was, nothing slides up), with its load and reps or seconds.
List<String> lastDetail(LastResult last) {
  final log = last.log;
  String load(double kg) => kg == 0 ? '' : kg < 0 ? '${tr.withAssistance(weightLabel(-kg))} · ' : '${weightLabel(kg)} × ';
  return [
    dayLabel(last.date),
    if (!log.cardio)
      for (final (i, r) in log.reps.indexed)
        tr.lastSet(
          i + 1,
          r == null || r <= 0
              ? tr.lastSetSkipped
              : '${load(i < log.weights.length ? log.weights[i] : 0)}$r${log.timed ? ' s' : ''}',
        ),
  ];
}

/// What a tap on a set changed, captured right before it, so the tap can be taken back without touching
/// anything else: the set (reps, time logged), the reserve asked after it and the rest as it ran before
/// (started, paused, its length, the pulse's recovery hint). Restoring puts the old clock back, so the rest
/// goes on where it was; nothing starts afresh. Lives only on the page: another edit, leaving the page,
/// finishing or a restart drop it.
class LogUndo {
  final String sessionId;
  final ExerciseLog log;
  final int set;
  final int? reps, rir, restSeconds;
  final DateTime? doneAt, restStartedAt, restPausedAt;
  final PulseRest? pulseRest;

  LogUndo.capture(Session s, this.log, this.set)
      : sessionId = s.id,
        reps = log.reps[set],
        doneAt = log.doneAt[set],
        rir = log.rir,
        restSeconds = s.restSeconds,
        restStartedAt = s.restStartedAt,
        restPausedAt = s.restPausedAt,
        pulseRest = s.pulseRest;

  /// Still the same training and exercise (an edit replaces the log, so it no longer matches).
  bool fits(Session s) => s.id == sessionId && s.exercises.any((l) => identical(l, log)) && set < log.reps.length;

  /// Puts the set and the rest back as they were; false (nothing changed) when it no longer fits.
  bool restore(Session s) {
    if (!fits(s)) return false;
    log.reps[set] = reps;
    log.doneAt[set] = doneAt;
    log.rir = rir;
    s
      ..restSeconds = restSeconds
      ..restStartedAt = restStartedAt
      ..restPausedAt = restPausedAt
      ..pulseRest = pulseRest;
    return true;
  }
}

/// One step to take back: the state before it, the exercise asked for its reserve then, and what the bar says.
typedef UndoStep = ({LogUndo snap, ExerciseLog? rirAsk, String text});

/// How long the undo stays offered: eight seconds, longer for someone navigating by screen reader or switch.
Duration undoWindow({required bool accessible}) => Duration(seconds: accessible ? 30 : 8);
