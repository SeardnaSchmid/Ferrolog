import 'package:ferrolog/edit.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_sensor.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/training_pulse.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePulseMonitor extends PulseMonitor {
  int? _reading;
  int disconnects = 0;

  @override
  int? get bpm => _reading;

  @override
  bool get active => _reading != null;

  void emit(int? bpm) {
    _reading = bpm;
    notifyListeners();
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    emit(null);
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = await Store.open();
    unit.value = WeightUnit.kg;
  });

  testWidgets(
    'pulse recording survives the workout editor and stops at session end',
    (tester) async {
      final workout = Workout(
        name: 'Full Body',
        exercises: [Exercise(name: 'Kniebeuge', weight: 60, sets: 2, reps: 5)],
      );
      await store.saveWorkout(workout);
      final start = DateTime.now().subtract(const Duration(minutes: 2));
      final session = Session(
        workoutId: workout.id,
        workoutName: workout.name,
        date: start,
        exercises: [ExerciseLog.fromPlan(workout.exercises.single)],
      );
      await store.saveActive(session);
      final lastActivity = session.lastActivity;
      final sensor = FakePulseMonitor();
      var now = start;
      final recorder = TrainingPulse(store, monitor: sensor, now: () => now);
      void sample(int seconds, int bpm) {
        now = start.add(Duration(seconds: seconds));
        sensor.emit(bpm);
      }

      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(sensor.dispose);

      await tester.pumpWidget(
        MaterialApp(home: SessionPage(session, pulseRecorder: recorder)),
      );
      sample(5, 120);
      await tester.pump();
      expect(find.text('120 bpm'), findsOneWidget);

      // Replacing the screen disposes SessionPage, as when returning to the
      // workouts list and opening the editor from there.
      await tester.pumpWidget(MaterialApp(home: EditWorkout(workout)));
      expect(find.byType(EditWorkout), findsOneWidget);
      expect(sensor.disconnects, 0);
      var notices = 0;
      void countStoreChanges() => notices++;
      store.addListener(countStoreChanges);
      addTearDown(() => store.removeListener(countStoreChanges));
      for (final (second, bpm) in [
        (10, 118),
        (15, 116),
        (20, 114),
        (25, 112),
        (30, 110),
      ]) {
        sample(second, bpm);
      }
      await tester.pump();
      expect(session.pulse, [
        (5, 120),
        (10, 118),
        (15, 116),
        (20, 114),
        (25, 112),
        (30, 110),
      ]);
      expect((await Store.open()).active?.pulse, session.pulse);
      expect(
        session.lastActivity,
        lastActivity,
        reason: 'measurements must not keep an abandoned session alive',
      );
      expect(notices, 0, reason: 'samples must not reschedule rest alerts');

      await tester.pumpWidget(
        MaterialApp(home: SessionPage(session, pulseRecorder: recorder)),
      );
      sample(35, 108);
      await tester.pump();
      expect(find.text('108 bpm'), findsOneWidget);
      expect(session.pulse.last, (35, 108));
      expect(sensor.disconnects, 0);
      await tester.pumpWidget(const SizedBox());

      // Ending the session from another screen must also release the sensor.
      await store.saveActive(null);
      expect(sensor.disconnects, 1);
      sample(40, 106);
      expect(session.pulse.last, (35, 108));
    },
  );
}
