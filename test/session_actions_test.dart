import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'session.askRir': true});
    prefs = await SharedPreferences.getInstance();
    unit.value = WeightUnit.kg;
    store = await Store.open(); // one for the whole file, emptied by [start]
  });

  /// A running training of a fresh workout with [exercises].
  Future<Session> start(List<Exercise> exercises) async {
    store
      ..workouts = []
      ..sessions = [];
    final w = Workout(name: 'A', exercises: exercises);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    return s;
  }

  Future<void> open(WidgetTester tester, Session s) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  test('finishing a training again while the first save runs stores it once', () async {
    final s = await start([Exercise(name: 'Kniebeuge', weight: 100, sets: 1, reps: 5)]);
    s.exercises.single.reps[0] = 5;
    await Future.wait([store.finishSession(s), store.finishSession(s)]);
    expect(store.sessions, hasLength(1));
    expect(store.active, isNull);
    expect(store.workouts.single.exercises.single.weight, 102.5);
    await store.deleteSession(s);
    expect(store.workouts.single.exercises.single.weight, 100, reason: 'the plan before it is still known');
  });

  testWidgets('a double tap on finish: one training, one recap', (tester) async {
    final s = await start([Exercise(name: 'Kniebeuge', weight: 100, sets: 1, reps: 5)]);
    s.exercises.single.reps[0] = 5;
    await open(tester, s);
    final finish = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Beenden')).onPressed!;
    finish();
    finish(); // the second tap of a double tap, before the save is done
    await settle(tester);
    expect(store.sessions, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a double tap on finish with open sets asks once; cancelled, it can be tapped again', (tester) async {
    final s = await start([Exercise(name: 'Kniebeuge', weight: 100, sets: 2, reps: 5)]);
    s.exercises.single.reps[0] = 5;
    await open(tester, s);
    final button = find.widgetWithText(FilledButton, 'Beenden');
    final finish = tester.widget<FilledButton>(button.first).onPressed!;
    finish();
    finish();
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(store.sessions, isEmpty);
    await tester.tap(button.first);
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the question about the reserve survives editing the exercise', (tester) async {
    final s = await start([
      Exercise(name: 'Kniebeuge', weight: 100, sets: 1, reps: 5),
      Exercise(name: 'Rudern', weight: 50, sets: 2, reps: 5),
    ]);
    await open(tester, s);
    await tester.tap(find.descendant(of: find.byType(SetTile).first, matching: find.byType(InkWell)).first);
    await settle(tester);
    expect(find.text('Wie viele gingen noch?'), findsOneWidget);

    await tester.tap(find.byTooltip('Übung bearbeiten').first);
    await settle(tester);
    await tester.tap(find.text('Bearbeiten'));
    await settle(tester);
    await tester.tap(find.text('Übernehmen'));
    await settle(tester);
    expect(find.text('Wie viele gingen noch?'), findsOneWidget);

    await tester.tap(find.text('2'));
    await settle(tester);
    expect(s.exercises.first.rir, 2);
    expect(find.byKey(const Key('done:Kniebeuge')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
