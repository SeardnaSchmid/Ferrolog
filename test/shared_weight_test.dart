import 'dart:convert';

import 'package:ferrolog/edit.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/templates.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Workout a, b;
  Exercise squat(Workout w) => store.workouts.firstWhere((x) => x.id == w.id).exercises.first;
  (double, int) at(Workout w) => (squat(w).weight, squat(w).fails);
  var day = 0;

  Future<Session> train(Workout w, List<int?> reps, {int? rir, List<String> tags = const []}) async {
    final s = Session.start(store.workouts.firstWhere((x) => x.id == w.id))
      ..date = DateTime(2026, 11, 1 + 2 * day++)
      ..tags = [...tags];
    s.exercises.first
      ..reps.setAll(0, reps)
      ..rir = rir;
    await store.finishSession(s, at: s.date);
    return s;
  }

  Exercise plan({double kg = 60, bool shared = true, bool auto = false, int sets = 3, int reps = 5}) => Exercise(
      name: 'Kniebeuge', weight: kg, sets: sets, reps: reps, down: true, decrement: 10, shared: shared, auto: auto, loadStep: auto ? 2.5 : null);

  Future<void> open(Exercise ea, Exercise eb) async {
    await (await SharedPreferences.getInstance()).clear();
    unit.value = WeightUnit.kg;
    day = 0;
    store
      ..sessions = []
      ..active = null;
    a = Workout(id: 'a', name: 'A', exercises: [ea]);
    b = Workout(id: 'b', name: 'B', exercises: [eb]);
    store.workouts = [a, b];
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    prefs = await SharedPreferences.getInstance();
  });

  test('goes up every training, misses count together', () async {
    await open(plan(), plan());
    final lifted = <double>[];
    for (final w in [a, b, a, b]) {
      lifted.add((await train(w, [5, 5, 5])).exercises.first.weight);
    }
    expect(lifted, [60, 62.5, 65, 67.5]);
    await train(a, [5, 5, 4]);
    await train(b, [5, 5, 4]);
    expect((at(a), at(b)), ((70, 2), (70, 2)));
    await train(a, [5, 5, 4]);
    expect((at(a), at(b)), ((60, 0), (60, 0)), reason: 'third miss in a row');
  });

  test('unshared stays separate', () async {
    await open(plan(shared: false), plan(shared: false));
    await train(a, [5, 5, 5]);
    expect((at(a), at(b)), ((62.5, 0), (60, 0)));
  });

  test('only the newest training of the exercise moves it back, in both', () async {
    await open(plan(), plan());
    final first = await train(a, [5, 5, 5]);
    final second = await train(b, [5, 5, 5]);
    expect(store.movesPlan(first), isFalse);
    final edited = first.copy()..exercises.first.reps.setAll(0, [5, 5, 1]);
    await store.replaceSession(edited);
    expect((at(a), at(b)), ((65, 0), (65, 0)), reason: 'the older one is history');
    final missed = second.copy()..exercises.first.reps.setAll(0, [5, 5, 1]);
    await store.replaceSession(missed);
    expect((at(a), at(b)), ((62.5, 1), (62.5, 1)));
    await store.deleteSession(missed);
    expect((at(a), at(b)), ((62.5, 0), (62.5, 0)));
    await store.deleteSession(edited);
    expect((at(a), at(b)), ((62.5, 0), (62.5, 0)));
  });

  test('another exercise of the older training is still redone, the shared one left alone', () async {
    await open(plan(), plan());
    a.exercises.add(Exercise(name: 'Bankdrücken', weight: 50, sets: 1, reps: 5));
    final s = Session.start(a)..date = DateTime(2026, 11, 1);
    s.exercises[0].reps.setAll(0, [5, 5, 5]);
    s.exercises[1].reps.setAll(0, [5]);
    await store.finishSession(s, at: s.date);
    day = 1;
    await train(b, [5, 5, 5]);
    final edited = s.copy()..exercises[1].reps.setAll(0, [4]);
    await store.replaceSession(edited);
    expect(store.workouts.first.exercises[1].weight, 50);
    expect((at(a), at(b)), ((65, 0), (65, 0)));
    expect(edited.exercises.first.decision?.after.weight, 62.5, reason: 'what it decided then');
  });

  test('auto: the goal goes on in either workout, a tag redoes both', () async {
    await open(plan(kg: 20, auto: true), plan(kg: 20, auto: true));
    await train(a, [5, 5, 5]);
    expect((squat(a).reps, squat(b).reps, '${squat(b).baseReps}'), (6, 6, '[5, 5, 5]'));
    final s = await train(b, [6, 5, 3]);
    expect([squat(a).repsPerSet, squat(b).repsPerSet], [[5, 5, 5], [5, 5, 5]]);
    s.tags = ['Krank'];
    await store.updateSession(s, replan: true);
    expect([squat(a).repsPerSet, squat(b).repsPerSet], [[6, 5, 5], [6, 5, 5]]);
  });

  test('another scheme shares the weight only', () async {
    await open(plan(), plan(sets: 1, reps: 3));
    await train(a, [5, 5, 5]);
    expect((squat(b).weight, squat(b).sets, squat(b).reps), (62.5, 1, 3));
  });

  test('switched on and off, and changed by hand', () async {
    await open(plan(kg: 80, shared: false), plan(shared: false));
    Workout edited(Workout w, void Function(Exercise) change) {
      final copy = store.workouts.firstWhere((x) => x.id == w.id).copy();
      change(copy.exercises.first);
      return copy;
    }

    await store.saveWorkout(edited(a, (e) => e.shared = true));
    expect((squat(b).shared, at(b)), (true, (80, 0)));
    await store.saveWorkout(edited(b, (e) => e.weight = 85));
    expect(at(a), (85, 0));
    await store.saveWorkout(edited(b, (e) => e.shared = false));
    await train(b, [5, 5, 5]);
    expect((at(a), at(b)), ((85, 0), (87.5, 0)));
    expect(store.shareOffer, isNull, reason: 'separate on purpose');
  });

  test('stored, exported and aligned after a merge', () async {
    await open(plan(kg: 70), plan(kg: 70));
    final newer = await train(b, [5, 5, 5]);
    expect((jsonDecode(store.exportJson())['workouts'] as List).first['exercises'][0]['shareWeight'], isTrue);
    expect(Store(await SharedPreferences.getInstance()).workouts.first.exercises.first.shared, isTrue);
    // GitHub: only a training of A, older than ours of B.
    final remote = {
      'app': 'ferrolog',
      'version': 1,
      'workouts': [
        for (final id in ['a', 'b']) Workout(id: id, name: id, exercises: [plan(kg: 65)]).toJson(),
      ],
      'sessions': [
        (Session(workoutId: 'a', workoutName: 'A', date: newer.date.subtract(const Duration(days: 3)), exercises: [
          ExerciseLog(name: 'Kniebeuge', weight: 62.5, targetReps: 5, reps: [5, 5, 5]),
        ])).toJson(),
      ],
    };
    await store.importJson(remote, merge: true);
    expect((at(a), at(b)), ((72.5, 0), (72.5, 0)));
  });

  test('a new plan for one workout moves the shared weight', () async {
    await open(plan(), plan());
    final next = [for (final w in store.workouts) w.copy()];
    next.last.exercises.first.weight = 50;
    await store.replacePlans(next, muscles: {});
    expect((at(a), at(b)), ((50, 0), (50, 0)));
  });

  test('templates: the lifts of several days are shared, only in these programs', () async {
    final strong = programs.firstWhere((p) => p.name.startsWith('StrongLifts'));
    expect((strong.shares('Kniebeuge'), strong.shares('Bankdrücken')), (true, false));
    expect(programs.where((p) => p.sharedLifts).map((p) => p.name), ['Starting Strength', 'StrongLifts 5×5']);
    await open(plan(kg: 90, shared: false), plan(kg: 70));
    final e = knownExercise('Kniebeuge', sets: 5, reps: 5, shared: true)..shared = true;
    expect(e.weight, 70, reason: 'from those that share');
    expect(knownExercise('Kniebeuge').shared, isFalse);
  });

  testWidgets('existing plans are asked once', (tester) async {
    for (final share in [true, false]) {
      await open(plan(kg: 70, shared: false), plan(kg: 60, shared: false));
      await train(b, [5, 5, 5]);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: ListenableBuilder(listenable: store, builder: (_, _) => WorkoutList(key: ValueKey(share))))));
      expect(find.text('Kniebeuge: Gewicht gemeinsam steigern?'), findsOneWidget);
      expect(find.textContaining('mit 62,5 kg weiter'), findsOneWidget);
      await tester.tap(find.text(share ? 'Teilen' : 'Getrennt lassen'));
      await tester.pumpAndSettle();
      expect(find.byType(ShareOfferCard), findsNothing);
      expect(at(a).$1, share ? 62.5 : 70);
      expect((squat(a).shared, squat(b).shared), (share, share));
    }
  });

  testWidgets('the editor shares with every other workout, from where it was trained last', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(plan(kg: 70, shared: false), plan(kg: 60, shared: false));
    await train(b, [5, 5, 5]);
    await tester.pumpWidget(MaterialApp(home: ExerciseEditor(squat(a).copy(), workout: a)));
    await tester.pumpAndSettle();
    expect(find.text('Eigenes Gewicht. Auch in: B'), findsOneWidget);
    await tester.tap(find.text('Gewicht mit anderen Workouts teilen'));
    await tester.pump();
    expect(find.text('Gewicht und Fehlversuche gelten gemeinsam mit: B'), findsOneWidget);
    expect(find.text('62,5 kg', findRichText: true), findsWidgets);
  });
}
