import 'dart:convert';

import 'package:ferrolog/edit.dart';
import 'package:ferrolog/loading.dart';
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
    store = await Store.open();
  });

  setUp(() {
    store.workouts.clear();
    unit.value = WeightUnit.kg;
  });

  void big(WidgetTester tester, [Size size = const Size(500, 1600)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('the label names the bar; all usual plates are stored as no choice', () {
    final usual = BarbellSetup.defaults(WeightUnit.kg);
    expect(perSideLabel(117.5, usual), 'Stange 20 kg · pro Seite 25 + 20 + 2,5 + 1,25');
    expect(perSideLabel(20, usual), 'Nur die Stange (20 kg)');
    expect(perSideLabel(60, BarbellSetup(15, const [])), 'Stange 15 kg · pro Seite 20 + 2,5');
    expect(perSideLabel(82.5, BarbellSetup(20, const [20, 10, 5])), 'Stange 20 kg · mit deinen Scheiben nicht ladbar');
    expect(BarbellSetup.of(20, plateChoices[WeightUnit.kg]!, WeightUnit.kg).isDefault(WeightUnit.kg), isTrue);
    expect(withSetup({WeightUnit.kg: BarbellSetup(15, const [])}, WeightUnit.kg, usual), isEmpty);
  });

  test('another bar alone leaves the load step; a choice of plates sets the suggested one', () {
    final e = Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5);
    final before = store.loadStepOf(e);
    e.barbellSetups = {WeightUnit.kg: BarbellSetup.of(15, plateChoices[WeightUnit.kg]!, WeightUnit.kg)};
    final back = Exercise.fromJson(jsonDecode(jsonEncode(e.toJson())));
    expect(back.barbellSetups[WeightUnit.kg]!.bar, 15);
    expect(store.loadStepOf(back), before);
    e.barbellSetups = {WeightUnit.kg: BarbellSetup.of(20, [20, 10, 5, 2.5], WeightUnit.kg)};
    expect(store.loadStepOf(e), (5.0, LoadSource.plates));
  });

  testWidgets('on the card without a tap, with an own weight step too, for the next open set', (tester) async {
    big(tester);
    final w = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 140, sets: 3, reps: 5, loadStep: 10),
      Exercise(name: 'Bankdrücken', weight: 80, sets: 2, reps: 5, setWeights: [80, 70]),
      Exercise(name: 'Klimmzüge', weight: -10, sets: 3, reps: 5),
      Exercise(name: 'Kurzhantel-Bankdrücken', weight: 30, sets: 3, reps: 8),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();
    Future<void> open(String name) async {
      await tester.tap(find.byKey(Key('waiting:$name')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.text('25 + 25 + 10'), findsOneWidget);
    await open('Bankdrücken');
    expect(find.text('25 + 5'), findsOneWidget);
    s.exercises[1].reps[0] = 5;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('25'), findsOneWidget, reason: 'the next set');
    for (final name in ['Klimmzüge', 'Kurzhantel-Bankdrücken']) {
      await open(name);
      expect(find.byKey(Key('hero:$name')), findsOneWidget);
      expect(find.byKey(Key('plates:$name')), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a tap picks bar and plates for the training and every workout; logged sets and the step stay', (tester) async {
    big(tester);
    final a = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, loadStep: 5)]);
    final b = Workout(name: 'B', exercises: [Exercise(name: 'Kniebeuge', weight: 90, sets: 3, reps: 5)]);
    await store.saveWorkout(a);
    await store.saveWorkout(b);
    final s = Session.start(a);
    s.exercises.single.reps[0] = 5;
    await store.saveActive(s);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tester.tap(find.byKey(const Key('plates:Kniebeuge')));
    await settle();
    await tester.tap(find.widgetWithText(ChoiceChip, '15 kg'));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('platesPreview'))).data, 'Stange 15 kg · pro Seite 25 + 15 + 2,5');
    await tester.tap(find.widgetWithText(FilterChip, '25'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await settle();
    expect(find.text('20 + 20 + 2,5'), findsOneWidget);
    expect(s.exercises.single.reps, [5, null, null]);
    expect((s.exercises.single.loadStep, s.exercises.single.weightOverride), (5, false));
    for (final w in store.workouts) {
      expect(w.exercises.single.barbellSetups[WeightUnit.kg]!.bar, 15);
      expect(w.exercises.single.barbellSetups[WeightUnit.kg]!.plates, isNot(contains(25)));
    }
    expect([for (final w in store.workouts) w.exercises.single.weight], unorderedEquals([100, 90]), reason: 'weights untouched');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a machine: no plates on the card, in every workout, no step from them; undone in the editor', (tester) async {
    big(tester);
    Exercise press() => Exercise(name: 'Schulterdrücken', weight: 40, sets: 3, reps: 8, barbellSetups: {
          WeightUnit.kg: BarbellSetup(20, const [20, 10, 5]),
        });
    final a = Workout(name: 'A', exercises: [press()]), b = Workout(name: 'B', exercises: [press()]);
    await store.saveWorkout(a);
    await store.saveWorkout(b);
    expect(store.loadStepOf(a.exercises.single), (10.0, LoadSource.plates));
    final s = Session.start(a);
    await store.saveActive(s);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.pump();
    await tap(find.byKey(const Key('plates:Schulterdrücken')));
    await tap(find.widgetWithText(ChoiceChip, 'Gerät, Kabel oder Kurzhantel'));
    expect(find.text('Vorhandene Scheiben'), findsNothing);
    await tap(find.text('Speichern'));
    expect(find.byKey(const Key('plates:Schulterdrücken')), findsNothing);
    for (final w in store.workouts) {
      final e = Exercise.fromJson(jsonDecode(jsonEncode(w.exercises.single.toJson())));
      expect((e.barbell, e.usesPlates, store.loadStepOf(e)), (false, false, (2.5, LoadSource.guess)));
    }
    final log = ExerciseLog.fromJson(jsonDecode(jsonEncode(store.active!.exercises.single.toJson())));
    expect((log.usesPlates, log.reshaped(a.exercises.single).usesPlates), (false, false));

    // Back again from the editor, where it can be found without the line on the card.
    await tap(find.byTooltip('Übung bearbeiten'));
    await tap(find.text('Bearbeiten'));
    await tester.ensureVisible(find.text('Keine · Gerät, Kabel oder Kurzhantel'));
    await tap(find.text('Keine · Gerät, Kabel oder Kurzhantel'));
    await tap(find.widgetWithText(ChoiceChip, 'Mit Scheiben'));
    await tap(find.text('Speichern').last);
    await tap(find.text('Übernehmen'));
    expect(find.byKey(const Key('plates:Schulterdrücken')), findsOneWidget);
    expect(a.exercises.single.barbell, isNull);
    expect(a.exercises.single.barbellSetups[WeightUnit.kg]!.plates, [20, 10, 5], reason: 'the plates picked before stay');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    big(tester, const Size(320, 1200));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final w = Workout(name: 'A', exercises: [Exercise(name: 'Kreuzheben', weight: 117.5, sets: 3, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();
    await tester.tap(find.byKey(const Key('plates:Kreuzheben')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the exercise editor sets them too', (tester) async {
    big(tester, const Size(500, 2400));
    Exercise? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.push<Exercise>(
              context,
              MaterialPageRoute(
                  builder: (_) => ExerciseEditor(Exercise(name: 'Kreuzheben', weight: 100, sets: 3, reps: 5)))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Stange 20 kg · alle üblichen Scheiben'), findsOneWidget);
    await tester.tap(find.text('Stange und Scheiben'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '10 kg').last);
    await tester.pump();
    await tester.tap(find.text('Speichern').last);
    await tester.pumpAndSettle();
    expect(find.text('Stange 10 kg · alle üblichen Scheiben'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is Text && const ['Fertig', 'Übernehmen', 'Speichern'].contains(w.data)).first);
    await tester.pumpAndSettle();
    expect(result?.barbellSetups[WeightUnit.kg]?.bar, 10);
  });
}
