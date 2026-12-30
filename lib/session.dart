import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'language.dart';
import 'live_logging.dart';
import 'main.dart';
import 'model.dart';
import 'plates_sheet.dart';
import 'pulse_live.dart';
import 'pulse_rest.dart';
import 'pulse_sensor.dart';
import 'recap.dart';
import 'timing.dart';
import 'training_pulse.dart';
import 'edit.dart';
import 'loading.dart';
import 'next_target.dart';
import 'next_target_sheet.dart';
import 'units.dart';

final _activeTrainingPulse = TrainingPulse(
  store,
  simulated: () => simulatedPulseEnabled,
);

const _pulseAfterSet = 150;
const _secondsPerBeatDrop = 4;

/// How often the page built its previous results from the history (see [lastResults]); for tests.
@visibleForTesting
int lastResultLookups = 0;

/// How often the page worked out a line "Nächstes Mal" (see [nextTargetOf]); for tests.
@visibleForTesting
int nextTargetLookups = 0;

bool get simulatedPulseEnabled => prefs.getBool('demo.simulatedPulse') ?? false;

int _simulatedBpm(int restElapsed) =>
    max(78, _pulseAfterSet - max(0, restElapsed) ~/ _secondsPerBeatDrop);

/// A visual advisory after the planned pause, never a timer or signal deadline.
bool showPulseRecovery(Session session, int plannedLeft) {
  final planned = session.restSeconds ?? 0;
  if (plannedLeft > 0 || plannedLeft <= -planned) return false;
  return simulatedPulseEnabled
      ? _simulatedBpm(planned - plannedLeft) >= pulseRestThreshold
      : session.pulseRest?.pending == true;
}

/// Live training: tap a set circle to log it (first tap = target reps, each
/// further tap one rep less, then back to empty). A rest timer runs after each set, in the live strip on top.
class SessionPage extends StatefulWidget {
  final Session session;
  const SessionPage(this.session, {super.key, this.pulseRecorder});

  @visibleForTesting
  final TrainingPulse? pulseRecorder;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Session get s => widget.session;
  late final pulseRecorder = widget.pulseRecorder ?? _activeTrainingPulse;
  PulseMonitor get pulse => pulseRecorder.monitor;
  bool choosingPulse = false;

  // The rest lives in the session, so it survives leaving the page and the app being killed.
  DateTime? get lastSetAt => s.restStartedAt;
  set lastSetAt(DateTime? t) {
    s.restStartedAt = t;
    if (t == null) s.pulseRest = null;
  }
  DateTime? get pausedAt => s.restPausedAt;
  set pausedAt(DateTime? t) => s.restPausedAt = t;
  int get restTarget => s.restSeconds ?? 0;
  set restTarget(int seconds) => s.restSeconds = seconds;
  ExerciseLog? touched; // highlighted: the exercise last logged or edited

  /// The exercise whose last set was just logged, while its card asks how many reps were left; see
  /// [askRir]. Only on this page: an answer or the next set tapped and the question is gone.
  ExerciseLog? rirAsk;

  /// Whether the reserve is asked after an exercise's last set: a setting, off unless switched on, and
  /// always for an exercise in auto mode, which steers by it; only where [rirEligible].
  bool askRir(ExerciseLog log) =>
      ((prefs.getBool('session.askRir') ?? false) || autoRir(s, log)) && rirEligible(log);

  void answerRir(ExerciseLog log, int rir) {
    dropUndo();
    setState(() {
      log.rir = rir;
      rirAsk = null;
    });
    store.saveActive(s);
  }

  /// Estimates from the trainings before this one; they don't change while training.
  final pace = currentPace();

  /// Each exercise's previous result by name, built from the history once and again only when the history
  /// changed ([Store.revision]), never on a tick or a pulse sample.
  (int, Map<String, LastResult>)? _last;
  Map<String, LastResult> get lastByName {
    if (_last case (final revision, final map) when revision == store.revision) return map;
    lastResultLookups++;
    final map = lastResults(store, s);
    _last = (store.revision, map);
    return map;
  }

  /// Each exercise's line "Nächstes Mal", worked out again only when something it goes by changed: the sets, the
  /// weights, the reserve, a weight for today or for the plan, the tags, the stored plan and history
  /// ([Store.revision]), the unit or the language; never on a tick or a pulse sample.
  final _next = <ExerciseLog, (String, NextTarget?)>{};
  NextTarget? nextOf(ExerciseLog log) {
    final key = '${store.revision}|${log.reps}|${log.weights}|${log.rir}|${log.weightOverride}|${log.planWeights}|'
        '${s.tags}|${unit.value}|${appLocale.languageCode}|${s.exercises.length}';
    if (_next[log] case (final k, final n) when k == key) return n;
    nextTargetLookups++;
    final n = nextTargetOf(store, s, log, stepKept: stepHintKept(log.name));
    _next[log] = (key, n);
    return n;
  }

