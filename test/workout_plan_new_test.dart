import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'the workout shows New below a changed weight or rep target, not below unchanged values',
    (tester) async {
      tester.view.physicalSize = const Size(390, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'home.insights': false,
        'home.tasks': false,
      });
      prefs = await SharedPreferences.getInstance();
      store = Store(prefs);
      unit.value = WeightUnit.kg;
      final workout = Workout(
        name: 'Full Body',
        exercises: [
          Exercise(
            name: 'Bankdrücken',
            weight: 55,
            sets: 3,
            reps: 5,
            up: true,
            increment: 2.5,
          ),
          Exercise(
            name: 'Kniebeuge',
            weight: 95,
            sets: 3,
            reps: 5,
            auto: true,
            loadStep: 10,
          ),
          Exercise(
            name: 'Kreuzheben',
            weight: 65,
            sets: 3,
            reps: 5,
            auto: true,
          ),
        ],
      );
      await store.saveWorkout(workout);
      await tester.pumpWidget(const MaterialApp(home: Home()));
      final newLabel = find.text('Neu');
      expect(newLabel, findsNothing, reason: 'no past workout to compare with');

      final session = Session.start(workout);
      for (final log in session.exercises) {
        log.reps.setAll(0, [5, 5, 5]);
        log.rir = 2;
      }
      session.exercises.last.weights[2] =
          110; // A lighter set did not change the plan.
      await store.finishSession(session);
      await tester.pump();
      expect(find.text('57,5 kg', findRichText: true), findsOneWidget);
      expect(find.text('6'), findsNWidgets(3));
      expect(newLabel, findsNWidgets(2));
      final weight = tester.getCenter(find.text('57,5 kg', findRichText: true));
      final reps = tester.getCenter(find.text('6').at(1));
      expect(tester.getCenter(newLabel.at(0)).dx, closeTo(weight.dx, 1));
      expect(tester.getCenter(newLabel.at(0)).dy, greaterThan(weight.dy));
      expect(tester.getCenter(newLabel.at(1)).dx, closeTo(reps.dx, 1));
      expect(tester.getCenter(newLabel.at(1)).dy, greaterThan(reps.dy));
      expect(tester.takeException(), isNull);

      // GitHub export keeps the logged outcomes but omits the local undo snapshot.
      session.planBefore = null;
      await store.saveWorkout(workout);
      await tester.pump();
      expect(newLabel, findsNWidgets(2));

      final next = Session.start(workout);
      next.exercises.first.reps.setAll(0, [
        5,
        5,
        4,
      ]); // Neither a raise nor a reduction.
      await store.finishSession(next);
      await tester.pump();
      expect(newLabel, findsNothing);
    },
  );
}
