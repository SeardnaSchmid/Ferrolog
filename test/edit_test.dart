import 'package:ferrolog/edit.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    unit.value = WeightUnit.kg;
  });

  testWidgets('editor suggests in English too and fills catalogue defaults', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Exercise? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result =
              await Navigator.push<Exercise>(context, MaterialPageRoute(builder: (_) => const ExerciseEditor(null))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'bench-press');
    await tester.pump();
    await tester.tap(find.text('Bankdrücken'));
    await tester.pump();
    expect(find.text('Standardwerte für Bankdrücken übernommen'), findsOneWidget);
    expect(find.byTooltip('So funktioniert Auto'), findsOneWidget, reason: 'new ones start in auto mode');
    expect(find.textContaining('Reserve'), findsNothing);
    await tester.tap(find.byTooltip('So funktioniert Auto'));
    await tester.pumpAndSettle();
    expect(find.text('Reserve'), findsOneWidget);
    expect(find.text('Sonst mehr Wiederholungen'), findsOneWidget);
    expect(find.text('Wenn es nicht klappt'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Sätze')).dy, lessThan(tester.getTopLeft(find.text('Gewicht und Steigerung')).dy));
    expect(find.textContaining('Gewicht passt sich automatisch an.'), findsNothing);

    await tester.tap(find.text('Kleinster Gewichtsschritt'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '2,5 kg'));
    await tester.pump();
    await tester.tap(find.text('Kleinster Gewichtsschritt'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fest').first); // weight, not the rest
    await tester.pump();
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '+0,5 kg')).onSelected, isNull);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '+5 kg')).onSelected, isNotNull);
    expect(find.textContaining('Ausgegraute Schritte'), findsOneWidget);
    await tester.tap(find.text('Senkung bei Misserfolg'));
    await tester.pump();
    // First set tile → sheet: one plate step lighter, this set only.
    await tester.tap(find.text('50 kg', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.remove).last); // the weight stepper
    await tester.tap(find.text('Dieser Satz'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Satz').last); // dashed "+ Satz": copies the last set
    await tester.pump();
    await tester.tap(find.text('Hinzufügen'));
    await tester.pumpAndSettle();

    expect(result?.name, 'Bankdrücken');
    expect((result?.sets, result?.reps, result?.setReps), (4, 5, null));
    expect(result?.decrement, 2.5);
    expect(result?.loadStep, 2.5);
    expect(result?.auto, isFalse);
    expect(result?.setWeights, [47.5, 50, 50, 50], reason: 'catalogue weight 50 kg, first set −2,5, one set added');
    expect(result?.weight, 50);
    expect((result?.restSeconds, result?.failRestSeconds), (90, 120), reason: 'catalogue rest, longer after a miss');
  });

  test('search matches German and English, ignoring case, dashes and umlauts', () {
    final names = exerciseCatalogue.keys;
    expect(searchExercises('bench press', names).first, 'Bankdrücken');
    expect(searchExercises('Bench-Press', names).first, 'Bankdrücken');
    expect(searchExercises('bankdruecken', names).first, 'Bankdrücken');
    expect(searchExercises('squat', names).first, 'Kniebeuge');
    expect(searchExercises('ohp', names), ['Schulterdrücken']);
    expect(searchExercises('', names), isEmpty);
    expect(searchExercises('treadmill', cardioCatalogue.keys), ['Laufband']);
    expect(searchExercises('rowing', cardioCatalogue.keys), ['Ergometer-Rudern']);
  });

  test('progression: up on success, down after N misses in a row', () {
    final e = Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, increment: 2.5, decrement: 10, down: true, failsToDeload: 2);
    ExerciseLog log(List<int?> reps) => ExerciseLog(name: 'Kniebeuge', weight: e.weight, targetReps: 5, reps: reps);
    e.applyResult(log([5, 5, 5]));
    expect(e.weight, 102.5);
    e.applyResult(log([5, 4, 3]));
    expect((e.weight, e.fails), (102.5, 1));
    e.applyResult(log([5, 3, 3]));
    expect((e.weight, e.fails), (92.5, 0), reason: 'second miss in a row deloads');

    final backOff = Exercise(name: 'Bankdrücken', sets: 3, reps: 5, setWeights: [80, 80, 70]);
    backOff.applyResult(ExerciseLog(name: 'Bankdrücken', weight: 0, targetReps: 5, reps: [5, 5, 5], weights: [80, 80, 70]));
    expect(backOff.setWeights, [82.5, 82.5, 72.5]);
    expect(backOff.weight, 82.5);
  });

  test('progression: a set done lighter than planned holds the weight, neither up nor a miss', () {
    final e = Exercise(name: 'Schulterdrücken', weight: 50, sets: 3, reps: 5, increment: 1.25, down: true, failsToDeload: 2);
    e.applyResult(ExerciseLog(name: 'Schulterdrücken', weight: 50, targetReps: 5, reps: [5, 5, 5], weights: [50, 50, 40]));
    expect((e.weight, e.fails), (50, 0), reason: 'all reps, but the last set dropped back');
    e.applyResult(ExerciseLog(name: 'Schulterdrücken', weight: 50, targetReps: 5, reps: [5, 5, 4], weights: [50, 50, 40]));
    expect((e.weight, e.fails), (50, 0), reason: 'a missed rep on the lighter set does not deload either');
    e.applyResult(ExerciseLog(name: 'Schulterdrücken', weight: 50, targetReps: 5, reps: [5, 5, null], weights: [50, 50, 40]));
    expect(e.fails, 0, reason: 'the skipped set leaves the plan alone');

    final backOff = Exercise(name: 'Bankdrücken', sets: 3, reps: 5, setWeights: [80, 80, 70]);
    backOff.applyResult(ExerciseLog(name: 'Bankdrücken', weight: 0, targetReps: 5, reps: [5, 5, 5], weights: [80, 70, 70]));
    expect(backOff.setWeights, [80, 80, 70], reason: 'the plan keeps its shape, not the lighter set');
  });

  testWidgets('new workout: program chips show the day right away, switching days swaps the list', (tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: EditWorkout(Workout(name: ''))));

    await tester.tap(find.text('Starting Strength'));
    await tester.pump();
    expect(find.text('Bankdrücken'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Starting Strength A'), findsOneWidget, reason: 'empty name gets filled');

    await tester.tap(find.text('B'));
    await tester.pump();
    expect(find.text('Bankdrücken'), findsNothing);
    expect(find.text('Schulterdrücken'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Starting Strength B'), findsOneWidget, reason: 'auto name follows the day');

    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    final saved = store.workouts.last;
    expect(saved.name, 'Starting Strength B');
    expect(saved.exercises.map((e) => '${e.name} ${e.sets}×${e.reps}'),
        ['Kniebeuge 3×5', 'Schulterdrücken 3×5', 'Kreuzheben 1×5']);
  });

  test('catalogue defaults start on round plates in lb', () {
    unit.value = WeightUnit.lb;
    addTearDown(() => unit.value = WeightUnit.kg);
    final e = knownExercise('Bankdrücken'); // 50 kg, +2,5 kg
    expect((weightNum(e.weight), weightNum(e.increment)), ('110', '5'));
  });

  test('new accessories start with a range, the big lifts with fixed reps', () {
    expect(knownExercise('Kniebeuge').maxReps, isNull);
    final rows = knownExercise('Face Pulls');
    expect(rows.maxReps, rangeTop(rows.reps));
  });

  testWidgets('timed exercises: seconds with or without weight', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Exercise? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result =
              await Navigator.push<Exercise>(context, MaterialPageRoute(builder: (_) => const ExerciseEditor(null))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'farmer');
    await tester.pump();
    await tester.tap(find.text('Farmers Walk'));
    await tester.pump();
    expect(find.text('30–45 s', findRichText: true), findsNWidgets(3), reason: 'catalogue: 3 × 30–45 s, a range as an accessory');
    expect(find.text('Zeit-Spanne'), findsOneWidget);

    // Seconds in steps of 5 for every set.
    await tester.tap(find.text('30–45 s', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.widgetWithText(BigStepper, 'Sekunden mindestens'), matching: find.byIcon(Icons.add)));
    await tester.tap(find.text('Alle Sätze'));
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hinzufügen'));
    await tester.pumpAndSettle();
    expect((result?.timed, result?.reps, result?.maxReps, result?.weight), (true, 35, 45, 24.0));

    // Switching back to reps.
    final e = result!..timed = false;
    expect(Exercise.fromJson(e.toJson()).timed, isFalse);
  });

  testWidgets('Full Body Kraft: one day with rep ranges and a timed carry', (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: EditWorkout(Workout(name: ''))));
    await tester.tap(find.text('Full Body Kraft'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    final saved = store.workouts.last;
    expect(saved.name, 'Full Body');
    expect(saved.exercises.map((e) => '${e.name} ${setsLabel(e.repsPerSet, e.maxReps, seconds: e.timed)}'), [
      'Kniebeuge 3×5',
      'Bankdrücken 3×5',
      'Kreuzheben 1×3–5',
      'Schulterdrücken 2×5',
      'Langhantelrudern 3×6–8',
      'Klimmzüge 3×5–8',
      'Face Pulls 2×12–15',
      'Farmers Walk 3×30–45 s',
    ]);
  });

  testWidgets('interim goal: a weight or reps changed by hand end it, another set does not', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<Exercise> edited(Future<void> Function() change) async {
      Exercise? result;
      final e = Exercise(name: 'Curls', weight: 10, sets: 2, reps: 7, auto: true, loadStep: 2.5, state: AutoState(base: [5, 5]));
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await Navigator.push<Exercise>(context, MaterialPageRoute(builder: (_) => ExerciseEditor(e))),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await change();
      await tester.tap(find.text('Speichern'));
      await tester.pumpAndSettle();
      return result!;
    }

    Future<void> inSheet(IconData icon, bool weight) async {
      await tester.tap(find.text('10 kg', findRichText: true).first);
      await tester.pumpAndSettle();
      final buttons = find.byIcon(icon);
      await tester.tap(weight ? buttons.last : buttons.at(buttons.evaluate().length - 2));
      await tester.pump();
      await tester.tap(find.text('Alle Sätze'));
      await tester.pump();
      await tester.tap(find.text('Speichern').last);
      await tester.pumpAndSettle();
    }

    final same = await edited(() async {});
    expect([same.repsPerSet, same.baseReps], [[7, 7], [5, 5]]);
    final heavier = await edited(() => inSheet(Icons.add, true));
    expect((heavier.weight, heavier.reps, heavier.offBase), (12.5, 5, false));
    final more = await edited(() => inSheet(Icons.add, false));
    expect((more.weight, more.reps, more.offBase), (10, 6, false), reason: 'the base goal is what is edited');
    final added = await edited(() async {
      await tester.tap(find.text('Satz').last);
      await tester.pump();
    });
    expect([added.repsPerSet, added.baseReps], [[7, 7, 5], [5, 5, 5]], reason: 'the new set starts at the base goal');
  });

  testWidgets('uneven weights of a machine: typed once, then plus goes to the next one', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Exercise? result;
    final e = Exercise(name: 'Beinpresse', weight: 7, sets: 2, reps: 8, auto: true, loadStep: 5);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await Navigator.push<Exercise>(context, MaterialPageRoute(builder: (_) => ExerciseEditor(e))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kleinster Gewichtsschritt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ungleichmäßige Stufen'));
    await tester.pumpAndSettle();
    final field = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(field, '5');
    await tester.pump();
    expect(find.text('Mindestens zwei Gewichte, mit Leerzeichen getrennt'), findsOneWidget);
    await tester.enterText(field, '5 7 12,5 20');
    await tester.pump();
    expect(find.text('5 · 7 · 12,5 · 20 kg'), findsOneWidget);
    await tester.tap(find.text('Speichern').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bei 1,25 kg pro Seite'), findsNothing, reason: 'no even step beside the list');

    await tester.tap(find.text('7 kg', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pump();
    await tester.tap(find.text('Speichern').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(result!.loads, [5, 7, 12.5, 20]);
    expect((result!.loadStep, result!.weight), (null, 12.5));
  });

  testWidgets('set sheet: reps and weight can be typed, not only stepped', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Exercise? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.push<Exercise>(context,
              MaterialPageRoute(builder: (_) => ExerciseEditor(Exercise(name: 'Eigene Presse', weight: 60, sets: 3, reps: 5)))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60 kg', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.widgetWithText(BigStepper, 'Wiederholungen'), matching: find.byType(TextField)), '8');
    await tester.enterText(find.descendant(of: find.widgetWithText(BigStepper, 'Gewicht (kg)'), matching: find.byType(TextField)), '120,5');
    await tester.tap(find.text('Alle Sätze'));
    await tester.tap(find.text('Speichern').last); // the sheet's
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern')); // the editor's
    await tester.pumpAndSettle();
    expect((result?.reps, result?.weight, result?.sets), (8, 120.5, 3));
  });

  testWidgets('without weight: a switch raises the reps by itself or leaves the goal alone', (tester) async {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: ExerciseEditor(Exercise(name: 'Klimmzüge', weight: 0, sets: 3, reps: 8, auto: true))));
    await tester.pumpAndSettle();
    final row = find.widgetWithText(SwitchListTile, 'Wiederholungen automatisch steigern');
    expect(tester.widget<SwitchListTile>(row).value, isTrue);
    expect(find.textContaining('bis 20'), findsNothing, reason: 'no upper limit');
    await tester.tap(row);
    await tester.pump();
    expect(find.text('Aus: Das Ziel bleibt, wie du es einstellst.'), findsOneWidget);
    await tester.tap(find.text('Mit Gewicht'));
    await tester.pump();
    expect(row, findsNothing);
  });
}