  /// "Ausrüstung prüfen", confirmed: the exercise takes the step of its plates in every workout, and so does this
  /// training (its own copy of the step goes).
  Future<void> usePlatesStep(ExerciseLog log) async {
    dropUndo();
    await store.updateExercise(log.name, (e) => e.loadStep = null);
    if (!mounted || !s.exercises.contains(log)) return;
    final fresh = ExerciseLog.fromJson(log.toJson()..remove('loadStep'));
    setState(() {
      if (rirAsk == log) rirAsk = fresh;
      replaceLog(log, [fresh]);
    });
    await store.saveActive(s);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr.reviewApplied(weightLabel(store.loadStepOf(planOf(fresh) ?? exerciseOf(fresh)).$1)))));
    }
  }

  /// Exercises whose previous result is opened to the single sets.
  final openLast = <String>{};

  /// Done exercises opened by hand again; they stay open through ticks and scrolling.
  final openDone = <ExerciseLog>{};

  /// What to take back, the newest step last: logging a set, then the taps lowering its reps, together one step
  /// (5 → 4 → 3 goes back to 5, not to 4). At most those two, always of one set, see [LogUndo].
  final undoSteps = <UndoStep>[];

  /// When the undo was last offered or used; it expires [undoTime] later.
  DateTime undoAt = DateTime.now();

  LogUndo? get undo => undoSteps.lastOrNull?.snap;
  bool get undoExpired => DateTime.now().difference(undoAt) > undoTime;

  Duration get undoTime => undoWindow(accessible: MediaQuery.maybeAccessibleNavigationOf(context) ?? false);

  /// Another edit, leaving or finishing: the tap can't be taken back any more.
  void dropUndo() {
    if (undoSteps.isEmpty) return;
    undoSteps.clear();
    if (mounted) setState(() {});
  }

  /// Offers to take back the tap captured in [snap], for [undoTime], in a bar at the bottom of the page. A tap
  /// lowering a set just logged or lowered joins what's offered for it; any other tap starts over.
  void offerUndo(LogUndo snap, ExerciseLog? askBefore, String text) {
    setState(() {
      final last = undo;
      final goesOn =
          last != null && !undoExpired && snap.reps != null && identical(last.log, snap.log) && last.set == snap.set;
      if (!goesOn) undoSteps.clear();
      if (goesOn && last.reps != null) {
        final first = undoSteps.removeLast(); // still back to the reps before the first of these taps
        undoSteps.add((snap: first.snap, rirAsk: first.rirAsk, text: text));
      } else {
        undoSteps.add((snap: snap, rirAsk: askBefore, text: text));
      }
      undoAt = DateTime.now();
    });
  }

  /// Puts the set and the rest back as before the step: the rest runs on by its old clock, no beep is
  /// repeated, pulse samples stay. Lowered reps taken back, the logging itself can still go too.
  void undoLast(LogUndo snap) {
    if (!mounted || undo != snap || store.active != s) return;
    final expired = undoExpired;
    final ask = undoSteps.removeLast().rirAsk;
    var restored = false;
    setState(() {
      if (expired || !snap.restore(s)) {
        undoSteps.clear();
        return;
      }
      undoAt = DateTime.now();
      restored = true;
      touched = snap.log;
      rirAsk = ask;
      beepLeft = lastSetAt == null ? null : restLeft; // count on from here: marks passed stay quiet
    });
    if (restored) store.saveActive(s);
  }

  /// A timed set, hands-free: a tap starts a lead-in of [leadIn] seconds to pick up the weights, so
  /// [start] lies ahead until "go"; then it counts up and is logged by itself at the top of the range
  /// (the target without one), with a signal at go, at the bottom of a range and at the end. A tap
  /// while held logs the seconds so far, a tap during the lead-in cancels.
  ({ExerciseLog log, int set, DateTime start})? hold;
  bool holdGo = false, holdLow = false;

  /// Seconds held at the last tick, to count the lead-in down like the rest.
  int? beepHeld;

  static int get leadIn => prefs.getInt('timed.leadIn') ?? 10;

  /// Seconds held so far; negative during the lead-in.
  int heldOf(({ExerciseLog log, int set, DateTime start}) h) =>
      (DateTime.now().difference(h.start).inMilliseconds / 1000).floor();

  /// The seconds a timed set aims for at least, and at most (the top of the range).
  (int, int) holdRange(ExerciseLog log, int set) =>
      (log.targets[set], max(log.targets[set], log.maxReps ?? 0));

  /// One key per exercise card, to scroll a card back into view.
  final cardKeys = <ExerciseLog, GlobalKey>{};

  /// Seconds of rest left at the last tick, to beep at each countdown mark once.
  int? beepLeft;
  late final Timer ticker = Timer.periodic(const Duration(seconds: 1), (_) {
    // Ended elsewhere (finished automatically after a long break, see Store.autoFinish): close.
    if (store.active != s) {
      ticker.cancel();
      if (mounted) Navigator.pop(context);
      return;
    }
    // Timed set: the lead-in counts down (double at 10, 3, 2, 1, long at go), a signal at the bottom
    // of a range; at the top it's done, with a signal too.
    if (hold case final h?) {
      final held = heldOf(h);
      final (low, top) = holdRange(h.log, h.set);
      final before = beepHeld ?? held;
      beepHeld = held;
      if (!holdGo && held >= 0) {
        holdGo = true;
        restAlert();
      } else if (held < 0) {
        if (leadInBeep(-before, -held) case final beep?) restAlert(beep);
      }
      if (top > low && !holdLow && held >= low) {
        holdLow = true;
        restAlert();
      }
      if (held >= top) {
        setState(endHold);
        store.saveActive(s);
        restAlert();
      }
    }
    // Rest countdown: double beep at 30 and 15 s, higher at 3, 2, 1, long at 0, each vibrating, as configured.
    if (lastSetAt != null && pausedAt == null) {
      if (!simulatedPulseEnabled) pulseRecorder.refreshRecovery(s);
      final left = restLeft;
      if (restBeep(beepLeft ?? left, left) case final beep?) {
        restAlert(beep, left);
      }
      beepLeft = left;
    }
    if (simulatedPulseEnabled) {
      unawaited(store.recordActivePulse(s, currentBpm!, DateTime.now()));
    }
    if (undo != null && undoExpired) dropUndo();
    setState(() {}); // rest timer and elapsed minutes
  });

  /// The heart rate now: the sensor's, or the simulated one in the demo.
  int? get currentBpm => simulatedPulseEnabled
      ? switch (s.restLeft(DateTime.now())) {
          final left? => _simulatedBpm(restTarget - left),
          null => hold != null ? 128 : 78,
        }
      : pulse.bpm;

  /// Seconds of rest left; negative once the rest is over.
  int get restLeft => s.restLeft(DateTime.now())!;

  void resetPulseRest() {
    s.pulseRest = null;
    if (!simulatedPulseEnabled) pulseRecorder.refreshRecovery(s);
    beepLeft = restLeft;
  }

  void pulseChanged() {
    if (mounted && store.active == s) setState(() {});
  }

  Future<void> choosePulse() async {
    final picker = pulseRecorder.beginSensorPick(s);
    if (picker == null) return;
    setState(() => choosingPulse = true);
    try {
      if (pulse.trying) await pulse.disconnect();
      if (!mounted) return;
      final selected = await pickPulseSensor(context);
      if (!mounted || selected == null || store.active != s) return;
      final connected = await pulseRecorder.connectPickedSensor(picker, selected);
      if (connected == false && mounted && store.active == s) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.pulseConnectFailed)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.pulseScanFailed)));
      }
    } finally {
      pulseRecorder.endSensorPick(picker);
      if (mounted) setState(() => choosingPulse = false);
    }
  }

  void restartRest() {
    dropUndo();
    setState(() {
      lastSetAt = DateTime.now();
      if (pausedAt != null) pausedAt = lastSetAt;
      resetPulseRest();
    });
    store.saveActive(s);
  }

  void toggleRestPause() {
    dropUndo();
    setState(() {
      final now = DateTime.now();
      if (pausedAt == null) {
        pausedAt = now;
      } else {
        lastSetAt = lastSetAt!.add(now.difference(pausedAt!));
        pausedAt = null;
      }
    });
    if (pausedAt == null && !simulatedPulseEnabled) pulseRecorder.refreshRecovery(s);
    store.saveActive(s);
  }

  @override
  void initState() {
    super.initState();
    pulseRecorder.follow(s);
    pulse.addListener(pulseChanged);
    ticker; // start
    // Reopened: count on from here, no beep for marks passed while the app was away.
    beepLeft = lastSetAt == null ? null : restLeft;
    // A timed set running when the app was closed carries on.
    for (final log in s.exercises) {
      if (log.timed && log.startedAt != null) {
        final i = log.reps.indexWhere((r) => r == null);
        hold = (log: log, set: i < 0 ? 0 : i, start: log.startedAt!);
        holdGo = heldOf(hold!) >= 0;
        beepHeld = heldOf(hold!);
        holdLow = heldOf(hold!) >= holdRange(log, hold!.set).$1;
      }
    }
    if (prefs.getBool('session.keepScreenOn') ?? true) keepScreenOn(true);
    if (prefs.getBool('session.showWhenLocked') ?? true) showWhenLocked(true);
  }

  @override
  void dispose() {
    undoSteps.clear(); // leaving the page ends the undo
    ticker.cancel();
    pulse.removeListener(pulseChanged);
    keepScreenOn(false);
    showWhenLocked(false);
    super.dispose();
  }

  Exercise? planOf(ExerciseLog log) => planEntryOf(
    store.workouts.where((w) => w.id == s.workoutId).firstOrNull,
    s.exercises,
    log,
  );

  /// Rest after set [set] of [log]: the plan's, else what came with a swapped-in or added exercise.
  /// After a miss its own rest comes first; else a rest test or a rest learned for the next set.
  int restAfter(ExerciseLog log, int set, {required bool missed}) {
    final plan = planOf(log);
    final rest = plan?.restSeconds ?? log.restSeconds ?? 120;
    final fail = plan != null ? plan.failRestSeconds : log.failRestSeconds;
    if (missed && fail != null) return fail;
    if ((log.trialSet, log.trialSeconds) case (final t?, final seconds?) when t == set + 1) return seconds;
    // Learned rests only with smart rests; fixed ones apply as set.
    return (plan != null && plan.learnRest ? plan.setRests[set + 1] : null) ?? rest;
  }

  /// Puts [next] where [old] was. Logs are replaced, never resized in place, and the page keys its
  /// state by log, so the highlight, a running hold and the card's scroll key move along.
  void replaceLog(ExerciseLog old, List<ExerciseLog> next) {
    final i = s.exercises.indexOf(old);
    s.exercises.replaceRange(i, i + 1, next);
    final same = next.where((l) => l.name == old.name).firstOrNull;
    if (touched == old) touched = same ?? next.firstOrNull;
    if (cardKeys.remove(old) case final key? when same != null) {
      cardKeys[same] = key;
    }
    if (openDone.remove(old) && same != null) openDone.add(same);
    if (hold case final h? when h.log == old) {
      hold = same == null ? null : (log: same, set: h.set, start: h.start);
    }
  }

  /// An exercise picked in the editor, or null when cancelled or already in the training.
  Future<Exercise?> pickExercise() async {
    final e = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const ExerciseEditor(null),
      ),
    );
    if (e == null || !mounted) return null;
    if (s.exercises.any((l) => l.name == e.name)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.alreadyInTraining)));
      return null;
    }
    return e;
  }

  /// The exercise as it stands in this training, for the editor: the plan's settings, this training's sets.
  Exercise exerciseOf(ExerciseLog log) {
    final plan =
        planOf(log)?.copy() ??
        Exercise(
          name: log.name,
          increment: log.increment ?? 2.5,
          restSeconds: log.restSeconds ?? 120,
        );
    return plan
      ..loadStep = log.loadStep ?? plan.loadStep
      ..barbellSetups = log.barbellSetups
      ..barbell = log.barbell
      ..failRestSeconds = plan.failRestSeconds ?? log.failRestSeconds
      ..cardio = log.cardio
      ..timed = log.timed
      ..km = log.cardio ? log.targetKm : null
      ..sets = log.reps.length
      ..reps = log.targetReps
      ..setReps = log.targets.toSet().length == 1 ? null : List.of(log.targets)
      ..maxReps = log.maxReps
      ..weight = log.weight
      ..setWeights = log.weights.toSet().length == 1
          ? null
          : List.of(log.weights);
  }

  /// "Bearbeiten": the exercise in the editor as it stands in the training. Another name swaps it (machine
  /// taken: logged sets stay, the new exercise follows for the rest); the same name reshapes its sets,
  /// reps and weights for this training. Changed weights of open sets, the weight steps, progression and
  /// rests go into every workout with the exercise (muscles hold by name anyway).
  Future<void> editExercise(ExerciseLog log) async {
    dropUndo();
    final e = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ExerciseEditor(
          exerciseOf(log),
          forTraining: true,
          taken: {
            for (final l in s.exercises)
              if (l != log) l.name,
          },
        ),
      ),
    );
    if (e == null || !mounted) return;
    if (e.name != log.name) return swapExercise(log, e);
    if (e.cardio != log.cardio || e.timed != log.timed) {
      if (log.setsDone > 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr.kindStays)));
        return;
      }
      final next = ExerciseLog.fromPlan(
        e,
        replaces: log.replaces,
        added: log.added,
      );
      setState(() {
        replaceLog(log, [next]);
        touched = next;
      });
    } else {
      final next = log.reshaped(e);
      setState(() {
        replaceLog(log, [next]);
        touched = next;
        stageEditorWeights(log, next);
      });
    }
    if (!e.cardio) unawaited(store.updateExercise(e.name, (x) => x.takeSettings(e)));
    store.saveActive(s);
  }

  /// Machine taken: [e] in the place of [log]. With sets already logged those stay, and the new
  /// exercise follows for the sets that are left (the last of [e]'s).
  void swapExercise(ExerciseLog log, Exercise e) {
    dropUndo();
    if (log.setsDone > 0) {
      final left = max(1, e.sets - log.setsDone);
      final remaining = e.sets == log.reps.length && log.setsDone < e.sets
          ? [for (final (i, reps) in log.reps.indexed) if (reps == null) i]
          : [for (var i = e.sets - left; i < e.sets; i++) i];
      final weights = e.setWeights;
      final targets = e.setReps;
      e = e.copy()
        ..sets = left
        ..setWeights = weights == null ? null : [for (final i in remaining) weights[i]]
        ..setReps = targets == null ? null : [for (final i in remaining) targets[i]];
    }
    final next = ExerciseLog.fromPlan(
      e,
      replaces: log.added ? null : log.replaces ?? log.name,
      added: log.added,
    );
    setState(() {
      touched = next;
      if (log.setsDone == 0) {
        replaceLog(log, [next]);
      } else {
        final done = [
          for (final (i, r) in log.reps.indexed)
            if (r != null) i,
        ];
        replaceLog(log, [
          log.withSets(
            reps: [for (final i in done) log.reps[i]],
            targets: [for (final i in done) log.targets[i]],
            weights: [for (final i in done) log.weights[i]],
            doneAt: [for (final i in done) log.doneAt[i]],
          ),
          next,
        ]);
      }
    });
    store.saveActive(s);
  }

  Future<void> addExercise() async {
    dropUndo();
    final e = await pickExercise();
    if (e == null) return;
    final next = ExerciseLog.fromPlan(e, added: true);
    setState(() {
      s.exercises.add(next);
      touched = next;
    });
    store.saveActive(s);
    reveal(next);
  }

  void moveExercise(ExerciseLog log, int by) {
    dropUndo();
    setState(() {
      final i = s.exercises.indexOf(log);
      s.exercises
        ..removeAt(i)
        ..insert(i + by, log);
    });
    store.saveActive(s);
  }

  void removeExercise(ExerciseLog log) {
    dropUndo();
    setState(() => replaceLog(log, []));
    store.saveActive(s);
  }

  /// The cue of [log] in this workout's plan, edited on purpose: this workout only, never another one with the
  /// same exercise. Swapped-in or added exercises aren't in the plan and have none.
  Future<void> editCue(ExerciseLog log) async {
    dropUndo();
    final w = store.workouts.where((w) => w.id == s.workoutId).firstOrNull;
    final plan = planOf(log);
    if (w == null || plan == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.cueNoPlan)));
      return;
    }
    final text = await showCueDialog(context, plan.cue, workout: w.name);
    if (text == null || !mounted || planOf(log) != plan) return;
    setState(() => plan.cue = cleanCue(text));
    await store.saveWorkout(w);
  }

  /// The card's menu: change the training, never the plan (the cue aside, which says so). Small, so it sits at the card's edge.
  Widget _exerciseMenu(ExerciseLog log) {
    final i = s.exercises.indexOf(log);
    final running =
        hold?.log == log || log.startedAt != null; // a hold or stopwatch on it
    PopupMenuItem<VoidCallback> item(
      String label,
      IconData icon,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(label),
      ),
    );
    return PopupMenuButton<VoidCallback>(
      tooltip: tr.editExercise,
      enabled: !running,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        minimumSize: const Size(32, 32),
        fixedSize: const Size(32, 32),
        padding: EdgeInsets.zero,
      ),
      icon: const Icon(Icons.more_vert, size: 22),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(tr.edit, Icons.edit_outlined, () => editExercise(log)),
        item(planOf(log)?.cue == null ? tr.cueAdd : tr.cueEdit, Icons.lightbulb_outline, () => editCue(log)),
        if (i > 0)
          item(tr.moveUp, Icons.arrow_upward, () => moveExercise(log, -1)),
        if (i < s.exercises.length - 1)
          item(tr.moveDown, Icons.arrow_downward, () => moveExercise(log, 1)),
        if (log.added && log.setsDone == 0) ...[
          const PopupMenuDivider(),
          item(tr.remove, Icons.delete_outline, () => removeExercise(log)),
        ],
      ],
    );
  }

  /// Keeps [log]'s card in view once the next frame is laid out, so a set logged near the bottom
  /// edge doesn't stay half hidden.
  void reveal(ExerciseLog log) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final card = cardKeys[log]?.currentContext;
        if (card == null || !card.mounted) return;
        Scrollable.ensureVisible(
          card,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });

  /// Ends the hold: the seconds held (up to the top of the range) are the set's result, then the rest
  /// runs. During the lead-in nothing is logged.
  void endHold() {
    // When this earns a rest (automatically or manually), an older Undo must
    // not overwrite it. Callers already wrap ending the hold in setState.
    undoSteps.clear();
    final h = hold!;
    hold = null;
    h.log.startedAt = null;
    final target = h.log.targets[h.set];
    final held = min(holdRange(h.log, h.set).$2, heldOf(h));
    h.log.reps[h.set] = held >= 1 ? held : null;
    h.log.doneAt[h.set] = held >= 1 ? DateTime.now() : null;
    if (held < 1) return;
    lastSetAt = DateTime.now();
    pausedAt = null;
    restTarget = restAfter(h.log, h.set, missed: held < target);
    resetPulseRest();
  }

  /// A rest follows a set: with the last logged set of the training cleared again, there is none to rest from.
  void stopRestWithoutSets() {
    if (s.setsDone == 0) lastSetAt = pausedAt = null;
  }

  void tapSet(ExerciseLog log, int i) {
    reveal(log);
    if (log.timed || log.cardio) dropUndo();
    if (log.timed) {
      // Timed set: start the lead-in, tap again to cancel it or to stop early; a done set goes back to empty.
      setState(() {
        touched = log;
        if (hold case final h? when h.log == log && h.set == i) {
          endHold();
        } else if (log.reps[i] != null) {
          log.reps[i] = log.doneAt[i] = null;
          stopRestWithoutSets();
        } else {
          if (hold != null) endHold();
          final start = DateTime.now().add(Duration(seconds: leadIn));
          hold = (log: log, set: i, start: start);
          log.startedAt = start;
          holdGo = leadIn == 0;
          holdLow = false;
          beepHeld = -leadIn;
          // The tap itself is a mark too when it lands on one (a 10 s lead-in starts with the double beep).
          if (leadIn > 0) {
            if (leadInBeep(leadIn + 1, leadIn) case final beep?) restAlert(beep);
          }
          lastSetAt = pausedAt =
              null; // the rest is over once the next hold starts
        }
      });
      store.saveActive(s);
      return;
    }
    if (log.cardio) {
      // Cardio stopwatch: start, stop (the minutes are logged, a distance goal counts as reached),
      // tap again to undo. No rest timer.
      setState(() {
        touched = log;
        if (log.reps[0] != null) {
          log.reps[0] = log.km = null;
          log.doneAt[0] = null;
        } else if (log.startedAt case final start?) {
          log.reps[0] = max(
            1,
            (DateTime.now().difference(start).inSeconds / 60).round(),
          );
          log.doneAt[0] = DateTime.now();
          log.km ??= log.targetKm;
          log.startedAt = null;
        } else {
          log.startedAt = DateTime.now();
          lastSetAt = pausedAt = null; // cardio takes over from the rest
        }
      });
      store.saveActive(s);
      return;
    }
    final snap = LogUndo.capture(s, log, i);
    final askBefore = rirAsk;
    final r = log.reps[i];
    setState(() {
      touched = log;
      rirAsk = null; // the next set is on, the question is over
      final target = log.targets[i];
      // First tap: the goal (top of the range, if any), then one rep less per tap, then empty again.
      log.reps[i] = r == null ? log.maxReps ?? target : (r > 1 ? r - 1 : null);
      // Logged at the first tap; fewer reps later keep the time, undoing the set drops it.
      if (r == null) log.doneAt[i] = DateTime.now();
      if (log.reps[i] == null) log.doneAt[i] = null;
      if (log.reps[i] case final done?) {
        lastSetAt = DateTime.now();
        pausedAt = null;
        restTarget = restAfter(log, i, missed: done < target);
        resetPulseRest();
        if (r == null && askRir(log)) {
          rirAsk = log;
        }
      }
      if (log.setsDone < log.reps.length) {
        log.rir = null; // the last set undone takes the answer along
      }
      stopRestWithoutSets();
    });
    store.saveActive(s);
    offerUndo(
      snap,
      askBefore,
      r == null
          ? tr.undoSetLogged(i + 1)
          : log.reps[i] == null
              ? tr.undoSetCleared(i + 1)
              : tr.undoSetChanged(i + 1),
    );
  }

  /// Sets the weight of set [i], and depending on the scope of other sets of the exercise too. Today only
  /// (the default) holds the plan when finishing; with `plan` the change is staged for this workout's plan,
  /// see [ExerciseLog.planWeights]. Never another workout's plan.
  void applyWeight(ExerciseLog log, int i, WeightChoice r) {
    dropUndo();
    final before = List.of(log.weights);
    setState(() {
      if (r.plan) {
        log.planWeights = stagedPlanWeights(log, i, r.kg, r.scope) ?? log.planWeights;
      }
      applyWeightScope(log, i, r.kg, r.scope);
      if (!r.plan && !listEquals(before, log.weights)) log.weightOverride = true;
    });
    store.saveActive(s);
  }

  /// The plan's set weights with [kg] applied as [scope] from set [i], on top of a change staged before; null
  /// when this workout's plan can't take it: swapped in, added, cardio, or another set count than planned.
  List<double>? stagedPlanWeights(ExerciseLog log, int i, double kg, WeightScope scope) {
    final base = planWeightsOf(log);
    if (base == null) return null;
    return [for (final (j, w) in base.indexed) scopeHits(log, i, j, scope) ? kg : w];
  }

  /// The plan's set weights as they will be (a staged change included), or null when it can't be changed here.
  List<double>? planWeightsOf(ExerciseLog log) {
    final plan = planOf(log);
    if (plan == null || log.cardio || plan.cardio || plan.sets != log.reps.length) return null;
    return List.of(log.planWeights ?? plan.weights);
  }

  /// Weights changed in the exercise editor during the training: an edit of the exercise, so staged for this
  /// workout's plan where it fits, else for today only. A set added there is extra work, no other weight: the plan
  /// goes on as usual.
  void stageEditorWeights(ExerciseLog old, ExerciseLog next) {
    if (next.cardio) return;
    final base = planWeightsOf(next);
    final changed = {
      for (final (i, r) in next.reps.indexed)
        if (r == null && (i < old.weights.length ? old.weights[i] : base?[i] ?? next.weights[i]) != next.weights[i])
          i: next.weights[i],
    };
    if (changed.isEmpty) return;
    if (base != null) {
      next.planWeights = [for (final (i, w) in base.indexed) changed[i] ?? w];
    } else {
      next.weightOverride = true;
    }
  }

  Future<void> finish() async {
    dropUndo();
    if (s.exercises.every((e) => e.setsDone == 0)) {
      if (!await confirm(context, tr.noSetsDiscard)) return;
      ticker.cancel();
      await store.saveActive(null);
    } else {
      final missing = s.exercises.any((e) => e.setsDone < e.reps.length);
      if (missing && !await confirm(context, tr.notAllSetsFinish)) return;
      // Stop the "ended elsewhere → close" check first, it would close the recap pushed below.
      ticker.cancel();
      await store.finishSession(s);
      homeTab.value = 0; // "Fertig" on the recap lands on the workouts
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => RecapPage(s)),
        );
      }
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  /// Sheet to enter the actual minutes and distance of a cardio exercise.
  Future<void> editCardio(ExerciseLog log) async {
    dropUndo();
    setState(() => touched = log);
    final running = switch (log.startedAt) {
      final t? => (DateTime.now().difference(t).inSeconds / 60).round(),
      null => null,
    };
    final result = await showCardioSheet(
      context,
      log,
      running: running,
      focusDistance: true,
    );
    if (result == null) return;
    setState(() {
      applyCardio(log, result);
      if (log.reps[0] != null) log.startedAt = null;
      log.doneAt[0] = log.reps[0] == null
          ? null
          : log.doneAt[0] ?? DateTime.now();
    });
    store.saveActive(s);
  }

  /// Sheet to edit a set's weight, see [showWeightSheet].
  Future<void> pickWeight(ExerciseLog log, int i) async {
    dropUndo();
    setState(() => touched = log);
    final result = await showWeightSheet(
      context,
      log,
      i,
      step: store.loadStepOf(exerciseOf(log)).$1,
      loads: exerciseOf(log).loads,
      plan: (workout: s.workoutName, weights: planWeightsOf(log)),
    );
    if (result != null) applyWeight(log, i, result);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final status = stripStatus(c);
    final muted = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final done = s.exercises.fold(0, (n, e) => n + e.setsDone);
    final total = s.exercises.fold(0, (n, e) => n + e.reps.length);
    // Emphasize the exercise being trained: the one asking for its reserve, else the one last touched while it
    // has open sets, else the first with open sets. The next one with open sets is named too.
    bool open(ExerciseLog e) => e.setsDone < e.reps.length;
    final current =
        rirAsk ??
        (touched != null && open(touched!) ? touched : null) ??
        s.exercises.where(open).firstOrNull ??
        touched;
    final after = current == null ? -1 : s.exercises.indexOf(current);
    final next = [...s.exercises.skip(after + 1), ...s.exercises.take(max(0, after))]
        .where((e) => e != current && open(e))
        .firstOrNull;
    final now = DateTime.now();
    final left = sessionLeft(s, pace, now);
    // What's left of the training, null when nothing is left.
    final leftText = left <= Duration.zero ? null : tr.leftAbout(aboutLabel(left));
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton(
          style: TextButton.styleFrom(foregroundColor: c.error),
          onPressed: () async {
            dropUndo();
            if (!await confirm(context, tr.discardTrainingAsk)) return;
            // Stop the "ended elsewhere → close" check first: it would pop too while the save runs, and the
            // second pop closes the home page (black screen).
            ticker.cancel();
            await store.saveActive(null);
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(tr.discard),
        ),
        centerTitle: true,
        // The training's progress under its name: sets done and when it'll be over.
        title: InkWell(
          key: const Key('timeLeft'),
          onTap: left > Duration.zero ? explainTimeLeft : null,
          borderRadius: BorderRadius.circular(6),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.workoutName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
            ),
            Text(
              [
                '$done/$total',
                if (left > Duration.zero) tr.untilTime(timeOfDay(now.add(left))),
              ].join(' · '),
              maxLines: 1,
              style: muted.copyWith(fontSize: 11),
            ),
          ],
          ),
        ),
        actions: [
          if (!simulatedPulseEnabled)
            IconButton(
              tooltip: pulse.active ? tr.pulseDisconnect : tr.pulseSensor,
              onPressed: choosingPulse || (pulse.busy && !pulse.trying)
                  ? null
                  : pulse.active
                  ? pulseRecorder.disconnect
                  : choosePulse,
              icon: Icon(pulse.active ? Icons.bluetooth_connected : Icons.bluetooth),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(onPressed: finish, child: Text(tr.finish)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live strip under the app bar (which carries the training's progress). Always the same
          // height, so the list below never jumps. With a heart rate sensor (or the demo's simulated
          // one) the pulse panel, else the timer with its bar.
          if (simulatedPulseEnabled || pulse.active)
            pulsePanel(c, status)
          else
            restStrip(c, status, leftText),
          Expanded(
            child: Stack(
              children: [
                ListView(
                  // Room at the end for the undo bar, so it never hides the last card for good.
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 72),
                  children: [
                    for (final log in s.exercises)
                      KeyedSubtree(
                        key: cardKeys.putIfAbsent(log, GlobalKey.new),
                        child: _exerciseCard(log, log == current, c, muted, next: log == next),
                      ),
                    const SizedBox(height: 4),
                    DashedAddButton(tr.exercise, addExercise),
                  ],
                ),
                if (undoSteps.lastOrNull case final step?)
                  Positioned(left: 12, right: 12, bottom: 12, child: _undoBar(step, c)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The set the running rest follows and its planned end, for the pulse chart.
  PulseRestWindow? restWindow() {
    if (hold != null || lastSetAt == null) return null;
    ExerciseLog? last;
    DateTime? at;
    var reps = 0;
    for (final l in s.exercises) {
      if (l.cardio) continue;
      for (var i = 0; i < l.doneAt.length; i++) {
        if (l.doneAt[i] case final t? when at == null || t.isAfter(at)) {
          (at, last, reps) = (t, l, l.reps[i] ?? 0);
        }
      }
    }
    final end = (at ?? lastSetAt!).difference(s.date).inSeconds;
    final work = last == null ? 0 : setWorkSeconds(last, reps).round();
    return (setStart: end - work, setEnd: end, planEnd: s.restEndsAt(DateTime.now())!);
  }

  /// The live strip without a heart rate sensor, laid out like the pulse panel: left the timer (a
  /// rest, a timed set or cardio; between rests how long the training runs), right what it counts
  /// against (between rests what's left of the training), the bar under it. The rest's pause and
  /// restart are behind a tap on the timer ([restMenu]); a timed set keeps its button.
  Widget restStrip(
    ColorScheme c,
    ({String time, Color color, IconData icon, String word, String detail, List<Widget> buttons, Widget bar})? status,
    String? leftText,
  ) {
    final resting = hold == null && runningCardio == null && lastSetAt != null;
    final muted = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    final big = TextStyle(
      fontSize: 38,
      height: 1,
      fontWeight: FontWeight.w600,
      color: status?.color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        height: 76,
        color: Color.alphaBlend(c.primaryContainer.withValues(alpha: .45), c.surface),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Column(
          children: [
            SizedBox(
              height: 46,
              child: Row(
                children: [
                  if (status != null)
                    InkWell(
                      key: const Key('restTimer'),
                      onTap: resting ? restMenu : null,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          children: [
                            Text(status.time, style: big),
                            if (resting && pausedAt != null) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.pause, size: 18, color: status.color),
                            ],
                          ],
                        ),
                      ),
                    )
                  else
                    Elapsed(
                      s.date,
                      style: big.copyWith(fontSize: 28, fontWeight: FontWeight.w500, color: c.onSurfaceVariant),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: status == null && leftText != null ? explainTimeLeft : null,
                      child: Text(
                        status?.detail ?? leftText ?? '',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ),
                  ),
                  if (hold != null)
                    for (final button in status?.buttons ?? const <Widget>[]) ...[const SizedBox(width: 8), button],
                ],
              ),
            ),
            const SizedBox(height: 8),
            status?.bar ?? RestBar(color: c.onSurface, empty: true),
          ],
        ),
      ),
    );
  }

  /// Where the time left and the finish time come from, behind a tap on them (see [Pace]).
  void explainTimeLeft() => showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr.timeLeftTitle),
      content: SingleChildScrollView(child: Text(tr.timeLeftHint)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.ok))],
    ),
  );

  /// The cardio exercise whose stopwatch runs, null when none.
  ExerciseLog? get runningCardio => s.exercises
      .where((l) => l.cardio && l.startedAt != null && l.reps[0] == null)
      .firstOrNull;

  /// The live strip with the heart rate: the timer of the regular strip, its buttons only for a timed
  /// set; the rest's pause and restart are behind a tap on the timer ([restMenu]).
  Widget pulsePanel(
    ColorScheme c,
    ({String time, Color color, IconData icon, String word, String detail, List<Widget> buttons, Widget bar})? status,
  ) {
    final now = DateTime.now().difference(s.date).inSeconds;
    final cardio = runningCardio;
    final resting = hold == null && cardio == null && lastSetAt != null;
    final recovering = resting && pausedAt == null && showPulseRecovery(s, restLeft);
    return PulsePanel(
      time: status?.time,
      // The rest's and the cardio's length are on the chart; only a timed set says its goal.
      detail: hold == null ? '' : status?.detail ?? '',
      icon: resting && pausedAt != null ? Icons.pause : null,
      color: status?.color ?? c.primary,
      onTimeTap: resting ? restMenu : null,
      buttons: hold == null ? const [] : status?.buttons ?? const [],
      hint: recovering ? tr.stripWaitingForPulse : null,
      sensor: switch (pulse.device) {
        final device? when !simulatedPulseEnabled => pulseSensorName(device),
        _ => null,
      },
      samples: s.pulse,
      now: now,
      bpm: currentBpm,
      bpmLabel: simulatedPulseEnabled ? tr.simulatedPulse : tr.livePulse,
      rest: resting ? restWindow() : null,
      cardio: cardio == null
          ? null
          : (
              start: cardio.startedAt!.difference(s.date).inSeconds,
              goal: cardio.targetReps > 0 ? cardio.targetReps * 60 : null,
            ),
      footer: hold == null ? null : status?.bar,
    );
  }

  /// The rest's rarely needed controls, behind a tap on its timer.
  Future<void> restMenu() async {
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(pausedAt == null ? Icons.pause : Icons.play_arrow),
              title: Text(pausedAt == null ? tr.pause : tr.resumeRest),
              onTap: () => Navigator.pop(context, toggleRestPause),
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: Text(tr.restart),
              onTap: () => Navigator.pop(context, restartRest),
            ),
          ],
        ),
      ),
    );
    if (mounted) action?.call();
  }

  /// What the big line of the live strip shows: a timed set (lead-in, then held) before a running
  /// rest; null when neither runs. The rest's zones: blue while resting, orange from 30 s before the end
  /// ("go" once it's over) to 30 s over, then red with a striped bar; paused in grey with a dashed bar.
  ({
    String time,
    Color color,
    IconData icon,
    String word,
    String detail,
    List<Widget> buttons,
    Widget bar,
  })?
  stripStatus(ColorScheme c) {
    if (hold case final h?) {
      final held = heldOf(h);
      final (low, top) = holdRange(h.log, h.set);
      void stop() {
        setState(endHold);
        store.saveActive(s);
      }

      return held < 0
          ? (
              time: '${-held}',
              color: c.tertiary,
              icon: Icons.back_hand_outlined,
              word: tr.stripPickUp,
              detail: tr.stripPickUp, // the lone countdown needs saying what it counts to
              buttons: [_roundButton(Icons.close, tr.cancel, stop)],
              bar: RestBar(color: c.tertiary, fraction: -held / max(1, leadIn)),
            )
          : (
              time: clock(held),
              color: c.primary,
              icon: Icons.timer_outlined,
              word: tr.stripHold,
              detail: tr.holdGoal(top > low ? '$low–$top' : '$top'),
              buttons: [_roundButton(Icons.stop, tr.stop, stop, filled: true)],
              bar: RestBar(
                color: c.primary,
                fraction: held / top,
                marker: top > low ? low / top : null,
              ),
            );
    }
    if (runningCardio case final log?) {
      final ran = DateTime.now().difference(log.startedAt!).inSeconds;
      final goal = log.targetReps * 60;
      return (
        time: clock(ran),
        color: c.tertiary,
        icon: Icons.directions_run,
        word: log.name.toUpperCase(),
        detail: goal > 0 ? tr.restOf(clock(goal)) : log.name,
        buttons: const [],
        bar: RestBar(color: c.tertiary, fraction: goal > 0 ? min(1, ran / goal) : null),
      );
    }
    if (lastSetAt == null) return null;
    final left = restLeft;
    final fraction = restTarget == 0
        ? 0.0
        : (left / restTarget).clamp(0.0, 1.0);
    final time = left > 0 ? clock(left) : '+${clock(-left)}';
    const buttons = <Widget>[]; // pause and restart are behind a tap on the timer
    final of = tr.restOf(clock(restTarget)),
        goal = tr.restGoal(clock(restTarget));
    if (pausedAt != null) {
      return (
        time: time,
        color: c.onSurfaceVariant,
        icon: Icons.pause,
        word: tr.stripPaused,
        detail: left > 0 ? of : goal,
        buttons: buttons,
        bar: RestBar(color: c.primary, fraction: fraction, dashed: true),
      );
    }
    final zone = restZone(left, restTarget);
    return switch (zone) {
      RestZone.rest => (
        time: time,
        color: c.primary,
        icon: Icons.timer_outlined,
        word: tr.stripRest,
        detail: of,
        buttons: buttons,
        bar: RestBar(color: c.primary, fraction: fraction),
      ),
      RestZone.soon when left > 0 => (
        time: time,
        color: c.tertiary,
        icon: Icons.arrow_forward,
        word: tr.stripSoon,
        detail: of,
        buttons: buttons,
        bar: RestBar(color: c.tertiary, fraction: fraction),
      ),
      RestZone.soon => (
        time: time,
        color: c.tertiary,
        icon: Icons.notifications_none,
        word: tr.stripGo,
        detail: goal,
        buttons: buttons,
        bar: RestBar(color: c.tertiary.withValues(alpha: .35)),
      ),
      RestZone.late => (
        time: time,
        color: c.error,
        icon: Icons.warning_amber_rounded,
        word: tr.stripLate,
        detail: goal,
        buttons: buttons,
        bar: RestBar(color: c.error, striped: true),
      ),
    };
  }

  /// On the card of the exercise whose last set was just logged, under its sets: one tap answers, the
  /// next set tapped (or ignoring it) answers nothing.
  Widget _rirQuestion(ExerciseLog log, ColorScheme c) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: LayoutBuilder(
      builder: (context, box) {
        final label = Text(
          tr.rirQuestion,
          style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
        );
        final buttons = [
          for (final n in const [0, 1, 2, 3, 4]) ...[
            if (n > 0) const SizedBox(width: 6),
            Expanded(
              child: Material(
                color: c.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => answerRir(log, n),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36),
                    child: Center(
                      child: Text(
                        n == 4 ? '4+' : '$n',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ];
        // Narrow screen or large text: the question above the answers, so neither is cut off.
        final stacked = box.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(1) > 1.2;
        return stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [label, const SizedBox(height: 6), Row(children: buttons)],
              )
            : Row(children: [label, const SizedBox(width: 10), ...buttons]);
      },
    ),
  );

  /// A round 44 dp button for the live strip: tonal, or filled for the action that matters now.
  Widget _roundButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed, {
    bool filled = false,
  }) {
    final style = IconButton.styleFrom(
      fixedSize: const Size(44, 44),
      minimumSize: const Size(44, 44),
      padding: EdgeInsets.zero,
    );
    final child = Icon(icon, size: 22);
    return filled
        ? IconButton.filled(
            style: style,
            tooltip: tooltip,
            onPressed: onPressed,
            icon: child,
          )
        : IconButton.filledTonal(
            style: style,
            tooltip: tooltip,
            onPressed: onPressed,
            icon: child,
          );
  }

  /// Whether a done exercise's card is folded to its name and result: once its reserve is answered, or it was
  /// left for another exercise (which dismisses the question), unless opened by hand.
  bool folded(ExerciseLog log) =>
      log.setsDone == log.reps.length &&
      (log != touched || log.rir != null) &&
      log != rirAsk &&
      hold?.log != log &&
      log.startedAt == null &&
      !openDone.contains(log);

  /// A done exercise's fold, as a button of its own (screen readers, no gestures needed).
  Widget _foldButton(ExerciseLog log, ColorScheme c) {
    final isFolded = folded(log);
    return IconButton(
      tooltip: isFolded ? tr.semExpand : tr.semCollapse,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(minimumSize: const Size(32, 32), fixedSize: const Size(32, 32)),
      icon: Icon(isFolded ? Icons.expand_more : Icons.expand_less, size: 22, color: c.onSurfaceVariant),
      onPressed: () => setState(() {
        if (isFolded) {
          openDone.add(log);
        } else {
          openDone.remove(log);
          if (touched == log) touched = null;
        }
      }),
    );
  }

  /// The previous result under the title, quiet and apart from the targets: one line, the single sets on a tap.
  Widget _lastLine(LastResult last, TextStyle muted, ColorScheme c) {
    final name = last.log.name;
    final isOpen = openLast.contains(name);
    final summary = lastSummary(last.log);
    return Semantics(
      label: tr.lastTimeSemantics(summary),
      excludeSemantics: true,
      button: true,
      onTap: () => setState(() => isOpen ? openLast.remove(name) : openLast.add(name)),
      child: InkWell(
        onTap: () => setState(() => isOpen ? openLast.remove(name) : openLast.add(name)),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.history, size: 14, color: c.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr.lastTime(summary),
                      maxLines: isOpen ? null : 1,
                      overflow: isOpen ? null : TextOverflow.ellipsis,
                      style: muted.copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                  Icon(isOpen ? Icons.expand_less : Icons.expand_more, size: 14, color: c.onSurfaceVariant),
                ],
              ),
              if (isOpen)
                for (final line in lastDetail(last))
                  Padding(
                    padding: const EdgeInsets.only(left: 18),
                    child: Text(line, style: muted),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// What finishing would do to the plan, under the previous result: one line, the inputs and the reason on a tap.
  /// A hint about the load step marks the line ([NextTarget.stepHint]).
  Widget _nextLine(ExerciseLog log, NextTarget n, TextStyle muted, ColorScheme c) => Semantics(
        label: n.line,
        excludeSemantics: true,
        button: true,
        onTap: () => openNext(log, n),
        child: InkWell(
          key: Key('next:${log.name}'),
          onTap: () => openNext(log, n),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(n.hold ? Icons.pause_circle_outline : Icons.trending_up, size: 14, color: c.onSurfaceVariant),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(n.short, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                ),
                if (n.stepHint != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.fitness_center, size: 14, color: c.tertiary),
                ],
                Icon(Icons.chevron_right, size: 14, color: c.onSurfaceVariant),
              ],
            ),
          ),
        ),
      );

  Future<void> openNext(ExerciseLog log, NextTarget n) async {
    final kept = await showNextTargetSheet(
      context,
      session: s,
      log: log,
      next: n,
      onUsePlatesStep: () => usePlatesStep(log),
    );
    if (kept == true && mounted) setState(() => _next.remove(log));
  }

  /// What goes on the bar for the next open set of a barbell lift, right above its sets; names the set when the
  /// weights differ. A tap picks the bar and the plates. Null when there's nothing to load.
  Widget? _platesLine(ExerciseLog log, ColorScheme c) {
    if (!log.usesPlates) return null;
    final i = log.reps.indexOf(null);
    if (i < 0 || log.weights[i] <= 0) return null;
    final label = perSideLabel(log.weights[i], log.barbellSetups[unit.value] ?? BarbellSetup.defaults(unit.value));
    return Semantics(
      button: true,
      child: InkWell(
        key: Key('plates:${log.name}'),
        onTap: () => pickPlates(log, log.weights[i]),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Row(
            children: [
              Icon(Icons.fitness_center, size: 16, color: c.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  log.weights.toSet().length > 1 ? tr.lastSet(i + 1, label) : label,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right, size: 16, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  /// Bar and plates of [log]'s exercise, or that it has none: for this training and for every workout with it.
  Future<void> pickPlates(ExerciseLog log, double kg) async {
    dropUndo();
    final picked = await showPlatesSheet(context,
        name: log.name, setup: log.barbellSetups[unit.value], barbell: log.usesPlates, kg: kg, note: tr.platesAllWorkouts);
    if (picked == null || !mounted || !s.exercises.contains(log)) return;
    final setups = withSetup(log.barbellSetups, unit.value, picked.setup);
    final barbell = barbellChoice(log.name, picked.barbell);
    await store.updateExercise(log.name, (e) => e
      ..barbellSetups = setups
      ..barbell = barbell);
    if (!mounted || !s.exercises.contains(log)) return;
    final fresh = ExerciseLog.fromJson({...log.toJson()..remove('barbellSetups')..remove('barbell'),
      'barbell': ?barbell,
      if (setups.isNotEmpty) 'barbellSetups': barbellSetupsToJson(setups)});
    setState(() {
      if (rirAsk == log) rirAsk = fresh;
      if (touched == log) touched = fresh;
      replaceLog(log, [fresh]);
    });
    await store.saveActive(s);
  }

  /// One exercise as a card; the current one outlined and tinted like the running training on the overview.
  /// A done one folds to its name and result ([folded]); the next one is named.
  Widget _exerciseCard(
    ExerciseLog log,
    bool current,
    ColorScheme c,
    TextStyle muted, {
    bool next = false,
  }) => folded(log) ? _foldedCard(log, c, muted) : Card(
    color: current
        ? Color.alphaBlend(
            c.primaryContainer.withValues(alpha: .45),
            c.surfaceContainerLow,
          )
        : null,
    shape: current
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: c.primary, width: 2),
          )
        : null,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      log.cardio
                          ? tr.cardioGoal(
                              cardioLabel(log.targetReps, log.targetKm),
                            )
                          : [
                              setsLabel(
                                log.targets,
                                log.maxReps,
                                seconds: log.timed,
                              ),
                              if (planOf(log)?.restSeconds ?? log.restSeconds
                                  case final rest?)
                                tr.restLine(clock(rest)),
                              if (log.setsDone == log.reps.length
                                      ? measured(s, log)
                                      : null
                                  case final m?)
                                takenLabel(m.total)
                              else if (log.setsDone == 0)
                                aboutLabel(
                                  pace.of(shapeOfLog(log, planOf(log))),
                                ),
                            ].join(' · '),
                      style: muted,
                    ),
                    // Before the first set the line "Nächstes Mal" says what the range takes; then the live count.
                    if (log.cardio || (log.setsDone == 0 && nextOf(log) != null)
                            ? null
                            : rangeProgress(
                                log,
                                auto: planOf(log)?.auto ?? false,
                              )
                        case final p?)
                      Text(p, style: muted),
                    if (log.replaces case final r?)
                      Text(tr.insteadOf(r), style: muted),
                    if ((log.cardio || log.maxReps != null
                            ? null
                            : planOf(log)?.state?.bridgeFrom)
                        case final base? when log.targetReps > base)
                      Text(
                        bridgeLabel(log.targetReps, base, timed: log.timed),
                        style: muted,
                      ),
                    if (log.rir case final r?) Text(rirLabel(r, timed: log.timed), style: muted),
                    if (planOf(log)?.cue case final cue?) _cueLine(log, cue, muted, c),
                    if (log.setsDone < log.reps.length || touched == log)
                      if (lastByName[log.name] case final last?) _lastLine(last, muted, c),
                    if (log.cardio ? null : nextOf(log) case final n?) _nextLine(log, n, muted, c),
                  ],
                ),
              ),
              // On the title's line: the state, then the menu at the edge.
              SizedBox(
                height: 26,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (log.setsDone == log.reps.length)
                      Icon(
                        Icons.check_circle,
                        size: 22,
                        color: log.succeeded ? c.primary : c.tertiary,
                      )
                    else if (current || next)
                      // A small badge: large text may grow it a little, never push the name out.
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              current ? tr.now : tr.upNext,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                                color: current ? c.primary : c.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (log.setsDone == log.reps.length) _foldButton(log, c),
                    const SizedBox(width: 2),
                    Transform.translate(
                      offset: const Offset(6, 0),
                      child: _exerciseMenu(log),
                    ),
                  ],
                ),
              ),
            ],
          ),
          ?_platesLine(log, c),
          const SizedBox(height: 10),
          if (log.cardio)
            _cardioTile(log, c)
          else
            Row(
              children: [
                for (final (i, r) in log.reps.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 84),
                      child: SetTile(
                        reps: r,
                        target: log.targets[i],
                        targetMax: log.maxReps,
                        repsUnit: log.timed ? ' s' : '',
                        // Held: the seconds so far; in the lead-in the seconds to go, negative.
                        live: switch (hold) {
                          final h? when h.log == log && h.set == i =>
                            '${heldOf(h)}',
                          _ => null,
                        },
                        // No weight: reps only, the weight can still be added by tapping.
                        weight: log.weights[i] == 0
                            ? '–'
                            : weightNum(log.weights[i]),
                        weightUnit: log.weights[i] == 0 ? '' : null,
                        onTapReps: () => tapSet(log, i),
                        onTapWeight: () => pickWeight(log, i),
                        repsSemantics: setSemantics(log, i),
                        weightSemantics: tr.semWeight(
                          i + 1,
                          log.weights[i] == 0
                              ? tr.noWeightShort
                              : log.weights[i] < 0
                              ? tr.withAssistance(weightLabel(-log.weights[i]))
                              : weightLabel(log.weights[i]),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          if (rirAsk == log) _rirQuestion(log, c),
        ],
      ),
    ),
  );

  /// The bar offering to take the last step back, at the bottom within thumb reach; gone after [undoTime]. For
  /// lowered reps the button names the number it goes back to.
  Widget _undoBar(UndoStep step, ColorScheme c) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.5,
    child: Material(
    key: const Key('undoBar'),
    color: c.inverseSurface,
    elevation: 3,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text('${step.snap.log.name} · ${step.text}', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.onInverseSurface)),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.inversePrimary, minimumSize: const Size(64, 48)),
            onPressed: () => undoLast(step.snap),
            child: Text(switch (step.snap.reps) { final reps? => tr.undoBackTo(reps), null => tr.undo }),
          ),
        ],
      ),
    ),
    ),
  );

  /// What a screen reader says for set [i]: its number, the result against the target (or the seconds held so
  /// far), done or open.
  String setSemantics(ExerciseLog log, int i) {
    final unit = log.timed ? ' s' : '';
    final top = log.maxReps;
    final target = '${log.targets[i]}${top != null && top > log.targets[i] ? '–$top' : ''}$unit';
    if (hold case final h? when h.log == log && h.set == i) {
      return tr.semSetHeld(i + 1, log.reps.length, '${heldOf(h)}');
    }
    return switch (log.reps[i]) {
      final r? => tr.semSetDone(i + 1, log.reps.length, '$r$unit', target),
      null => tr.semSetOpen(i + 1, log.reps.length, target),
    };
  }

  /// A done exercise folded: its name, the result in one line and the check; a tap opens it again.
  Widget _foldedCard(ExerciseLog log, ColorScheme c, TextStyle muted) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => openDone.add(log)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(log.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(lastSummary(log), maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                ],
              ),
            ),
            Icon(Icons.check_circle, size: 22, color: log.succeeded ? c.primary : c.tertiary),
            _foldButton(log, c),
            _exerciseMenu(log),
          ],
        ),
      ),
    ),
  );

  /// This workout's cue for the exercise, one line; a tap shows all of it.
  Widget _cueLine(ExerciseLog log, String cue, TextStyle muted, ColorScheme c) {
    final key = 'cue:${log.name}';
    final isOpen = openLast.contains(key);
    return InkWell(
      onTap: () => setState(() => isOpen ? openLast.remove(key) : openLast.add(key)),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.lightbulb_outline, size: 14, color: c.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                cue,
                maxLines: isOpen ? null : 1,
                overflow: isOpen ? null : TextOverflow.ellipsis,
                style: muted.copyWith(color: c.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cardio as one wide tile: a stopwatch on top (start / stop / undo), what was done below (tap to edit).
  Widget _cardioTile(ExerciseLog log, ColorScheme c) {
    final minutes = log.reps[0], start = log.startedAt;
    final (bg, fg) = minutes != null
        ? (log.succeeded
              ? (c.primary, c.onPrimary)
              : (c.tertiaryContainer, c.onTertiaryContainer))
        : start != null
        ? (c.primaryContainer, c.onPrimaryContainer)
        : (c.surfaceContainerHigh, c.onSurfaceVariant);
    final big = TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: fg,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final small = TextStyle(fontSize: 13, color: fg.withValues(alpha: .75));
    final goal = tr.restGoal(cardioLabel(log.targetReps, log.targetKm));
    final top = switch ((minutes, start)) {
      (final m?, _) => Text.rich(
        TextSpan(
          children: [
            TextSpan(text: tr.minutes(m), style: big),
            TextSpan(text: '  ·  $goal', style: small),
          ],
        ),
      ),
      (null, final t?) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(clock(DateTime.now().difference(t).inSeconds), style: big),
          const SizedBox(width: 10),
          Icon(Icons.stop_circle_outlined, color: fg),
          Text(' ${tr.stop}', style: small),
        ],
      ),
      _ => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_arrow, color: fg),
          Text(' ${tr.start}', style: big.copyWith(fontSize: 20)),
          Text('  ·  $goal', style: small),
        ],
      ),
    };
    final km = log.km;
    final radius = BorderRadius.circular(14);
    return ClipRRect(
      borderRadius: radius,
      child: Column(
        children: [
          Material(
            color: bg,
            child: InkWell(
              onTap: () => tapSet(log, 0),
              child: SizedBox(height: 56, child: Center(child: top)),
            ),
          ),
          const SizedBox(height: 2),
          Material(
            color: c.surfaceContainer,
            child: InkWell(
              onTap: () => editCardio(log),
              child: SizedBox(
                height: 36,
                child: Center(
                  child: Text(
                    km == null
                        ? tr.enterDistance
                        : '${distanceNum(km)} $distanceLabel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: km == null ? c.onSurfaceVariant : c.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// The rest bar under the big line of the live strip, 6 dp: filled from the left to [fraction] (all
/// of it when null), dashed while paused, striped when the rest ran far over, with an optional [marker]
/// (the bottom of a timed range). [empty]: just the track, faded.
class RestBar extends StatelessWidget {
  final Color color;
  final double? fraction, marker;
  final bool dashed, striped, empty;
  const RestBar({
    required this.color,
    this.fraction,
    this.marker,
    this.dashed = false,
    this.striped = false,
    this.empty = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Opacity(
      opacity: empty ? .5 : 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: 6,
          width: double.infinity,
          child: CustomPaint(
            painter: _RestBarPainter(
              this,
              c.surfaceContainerHighest,
              c.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _RestBarPainter extends CustomPainter {
  final RestBar bar;
  final Color track, markerColor;
  _RestBarPainter(this.bar, this.track, this.markerColor);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    if (bar.empty) return;
    final fill = Paint()..color = bar.color;
    final w = size.width * (bar.fraction ?? 1).clamp(0.0, 1.0);
    if (bar.striped) {
      // Diagonal stripes, 6 on and 5 off, leaning right.
      for (var x = -size.height; x < size.width; x += 11) {
        canvas.drawPath(
          Path()
            ..moveTo(x, size.height)
            ..lineTo(x + 6, size.height)
            ..lineTo(x + 6 + size.height, 0)
            ..lineTo(x + size.height, 0)
            ..close(),
          fill,
        );
      }
    } else if (bar.dashed) {
      fill.color = bar.color.withValues(alpha: .7);
      for (var x = 0.0; x < w; x += 12) {
        canvas.drawRect(Rect.fromLTWH(x, 0, min(8, w - x), size.height), fill);
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, w, size.height),
          const Radius.circular(3),
        ),
        fill,
      );
    }
    if (bar.marker case final m?) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * m - 1, 0, 2, size.height),
        Paint()..color = markerColor,
      );
    }
  }

  @override
  bool shouldRepaint(_RestBarPainter old) =>
      old.bar.fraction != bar.fraction ||
      old.bar.color != bar.color ||
      old.bar.dashed != bar.dashed ||
      old.bar.striped != bar.striped ||
      old.bar.marker != bar.marker ||
      old.track != track;
}

/// How far a rep range is from its increase: before the first set what it takes (3×8), then what the
/// done sets still miss of the top, until every set made it. Null without a range.
String? rangeProgress(ExerciseLog log, {bool auto = false}) {
  final top = log.maxReps;
  if (top == null) return null;
  final goal = '${log.reps.length}×$top${log.timed ? ' s' : ''}';
  final missing = [
    for (final r in log.reps)
      if (r != null) max(0, top - r),
  ].fold(0, (a, b) => a + b);
  if (log.setsDone == log.reps.length && missing == 0) {
    return auto ? tr.rangeGoalDone(goal) : tr.rangeDone(goal);
  }
  if (log.setsDone == 0) return tr.rangeIncreaseAt(goal);
  if (missing == 0) return tr.rangeAllTop(goal);
  return (log.timed ? tr.rangeMissingSeconds : tr.rangeMissingReps)(
    goal,
    missing,
  );
}

/// Rest timer colors: resting, about to go or just over, too long.
enum RestZone { rest, soon, late }

/// The zone with [left] seconds of rest left of [target]: orange from 30 s before the end (half the
/// rest when it's shorter than a minute) to 30 s over, red after that.
RestZone restZone(int left, int target) => left <= -30
    ? RestZone.late
    : left <= min(30, target ~/ 2)
    ? RestZone.soon
    : RestZone.rest;

/// Whether [log] trains an exercise in auto mode in [s]'s plan: the reserve is then always asked.
bool autoRir(Session s, ExerciseLog log) =>
    planEntryOf(
      store.workouts.where((w) => w.id == s.workoutId).firstOrNull,
      s.exercises,
      log,
    )?.auto ??
    false;

/// A dialog to write or clear an exercise's cue in the plan of [workout]; null when cancelled, '' to clear.
Future<String?> showCueDialog(BuildContext context, String? cue, {required String workout}) async {
  final field = TextEditingController(text: cue ?? '');
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr.cue),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: field,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            maxLength: cueMaxLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: tr.cueHint, border: const OutlineInputBorder()),
          ),
          Text(tr.cueFor(workout), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, field.text), child: Text(tr.save)),
      ],
    ),
  );
  return result;
}

/// Which sets a weight change in the sheet applies to.
enum WeightScope { set, open, all }

/// What the weight sheet returns: the weight, which sets of today it applies to and whether this workout's plan
/// takes it too.
typedef WeightChoice = ({double kg, WeightScope scope, bool plan});

/// Whether a change to set [i] with [scope] hits set [j].
bool scopeHits(ExerciseLog log, int i, int j, WeightScope scope) => switch (scope) {
      WeightScope.set => j == i,
      WeightScope.open => j == i || log.reps[j] == null,
      WeightScope.all => true,
    };

/// "80 kg", or per set "80/80/70 kg".
String weightsLabel(List<double> kg) =>
    kg.toSet().length == 1 ? weightLabel(kg.first) : '${kg.map(weightNum).join('/')} $unitLabel';

/// Sheet to edit the weight of set [i]: type it or step it by [step], choose which sets it applies
/// to ([scope] preselected) and, with a [plan], whether only today or this workout's plan too (today by
/// default; `weights` null = the plan can't take it here, the choice shows why). Without [plan] (a past
/// training) there's no plan choice at all. Null when closed without saving.
Future<WeightChoice?> showWeightSheet(
  BuildContext context,
  ExerciseLog log,
  int i, {
  required double step,
  List<double> loads = const [],
  WeightScope scope = WeightScope.open,
  ({String workout, List<double>? weights})? plan,
}) async {
  var toPlan = false;
  final setup =
      log.barbellSetups[unit.value] ?? BarbellSetup.defaults(unit.value);
  final field = TextEditingController(text: weightNum(log.weights[i]));
  double? exactWeight = log.weights[i];
  double? parse() => switch (exactWeight ?? parseWeight(field.text)) {
    final kg? when kg >= minWeight && kg <= 1000 => kg,
    _ => null,
  };
  final result = await showModalBottomSheet<WeightChoice>(
    context: context,
    isScrollControlled: true, // lets the sheet move above the keyboard
    showDragHandle: true,
    // Never over the live strip: the rest and the pulse stay in sight while a set is edited.
    constraints: BoxConstraints(maxHeight: max(320, MediaQuery.sizeOf(context).height - 150)),
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) {
        final c = Theme.of(context).colorScheme;
        final w = parse();
        void nudge(int dir) {
          final next = nudgeWeight(w ?? log.weights[i], step, dir, loads: loads);
          setSheet(() {
            exactWeight = next;
            field.text = weightNum(next);
          });
        }

        Widget stepButton(IconData icon, int dir) => IconButton.filledTonal(
          iconSize: 28,
          style: IconButton.styleFrom(
            fixedSize: const Size(56, 56),
            backgroundColor: c.surfaceContainerHigh,
          ),
          icon: Icon(icon),
          tooltip: loads.isEmpty
              ? '${dir < 0 ? '−' : '+'}${weightNum(step)} $unitLabel'
              : weightLabel(nudgeWeight(w ?? log.weights[i], step, dir, loads: loads)),
          onPressed: () => nudge(dir),
        );
        return SingleChildScrollView(
          child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      log.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    tr.setOf(i + 1, log.reps.length),
                    style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  stepButton(Icons.remove, -1),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: field,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        suffixText: unitLabel,
                        errorText: w == null
                            ? tr.weightBetween(
                                weightLabel(minWeight),
                                weightLabel(1000),
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onChanged: (_) => setSheet(() => exactWeight = null),
                      onTap: () => field.selection = TextSelection(
                        baseOffset: 0,
                        extentOffset: field.text.length,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  stepButton(Icons.add, 1),
                ],
              ),
              if (w != null &&
                  w > 0 &&
                  log.usesPlates) ...[
                const SizedBox(height: 8),
                Text(
                  perSideLabel(w, setup),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                tr.applyTo,
                style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              SegmentedButton<WeightScope>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: WeightScope.set,
                    label: Text(tr.thisSet),
                  ),
                  ButtonSegment(
                    value: WeightScope.open,
                    label: Text(tr.openSets),
                  ),
                  ButtonSegment(
                    value: WeightScope.all,
                    label: Text(tr.allSets),
                  ),
                ],
                selected: {scope},
                onSelectionChanged: (v) => setSheet(() => scope = v.single),
              ),
              if (plan != null) ...[
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, label: Text(tr.weightTodayOnly)),
                    ButtonSegment(
                      value: true,
                      enabled: plan.weights != null,
                      label: Text(tr.weightUpdatePlan),
                    ),
                  ],
                  selected: {toPlan},
                  onSelectionChanged: (v) => setSheet(() => toPlan = v.single),
                ),
                const SizedBox(height: 8),
                if (plan.weights == null)
                  Text(tr.weightPlanUnavailable, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant))
                else if (toPlan && w != null)
                  Text(
                    tr.weightPlanSummary(
                      plan.workout,
                      weightsLabel(plan.weights!),
                      weightsLabel([
                        for (final (j, kg) in plan.weights!.indexed) scopeHits(log, i, j, scope) ? w : kg,
                      ]),
                    ),
                    style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                  ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(tr.close),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: w == null
                          ? null
                          : () => Navigator.pop(context, (kg: w, scope: scope, plan: toPlan && plan?.weights != null)),
                      child: Text(tr.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    ),
  );
  // No field.dispose() here: the sheet's closing animation still rebuilds the TextField.
  return result;
}

