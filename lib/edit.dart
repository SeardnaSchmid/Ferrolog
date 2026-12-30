import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'language.dart';
import 'loading.dart';
import 'main.dart';
import 'body_map.dart';
import 'model.dart';
import 'plates_sheet.dart';
import 'muscles.dart';
import 'rest_learning.dart';
import 'templates.dart';
import 'units.dart';

/// Edits a copy of a workout; nothing is stored until "Speichern".
class EditWorkout extends StatefulWidget {
  final Workout workout;
  const EditWorkout(this.workout, {super.key});

  @override
  State<EditWorkout> createState() => _EditWorkoutState();
}

class _EditWorkoutState extends State<EditWorkout> {
  Workout get w => widget.workout;
  late final bool isNew = !store.workouts.any((x) => x.id == w.id);
  late final nameField = TextEditingController(text: w.name);
  Program? program; // picked template; null = none yet or "Custom"
  Day? day;
  bool custom = false;
  bool changedByHand = false; // exercises edited since the template was applied
  String? autoName; // name the template set; replaced again as long as it wasn't typed over

  @override
  void dispose() {
    nameField.dispose();
    super.dispose();
  }

  /// Shows a template day's exercises right away (WYSIWYG). Asks first if the list was edited by hand.
  Future<void> applyDay(Program p, Day? d) async {
    if (changedByHand && w.exercises.isNotEmpty) {
      if (!await confirm(context, tr.replaceExercisesAsk)) return;
    }
    setState(() {
      program = d == null ? null : p;
      day = d;
      custom = d == null;
      w.exercises = [
        for (final (name, sets, reps) in d?.exercises ?? const <(String, int, int)>[])
          knownExercise(exerciseLabel(name), sets: sets, reps: reps, shared: p.shares(name))
            ..shared = p.shares(name)
            ..maxReps = d!.upTo[name],
      ];
      changedByHand = false;
      final next = d?.workoutName;
      if (nameField.text.trim().isEmpty || nameField.text == autoName) {
        nameField.text = next ?? '';
        w.name = nameField.text;
        autoName = next;
      }
    });
  }

  /// Histories to take along on "Speichern": old name → new name.
  final renames = <String, String>{};

  Future<void> editExercise([int? index]) async {
    final result = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ExerciseEditor(index == null ? null : w.exercises[index].copy(),
            workout: w, taken: {for (final (i, e) in w.exercises.indexed) if (i != index) e.name}),
      ),
    );
    if (result == null || !mounted) return;
    if (index != null) {
      final before = w.exercises[index].name;
      // Renamed twice before saving: the history still sits under the first name.
      final from = renames.entries.where((r) => r.value == before).firstOrNull?.key ?? before;
      renames.remove(from);
      if (from != result.name && await transferHistory(context, w, from, result.name)) renames[from] = result.name;
    }
    setState(() {
      index == null ? w.exercises.add(result) : w.exercises[index] = result;
      changedByHand = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? tr.newWorkout : tr.editWorkout),
        actions: [
          if (!isNew)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: tr.deleteWorkout,
              onPressed: () async {
                if (!await confirm(context, tr.deleteWorkoutAsk(w.name))) return;
                store.deleteWorkout(w);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: () async {
                if (w.name.trim().isEmpty) w.name = tr.newWorkout;
                final names = {for (final e in w.exercises) e.name};
                for (final MapEntry(key: from, value: to) in renames.entries) {
                  if (names.contains(to)) await store.renameExercise(from, to);
                }
                await store.saveWorkout(w);
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(tr.save),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: nameField,
              autofocus: isNew,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr.name,
                hintText: tr.example(tr.workoutA),
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => w.name = v,
            ),
          ),
          // Templates only for new workouts, so an existing one isn't replaced by accident.
          if (isNew) templatePicker(context),
          // Exercises from before the auto mode (or a template) stay fixed until switched; one tap does all.
          if (w.exercises.where((e) => !e.auto && !e.cardio && !e.noWeight).length case final n when n > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(children: [
                Expanded(
                  child: Text(tr.fixedSteps(n),
                      style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(tr.allAuto),
                  onPressed: () => setState(() {
                    for (final e in w.exercises) {
                      if (!e.cardio && !e.noWeight) e.auto = true;
                    }
                    changedByHand = true;
                  }),
                ),
              ]),
            ),
          Expanded(
            child: ReorderableListView(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              footer: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: DashedAddButton(tr.exercise, editExercise),
              ),
              onReorder: (from, to) => setState(() {
                changedByHand = true;
                if (to > from) to--;
                w.exercises.insert(to, w.exercises.removeAt(from));
              }),
              children: [
                for (final (i, e) in w.exercises.indexed)
                  ListTile(
                    key: ObjectKey(e),
                    title: Text(e.name),
                    subtitle: Text(e.cardio
                        ? tr.cardioLine(cardioLabel(e.reps, e.km))
                        : [
                            setsLabel(e.repsPerSet, e.maxReps),
                            if (!e.noWeight) weightLabel(e.weight),
                            if (e.auto && !e.noWeight) tr.auto
                            else if (e.up && !e.noWeight) e.loads.isNotEmpty ? tr.loadsNext : tr.onSuccess(weightLabel(e.increment)),
                          ].join(' · ')),
                    onTap: () => editExercise(i),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: tr.editExercise,
                          onPressed: () => editExercise(i),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: tr.removeExercise,
                          onPressed: () => setState(() {
                            w.exercises.remove(e);
                            changedByHand = true;
                          }),
                        ),
                        ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Program chips, and below them the program's days when it has more than one.
  Widget templatePicker(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final p = program;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr.template, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.onSurfaceVariant)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in programs)
            ChoiceChip(
              showCheckmark: false,
              label: Text(x.name),
              selected: p == x,
              onSelected: (_) => applyDay(x, x.days.first),
            ),
          ChoiceChip(
            showCheckmark: false,
            avatar: const Icon(Icons.edit, size: 14),
            label: Text(tr.custom),
            selected: custom,
            onSelected: (_) => applyDay(programs.first, null),
          ),
        ]),
        if (p != null && p.days.length > 1) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.subdirectory_arrow_right, size: 18, color: c.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in p.days)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(d.name),
                    selected: day == d,
                    onSelected: (_) => applyDay(p, d),
                  ),
              ]),
            ),
          ]),
        ],
        if (p?.note case final note?) ...[
          const SizedBox(height: 6),
          Text(note, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
        ],
        if (custom) ...[
          const SizedBox(height: 6),
          Text(tr.customHint, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
        ],
      ]),
    );
  }
}

