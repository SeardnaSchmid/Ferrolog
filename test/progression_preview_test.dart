import 'dart:convert';

import 'package:ferrolog/loading.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/next_target.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 0.13: one calculation for the preview and for finishing ([decideExercise]); previews never change anything.
void main() {
  late Store st;
  late SharedPreferences prefs;
  var saves = 0;

  Future<Workout> open(List<Exercise> exercises) async {
    SharedPreferences.setMockInitialValues({});
    unit.value = WeightUnit.kg;
    prefs = await SharedPreferences.getInstance();
    st = Store(prefs)..onSaved = () => saves++;
    final w = Workout(id: 'a', name: 'A', exercises: exercises);
    await st.saveWorkout(w);
    saves = 0;
    return w;
  }

  /// A running training of [w]: [reps] per exercise, [rir] after the last set, [tags].
  Session running(Workout w, List<List<int?>> reps, {List<int?>? rir, List<String> tags = const []}) {
    final s = st.startSession(w, DateTime(2026, 12, 1, 18))
      ..date = DateTime(2026, 12, 1, 18)
      ..tags = [...tags];
    for (final (i, r) in reps.indexed) {
      s.exercises[i].reps.setAll(0, r);
      s.exercises[i].rir = rir?[i];
    }
    return s;
  }

  /// Everything a preview could touch: plans, history, the running training, stored preferences, the save count.
  String snapshot() => jsonEncode({
        'store': st.toJson()..remove('exportedAt'),
        'active': st.active?.toJson(),
        'prefs': {for (final k in prefs.getKeys()) k: prefs.get(k).toString()},
        'revision': st.revision,
        'saves': saves,
      });

  test('13.1 auto bench 80 kg, 3×5 with 2 in reserve, 2,5 kg step: preview and finish both 82,5; the source stays', () async {
    final w = await open([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true, loadStep: 2.5)]);
    final s = running(w, [[5, 5, 5]], rir: [2]);
    final before = snapshot(), log = jsonEncode(s.exercises.single.toJson());
    final p = st.previewProgression(s, s.exercises.single)!;
    expect((p.decision.outcome, p.decision.after.weight), (Progression.up, 82.5));
    expect(snapshot(), before);
    expect(jsonEncode(s.exercises.single.toJson()), log, reason: 'the log itself is not touched');
    expect(w.exercises.single.weight, 80);
    await st.finishSession(s);
    expect(s.exercises.single.decision!.after.weight, 82.5);
    expect(jsonEncode(s.exercises.single.decision!.toJson()), jsonEncode(p.decision.toJson()));
  });

  test('13.2 rows in a range, 5 kg step: single reps up to the top, then the next weight whatever the reserve', () async {
    final w = await open([Exercise(name: 'Rudern', weight: 40, sets: 3, reps: 6, maxReps: 8, auto: true, loadStep: 5)]);
    final s = running(w, [[8, 8, 7]]);
    final p = st.previewProgression(s, s.exercises.single)!;
    expect([p.decision.after.weight, p.decision.after.setReps ?? p.decision.after.reps, p.decision.after.maxReps], [40, 8, 8]);
    expect(nextTargetOf(st, s, s.exercises.single)!.hold, isFalse);
    await st.finishSession(s);
    final top = running(w, [[8, 8, 8]]);
    final up = st.previewProgression(top, top.exercises.single)!;
    expect((up.decision.outcome, up.decision.after.weight, up.decision.after.reps), (Progression.up, 45.0, 6));
    await st.finishSession(top);
    expect(jsonEncode(top.exercises.single.decision!.toJson()), jsonEncode(up.decision.toJson()));
  });

  test('what auto mode reckoned with, in words', () async {
    final w = await open([Exercise(name: 'Rudern', weight: 45, sets: 3, reps: 6, auto: true, loadStep: 5)]);
    List<String> math(List<int> reps, {int? rir}) {
      final s = running(w, [reps], rir: [rir]);
      final p = st.previewProgression(s, s.exercises.single)!;
      return autoMathLabels(p.decision, timed: false, plan: p.plan);
    }

    const above = '50 kg mit 3×6 wären 900 kg: noch zu viel, erst mehr Wdh.';
    expect(math([6, 6, 6]), ['Geschafft: 810 kg, nächstes Ziel: 830 kg (+2,5 %)', above]);
    expect(math([6, 6, 6], rir: 2), [
      'Geschafft: 900 kg, nächstes Ziel: 923 kg (+2,5 %)',
      'Darin zählen 2 Wdh. Reserve mit',
      '50 kg mit 3×6 sind 900 kg: passt',
    ]);
    expect(math([6, 6, 4]), ['Geschafft: 720 kg, nächstes Ziel danach: etwa 738 kg']);
  });

  test('13.4 a miss previewed 100 times changes nothing; finishing lowers the goal once', () async {
    final w = await open([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, auto: true, fails: 2, loadStep: 2.5)
      ..setGoal([6, 5, 5])]);
    final s = running(w, [[5, 4, 3]]);
    await st.saveActive(s);
    saves = 0;
    final before = snapshot();
    for (var i = 0; i < 100; i++) {
      expect(st.previewProgression(s, s.exercises.single)!.decision.outcome, Progression.goalDown);
      nextTargetOf(st, s, s.exercises.single);
    }
    expect(snapshot(), before, reason: 'no fails counted, no goal moved, no preference, no save or sync');
    expect([w.exercises.single.repsPerSet, w.exercises.single.baseReps], [[6, 5, 5], [5, 5, 5]]);
    await st.finishSession(s);
    expect(s.exercises.single.decision!.outcome, Progression.goalDown);
    expect([w.exercises.single.weight, w.exercises.single.repsPerSet], [100, [5, 4, 4]]);
    expect(saves, 1, reason: 'only the commit saves');
  });

  test('13.5 pain tagged after a previewed increase: the preview turns to the pain hold before finishing', () async {
    final w = await open([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true, loadStep: 2.5)]);
    final s = running(w, [[5, 5, 5]], rir: [2]);
    expect(st.previewProgression(s, s.exercises.single)!.decision.outcome, Progression.up);
    s.tags.add(painTag);
    final p = st.previewProgression(s, s.exercises.single)!;
    expect((p.decision.outcome, p.decision.after.weight), (Progression.pain, 80.0));
    expect(nextTargetOf(st, s, s.exercises.single)!.line, 'Halten · Schmerzen notiert, das Gewicht bleibt');
    await st.finishSession(s);
    expect((s.exercises.single.decision!.outcome, w.exercises.single.weight), (Progression.pain, 80.0));
  });

  test('13.6 assisted −15 kg, 5 kg step, target met: 10 kg assistance next, never a negative record', () async {
    final w = await open([Exercise(name: 'Klimmzüge', weight: -15, sets: 3, reps: 5, loadStep: 5, increment: 5)]);
    final s = running(w, [[5, 5, 5]]);
    final p = st.previewProgression(s, s.exercises.single)!;
    expect(p.decision.after.weight, -10);
    expect(nextTargetOf(st, s, s.exercises.single)!.line, 'Nächstes Mal · 10 kg Unterstützung');
    await st.finishSession(s);
    expect(w.exercises.single.weight, -10);
    expect(s.exercises.single.topLoad, 0, reason: 'records compare positive loads only');
    expect(estimated1rm(s.exercises.single), 0);
  });

  test('13.7 units, a rename or new equipment after finishing leave the saved step and target as they were', () async {
    final w = await open([Exercise(name: 'Kniebeuge', weight: 130, sets: 3, reps: 5, loadStep: 10)]);
    final s = running(w, [[5, 5, 5]]);
    await st.finishSession(s);
    final saved = jsonEncode(s.exercises.single.decision!.toJson());
    unit.value = WeightUnit.lb;
    expect(jsonEncode(st.sessions.first.exercises.single.decision!.toJson()), saved);
    expect(planTargetLabel(st.sessions.first.exercises.single.decision!.after, timed: false, full: true), contains('lb'),
        reason: 'only the presentation follows the unit');
    unit.value = WeightUnit.kg;
    await st.updateExercise('Kniebeuge', (e) => e
      ..loadStep = null
      ..barbellSetups = {WeightUnit.kg: BarbellSetup(20, [20, 10, 1.25])});
    await st.renameExercise('Kniebeuge', 'Back Squat');
    final reopened = Store(prefs).sessions.first.exercises.single;
    expect((reopened.name, jsonEncode(reopened.decision!.toJson())), ('Back Squat', saved));
  });

  group('parity: preview == finish, and the preview leaves everything as it was', () {
    final cases = <String, (List<Exercise>, List<int?>, int?, List<String>, void Function(ExerciseLog)?)>{
      'fixed up': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5)], [5, 5, 5], null, [], null),
      'fixed step too large': ([Exercise(name: 'Kniebeuge', weight: 130, sets: 3, reps: 5, loadStep: 10)], [5, 5, 5], null, [], null),
      'fixed increase off': ([Exercise(name: 'Kniebeuge', weight: 130, sets: 3, reps: 5, up: false)], [5, 5, 5], null, [], null),
      'fixed range': ([Exercise(name: 'Curls', weight: 12, sets: 3, reps: 8, maxReps: 12)], [10, 9, 9], null, [], null),
      'fixed miss': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, down: true)], [5, 5, 3], null, [], null),
      'fixed deload': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, down: true, fails: 2, decrement: 10)], [5, 5, 3], null, [], null),
      'lighter': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)], [5, 5, 5], null, [], (l) => l.weights[2] = 90),
      'fewer': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)], [5, 5, null], null, [], null),
      'today only': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)], [5, 5, 5], null, [], (l) => l
        ..weights.fillRange(0, 3, 105)
        ..weightOverride = true),
      'plan edited': ([Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)], [5, 5, 5], null, [], (l) => l.planWeights = [110, 110, 100]),
      'auto up': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 5], 2, [], null),
      'auto no answer': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 5], null, [], null),
      'auto nothing left': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 5], 0, [], null),
      'auto more reps': ([Exercise(name: 'Curls', weight: 10, sets: 3, reps: 6, auto: true, loadStep: 2.5)], [6, 6, 6], 2, [], null),
      'auto range': ([Exercise(name: 'Rudern', weight: 40, sets: 3, reps: 6, maxReps: 8, auto: true)], [7, 7, 6], 2, [], null),
      'auto miss': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 3], null, [], null),
      'auto goal down': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)..setGoal([6, 6, 6])], [6, 6, 4], null, [], null),
      'auto weight down': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [3, 3, 2], null, [], null),
      'auto bad day': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 3], null, ['Krank'], null),
      'auto pain': ([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true)], [5, 5, 5], 3, [painTag], null),
      'auto assisted': ([Exercise(name: 'Dips', weight: -20, sets: 3, reps: 8, auto: true, loadStep: 5)], [8, 8, 8], null, [], null),
      'auto hold up': ([Exercise(name: 'Farmer’s Walk', weight: 30, sets: 3, reps: 30, timed: true, auto: true, loadStep: 2)], [45, 45, 45], null, [], null),
      'auto hold longer': ([Exercise(name: 'Farmer’s Walk', weight: 30, sets: 3, reps: 30, timed: true, auto: true, loadStep: 5)], [31, 31, 31], null, [], null),
      'no weight': ([Exercise(name: 'Liegestütze', weight: 0, sets: 3, reps: 10, auto: true)], [10, 10, 10], 2, [], null),
    };
    for (final MapEntry(key: name, value: (plan, reps, rir, tags, tweak)) in cases.entries) {
      test(name, () async {
        final w = await open([for (final e in plan) e.copy()]);
        final s = running(w, [reps], rir: [rir], tags: tags);
        tweak?.call(s.exercises.single);
        await st.saveActive(s);
        saves = 0;
        final before = snapshot();
        final p = st.previewProgression(s, s.exercises.single)!;
        nextTargetOf(st, s, s.exercises.single); // the card's line goes the same way
        expect(snapshot(), before, reason: 'a preview writes nothing');
        await st.finishSession(s);
        final log = s.exercises.single;
        expect(jsonEncode(log.decision!.toJson()), jsonEncode(p.decision.toJson()), reason: 'outcome ${p.decision.outcome}');
        expect(jsonEncode(w.exercises.single.toJson()), jsonEncode(p.next.toJson()), reason: 'the plan as the preview left its copy');
      });
    }
  });

  group('the line on the card', () {
    test('open sets: a condition, never a hidden reserve', () async {
      final w = await open([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true, loadStep: 2.5)]);
      final s = running(w, [[5, null, null]]);
      final n = nextTargetOf(st, s, s.exercises.single)!;
      expect(n.line, 'Nächstes Mal · 6/5/5, wenn alle Sätze 5 schaffen');
      expect(n.details, contains('Angenommen: alle offenen Sätze schaffen ihr Ziel.'));
      expect(n.details, contains('So würde sich der Plan bewegen – keine Vorhersage deiner Leistung.'));
      expect(n.tryReserve, isTrue);
      expect(s.exercises.single.rir, isNull, reason: 'nothing written');
    });

    test('done without a reserve: the plan moves on; the sheet can try what an answer would do', () async {
      final w = await open([Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true, loadStep: 2.5)]);
      final s = running(w, [[5, 5, 5]]);
      final log = s.exercises.single;
      final n = nextTargetOf(st, s, log)!;
      expect((n.line, n.hold, n.tryReserve), ('Nächstes Mal · 6/5/5', false, true));
      expect(resultLabel(st.previewProgression(s, log, rir: 0, setRir: true)!), 'Nächstes Mal · 6/5/5');
      expect(resultLabel(st.previewProgression(s, log, rir: 1, setRir: true)!), 'Nächstes Mal · 82,5 kg');
      expect(log.rir, isNull);
    });

    test('a range tells the bottom from the top', () async {
      final w = await open([Exercise(name: 'Curls', weight: 12, sets: 3, reps: 8, maxReps: 12, loadStep: 2.5, increment: 2.5)]);
      final s = running(w, [[12, null, null]]);
      final n = nextTargetOf(st, s, s.exercises.single)!;
      expect(n.line, 'Nächstes Mal · 14,5 kg, wenn alle Sätze 12 schaffen');
      expect(n.details, contains('Alle Sätze mit 12/8/8: Halten · erst mehr Wdh., bis 12'));
      expect(n.details, contains('Alle Sätze mit 3×12: Nächstes Mal · 14,5 kg'));
    });

    test('today only, holds in seconds, no weight, cardio and swapped-in exercises', () async {
      final w = await open([
        Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5),
        Exercise(name: 'Farmer’s Walk', weight: 30, sets: 2, reps: 30, maxReps: 45, timed: true, auto: true, loadStep: 5),
        Exercise(name: 'Liegestütze', weight: 0, sets: 3, reps: 10),
        Exercise.cardio(name: 'Laufen', minutes: 20),
      ]);
      final s = running(w, [[5, null, null], [35, 35], [10, 10, 10], [20]]);
      s.exercises[0]
        ..weights.fillRange(0, 3, 105)
        ..weightOverride = true;
      expect(nextTargetOf(st, s, s.exercises[0])!.line, 'Nur heute · der Plan bleibt bei 3×5 mit 100 kg');
      expect(nextTargetOf(st, s, s.exercises[1])!.line, 'Nächstes Mal · 40/35–45 s');
      expect(nextTargetOf(st, s, s.exercises[2])!.line, 'Nächstes Mal · 2,5 kg',
          reason: 'what finishing does in the fixed mode: its own increment, no guessed load');
      expect(nextTargetOf(st, s, s.exercises[3]), isNull, reason: 'cardio shows no load');
      s.exercises.add(ExerciseLog(name: 'Hackenschmidt', weight: 80, targetReps: 8, reps: [8, 8], replaces: 'Kniebeuge'));
      expect(nextTargetOf(st, s, s.exercises.last)!.line, 'Nicht im Plan · der Plan bleibt unverändert');
    });
  });

  group('13C the load step that keeps holding', () {
    test('twice in a row, comparable, within 28 days: a hint with the plates as the only alternative', () async {
      final w = await open([
        Exercise(name: 'Kniebeuge', weight: 130, sets: 3, reps: 5, loadStep: 10,
            barbellSetups: {WeightUnit.kg: BarbellSetup(20, [20, 10, 1.25])}),
      ]);
      for (final day in [1, 4]) {
        final s = running(w, [[5, 5, 5]])..date = DateTime(2026, 12, day, 18);
        await st.finishSession(s);
      }
      final e = w.exercises.single;
      final hint = stepHintOf(st, e, now: DateTime(2026, 12, 5))!;
      expect((hint.repeated, hint.step, hint.source, hint.platesStep, hint.conflict), (true, 10.0, LoadSource.set, 2.5, false));
      expect(stepHintOf(st, e, now: DateTime(2027, 1, 20)), isNull, reason: 'older than 28 days');
      expect(stepHintOf(st, e, now: DateTime(2026, 12, 5), kept: DateTime(2026, 12, 5)), isNull, reason: 'plan kept');

      // The review previews the plates' step on a copy; nothing changes until confirmed.
      final s = running(w, [[5, 5, 5]]);
      final before = jsonEncode(st.toJson()..remove('exportedAt'));
      final p = st.previewProgression(s, s.exercises.single, plan: e.copy()..loadStep = null, keepSessionStep: false)!;
      expect((p.decision.outcome, p.decision.after.weight, p.decision.stepSource), (Progression.up, 132.5, LoadSource.plates));
      expect(jsonEncode(st.toJson()..remove('exportedAt')), before);
      expect(e.loadStep, 10);

      // Confirmed: the plates' step from now on, and the old holds no longer count (other equipment).
      await st.updateExercise('Kniebeuge', (x) => x.loadStep = null);
      expect(stepHintOf(st, e, now: DateTime(2026, 12, 5)), isNull);
    });

    test('a step set by hand that the plates can\'t load is flagged at once; never equipment not configured', () async {
      final w = await open([
        Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, loadStep: 2.5,
            barbellSetups: {WeightUnit.kg: BarbellSetup(20, [20, 10, 5, 2.5])}),
        Exercise(name: 'Kurzhantel-Curls', weight: 12, sets: 3, reps: 10, loadStep: 2),
      ]);
      final hint = stepHintOf(st, w.exercises[0])!;
      expect((hint.conflict, hint.repeated, hint.platesStep), (true, false, 5.0));
      expect(stepHintOf(st, w.exercises[1]), isNull, reason: 'no plates saved, nothing to suggest');
    });
  });
}