/// Sets the weight of set [i], and depending on [scope] of other sets of the exercise too.
void applyWeightScope(ExerciseLog log, int i, double w, WeightScope scope) {
  for (var j = 0; j < log.weights.length; j++) {
    if (scopeHits(log, i, j, scope)) log.weights[j] = w;
  }
}

/// Sheet to enter the minutes and distance of a cardio exercise; null when closed without saving.
/// [running]: minutes on the stopwatch, the suggestion when nothing is entered yet.
/// [focusDistance]: open the keyboard on distance when launched from the distance button.
Future<({int? minutes, double? km})?> showCardioSheet(
  BuildContext context,
  ExerciseLog log, {
  int? running,
  bool focusDistance = false,
}) async {
  final minutes = TextEditingController(
    text:
        '${log.reps[0] ?? running ?? (log.targetReps > 0 ? log.targetReps : '')}',
  );
  final distance = TextEditingController(
    text: switch (log.km ?? log.targetKm) {
      final km? => distanceNum(km),
      null => '',
    },
  );
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            log.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: minutes,
                  autofocus: !focusDistance,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: tr.durationGoal,
                    suffixText: tr.minutesUnit,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: distance,
                  autofocus: focusDistance,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: tr.distanceOptional,
                    suffixText: distanceLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr.close),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(tr.save),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  if (saved != true) return null;
  final m = int.tryParse(minutes.text.trim());
  return (
    minutes: m != null && m > 0 ? m : null,
    km: parseDistance(distance.text),
  );
}