/// Asks, when an exercise of [w] was renamed from [from] to [to], whether its history goes along; true =
/// take it along (see [Store.renameExercise]). Not asked (false) with no history to take, for a swap ([to]
/// has its own history and [from] stays in another workout), or when the two can't become one.
Future<bool> transferHistory(BuildContext context, Workout w, String from, String to) async {
  if (from == to || store.historyOf(from).isEmpty) return false;
  final elsewhere = store.workouts.where((x) => x.id != w.id);
  bool has(Workout x, String name) => x.exercises.any((e) => e.name == name);
  if (store.historyOf(to).isNotEmpty && elsewhere.any((x) => has(x, from))) return false;
  if (elsewhere.any((x) => has(x, from) && has(x, to))) return false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: Text(tr.transferAsk(from, to)),
          content: Text(tr.transferHint(from, to)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.newExercise)),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.transfer)),
          ],
        ),
      ) ??
      false;
}

/// The weights of a machine with uneven steps, typed one after the other; empty when removed, null on cancel.
Future<List<double>?> showLoadsDialog(BuildContext context, List<double> loads) {
  final field = TextEditingController(text: loads.map(weightNum).join('  '));
  return showDialog<List<double>>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, setDialog) {
      final parsed = parseLoads(field.text);
      final ok = parsed != null && parsed.length >= 2;
      return AlertDialog(
        title: Text(tr.loadsTitle),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr.loadsAsk),
          const SizedBox(height: 12),
          TextField(
            controller: field,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: tr.loadsExample,
              suffixText: unitLabel,
              border: const OutlineInputBorder(),
              errorText: field.text.trim().isEmpty || ok ? null : tr.loadsError,
            ),
            onChanged: (_) => setDialog(() {}),
          ),
          if (ok) ...[const SizedBox(height: 8), Text(loadsLabel(parsed))],
        ]),
        actions: [
          if (loads.isNotEmpty)
            TextButton(onPressed: () => Navigator.pop(context, const <double>[]), child: Text(tr.loadsRemove)),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.cancel)),
          FilledButton(onPressed: ok ? () => Navigator.pop(context, parsed) : null, child: Text(tr.save)),
        ],
      );
    }),
  );
}

/// Full-screen add/edit of one exercise (design screen 07): search in German or English,
/// steppers for sets and reps, one weight or one per set, rest time and automatic adjustment.
/// Works on a copy; returns it on "Hinzufügen"/"Übernehmen", null on close.
class ExerciseEditor extends StatefulWidget {
  final Exercise? initial;

  /// Names of the workout's other exercises: the same name twice in one workout isn't allowed.
  final Set<String> taken;

  /// Editing an exercise of the running training: only what it is and its sets. Rest and the automatic
  /// adjustment belong to the plan and stay hidden.
  final bool forTraining;

  /// The workout it belongs to; null in a training.
  final Workout? workout;
  const ExerciseEditor(this.initial, {super.key, this.taken = const {}, this.forTraining = false, this.workout});

