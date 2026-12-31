import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    unit.value = WeightUnit.kg;
    store = await Store.open();
  });

  testWidgets('logging a set at the bottom keeps its exercise in view; the rest sits on top, the list does not jump', (tester) async {
    final w = Workout(name: 'Lang', exercises: [
      for (final name in ['Kniebeuge', 'Bankdrücken', 'Rudern', 'Schulterdrücken', 'Kreuzheben'])
        Exercise(name: name, weight: 60, sets: 3, reps: 5),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();

    final last = find.text('Kreuzheben');
    await tester.scrollUntilVisible(last, 200);
    await tester.tap(last); // the one being trained now
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final open = find.ancestor(of: last, matching: find.byType(Card));
    expect(tester.getRect(open).bottom, lessThanOrEqualTo(800), reason: 'opening it brings all of it into view');
    // Its sets just peeking in.
    final sets = find.descendant(of: open, matching: find.byType(SetTile)).first;
    await tester.drag(find.byType(ListView), Offset(0, 800 - 40 - tester.getRect(sets).top + 20));
    await tester.pump(const Duration(milliseconds: 500));
    final screen = tester.view.physicalSize.height;
    // The last card's first set, close to the bottom edge.
    final tile = find.descendant(of: find.ancestor(of: last, matching: find.byType(Card)), matching: find.text('–/5', findRichText: true)).first;
    expect(tester.getRect(tile).bottom, greaterThan(screen - 200), reason: 'starts near the bottom');
    final listTop = tester.getRect(find.byType(ListView)).top;
    await tester.tapAt(tester.getRect(tile).topCenter + const Offset(0, 8)); // its visible top
    await tester.pump(); // rest line appears
    await tester.pump(); // scroll animation starts
    await tester.pump(const Duration(milliseconds: 400));

    final card = tester.getRect(find.ancestor(of: last, matching: find.byType(Card)));
    final timer = tester.getRect(find.text('von 2:00'));
    expect(card.bottom, lessThanOrEqualTo(screen), reason: 'the whole card stays in view');
    expect(timer.bottom, lessThan(card.top), reason: 'the timer is in the strip above the list');
    expect(timer.top, lessThan(150), reason: 'right under the app bar, not at the bottom');
    expect(tester.getRect(find.byType(ListView)).top, listTop, reason: 'the strip keeps its height');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('12.7: large text, narrow screen, German, simulated pulse, a timed carry and an assisted lift', (tester) async {
    await prefs.setBool('demo.simulatedPulse', true);
    await prefs.setBool('session.askRir', true);
    await prefs.setInt('timed.leadIn', 0);
    addTearDown(() async {
      await prefs.remove('demo.simulatedPulse');
      await prefs.remove('session.askRir');
      await prefs.remove('timed.leadIn');
    });
    final w = Workout(name: 'Großer Text', exercises: [
      Exercise(name: 'Unterstützte Klimmzüge', weight: -20, sets: 2, reps: 8),
      Exercise(name: 'Farmer’s Walk', weight: 32, sets: 2, reps: 30, maxReps: 45, timed: true),
      Exercise(name: 'Bankdrücken', weight: 60, sets: 2, reps: 5, cue: 'Schulterblätter zusammen, Füße fest, Blick zur Stange'),
    ]);
    await store.saveWorkout(w);
    store.sessions.insert(
        0,
        Session(workoutId: w.id, workoutName: w.name, date: DateTime(2026, 12, 8), exercises: [
          ExerciseLog(name: 'Unterstützte Klimmzüge', weight: -20, targetReps: 8, reps: [8, 7]),
          ExerciseLog(name: 'Farmer’s Walk', weight: 32, targetReps: 30, reps: [40, null], timed: true),
        ]));
    addTearDown(() => store.sessions.removeAt(0));
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: SessionPage(s),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'nothing clipped or overflowing');
    expect(find.descendant(of: find.byKey(const Key('last:Unterstützte Klimmzüge')), matching: find.text('−20 kg')), findsOneWidget);

    Finder tile(String exercise, int i) => find
        .descendant(
            of: find.ancestor(of: find.text(exercise), matching: find.byType(Card)),
            matching: find.descendant(of: find.byType(SetTile), matching: find.byType(InkWell)))
        .at(i * 2);
    // The assisted lift, done: its reserve is asked too (0.13), and fits at 320 px with large text.
    for (final i in [0, 1]) {
      await tester.ensureVisible(tile('Unterstützte Klimmzüge', i));
      await tester.pump();
      await tester.tap(tile('Unterstützte Klimmzüge', i));
      await tester.pump();
    }
    expect(s.exercises[0].setsDone, 2);
    expect(find.text('Wie viele gingen noch?'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final rest = s.restStartedAt;
    expect(rest, isNotNull);

    // Scrolling keeps the rest going.
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pump(const Duration(seconds: 1));
    expect(s.restStartedAt, rest);
    expect(tester.takeException(), isNull);

    // The carry, held for seconds: no reserve either.
    await tester.scrollUntilVisible(find.byKey(const Key('waiting:Farmer’s Walk')), 100, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('waiting:Farmer’s Walk')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(tile('Farmer’s Walk', 0));
    await tester.pump();
    await tester.tap(tile('Farmer’s Walk', 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(tile('Farmer’s Walk', 0));
    await tester.pump();
    await tester.ensureVisible(tile('Farmer’s Walk', 1));
    await tester.pump();
    await tester.tap(tile('Farmer’s Walk', 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(tile('Farmer’s Walk', 1));
    await tester.pump();
    expect(find.text('Wie viele gingen noch?'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cue on the card, one line until tapped; edited from the card for this workout only', (tester) async {
    final a = Workout(name: 'A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, cue: 'Schulterblätter zusammen')]);
    final b = Workout(name: 'B', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5)]);
    await store.saveWorkout(a);
    await store.saveWorkout(b);
    final s = Session.start(a);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    expect(find.text('Schulterblätter zusammen'), findsOneWidget);
    await tester.tap(find.byTooltip('Übung bearbeiten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Hinweis bearbeiten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Gilt nur im Plan „A“, ab sofort.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Füße fest');
    await tester.tap(find.text('Speichern'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(a.exercises.first.cue, 'Füße fest');
    expect(b.exercises.first.cue, isNull, reason: 'workout B untouched');
    expect(find.text('Füße fest'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