/// What the cardio sheet returned, into the log; no minutes means not done, and then no distance either.
void applyCardio(ExerciseLog log, ({int? minutes, double? km}) result) {
  log.reps[0] = result.minutes;
  log.km = result.minutes == null ? null : result.km;
}

const _alert = MethodChannel('ferrolog/alert');

/// Keeps the display on while [on] (Android, see MainActivity.kt); elsewhere nothing.
Future<void> keepScreenOn(bool on) async {
  try {
    await _alert.invokeMethod('keepScreenOn', {'on': on});
  } on MissingPluginException {
    // web, tests
  }
}

/// Shows the app over the lock screen while [on] (Android, see MainActivity.kt), so a glance
/// at the rest timer doesn't need an unlock. Leaving the page clears it again.
Future<void> showWhenLocked(bool on) async {
  try {
    await _alert.invokeMethod('showWhenLocked', {'on': on});
  } on MissingPluginException {
    // web, tests
  }
}

/// The countdown signals: a short double beep (rest: 30 and 15 s, lead-in: 10 s), a higher one
/// (3, 2, 1) and a long one (0, go). Each vibrates too, as configured, in the same rhythm.
enum Beep { twice, last, end }

/// The beep for the rest going from [before] to [now] seconds left between two ticks: the lowest
/// mark passed (a tick can come late, or the app was away), null when none.
Beep? restBeep(int before, int now) {
  if (now >= before || before <= 0) return null;
  if (now <= 0) return Beep.end;
  for (var m = now; m < before; m++) {
    if (m <= 3) return Beep.last;
    if (m == 15 || m == 30) return Beep.twice;
  }
  return null;
}

