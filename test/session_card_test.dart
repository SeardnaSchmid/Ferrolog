import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  /// The big numbers of [name]'s card, as shown.
  String hero(WidgetTester tester, String name) => tester
      .widgetList<RichText>(find.descendant(of: find.byKey(Key('hero:$name')), matching: find.byType(RichText)))
      .map((t) => t.text.toPlainText())
      .toSet() // the outline is drawn from the same text
      .join(' ');

  testWidgets('the card in its three states: waiting, on, done; the big numbers show the next open set', (tester) async {
    SharedPreferences.setMockInitialValues({'session.askRir': true});
    prefs = await SharedPreferences.getInstance();
    unit.value = WeightUnit.kg;
    store = await Store.open();
    final w = Workout(name: 'Karte', exercises: [
      Exercise(name: 'Kniebeuge', weight: 140, sets: 3, reps: 6, setReps: [6, 5, 4], setWeights: [140, 140, 130], cue: 'Tief'),
      Exercise(name: 'Bankdrücken', weight: 70, sets: 2, reps: 5),
      Exercise(name: 'Curls', weight: 12.5, sets: 2, reps: 8, maxReps: 12),
      Exercise(name: 'Liegestütze', weight: 0, sets: 2, reps: 10),
      Exercise(name: 'Unterstützte Klimmzüge', weight: -15, sets: 2, reps: 5),
      Exercise(name: 'Farmers Walk', weight: 24, sets: 1, reps: 30, timed: true),
      Exercise.cardio(name: 'Radfahren', minutes: 10),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    for (final brightness in Brightness.values) {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: ThemeData(brightness: brightness), home: SessionPage(s)));
      expect(hero(tester, 'Kniebeuge'), '140 kg ×6');
    }
    expect(find.byType(SetTile), findsNWidgets(3), reason: 'only the current exercise has its sets out');
    expect(find.text('70 kg · 2×5'), findsOneWidget, reason: 'the others: target in one line');
    expect(find.byTooltip('Übung bearbeiten'), findsOneWidget);
    Finder tile(int i) => find.descendant(of: find.byType(SetTile).at(i), matching: find.byType(InkWell)).first;
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    // Lowering a logged set doesn't change what's asked next.
    await tap(tile(0));
    expect(hero(tester, 'Kniebeuge'), '140 kg ×5');
    await tap(tile(0));
    await tap(tile(0));
    expect(s.exercises.first.reps, [4, null, null]);
    expect(hero(tester, 'Kniebeuge'), '140 kg ×5');
    expect(find.text('Satz 2 von 3'), findsOneWidget);
    // The big numbers are only looked at.
    await tester.tap(find.byKey(const Key('hero:Kniebeuge')), warnIfMissed: false);
    await tester.pump();
    expect(s.exercises.first.setsDone, 1);
    await tap(tile(1));
    expect(hero(tester, 'Kniebeuge'), '130 kg ×4', reason: 'the weight follows the set too');

    // The last set: the question comes, the tile stays under the finger, what's no longer needed goes.
    final before = tester.getRect(tile(2));
    await tap(tile(2));
    expect(find.text('Wie viele gingen noch?'), findsOneWidget);
    expect(tester.getRect(tile(2)), before);
    expect(find.text('Tief'), findsNothing);
    expect(find.byKey(const Key('next:Kniebeuge')), findsNothing);
    await tap(tile(2)); // one rep less instead of an answer
    expect(s.exercises.first.reps, [4, 5, 3]);
    expect(tester.getRect(tile(2)), before);

    // Another exercise tapped: it's on, the squat folds; with reps missed it isn't green.
    await tap(find.byKey(const Key('waiting:Curls')));
    Card folded(String name) => tester.widget(find.byKey(Key('done:$name')));
    expect(folded('Kniebeuge').color, isNull);
    expect(hero(tester, 'Curls'), '12,5 kg ×8–12');
    expect(find.byType(SetTile), findsNWidgets(2));
    await tap(tile(0));
    await tap(find.byKey(const Key('waiting:Bankdrücken')));
    expect(find.text('1/2 Sätze'), findsOneWidget, reason: 'a started one says how far it got');

    // All sets made and the reserve answered: folded and green, the next one is on.
    await tap(tile(0));
    await tap(tile(1));
    await tap(find.text('2'));
    expect(folded('Bankdrücken').color, isNotNull);
    expect(hero(tester, 'Curls'), '12,5 kg ×8–12');

    await tap(find.byKey(const Key('waiting:Liegestütze')));
    expect(hero(tester, 'Liegestütze'), '10 Wdh.');
    await tap(find.byKey(const Key('waiting:Unterstützte Klimmzüge')));
    expect(hero(tester, 'Unterstützte Klimmzüge'), '−15 kg ×5');
    await tap(find.byKey(const Key('waiting:Farmers Walk')));
    expect(hero(tester, 'Farmers Walk'), '24 kg 30 s');
    await tap(find.byKey(const Key('waiting:Radfahren')));
    expect(hero(tester, 'Radfahren'), '10 Min');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await prefs.remove('session.askRir');
  });
}
