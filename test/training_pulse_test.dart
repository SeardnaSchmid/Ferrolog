import 'dart:async';

import 'package:ferrolog/edit.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_sensor.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/training_pulse.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

class FakePulseMonitor extends PulseMonitor {
  int? _reading;
  int disconnects = 0;
  int connectionAttempts = 0;
  bool available = true;
  Future<void>? connectionGate;

  @override
  Future<bool> connect(BleDevice selected, {bool background = false}) async {
    connectionAttempts++;
    if (connectionGate case final gate?) {
      busy = true;
      await gate;
      busy = false;
    }
    if (!available) return false;
    device = selected;
    notifyListeners();
    return true;
  }

  void loseLink() {
    device = null;
    emit(null);
  }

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
    loseLink();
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
    'Android requests pulse service before a pending connection is backgrounded',
    (tester) async {
      final binding = tester.binding;
      void changeLifecycle(List<AppLifecycleState> states) {
        for (final state in states) {
          binding.handleAppLifecycleStateChanged(state);
        }
      }

      final resume = [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ];
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      addTearDown(() {
        if (binding.lifecycleState == AppLifecycleState.paused) {
          changeLifecycle(resume);
        }
      });
      final messages = <bool>[];
      const channel = MethodChannel('ferrolog/notify');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pulseBackground') {
          messages.add(((call.arguments as Map)['on'] as bool));
          expect((call.arguments as Map).containsKey('bpm'), isFalse);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final session = Session.start(Workout(name: 'Cardio'));
      await store.saveActive(session);
      final sensor = FakePulseMonitor();
      final strap = BleDevice(deviceId: 'test-strap', name: 'Test strap');
      var now = session.date;
      var demo = true;
      final recorder = TrainingPulse(
        store,
        monitor: sensor,
        now: () => now,
        lastSensor: () => null,
        simulated: () => demo,
      );
      addTearDown(sensor.dispose);
      recorder.follow(session);

      var picker = recorder.beginSensorPick(session)!;
      expect(await recorder.connectPickedSensor(picker, strap), isNull);
      recorder.endSensorPick(picker);
      await tester.pump();
      expect(messages, isEmpty, reason: 'demo does not start a BLE service');

      demo = false;
      sensor.available = false;
      picker = recorder.beginSensorPick(session)!;
      expect(await recorder.connectPickedSensor(picker, strap), false);
      recorder.endSensorPick(picker);
      await tester.pump();
      expect(messages, [
        true,
        false,
      ], reason: 'failed initial attempt releases service');
      messages.clear();

      sensor.available = true;
      final gate = Completer<void>();
      sensor.connectionGate = gate.future;
      picker = recorder.beginSensorPick(session)!;
      final connecting = recorder.connectPickedSensor(picker, strap);
      await tester.pump();
      expect(sensor.busy, isTrue);
      expect(sensor.device, isNull);
      expect(session.setsDone, 0);
      expect(messages, [true]);

      changeLifecycle([
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      gate.complete();
      expect(await connecting, isTrue);
      sensor.connectionGate = null;
      recorder.endSensorPick(picker);
      now = now.add(const Duration(seconds: 5));
      sensor.emit(120);
      now = now.add(const Duration(seconds: 5));
      sensor.emit(125);
      expect(session.pulse, [(5, 120), (10, 125)]);
      sensor.loseLink();
      now = now.add(const Duration(seconds: 10));
      expect(
        session.pulse.length,
        2,
        reason: 'no samples synthesized on dropout',
      );
      await tester.pump();
      expect(messages, [true], reason: 'temporary link loss allows reconnect');

      changeLifecycle(resume);
      await tester.pump();
      expect(messages, [true, true], reason: 'retry Android start on resume');
      await recorder.disconnect();
      await tester.pump();
      expect(messages, [true, true, false]);

      picker = recorder.beginSensorPick(session)!;
      expect(await recorder.connectPickedSensor(picker, strap), true);
      recorder.endSensorPick(picker);
      await store.saveActive(null);
      await tester.pump();
      expect(messages, [true, true, false, true, false]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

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
  testWidgets('a lost strap reconnects while the workout editor is open', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final workout = Workout(
      name: 'Push',
      exercises: [Exercise(name: 'Bankdrücken', weight: 55, sets: 2, reps: 5)],
    );
    await store.saveWorkout(workout);
    final session = Session.start(workout);
    await store.saveActive(session);
    final sensor = FakePulseMonitor();
    final strap = BleDevice(deviceId: 'test-strap', name: 'Test strap');
    var now = session.date;
    var demo = false;
    final recorder = TrainingPulse(
      store,
      monitor: sensor,
      now: () => now,
      lastSensor: () => strap,
      simulated: () => demo,
    );
    addTearDown(sensor.dispose);
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> wait(int seconds) async {
      final duration = Duration(seconds: seconds);
      now = now.add(duration);
      await tester.pump(duration);
    }

    await tester.pumpWidget(
      MaterialApp(home: SessionPage(session, pulseRecorder: recorder)),
    );
    await tester.pump(const Duration(milliseconds: 1));
    expect(sensor.connectionAttempts, 1);
    sensor.emit(120);
    expect(session.pulse.length, 1);

    // Replacing the live route disposes its ticker.
    await tester.pumpWidget(MaterialApp(home: EditWorkout(workout)));
    expect(find.byType(EditWorkout), findsOneWidget);
    sensor.available = false;
    sensor.loseLink();
    expect(sensor.connectionAttempts, 1);
    await wait(1);
    expect(sensor.connectionAttempts, 2, reason: 'first retry fails');
    expect(sensor.device, isNull);
    await wait(1);
    expect(sensor.connectionAttempts, 2, reason: 'retries back off');

    sensor.available = true;
    await wait(1);
    expect(sensor.connectionAttempts, 3);
    await wait(2);
    expect(sensor.device, same(strap));
    sensor.emit(112);
    expect(session.pulse.map((sample) => sample.$2), [120, 112]);
    expect(session.pulseSensors, [
      (at: 0, name: 'Test strap', id: 'strap'),
    ], reason: 'the same sensor after a reconnect is noted once');

    final picker = recorder.beginSensorPick(session)!;
    sensor.loseLink();
    await wait(30);
    expect(sensor.connectionAttempts, 3, reason: 'the picker owns connection');
    recorder.endSensorPick(picker);
    await wait(1);
    expect(sensor.connectionAttempts, 4);

    demo = true;
    sensor.loseLink();
    await wait(30);
    expect(sensor.connectionAttempts, 4, reason: 'demo never retries');
    demo = false;
    recorder.follow(session);
    await wait(1);
    expect(sensor.connectionAttempts, 5);

    await recorder.disconnect();
    await wait(30);
    expect(sensor.connectionAttempts, 5, reason: 'manual disconnect sticks');
    final manual = recorder.beginSensorPick(session)!;
    expect(await recorder.connectPickedSensor(manual, strap), isTrue);
    recorder.endSensorPick(manual);
    expect(sensor.connectionAttempts, 6);
    sensor.loseLink();
    await store.saveActive(null);
    await wait(30);
    expect(sensor.connectionAttempts, 6, reason: 'session ended before retry');
  });

  testWidgets('retries get rarer without a reading and start over after one', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final session = Session.start(Workout(name: 'Pull'));
    await store.saveActive(session);
    final sensor = FakePulseMonitor()..available = false;
    final strap = BleDevice(deviceId: 'test-strap', name: 'Test strap');
    var now = session.date;
    final recorder = TrainingPulse(
      store,
      monitor: sensor,
      now: () => now,
      lastSensor: () => strap,
    );
    addTearDown(sensor.dispose);
    Future<void> wait(int seconds) async {
      now = now.add(Duration(seconds: seconds));
      await tester.pump(Duration(seconds: seconds));
    }

    recorder.follow(session);
    await tester.pump(const Duration(milliseconds: 1));
    expect(sensor.connectionAttempts, 1, reason: 'at once');
    var attempts = 1;
    for (final delay in [2, 4, 8, 15, 15]) {
      await wait(delay - 1);
      expect(sensor.connectionAttempts, attempts, reason: 'not before $delay s');
      await wait(1);
      expect(sensor.connectionAttempts, ++attempts);
    }

    sensor.available = true;
    await wait(15);
    expect(sensor.device, same(strap));
    sensor.emit(120);
    await wait(60);
    sensor.loseLink();
    await tester.pump(const Duration(milliseconds: 1));
    expect(sensor.connectionAttempts, attempts + 2, reason: 'at once again');
    await store.saveActive(null);
  });

  test('a slipped sensor does not end the recovery hint, a real recovery does', () async {
    for (final (bpm, waiting) in [(75, true), (108, false)]) {
      final start = DateTime.now().subtract(const Duration(minutes: 5));
      final session = Session(workoutId: 'x', workoutName: 'X', date: start, exercises: []);
      await store.saveActive(session);
      final sensor = FakePulseMonitor();
      var now = start;
      final recorder = TrainingPulse(store, monitor: sensor, now: () => now)..follow(session);
      session
        ..restStartedAt = start.add(const Duration(seconds: 30))
        ..restSeconds = 30;
      for (var t = 30; t <= 60; t += 5) {
        now = start.add(Duration(seconds: t));
        sensor.emit(150);
      }
      expect(session.pulseRest?.pending, isTrue);
      now = start.add(const Duration(seconds: 65));
      sensor.emit(bpm);
      expect(session.pulseRest?.pending, waiting, reason: '$bpm');
      now = start.add(const Duration(seconds: 91));
      recorder.refreshRecovery(session);
      expect(session.pulseRest?.pending, isFalse, reason: 'twice the rest at most');
      await store.saveActive(null);
    }
  });
}
