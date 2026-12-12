import 'dart:convert';

import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/recap.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('recap compares the next plan with the plan before training', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    unit.value = WeightUnit.kg;
    store = Store(prefs);
    final w = Workout(id: 'recap', name: 'A', exercises: [
      Exercise(name: 'Squat', weight: 100, sets: 3, reps: 5, auto: true),
      Exercise(name: 'Pull-up', weight: -10, sets: 3, reps: 5, auto: true),
      Exercise(name: 'Face pull', weight: 10, sets: 3, reps: 12, auto: true, fails: 2),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    s.exercises[0].reps.setAll(0, [5, 5, 5]);
    s.exercises[0].weights.setAll(0, [90, 90, 90]);
    s.exercises[0].rir = 2;
    s.exercises[1].reps.setAll(0, [5, 4, 4]);
    s.exercises[1].weights.setAll(0, [-10, -15, -20]);
    s.exercises[2].reps.setAll(0, [12, 12, 10]);
    await store.finishSession(s);
    await tester.pumpWidget(MaterialApp(home: RecapPage(s)));
    expect(w.exercises[2].weight, 7.5);
    expect(find.byIcon(Icons.arrow_forward), findsNWidgets(2), reason: 'lighter sets hold the previous plan');
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(find.textContaining('Heute leichter als geplant', findRichText: true), findsOneWidget);
    expect(find.textContaining('Unterstützung erhöht', findRichText: true), findsOneWidget);
    expect(find.textContaining('Nach 3 Trainings ohne Zielerreichung reduziert', findRichText: true), findsOneWidget);
    expect(find.text('2 Wdh. Reserve'), findsOneWidget);

    s.planBefore = null; // a training from before the plan or its decision was recorded
    for (final l in s.exercises) {
      l.decision = null;
    }
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: RecapPage(s)));
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
    expect(find.byIcon(Icons.arrow_downward), findsNothing);
    expect(find.textContaining('3 Trainings in Folge Ziel nicht erreicht', findRichText: true), findsOneWidget);
  });

  group('0.12 reserve given in the recap', () {
    late Workout w;
    late Session s;

    Future<void> setUpBench(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      unit.value = WeightUnit.kg;
      try {
        store.workouts = []; // prefs and store are late final: set once per file
        store.sessions = [];
      } on Error {
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        store = Store(prefs);
      }
      w = Workout(id: 'auto', name: 'A', exercises: [
        Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5, auto: true, loadStep: 2.5),
      ]);
      await store.saveWorkout(w);
      s = Session.start(w);
      s.exercises[0].reps.setAll(0, [5, 5, 5]);
      await store.finishSession(s);
    }

    final question = find.text('Wie viele Wiederholungen hättest du noch geschafft?');

    testWidgets('12.4: supplied twice rapidly, the hold becomes 82.5 kg exactly once; cancelling keeps 80', (tester) async {
      await setUpBench(tester);
      expect(s.exercises[0].decision!.outcome, Progression.reserveNeeded);
      expect(w.exercises[0].weight, 80);
      await tester.pumpWidget(MaterialApp(home: RecapPage(s)));
      expect(question, findsOneWidget);

      // Chosen, then cancelled: nothing changes.
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pump();
      expect(find.textContaining('82,5 kg'), findsOneWidget, reason: 'the proposed target before confirming');
      expect(w.exercises[0].weight, 80, reason: 'only a preview');
      await tester.tap(find.text('Abbrechen'));
      await tester.pump();
      expect((w.exercises[0].weight, store.sessions.first.exercises[0].rir), (80, null));

      // Chosen and applied with two quick taps.
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pump();
      final apply = find.text('Übernehmen');
      await tester.tap(apply);
      await tester.tap(apply, warnIfMissed: false);
      await tester.pump();
      await tester.pump();
      expect(w.exercises[0].weight, 82.5);
      expect(store.sessions.first.exercises[0].rir, 2);
      expect(store.sessions.first.exercises[0].decision!.outcome, Progression.up);
      expect(question, findsNothing, reason: 'answered: the question is gone');
      expect(store.sessions, hasLength(1));

      // A retry on what's stored now changes nothing more.
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: RecapPage(store.sessions.first)));
      expect(question, findsNothing);
      expect(w.exercises[0].weight, 82.5);
    });

    testWidgets('12.5: an older recap without a snapshot changes the history only; the plan stays identical', (tester) async {
      await setUpBench(tester);
      store.sessions.first.planBefore = null; // from before the snapshot was kept
      final planBefore = jsonEncode(w.toJson());
      await tester.pumpWidget(MaterialApp(home: RecapPage(store.sessions.first)));
      await tester.tap(find.widgetWithText(ChoiceChip, '3'));
      await tester.pump();
      expect(find.textContaining('Nur der Verlauf ändert sich'), findsOneWidget);
      await tester.tap(find.text('Übernehmen'));
      await tester.pump();
      expect(store.sessions.first.exercises[0].rir, 3);
      expect(jsonEncode(w.toJson()), planBefore);
    });

    testWidgets('a plan changed by hand since: history only, the hand edit stays', (tester) async {
      await setUpBench(tester);
      w.exercises[0].weight = 77.5;
      await store.saveWorkout(w);
      await tester.pumpWidget(MaterialApp(home: RecapPage(store.sessions.first)));
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pump();
      expect(find.textContaining('Nur der Verlauf ändert sich'), findsOneWidget);
      await tester.tap(find.text('Übernehmen'));
      await tester.pump();
      expect((w.exercises[0].weight, store.sessions.first.exercises[0].rir), (77.5, 2));
    });

    testWidgets('only that exercise is redone: every other plan entry and decision stays as recorded', (tester) async {
      await setUpBench(tester);
      // A second exercise whose recorded outcome a fresh run would not repeat (here: held, though all reps were hit).
      w.exercises.add(Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5));
      final stored = store.sessions.first;
      final squat = ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5, 5]);
      squat.decision = PlanDecision(
        before: planTargetOf(w.exercises[1]),
        after: planTargetOf(w.exercises[1]),
        step: 2.5,
        stepSource: LoadSource.guess,
        outcome: Progression.limit,
      );
      stored.exercises.add(squat);
      stored.planBefore!['Kniebeuge'] = (weight: 100, setWeights: null, fails: 0, auto: null, rests: {'setRests': {}});
      await store.saveWorkout(w);
      await tester.pumpWidget(MaterialApp(home: RecapPage(stored)));
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pump();
      await tester.tap(find.text('Übernehmen'));
      await tester.pump();
      expect(w.exercises[0].weight, 82.5);
      expect(w.exercises[1].weight, 100, reason: 'the squat plan is not touched');
      expect(store.sessions.first.exercises[1].decision!.outcome, Progression.limit);
    });

    testWidgets('a duplicate exercise saves reserve to the selected log, without changing its plan', (tester) async {
      await setUpBench(tester);
      final name = w.exercises.single.name;
      w.exercises.add(Exercise(name: name, weight: 55, sets: 3, reps: 5, auto: true, loadStep: 2.5));
      await store.saveWorkout(w);
      final t = Session.start(w);
      for (final l in t.exercises) {
        l.reps.setAll(0, [5, 5, 5]);
      }
      t.exercises.first.rir = 1;
      await store.finishSession(t);
      expect(t.exercises.last.decision!.outcome, Progression.reserveNeeded);
      expect(t.exercises.first.rir, 1);
      final before = jsonEncode(w.toJson());
      await tester.pumpWidget(MaterialApp(home: RecapPage(t)));
      expect(question, findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '3'));
      await tester.pump();
      expect(find.textContaining('Nur der Verlauf ändert sich'), findsOneWidget);
      await tester.tap(find.text('Übernehmen'));
      await tester.pump();
      expect(store.sessions.first.exercises.map((l) => l.rir), [1, 3]);
      expect(jsonEncode(w.toJson()), before);
    });

    testWidgets('left unanswered: never guessed, the plan holds', (tester) async {
      await setUpBench(tester);
      await tester.pumpWidget(MaterialApp(home: RecapPage(s)));
      await tester.tap(find.text('Offen lassen'));
      await tester.pump();
      expect(question, findsNothing);
      expect((w.exercises[0].weight, store.sessions.first.exercises[0].rir), (80, null));
    });

    testWidgets('not for holds, assistance or a set left open', (tester) async {
      await setUpBench(tester);
      final other = Session.start(w);
      other.exercises[0].reps.setAll(0, [5, 5, null]);
      other.exercises[0].progression = Progression.reserveNeeded; // even so: not all sets done
      store.sessions.insert(0, other);
      await tester.pumpWidget(MaterialApp(home: RecapPage(other)));
      expect(question, findsNothing);
    });
  });
}