  @override
  State<ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<ExerciseEditor> {
  late final Exercise e = widget.initial ?? Exercise(name: '', auto: true); // new ones start in auto mode
  late final nameField = TextEditingController(text: e.name);
  late List<double> ws = List.of(e.noWeight ? List.filled(e.sets, 20.0) : e.weights); // kg, one per set
  late List<int> rs = List.of(e.repsPerSet); // reps, one per set
  late bool noWeight = e.noWeight;
  late final weightsBefore = List.of(e.weights); // a weight raised by hand ends the bridge too
  late final repsBefore = List.of(e.repsPerSet); // reps changed by hand end an auto mode's rep bridge
  late final topBefore = e.maxReps;
  late int? maxReps = e.maxReps; // rep range top, null = fixed reps
  late bool byDistance = e.cardio && e.km != null; // cardio goal
  String? filledFrom; // catalogue/used exercise whose defaults were taken
  bool typed = false; // suggestions only once the name was typed, not for an opened exercise
  String? editing; // chip group with its "Eigene" input open: 'pause', 'inc' or 'dec'
  Muscles? muscles; // changed in this editor; null = follow the name
  final draft = TextEditingController();
  late final cueField = TextEditingController(text: e.cue ?? '');

  /// Reps changed by hand; a set more or less with the same goal is none.
  bool get repsChanged => rs.indexed.any((s) => s.$2 != repsBefore[min(s.$1, repsBefore.length - 1)]);

  @override
  void initState() {
    super.initState();
    // Read now: later they'd show what was edited.
    repsBefore;
    weightsBefore;
    topBefore;
  }

  @override
  void dispose() {
    cueField.dispose();
    nameField.dispose();
    draft.dispose();
    super.dispose();
  }

  List<String> get knownNames => {
        ...exerciseCatalogue.keys.map(exerciseLabel),
        ...cardioCatalogue.keys.map(exerciseLabel),
        for (final w in store.workouts) ...w.exercises.map((e) => e.name),
        ...store.loggedExercises,
      }.toList()
        ..sort();

  List<String> get suggestions => typed ? searchExercises(e.name, knownNames).take(6).toList() : [];

  void pick(String name) {
    nameField.text = name;
    final x = knownExercise(name);
    final planned = store.workouts.any((w) => w.exercises.any((y) => y.name == name));
    final keepTargets = widget.forTraining && widget.initial != null && !e.cardio && !x.cardio && e.timed == x.timed;
    final targets = keepTargets ? rs : x.repsPerSet;
    setState(() {
      e
        ..name = name
        ..cardio = x.cardio
        ..timed = x.timed
        ..km = x.km
        ..sets = targets.length
        ..reps = targets.first
        ..weight = x.weight
        ..increment = x.increment
        ..up = x.up
        ..decrement = x.decrement
        ..down = x.down
        ..failsToDeload = x.failsToDeload
        // As set up in another workout; else a new exercise stays in auto mode, an opened one keeps its mode.
        ..auto = planned ? x.auto : widget.initial == null || e.auto
        ..loadStep = x.loadStep
        ..loads = x.loads
        ..barbellSetups = x.barbellSetups
        ..barbell = x.barbell
        ..restSeconds = x.restSeconds;
      noWeight = x.noWeight;
      final weights = x.weights;
      ws = List.generate(targets.length, (i) => noWeight ? 20.0 : weights[min(i, weights.length - 1)]);
      rs = List.of(targets);
      if (!keepTargets) maxReps = x.maxReps;
      byDistance = x.cardio && x.km != null;
      e.failRestSeconds = x.failRestSeconds;
      filledFrom = name;
    });
  }

  double get step => store.loadStepOf(e).$1;

  bool get invalidFixedStep => !e.cardio && !noWeight && !e.auto && e.loadStep != null &&
      ((e.up && !fitsLoadStep(e.increment, step)) || (e.down && !fitsLoadStep(e.decrement, step)));

  /// Distance goal ± 0,5 (km or mi), never below 0,5.
  double nudgedKm(int dir) {
    final perUnit = unit.value == WeightUnit.lb ? kmPerMile : 1.0;
    return max(.5, ((e.km ?? 5) / perUnit * 2).round() / 2 + dir * .5) * perUnit;
  }

  double nudged(double kg, int dir) => nudgeWeight(kg, step, dir, loads: e.loads);

  Exercise result() {
    e.name = e.name.trim();
    if (!widget.forTraining) e.cue = cleanCue(cueField.text);
    if (muscles case final m? when !e.cardio) setMuscles(e.name, m);
    if (e.cardio) {
      return e
        ..sets = 1
        ..setWeights = null
        ..setReps = null
        ..maxReps = null
        ..failRestSeconds = null
        ..learnRest = false
        ..setRests = {}
        ..restTrial = null
        ..weight = 0
        ..timed = false
        ..reps = byDistance ? 0 : max(1, e.reps)
        ..km = byDistance ? e.km ?? 5 : null
        ..up = false
        ..down = false;
    }
    e
      ..km = null
      ..sets = rs.length
      ..reps = rs.first
      ..setReps = rs.toSet().length == 1 ? null : List.of(rs)
      ..maxReps = maxReps == null ? null : max(maxReps!, rs.reduce(max))
      ..weight = noWeight ? 0 : ws.reduce(max)
      ..setWeights = noWeight || ws.toSet().length == 1 ? null : List.of(ws);
    if (noWeight) {
      e
        ..up = false
        ..down = false;
    }
    e.setRests.removeWhere((set, _) => set >= e.sets); // learned for a set that's gone
    if (maxReps != topBefore) e.state?.topFrom = null; // set by hand
    if (repsChanged || (maxReps != null && e.state?.topFrom == null)) {
      e.state?.bridgeFrom = null;
    } else if (!e.auto || noWeight || e.raisedFrom(weightsBefore)) {
      e.endBridge();
    }
    return e;
  }

  /// The other workouts with this exercise, whose weight it can share.
  List<(Workout, Exercise)> get elsewhere => [
        if (widget.workout case final own?)
          for (final w in store.workouts)
            if (w.id != own.id)
              for (final x in w.exercises)
                if (x.name == e.name.trim() && !x.cardio && x.timed == e.timed) (w, x),
      ];

  Widget shareSwitch(List<(Workout, Exercise)> others) {
    final own = widget.workout!;
    final sharing = store.enlists(own, e.name.trim()) ? others : [for (final x in others) if (x.$2.shared) x];
    String names(List<(Workout, Exercise)> l) => l.map((x) => x.$1.name).join(', ');
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(tr.shareWeight),
      subtitle: Text(!e.shared
          ? tr.shareWeightOff(names(others))
          : sharing.isEmpty
              ? tr.shareWeightAlone(names(others))
              : tr.shareWeightOn(names(sharing))),
      value: e.shared,
      onChanged: (v) => setState(() {
        e.shared = v;
        if (!v) return;
        // From where it was trained last, shown right away.
        if (store.newestPlanOf(e.name.trim()) case (final w, final x) when w.id != own.id && x.timed == e.timed) {
          noWeight = x.noWeight;
          if (!noWeight) ws = [for (var i = 0; i < rs.length; i++) x.weights[min(i, x.sets - 1)]];
          e.fails = x.fails;
        }
      }),
    );
  }

