import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder editableField(String label) => find.descendant(
  of: find.widgetWithText(TextField, label),
  matching: find.byType(EditableText),
);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = await Store.open();
    unit.value = WeightUnit.kg;
  });

  testWidgets(
    'the live distance button focuses distance and preserves the measured duration',
    (tester) async {
      final workout = Workout(
        name: 'Zeitfahren',
        exercises: [Exercise.cardio(name: 'Radfahren', minutes: 20)],
      );
      final session = Session.start(workout);
      final ride = session.exercises.single;
      ride.startedAt = DateTime.now().subtract(const Duration(minutes: 20));
      await store.saveActive(session);

      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: SessionPage(session)));

      await tester.tap(find.text(' Stopp'));
      await tester.pump();
      expect(ride.reps.single, 20);

      await tester.tap(find.text('Distanz eintragen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final distance = tester.widget<EditableText>(
        editableField('Distanz (optional)'),
      );
      final duration = tester.widget<EditableText>(editableField('Dauer'));
      expect(distance.focusNode.hasPrimaryFocus, isTrue);
      expect(duration.focusNode.hasFocus, isFalse);
      expect(duration.controller.text, '20');

      // Enter through the already-focused keyboard, without tapping the distance field.
      tester.testTextInput.enterText('8,25');
      await tester.pump();
      await tester.tap(find.text('Speichern'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect((ride.reps.single, ride.km), (20, 8.25));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('the general cardio editor still focuses duration', (
    tester,
  ) async {
    final ride = ExerciseLog(
      name: 'Radfahren',
      weight: 0,
      targetReps: 20,
      reps: [20],
      cardio: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCardioSheet(context, ride),
              child: const Text('Cardio bearbeiten'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Cardio bearbeiten'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(editableField('Dauer'))
          .focusNode
          .hasPrimaryFocus,
      isTrue,
    );
    expect(
      tester
          .widget<EditableText>(editableField('Distanz (optional)'))
          .focusNode
          .hasFocus,
      isFalse,
    );
  });
}