/// The beep for a timed set's lead-in going from [before] to [now] seconds to go: double at 10,
/// higher at 3, 2, 1, long at go; null when no mark was passed.
Beep? leadInBeep(int before, int now) {
  if (now >= before || before <= 0) return null;
  if (now <= 0) return Beep.end;
  for (var m = now; m < before; m++) {
    if (m <= 3) return Beep.last;
    if (m == 10) return Beep.twice;
  }
  return null;
}

/// Plays [beep] and vibrates with it, each as configured (Android, see MainActivity.kt). The
/// countdown marks before the end follow the switch "Countdown" (`rest.warning`). [restLeft] marks
/// a rest beep: Android's training service plays those itself and the app's one is dropped there.
Future<void> restAlert([Beep beep = Beep.end, int? restLeft]) async {
  if (beep != Beep.end && !(prefs.getBool('rest.warning') ?? true)) return;
  final sound = prefs.getBool('rest.sound') ?? true,
      vibrate = prefs.getBool('rest.vibrate') ?? true;
  if (!sound && !vibrate) return;
  try {
    await _alert.invokeMethod('restOver', {
      'sound': sound,
      'vibrate': vibrate,
      'beep': beep.name,
      'restLeft': ?restLeft,
    });
  } on MissingPluginException {
    if (vibrate) HapticFeedback.heavyImpact(); // other platforms: best effort
  }
}