  /// Bar and plates for the plates per side, or that there are none (a machine, dumbbells).
  Widget platesPicker() {
    final setup = e.barbellSetups[unit.value] ?? BarbellSetup.defaults(unit.value);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(tr.platesTitle),
      subtitle: Text(!e.usesPlates
          ? tr.platesNone
          : tr.platesSummary('${plateNum(setup.bar)} $unitLabel',
              setup.plates.isEmpty ? tr.platesUsual : setup.plates.map(plateNum).join(' · '))),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final picked = await showPlatesSheet(context,
            name: e.name, setup: e.barbellSetups[unit.value], barbell: e.usesPlates, kg: ws.reduce(max));
        if (picked != null && mounted) {
          setState(() => e
            ..barbellSetups = withSetup(e.barbellSetups, unit.value, picked.setup)
            ..barbell = barbellChoice(e.name, picked.barbell));
        }
      },
    );
  }

  Widget loadStepPicker(TextStyle muted) {
    final presets = unit.value == WeightUnit.kg
        ? const [0.25, 0.5, 1, 1.25, 2, 2.5, 5, 10]
        : const [0.5, 1, 2.5, 5, 10];
    final current = e.loadStep;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(tr.loadStep),
      subtitle: Text(e.loads.isNotEmpty
          ? loadsLabel(e.loads)
          : current == null ? tr.loadStepSuggested(weightLabel(step)) : weightLabel(step)),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      childrenPadding: const EdgeInsets.only(bottom: 12),
      children: [
        if (!e.usesPlates || e.loads.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr.loadsTitle),
            subtitle: Text(e.loads.isEmpty ? tr.loadsHint : loadsLabel(e.loads)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final loads = await showLoadsDialog(context, e.loads);
              if (loads != null && mounted) {
                setState(() {
                  e.loads = loads;
                  if (loads.isNotEmpty) e.loadStep = null;
                });
              }
            },
          ),
        if (e.loads.isEmpty) ...[
        Text(tr.loadStepHint, style: muted),
        const SizedBox(height: 10),
        chips(
          key: 'step',
          presets: presets,
          current: current == null ? 0 : current * (unit.value == WeightUnit.lb ? lbPerKg : 1),
          none: current == null,
          lead: ChoiceChip(
            showCheckmark: false,
            label: Text(tr.loadStepSuggested(weightLabel(step))),
            selected: current == null && editing != 'step',
            onSelected: (_) => setState(() {
              e.loadStep = null;
              editing = null;
            }),
          ),
          label: (v) => weightLabel(toKg(v)),
          set: (v) => e.loadStep = toKg(v),
          hint: tr.example(weightNum(step)),
          unitText: unitLabel,
          parse: parseStep,
        ),
        ],
      ],
    );
  }

  double? parseStep(String input) {
    final value = double.tryParse(input.trim().replaceAll(',', '.'));
    if (value == null || validLoadStep(toKg(value)) == null) return null;
    final rounded = (value * 100).roundToDouble() / 100;
    return validLoadStep(toKg(rounded)) == null ? null : rounded;
  }

  /// Sheet for one set: reps and weight, for this set or all sets; or delete it.
  Future<void> editSet(int i) async {
    var r = rs[i], w = ws[i], all = rs.toSet().length == 1 && ws.toSet().length == 1, delete = false;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(builder: (context, setSheet) {
        final c = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(e.name.trim().isEmpty ? tr.set : e.name.trim(),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              Text(tr.setOf(i + 1, rs.length), style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                // Typing doesn't rebuild the sheet, so the field keeps focus; ± swap in the new value.
                child: e.timed
                    ? BigStepper(maxReps == null ? tr.seconds : tr.secondsAtLeast, '$r', () => setSheet(() => r = max(5, (r - 1) ~/ 5 * 5)),
                        () => setSheet(() => r = min(600, r ~/ 5 * 5 + 5)),
                        onTyped: (v) => r = (int.tryParse(v) ?? r).clamp(1, 600))
                    : BigStepper(maxReps == null ? tr.reps : tr.repsAtLeast, '$r',
                        () => setSheet(() => r = max(1, r - 1)), () => setSheet(() => r = min(50, r + 1)),
                        onTyped: (v) => r = (int.tryParse(v) ?? r).clamp(1, 50)),
              ),
              if (!noWeight) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: BigStepper(tr.weightIn(unitLabel), weightNum(w), () => setSheet(() => w = nudged(w, -1)),
                      () => setSheet(() => w = nudged(w, 1)),
                      decimal: true,
                      signed: true,
                      onTyped: (v) => w = switch (parseWeight(v)) {
                            final kg? when kg >= minWeight && kg <= 1000 => kg,
                            _ => w,
                          }),
                ),
              ],
            ]),
            if (!noWeight && w < 0) ...[
              const SizedBox(height: 8),
              Text(tr.assistHint,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(tr.thisSet)),
                ButtonSegment(value: true, label: Text(tr.allSets)),
              ],
              selected: {all},
              onSelectionChanged: (v) => setSheet(() => all = v.single),
            ),
            const SizedBox(height: 20),
            Row(children: [
              if (rs.length > 1) ...[
                IconButton.outlined(
                  icon: Icon(Icons.delete_outline, color: c.error),
                  tooltip: tr.deleteSet,
                  onPressed: () {
                    delete = true;
                    Navigator.pop(context, true);
                  },
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr.close),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(tr.save),
                ),
              ),
            ]),
          ]),
        );
      }),
    );
    if (saved != true) return;
    setState(() {
      if (delete) {
        rs.removeAt(i);
        ws.removeAt(i);
      } else if (all) {
        // Only what was changed goes to all sets, so a pyramid keeps its weights when only reps change.
        if (r != rs[i]) rs = List.filled(rs.length, r);
        if (w != ws[i]) ws = List.filled(ws.length, w);
      } else {
        rs[i] = r;
        ws[i] = w;
      }
      if (maxReps case final top?) maxReps = max(top, rs.reduce(max)); // the range top stays above every set
    });
  }

  /// Muscles as chips; a tap goes primary → secondary (counts half) → off.
  Widget musclePicker(BoxDecoration card, TextStyle muted) {
    final (p, s) = muscles ?? musclesOf(e.name) ?? (0, 0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr.muscles, style: const TextStyle(fontWeight: FontWeight.w500)),
        // An own exercise nothing is known about: without muscles it's missing from the statistics.
        if (muscles == null && musclesOf(e.name) == null && e.name.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(tr.unknownExercise,
              style: muted.copyWith(color: Theme.of(context).colorScheme.tertiary, fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 12),
        BodyMap((p, s), height: 180),
        const SizedBox(height: 14),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final g in Muscle.values) // ordered by body region
            FilterChip(
              label: Text(s & g.bit != 0 ? '${g.label} ½' : g.label),
              selected: (p | s) & g.bit != 0,
              showCheckmark: p & g.bit != 0,
              onSelected: (_) => setState(() => muscles = p & g.bit != 0
                  ? (p & ~g.bit, s | g.bit)
                  : s & g.bit != 0
                      ? (p, s & ~g.bit)
                      : (p | g.bit, s)),
            ),
        ]),
        const SizedBox(height: 8),
        Text(tr.musclesHint, style: muted),
      ]),
    );
  }

  /// A new set, copied from the last one.
  void addSet() => setState(() {
        if (rs.length >= 12) return;
        rs.add(rs.last);
        ws.add(ws.last);
      });

  /// Switches between strength and cardio with sensible starting values.
  void setCardio(bool cardio) => setState(() {
        if (cardio == e.cardio) return;
        e.cardio = cardio;
        if (cardio) {
          e
            ..reps = 30 // minutes
            ..km = null;
          byDistance = false;
        } else {
          e.up = true;
          rs = List.filled(3, 8);
          ws = List.filled(3, ws.isEmpty ? 20 : ws.first);
        }
      });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final isNew = widget.initial == null;
    final sugg = suggestions;
    final duplicate = widget.taken.any((t) => searchKey(t) == searchKey(e.name));
    final card = BoxDecoration(
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: c.outlineVariant.withValues(alpha: .6)),
    );
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: tr.close, onPressed: () => Navigator.pop(context)),
        title: Text(isNew ? tr.addExercise : tr.editExercise),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: e.name.trim().isEmpty || duplicate || invalidFixedStep ? null : () => Navigator.pop(context, result()),
              child: Text(isNew ? tr.add : widget.forTraining ? tr.takeOver : tr.save),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          TextField(
            controller: nameField,
            autofocus: isNew,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr.searchExercise,
              errorText: duplicate
                  ? tr.duplicateExercise
                  : null,
              errorMaxLines: 3,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: c.surfaceContainerHigh,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
            ),
            onChanged: (v) => setState(() {
              e.name = v;
              typed = true;
              filledFrom = null;
            }),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final n in sugg) ChoiceChip(showCheckmark: false, label: Text(n), selected: n == e.name, onSelected: (_) => pick(n)),
            if (typed && sugg.isEmpty && e.name.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(tr.noMatch, style: muted),
              ),
          ]),
          if (filledFrom != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.auto_awesome, size: 14, color: c.primary),
              const SizedBox(width: 6),
              Flexible(child: Text(tr.defaultsFrom(filledFrom!), style: muted)),
            ]),
          ],
          const SizedBox(height: 18),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.fitness_center), label: Text(tr.strength)),
              ButtonSegment(value: true, icon: const Icon(Icons.directions_run), label: Text(tr.cardio)),
            ],
            selected: {e.cardio},
            onSelectionChanged: (v) => setCardio(v.single),
          ),
          const SizedBox(height: 18),
          if (e.cardio) ...[
            // One goal: how long or how far. What was actually done is logged in the training.
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, icon: const Icon(Icons.timer_outlined), label: Text(tr.durationGoal)),
                ButtonSegment(value: true, icon: const Icon(Icons.route_outlined), label: Text(tr.distance)),
              ],
              selected: {byDistance},
              onSelectionChanged: (v) => setState(() {
                byDistance = v.single;
                if (byDistance) e.km ??= 5;
                if (!byDistance && e.reps <= 0) e.reps = 30;
              }),
            ),
            const SizedBox(height: 18),
            if (byDistance)
              BigStepper(tr.goalIn(distanceLabel), distanceNum(e.km ?? 5), () => setState(() => e.km = nudgedKm(-1)),
                  () => setState(() => e.km = nudgedKm(1)),
                  decimal: true, onTyped: (v) => e.km = parseDistance(v) ?? e.km)
            else
              BigStepper(tr.goalMinutes, '${max(1, e.reps)}', () => setState(() => e.reps = max(1, e.reps - 1)),
                  () => setState(() => e.reps = min(600, e.reps + 1)),
                  // Typing doesn't rebuild, so the field keeps focus; the steppers swap in the new value.
                  onTyped: (v) => e.reps = (int.tryParse(v) ?? e.reps).clamp(1, 600)),
          ] else ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.fitness_center), label: Text(tr.withWeight)),
              ButtonSegment(value: true, icon: const Icon(Icons.accessibility_new), label: Text(tr.withoutWeight)),
            ],
            selected: {noWeight},
            onSelectionChanged: (v) => setState(() => noWeight = v.single),
          ),
          const SizedBox(height: 8),
          // Held or carried for a time (plank, farmer's walk): seconds instead of reps.
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.repeat), label: Text(tr.reps)),
              ButtonSegment(value: true, icon: const Icon(Icons.timer_outlined), label: Text(tr.time)),
            ],
            selected: {e.timed},
            onSelectionChanged: (v) => setState(() {
              if (v.single == e.timed) return;
              e.timed = v.single;
              rs = List.filled(rs.length, e.timed ? 30 : 8);
              if (e.timed) maxReps = null;
            }),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Text(tr.sets, style: const TextStyle(fontWeight: FontWeight.w500))),
            Flexible(
              child: Text(
                  isNew
                      ? tr.tapSetToChange
                      : widget.forTraining
                          ? tr.thisTrainingTap
                          : tr.nextTrainingTap,
                  textAlign: TextAlign.end,
                  style: muted),
            ),
          ]),
          const SizedBox(height: 8),
          // Four tiles per row, like the sets in the training.
          LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 3 * 8) / 4;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < rs.length; i++)
                _PlanTile(
                    width: w,
                    reps: rs[i],
                    maxReps: maxReps,
                    seconds: e.timed,
                    weight: noWeight ? null : ws[i],
                    onTap: () => editSet(i)),
              if (rs.length < 12) SizedBox(width: w, child: DashedAddButton(tr.set, addSet, height: noWeight ? 56 : 94)),
            ]);
          }),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.timed ? tr.timeRange : tr.repRange),
            subtitle: Text(maxReps == null
                ? e.timed
                    ? tr.rangeOffTime
                    : tr.rangeOffReps
                : (e.timed ? tr.rangeOnSeconds : tr.rangeOnReps)(setsLabel(rs, maxReps, seconds: e.timed), maxReps!)),
            value: maxReps != null,
            onChanged: (on) => setState(() => maxReps = on ? rangeTop(rs.reduce(max), seconds: e.timed) : null),
          ),
          if (maxReps case final top?)
            Row(children: [
              Expanded(child: Text(e.timed ? tr.upToSeconds : tr.upToReps, style: TextStyle(color: c.onSurfaceVariant))),
              IconButton.filledTonal(
                icon: const Icon(Icons.remove, size: 20),
                onPressed: () => setState(() => maxReps = max(rs.reduce(max), top - (e.timed ? 5 : 1))),
              ),
              SizedBox(
                width: 36,
                child: Text('$top', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add, size: 20),
                onPressed: () => setState(() => maxReps = e.timed ? min(600, top + 5) : min(50, top + 1)),
              ),
            ]),
          if (!noWeight) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(tr.adjustWeight, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.primary)),
                  if (e.auto)
                    infoButton(tr.autoHelp, e.timed ? tr.autoHintTimed : tr.autoHintReps, autoRules),
                ]),
                loadStepPicker(muted),
                if (!e.timed) platesPicker(),
                ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: true, icon: const Icon(Icons.auto_awesome_outlined), label: Text(tr.automatic)),
                        ButtonSegment(value: false, icon: const Icon(Icons.tune), label: Text(tr.fixed)),
                      ],
                      selected: {e.auto},
                      onSelectionChanged: (v) => setState(() {
                        e.auto = v.first;
                        editing = null;
                      }),
                    ),
                  ),
                  if (e.auto) ...[
                    if (e.state?.bridgeFrom case final base? when rs.first > base) ...[
                      const SizedBox(height: 10),
                      Text(bridgeLabel(rs.first, base, timed: e.timed), style: muted),
                    ],
                    if ((e.state?.topFrom, maxReps) case (_?, final top?) when top == topBefore) ...[
                      const SizedBox(height: 10),
                      Text(tr.progBridgeRange(top), style: muted),
                    ],
                  ] else ...[
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.trending_up),
                      title: Text(tr.increaseOnSuccess),
                      subtitle: Text(e.up
                          ? e.loads.isNotEmpty ? tr.loadsNext : tr.increaseOn(weightLabel(e.increment))
                          : tr.offWeightStays),
                      value: e.up,
                      onChanged: (on) => setState(() {
                        e.up = on;
                        if (editing == 'inc') editing = null;
                      }),
                    ),
                    if (e.up && e.loads.isEmpty) weightChips('inc', '+', e.increment, (kg) => e.increment = kg),
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.trending_down),
                      title: Text(tr.decreaseOnMiss),
                      subtitle: Text(e.down
                          ? tr.decreaseOn(weightLabel(e.decrement), e.failsToDeload)
                          : tr.offWeightStays),
                      value: e.down,
                      onChanged: (on) => setState(() {
                        e.down = on;
                        if (editing == 'dec') editing = null;
                      }),
                    ),
                    if (e.down) ...[
                      weightChips('dec', '−', e.decrement, (kg) => e.decrement = kg),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: Text(tr.decreaseAfter, style: TextStyle(color: c.onSurfaceVariant))),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.remove, size: 20),
                          onPressed: () => setState(() => e.failsToDeload = max(1, e.failsToDeload - 1)),
                        ),
                        SizedBox(
                          width: 28,
                          child: Text('${e.failsToDeload}',
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        ),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.add, size: 20),
                          onPressed: () => setState(() => e.failsToDeload = min(5, e.failsToDeload + 1)),
                        ),
                      ]),
                    ],
                  ],
                ],
              ]),
            ),
          ],
          if (elsewhere case final others when others.isNotEmpty) shareSwitch(others),
          if (noWeight)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(e.timed ? tr.autoSecondsTitle : tr.autoRepsTitle),
              subtitle: Text(!e.auto
                  ? tr.autoRepsOff
                  : maxReps != null
                      ? tr.autoRepsRange
                      : e.timed
                          ? tr.autoSecondsOn(timedBridgeSeconds, maxBodyweightSeconds)
                          : tr.autoRepsOn(maxBodyweightReps)),
              value: e.auto,
              onChanged: (on) => setState(() => e.auto = on),
            ),
          ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(tr.rest, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.primary)),
                  if (e.learnRest) infoButton(tr.restSmartHelp, tr.restSmartHint, restRules),
                  const Spacer(),
                  // Smart: the range of what applies now, learned rests included.
                  Text(
                    switch ([for (var i = 1; i < rs.length; i++) e.learnRest ? restBefore(e, i) : e.restSeconds]) {
                      final r when e.learnRest && r.isNotEmpty && r.reduce(min) != r.reduce(max) =>
                        '${clock(r.reduce(min))}–${clock(r.reduce(max))}',
                      _ => clock(e.restSeconds),
                    },
                    style: TextStyle(fontWeight: FontWeight.w500, color: c.primary),
                  ),
                ]),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: true, icon: const Icon(Icons.auto_awesome_outlined), label: Text(tr.restSmart)),
                      ButtonSegment(value: false, icon: const Icon(Icons.tune), label: Text(tr.restFixed)),
                    ],
                    selected: {e.learnRest},
                    onSelectionChanged: (v) => setState(() {
                      e.learnRest = v.first;
                      editing = null;
                    }),
                  ),
                ),
                if (e.learnRest) ...[
                  const SizedBox(height: 4),
                  restPulseSwitch(muted),
                  // The sets as in the Sets card, each with the rest the timer gives before it.
                  if (rs.length > 1) ...[
                    const SizedBox(height: 8),
                    Text(tr.restNow, style: muted.copyWith(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    LayoutBuilder(builder: (context, box) {
                      final w = (box.maxWidth - 3 * 8) / 4;
                      return Wrap(spacing: 8, runSpacing: 8, children: [
                        for (var i = 0; i < rs.length; i++)
                          _RestTile(
                            width: w,
                            reps: rs[i],
                            maxReps: maxReps,
                            seconds: e.timed,
                            weight: noWeight ? null : ws[i],
                            rest: i == 0 ? null : e.setRests[i] ?? e.restSeconds,
                            learned: i > 0 && e.setRests.containsKey(i),
                            onTap: i > 0 && e.setRests.containsKey(i) ? () => resetRest(i) : null,
                          ),
                      ]);
                    }),
                    const SizedBox(height: 6),
                    Text(e.setRests.isEmpty ? tr.restNowNone : tr.restNowHint, style: muted),
                  ],
                  const SizedBox(height: 14),
                  Text(tr.restStartValue, style: muted.copyWith(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(tr.restStartHint, style: muted),
                  const SizedBox(height: 8),
                ],
                if (!e.learnRest) const SizedBox(height: 12),
                chips(
                  key: 'pause',
                  presets: const [30, 60, 90, 120, 180],
                  current: e.restSeconds.toDouble(),
                  label: (v) => clock(v.round()),
                  set: (v) => e.restSeconds = v.round(),
                  hint: tr.example('2:30'),
                  unitText: tr.minSecOrSec,
                  parse: parseDuration,
                ),
                const SizedBox(height: 14),
                Text(tr.afterMissedSet, style: muted.copyWith(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                chips(
                  key: 'failpause',
                  presets: const [0, 120, 180, 240, 300], // 0 = same as above
                  current: (e.failRestSeconds ?? 0).toDouble(),
                  label: (v) => v == 0 ? tr.sameAsAbove : clock(v.round()),
                  set: (v) => e.failRestSeconds = v == 0 ? null : v.round(),
                  hint: tr.example('4:00'),
                  unitText: tr.minSecOrSec,
                  parse: parseDuration,
                ),
                if (!e.learnRest) ...[
                  const SizedBox(height: 6),
                  restPulseSwitch(muted),
                ],
                // A test accepted in the recap, still to run.
                if (e.learnRest)
                  if (pendingTrial(store.sessions, e) case final t?)
                    Row(children: [
                      Expanded(child: Text(tr.restTrialPending(clock(t.seconds), t.set + 1), style: muted)),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: tr.restTrialCancel,
                        onPressed: () => setState(() => e.restTrial = null),
                      ),
                    ]),
              ]),
            ),
          ],
          const SizedBox(height: 18),
          musclePicker(card, muted),
          if (!widget.forTraining) ...[
            const SizedBox(height: 18),
            // This workout's cue, shown on the card while training.
            TextField(
              controller: cueField,
              minLines: 1,
              maxLines: 4,
              maxLength: cueMaxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr.cue,
                hintText: tr.cueHint,
                prefixIcon: const Icon(Icons.lightbulb_outline),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          ],
        ],
      ),
    );
  }

  /// "Use heart rate", with an info button explaining what it does.
  Widget restPulseSwitch(TextStyle muted) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Row(children: [
          Flexible(child: Text(tr.restPulse)),
          infoButton(tr.restPulseInfoTitle, tr.restPulseInfo),
        ]),
        subtitle: Text(tr.restPulseHint, style: muted),
        value: e.restPulse,
        onChanged: (on) => setState(() => e.restPulse = on),
      );

  /// Back to the starting value for the rest before set [i], after asking.
  Future<void> resetRest(int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.restBeforeSetRemove),
        content: Text(tr.restResetBody(i + 1, clock(e.setRests[i]!), clock(e.restSeconds))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.remove)),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => e.setRests.remove(i));
  }

  /// ⓘ next to a title: opens a dialog with a hint and the rules.
  Widget infoButton(String title, String hint, [List<(String, String)> rules = const []]) => IconButton(
        icon: Icon(Icons.info_outline, size: 18, color: Theme.of(context).colorScheme.primary),
        visualDensity: VisualDensity.compact,
        tooltip: title,
        onPressed: () => showDialog(
          context: context,
          builder: (context) {
            final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hint),
                  for (final (title, description) in rules) ...[
                    const SizedBox(height: 14),
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(description, style: muted.copyWith(height: 1.4)),
                  ],
                ]),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.ok))],
            );
          },
        ),
      );

  List<(String, String)> get restRules => [
        (tr.restRuleStartTitle, tr.restRuleStart),
        (tr.restRuleMeasureTitle, tr.restRuleMeasure),
        (tr.restRuleShorterTitle, tr.restRuleShorter),
        (tr.restRuleLongerTitle, tr.restRuleLonger),
        (tr.restRuleTestTitle, tr.restRuleTest),
        (tr.restRuleStableTitle, tr.restRuleStable),
      ];

  List<(String, String)> get autoRules => [
        if (maxReps != null) (tr.autoRangeTitle, tr.autoRuleRange),
        (tr.autoWeightTitle, e.timed ? tr.autoRuleTimed : tr.autoRuleDone),
        if (!e.timed && maxReps == null) (tr.autoBridgeTitle, tr.autoRuleBridge),
        (tr.autoDeloadTitle, tr.autoRuleMiss(autoFails)),
      ];

  /// Fixed changes are total weight changes, not the weight of a single plate.
  Widget weightChips(String key, String sign, double kg, void Function(double kg) set) {
    final List<double> presets = unit.value == WeightUnit.kg ? const [0.25, 0.5, 1, 2.5, 5] : const [0.5, 1, 2.5, 5, 10];
    // With a machine's own weights the amount is only a goal, the closest of them counts.
    bool available(double v) => e.loads.isNotEmpty || fitsLoadStep(toKg(v), step);
    double? parseFixed(String input) {
      final value = parseStep(input);
      if (value == null || e.loads.isNotEmpty) return value;
      final kg = toKg(value);
      final snapped = (kg / step).round() * step;
      // A step converted to another unit may have more decimals than the input shows.
      final precision = toKg(unit.value == WeightUnit.lb ? .05 : .005);
      if (snapped > 0 && (snapped - kg).abs() <= precision + 1e-8) {
        return snapped * (unit.value == WeightUnit.lb ? lbPerKg : 1);
      }
      return value;
    }
    final badCurrent = e.loads.isEmpty && !fitsLoadStep(kg, step);
    final explanation = tr.fixedStepUnavailable(weightLabel(step));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      chips(
        key: key,
        presets: presets,
        current: kg * (unit.value == WeightUnit.lb ? lbPerKg : 1),
        label: (v) => '$sign${weightLabel(toKg(v))}',
        set: (v) => set(toKg(v)),
        hint: tr.example(weightNum(step)),
        unitText: unitLabel,
        prefix: sign,
        parse: parseFixed,
        available: available,
        error: explanation,
      ),
      if (badCurrent || presets.any((v) => !available(v))) ...[
        const SizedBox(height: 6),
        Text(badCurrent ? tr.fixedStepChoose(weightLabel(step)) : explanation,
            style: TextStyle(color: badCurrent ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    ]);
  }

  /// Preset chips plus "Eigene", which opens an input for any other value.
  Widget chips({
    required String key,
    required List<num> presets,
    required double current,
    required String Function(double) label,
    required void Function(double) set,
    required String hint,
    required String unitText,
    required double? Function(String) parse,
    String prefix = '',
    Widget? lead,
    bool none = false,
    bool Function(double)? available,
    String? error,
  }) {
    // [none]: no value picked (the [lead] chip stands for it), so neither a preset nor "Eigene" is on.
    final isPreset = none || presets.any((p) => p == current);
    final open = editing == key;
    final value = open ? parse(draft.text) : null;
    final canSave = value != null && (available?.call(value) ?? true);
    void ok() {
      if (!canSave) return;
      setState(() {
        set(value);
        editing = null;
      });
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        ?lead,
        for (final p in presets)
          ChoiceChip(
            showCheckmark: false,
            label: Text(label(p.toDouble())),
            selected: p == current && !open && !none,
            tooltip: available?.call(p.toDouble()) == false ? error : null,
            onSelected: available?.call(p.toDouble()) == false ? null : (_) => setState(() {
              set(p.toDouble());
              editing = null;
            }),
          ),
        ChoiceChip(
          showCheckmark: false,
          avatar: const Icon(Icons.edit, size: 14),
          label: Text(isPreset ? tr.own : label(current)),
          selected: !isPreset || open,
          onSelected: (_) => setState(() {
            editing = open ? null : key;
            draft.text = '';
          }),
        ),
      ]),
      if (open) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              controller: draft,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                isDense: true,
                prefixText: prefix.isEmpty ? null : '$prefix ',
                suffixText: unitText,
                hintText: hint,
                errorText: draft.text.isNotEmpty && !canSave ? error : null,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => ok(),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: canSave ? ok : null, child: Text(tr.ok)),
        ]),
      ],
    ]);
  }
}

/// An exercise as you'd set it up today: your settings from another workout if it's in one,
/// else catalogue defaults with your last logged weight. [sets]/[reps] override (templates).
/// [shared]: takes part in a weight shared between workouts ([Exercise.shared]), from where it stands there.
Exercise knownExercise(String name, {int? sets, int? reps, bool shared = false}) {
  final all = store.workouts.expand((w) => w.exercises).where((x) => x.name == name);
  final used = (shared ? all.where((x) => x.shared).firstOrNull : null) ?? all.firstOrNull;
  final Exercise e;
  if (used != null) {
    e = used.copy()..shared = false;
    if (!(shared && used.shared)) e.fails = 0;
  } else if (cardioCatalogue[catalogueName(name)] case (final minutes, final km)) {
    return Exercise.cardio(name: name, minutes: minutes, km: km);
  } else {
    final d = exerciseCatalogue[catalogueName(name)];
    e = Exercise(name: name, timed: timedExercises.contains(catalogueName(name)));
    if (d != null) {
      e
        ..sets = d.$1
        ..reps = d.$2
        ..weight = d.$3
        ..increment = d.$4
        ..restSeconds = d.$5
        ..failRestSeconds = heavyLifts.contains(catalogueName(name)) ? 120 : null
        ..learnRest = heavyLifts.contains(catalogueName(name))
        // Accessories start with a range: the weight goes up once every set reaches its top.
        ..maxReps = heavyLifts.contains(catalogueName(name)) ? null : rangeTop(d.$2, seconds: e.timed);
      if (unit.value == WeightUnit.lb) {
        // Catalogue values are kg; in lb start on round plates (50 kg → 110 lb, +2,5 kg → +5 lb).
        e
          ..weight = toKg((shown(e.weight) / 5).round() * 5.0)
          ..increment = toKg(stepShown(e.increment));
      }
    }
    if (store.historyOf(name).lastOrNull?.$2 case final logged?) e.weight = logged.weight;
  }
  if (sets != null && sets != e.sets) {
    e
      ..sets = sets
      ..setWeights = null // a different set count can't keep a per-set shape
      ..setReps = null;
  }
  if (reps != null) {
    e
      ..reps = reps
      ..setReps = null;
  }
  return e;
}

/// "2:30" → 150, "90" → 90 (seconds); null when not a positive duration.
double? parseDuration(String s) {
  s = s.trim();
  final parts = s.split(':');
  final secs = parts.length == 2
      ? (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0)
      : int.tryParse(s) ?? 0;
  return secs > 0 ? secs.toDouble() : null;
}

String clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Big number with −/+ underneath, as in the design's sets/reps fields.
class BigStepper extends StatelessWidget {
  final String label, value;
  final VoidCallback onMinus, onPlus;

  /// Makes the value typeable: whole numbers, or with [decimal] a comma/point too.
  final void Function(String)? onTyped;
  final bool decimal;

  /// Typeable below zero too (assistance).
  final bool signed;

  /// Shown greyed while [value] is empty, e.g. the last body weight.
  final String? hint;
  const BigStepper(this.label, this.value, this.onMinus, this.onPlus,
      {super.key, this.onTyped, this.decimal = false, this.signed = false, this.hint});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    const style = TextStyle(fontSize: 28, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]);
    Widget button(IconData icon, VoidCallback onTap, BorderRadius radius) => Expanded(
          child: Material(
            color: c.surfaceContainerHigh,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: SizedBox(height: 44, child: Icon(icon, size: 22)),
            ),
          ),
        );
    return Column(children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.onSurfaceVariant)),
      const SizedBox(height: 6),
      Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16), bottom: Radius.circular(4)),
        ),
        child: switch (onTyped) {
          null => Text(value.isEmpty ? hint ?? '' : value,
              style: value.isEmpty ? style.copyWith(color: c.onSurfaceVariant.withValues(alpha: .45)) : style),
          final typed => TextFormField(
              key: ValueKey(value),
              initialValue: value,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal, signed: signed),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9${decimal ? '.,' : ''}${signed ? '−-' : ''}]'))],
              style: style,
              decoration: InputDecoration.collapsed(
                  hintText: hint ?? '', hintStyle: style.copyWith(color: c.onSurfaceVariant.withValues(alpha: .45))),
              onChanged: typed,
            ),
        },
      ),
      const SizedBox(height: 2),
      Row(children: [
        button(Icons.remove, onMinus,
            const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(4), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(4))),
        const SizedBox(width: 2),
        button(Icons.add, onPlus,
            const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(4), bottomLeft: Radius.circular(4), bottomRight: Radius.circular(16))),
      ]),
    ]);
  }
}

/// A planned set in the editor: reps on top, weight below (none without weight). Tap to edit.
class _PlanTile extends StatelessWidget {
  final double width;
  final int reps;
  final int? maxReps;
  final bool seconds;
  final double? weight;
  final VoidCallback onTap;
  const _PlanTile(
      {required this.width,
      required this.reps,
      required this.maxReps,
      this.seconds = false,
      required this.weight,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final w = weight;
    const figures = [FontFeature.tabularFigures()];
    return SizedBox(
      width: width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: c.surfaceContainer,
          child: InkWell(
            onTap: onTap,
            child: Column(children: [
              Container(
                height: 56,
                color: c.surfaceContainerHigh,
                alignment: Alignment.center,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$reps', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  if (maxReps case final top? when top > reps)
                    TextSpan(text: '–$top', style: TextStyle(fontSize: 16, color: c.onSurfaceVariant)),
                  if (seconds) TextSpan(text: ' s', style: TextStyle(fontSize: 16, color: c.onSurfaceVariant)),
                ]), style: const TextStyle(fontFeatures: figures)),
              ),
              if (w != null) ...[
                const SizedBox(height: 2),
                SizedBox(
                  height: 36,
                  child: Center(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: weightNum(w)),
                      TextSpan(text: ' $unitLabel', style: TextStyle(fontSize: 11, color: c.onSurfaceVariant)),
                    ]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, fontFeatures: figures)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A set as in the Sets card, with the rest before it underneath.
class _RestTile extends StatelessWidget {
  final double width;
  final int reps;
  final int? maxReps;
  final bool seconds;
  final double? weight;
  final int? rest;
  final bool learned;
  final VoidCallback? onTap;
  const _RestTile(
      {required this.width,
      required this.reps,
      required this.maxReps,
      required this.seconds,
      required this.weight,
      required this.rest,
      required this.learned,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final w = weight;
    const figures = [FontFeature.tabularFigures()];
    final color = learned ? c.primary : c.onSurfaceVariant;
    return SizedBox(
      width: width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: c.surfaceContainer,
          child: InkWell(
            onTap: onTap,
            child: Column(children: [
              Container(
                height: 44,
                color: c.surfaceContainerHigh,
                alignment: Alignment.center,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$reps', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  if (maxReps case final top? when top > reps)
                    TextSpan(text: '–$top', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  if (seconds) TextSpan(text: ' s', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  if (w != null) ...[
                    TextSpan(text: ' × ', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                    TextSpan(text: weightNum(w), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ]), style: const TextStyle(fontFeatures: figures), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              SizedBox(
                height: 40,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(rest == null ? Icons.play_arrow_rounded : learned ? Icons.auto_awesome : Icons.timer_outlined,
                      size: 15, color: color),
                  const SizedBox(width: 4),
                  Text(rest == null ? tr.restTileStart : clock(rest!),
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: rest == null ? c.onSurfaceVariant : learned ? c.primary : null, fontFeatures: figures)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
