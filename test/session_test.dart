import 'dart:convert';

import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/session.dart';
import 'package:ferrolog/timing.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pause and restart of the rest are behind a tap on its timer.
Future<void> restMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byKey(const Key('restTimer')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.text(item));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  test('rest timer zones: orange from 30 s before the end to 30 s over, then red', () {
    expect([for (final left in [120, 31, 30, 1, 0, -29, -30, -90]) restZone(left, 120).name],
        ['rest', 'rest', 'soon', 'soon', 'soon', 'soon', 'late', 'late']);
    expect([for (final left in [45, 30, 15]) restZone(left, 60).name], ['rest', 'soon', 'soon']);
    expect([for (final left in [30, 16, 15]) restZone(left, 30).name], ['rest', 'rest', 'soon'], reason: 'short rest: last half');
  });

  test('rep range progress: what the increase takes, what the done sets still miss', () {
    ExerciseLog row(List<int?> reps, {bool timed = false}) =>
        ExerciseLog(name: 'Rudern', weight: 40, targetReps: timed ? 30 : 6, maxReps: timed ? 45 : 8, reps: reps, timed: timed);
    expect(rangeProgress(row([null, null, null])), 'Steigerung bei 3×8');
    expect(rangeProgress(row([6, 8, null])), 'Steigerung bei 3×8 · noch 2 Wdh.');
    expect(rangeProgress(row([8, 8, 8])), '3×8 geschafft · nächstes Mal schwerer');
    expect(rangeProgress(row([45, 40, null], timed: true)), 'Steigerung bei 3×45 s · noch 5 s');
    expect(rangeProgress(ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5])), isNull);
    expect((rangeTop(6), rangeTop(12), rangeTop(30, seconds: true), rangeTop(10, seconds: true)), (9, 15, 45, 15));
  });

  test('rest countdown beeps: 30, 15 double, 3, 2, 1 higher, 0 long; each mark once', () {
    final beeps = {for (var left = 40; left > -3; left--) left: restBeep(left + 1, left)?.name}..removeWhere((_, b) => b == null);
    expect(beeps, {
      30: 'twice', 15: 'twice', 3: 'last', 2: 'last', 1: 'last', 0: 'end',
    });
    expect(restBeep(17, 12), Beep.twice, reason: 'a late tick still gives the 15 passed');
    expect(restBeep(5, -4), Beep.end, reason: 'past 0 at once: the long one, not the 3');
    expect((restBeep(12, 12), restBeep(14, 4), restBeep(0, -1)), (null, null, null));
  });

  test('lead-in beeps: double at 10, higher at 3, 2, 1, long at go; each mark once', () {
    final beeps = {for (var left = 15; left > -3; left--) left: leadInBeep(left + 1, left)?.name}..removeWhere((_, b) => b == null);
    expect(beeps, {10: 'twice', 3: 'last', 2: 'last', 1: 'last', 0: 'end'});
    expect((leadInBeep(11, 8), leadInBeep(5, -1), leadInBeep(9, 4)), (Beep.twice, Beep.end, null));
  });

  testWidgets('weight sheet applies to this set, open sets or all sets', (tester) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance(); // settings: screen on, rest signal
    unit.value = WeightUnit.kg; // the test locale is en-US, which would default to lb
    store = await Store.open();
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    final log = s.exercises.single;
    log.reps[0] = 5; // first set done, the other two open
    await store.saveActive(s); // the page closes when its training isn't the running one
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));

    // Not pumpAndSettle: the pulsing live dot never settles.
    Future<void> settle() async {
      await tester.pump(); // starts route animations
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> edit(int set, String value, String scope, {bool save = true}) async {
      await tester.tap(find.text('60 kg').at(set)); // weight part of the set tile
      await settle();
      await tester.enterText(find.byType(TextField), value);
      await tester.tap(find.text(scope));
      await tester.pump();
      await tester.tap(find.text(save ? 'Speichern' : 'Schließen'));
      await settle();
    }

    await edit(1, '70', 'Dieser Satz', save: false);
    expect(log.weights, [60, 60, 60], reason: 'Schließen discards');

    await edit(2, '62,5', 'Dieser Satz');
    expect(log.weights, [60, 60, 62.5]);

    await edit(1, '65', 'Offene Sätze');
    expect(log.weights, [60, 65, 65], reason: 'the logged first set keeps its weight');

    await tester.tap(find.text('60 kg'));
    await settle();
    await tester.enterText(find.byType(TextField), '70');
    await tester.tap(find.text('Alle Sätze'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await settle();
    expect(log.weights, [70, 70, 70]);
    expect(w.exercises.single.weights, [60, 60, 60], reason: 'today only by default: no plan touched');
    expect((log.weightOverride, log.planWeights), (true, null));

    // The plan on purpose: staged with a before/after summary, written only when finishing.
    await tester.tap(find.text('70 kg').at(1));
    await settle();
    await tester.enterText(find.byType(TextField), '75');
    await tester.tap(find.text('Offene Sätze'));
    await tester.tap(find.text('Plan dieses Workouts ändern'));
    await tester.pump();
    expect(find.textContaining('Plan „Push A“: 60 kg → 60/75/75 kg'), findsOneWidget);
    await tester.tap(find.text('Speichern'));
    await settle();
    expect(log.weights, [70, 75, 75]);
    expect(log.planWeights, [60, 75, 75]);
    expect(w.exercises.single.weights, [60, 60, 60]);

    await tester.pumpWidget(const SizedBox()); // stops the page's timers
  });

  testWidgets('weight sheet: no plan choice for an added exercise', (tester) async {
    unit.value = WeightUnit.kg;
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 1, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    s.exercises.add(ExerciseLog.fromPlan(Exercise(name: 'Dips', weight: 10, sets: 1, reps: 8), added: true));
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();
    await tester.ensureVisible(find.text('10 kg'));
    await tester.tap(find.text('10 kg'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Nur heute:'), findsOneWidget);
    await tester.tap(find.text('Plan dieses Workouts ändern'));
    await tester.pump();
    expect(find.textContaining('Plan „Push A“'), findsNothing, reason: 'disabled');
    await tester.tap(find.text('Schließen'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('finishing opens the recap, and it stays open', (tester) async {
    unit.value = WeightUnit.kg; // store: set up by the test above (late final, once per file)
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 1, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w)..exercises.single.reps[0] = 5;
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));

    await tester.tap(find.text('Beenden'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1)); // the live page's ticker used to close it
    }
    expect(find.text('Alles geschafft! 💪'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a set logs its time; the page estimates what is left', (tester) async {
    // The store from the tests above; their trainings have no timestamps.
    final w = Workout(name: 'Push A', exercises: [
      Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, restSeconds: 120),
      Exercise(name: 'Plank', weight: 0, sets: 3, reps: 30, restSeconds: 60, timed: true),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();

    // Bench: 60 s + 3 × 5 × 4.5 s + 2 × 120 s ≈ 6 Min; plank 30 s + 90 s + 120 s = 4 Min.
    expect(find.textContaining('≈ 6 Min'), findsOneWidget);
    expect(find.textContaining('≈ 4 Min'), findsOneWidget);
    expect(find.text('noch ≈ 10 Min'), findsOneWidget);
    expect(find.textContaining('0/6 · bis'), findsOneWidget, reason: 'progress and end in the app bar');

    await tester.tap(find.text('–/5', findRichText: true).first);
    await tester.pump();
    expect(s.exercises.first.doneAt.first, isNotNull);
    expect(find.textContaining('1/6 · bis'), findsOneWidget);
    await tester.tap(find.text('5/5', findRichText: true).first); // fewer reps keep the time
    expect(s.exercises.first.doneAt.first, isNotNull);
  });

  testWidgets('timed set, hands-free: lead-in, then logged by itself at the target; a tap cancels or stops', (tester) async {
    await prefs.setInt('timed.leadIn', 1);
    final w = Workout(name: 'Carry', exercises: [
      Exercise(name: 'Farmers Walk', weight: 24, sets: 2, reps: 1, restSeconds: 90, timed: true),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    final log = s.exercises.single;
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump();
    expect(find.textContaining('2×1 s'), findsOneWidget);
    expect(find.text('24 kg', findRichText: true), findsNWidgets(2), reason: 'weight per set, as usual');

    // A tap starts the lead-in; another one cancels it, nothing logged.
    await tester.tap(find.text('–/1 s', findRichText: true).first);
    await tester.pump();
    expect(find.text('AUFNEHMEN'), findsOneWidget, reason: 'time to pick up the weights');
    expect(log.startedAt, isNotNull, reason: 'kept with the training, survives a restart');
    await tester.tap(find.byTooltip('Abbrechen'));
    await tester.pump();
    expect((log.reps.first, log.startedAt), (null, null));

    // Started again and left alone: go after the lead-in, logged at the target, then the rest.
    await tester.tap(find.text('–/1 s', findRichText: true).first);
    await tester.pump();
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 2100)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect((log.reps.first, log.doneAt.first != null, log.startedAt), (1, true, null));
    expect(find.text('von 1:30'), findsOneWidget);

    // No lead-in and stopped right away: nothing held, nothing logged.
    await prefs.setInt('timed.leadIn', 0);
    await tester.tap(find.text('–/1 s', findRichText: true).first);
    await tester.pump();
    await tester.tap(find.byTooltip('Stopp'));
    await tester.pump();
    expect(log.reps.last, isNull);
    await prefs.remove('timed.leadIn');
  });

  testWidgets('timed set: the lead-in counts down with beeps from the tap, long at go and at the end', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), (call) async {
      if (call.method == 'restOver') calls.add('${call.arguments['beep']}${call.arguments['vibrate'] ? '+vib' : ''}');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), null));
    await prefs.setInt('timed.leadIn', 3);
    final w = Workout(name: 'Carry', exercises: [Exercise(name: 'Farmers Walk', weight: 24, sets: 2, reps: 1, timed: true)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.tap(find.text('–/1 s', findRichText: true).first);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1000)));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(calls, ['last+vib', 'last+vib', 'last+vib', 'end+vib', 'end+vib'], reason: '3 at the tap, 2, 1, go, held 1 s');
    await prefs.remove('timed.leadIn');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the page shows over the lock screen while open, unless switched off', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), (call) async {
      if (call.method == 'showWhenLocked') calls.add('${call.arguments['on']}');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), null));
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);

    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    expect(calls, ['true']);
    await tester.pumpWidget(const SizedBox()); // leaving the page
    expect(calls, ['true', 'false']);

    await prefs.setBool('session.showWhenLocked', false);
    calls.clear();
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    expect(calls, isEmpty, reason: 'setting off: never switched on');
    await tester.pumpWidget(const SizedBox());
    expect(calls, ['false'], reason: 'switching off is harmless and covers a setting changed mid-training');
    await prefs.remove('session.showWhenLocked');
  });

  testWidgets('the rest counts down with beeps, each vibrating too; reopening late stays quiet', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), (call) async {
      if (call.method == 'restOver') calls.add('${call.arguments['beep']}${call.arguments['vibrate'] ? '+vib' : ''}');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ferrolog/alert'), null));
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, restSeconds: 35)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.tap(find.text('–/5', findRichText: true).first);
    await tester.pump();
    for (var left = 34; left >= -3; left--) {
      s.restStartedAt = DateTime.now().subtract(Duration(seconds: 35 - left, milliseconds: 500));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(calls, ['twice+vib', 'twice+vib', 'last+vib', 'last+vib', 'last+vib', 'end+vib']);

    // Vibration off: the beeps stay, without it.
    await prefs.setBool('rest.vibrate', false);
    calls.clear();
    await restMenu(tester, 'Neu starten');
    s.restStartedAt = DateTime.now().subtract(const Duration(seconds: 33, milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, ['last']);
    await prefs.remove('rest.vibrate');

    // Countdown off: only the long one at 0.
    await prefs.setBool('rest.warning', false);
    calls.clear();
    await restMenu(tester, 'Neu starten');
    for (var left = 34; left >= -1; left--) {
      s.restStartedAt = DateTime.now().subtract(Duration(seconds: 35 - left, milliseconds: 500));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(calls, ['end+vib']);
    await prefs.remove('rest.warning');

    // Paused: no beeps.
    calls.clear();
    await restMenu(tester, 'Neu starten');
    await restMenu(tester, 'Anhalten');
    await tester.pump();
    s.restStartedAt = DateTime.now().subtract(const Duration(seconds: 40));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, isEmpty);

    // Reopened after the rest ran out: nothing for what passed meanwhile.
    s.restPausedAt = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the rest survives leaving the page and the app being killed, paused too', (tester) async {
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, restSeconds: 120)]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await tester.tap(find.text('–/5', findRichText: true).first);
    await tester.pump();
    expect(find.text('von 2:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // back to the home screen

    // Reopened 30 s later, after the app was killed: read back from the stored training.
    s.restStartedAt = s.restStartedAt!.subtract(const Duration(seconds: 30));
    await store.saveActive(s);
    final reloaded = (await Store.open()).active!;
    expect((reloaded.restSeconds, reloaded.restPausedAt), (120, null));
    store.active = reloaded; // the page closes when its training isn't the running one
    await tester.pumpWidget(MaterialApp(home: SessionPage(reloaded)));
    expect(find.text('1:30'), findsOneWidget);

    await restMenu(tester, 'Anhalten');
    await tester.pumpWidget(const SizedBox());
    final paused = (await Store.open()).active!;
    expect(paused.restPausedAt, isNotNull, reason: 'the pause is saved right away');
    store.active = paused;
    await tester.pumpWidget(MaterialApp(home: SessionPage(paused)));
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.text('1:30'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await store.finishSession(paused);
    expect((paused.restStartedAt, paused.restSeconds, paused.restPausedAt), (null, null, null));
    expect(jsonEncode(paused.toJson()), isNot(contains('rest')), reason: 'never in the history or the export');
  });

  testWidgets('simulated pulse leaves regular rest cues and overtime untouched', (
    tester,
  ) async {
    final calls = <String>[];
    const alert = MethodChannel('ferrolog/alert');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(alert, (call) async {
      if (call.method == 'restOver') calls.add(call.arguments['beep'] as String);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(alert, null));
    await prefs.setBool('demo.simulatedPulse', true);
    addTearDown(() => prefs.remove('demo.simulatedPulse'));
    final w = Workout(
      name: 'Pulse demo',
      exercises: [
        Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5, restSeconds: 90),
      ],
    );
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    expect(find.text('78 bpm (sim.)'), findsOneWidget);
    await tester.tap(find.text('–/5', findRichText: true).first);
    await tester.pump();
    expect(find.text('150 bpm (sim.)'), findsOneWidget);

    Future<void> at(int elapsed) async {
      s.restStartedAt = DateTime.now().subtract(
        Duration(seconds: elapsed, milliseconds: 100),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    for (final elapsed in [59, 60, 74, 75, 86, 87, 88, 89]) {
      await at(elapsed);
    }
    const warnings = ['twice', 'twice', 'last', 'last', 'last'];
    expect(calls, warnings);
    expect(find.text('Puls noch hoch'), findsNothing);
    await at(90);
    expect(find.text('Puls noch hoch'), findsOneWidget);
    expect(find.text('+0:00'), findsOneWidget);
    expect(find.text('128 bpm (sim.)'), findsOneWidget);
    expect(calls, [...warnings, 'end']);

    await at(163);
    expect(find.text('110 bpm (sim.)'), findsOneWidget);
    expect(find.text('Puls noch hoch'), findsOneWidget);
    expect(find.text('+1:13'), findsOneWidget);
    // Pause and restart are behind a tap on the timer.
    Future<void> menu(String timer, String item) async {
      await tester.tap(find.text(timer));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(item));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await menu('+1:13', 'Anhalten');
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.text('110 bpm (sim.)'), findsOneWidget);
    expect(calls, [...warnings, 'end']);
    await menu('+1:13', 'Weiter');
    await at(164);
    expect(find.text('109 bpm (sim.)'), findsOneWidget);
    expect(find.text('Puls noch hoch'), findsNothing);
    expect(find.text('+1:14'), findsOneWidget);
    expect(calls, [...warnings, 'end'], reason: 'pulse recovery is only visual');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    await at(166);
    expect(calls, [...warnings, 'end'], reason: 'reopening does not replay the signal');

    s.restSeconds = 30;
    await menu('+1:16', 'Neu starten');
    await at(30);
    expect(find.text('Puls noch hoch'), findsOneWidget);
    expect(calls, [...warnings, 'end', 'end']);
    await at(59);
    expect(find.text('Puls noch hoch'), findsOneWidget);
    await at(60);
    expect(find.text('135 bpm (sim.)'), findsOneWidget);
    expect(find.text('Puls noch hoch'), findsNothing);
    expect(calls, [...warnings, 'end', 'end'], reason: 'the hint limit does not play another cue');

    s.restSeconds = 180;
    await menu('+0:30', 'Neu starten');
    await at(164);
    expect(find.text('Puls noch hoch'), findsNothing);
    expect(calls.where((call) => call == 'end'), hasLength(2));
    await at(180);
    expect(find.text('Puls noch hoch'), findsNothing);
    expect(calls.where((call) => call == 'end'), hasLength(3), reason: 'early recovery does not shorten the pause');
    await tester.pumpWidget(const SizedBox());
  });

  test('rest fields: JSON round trip, omitted when unset', () {
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken', weight: 60, sets: 3, reps: 5)]);
    final s = Session.start(w);
    expect(s.toJson().keys.where((k) => k.startsWith('rest')), isEmpty);
    expect(s.restLeft(DateTime.now()), isNull);
    final t = DateTime(2026, 11, 11, 18);
    s
      ..restStartedAt = t
      ..restSeconds = 90
      ..restPausedAt = t.add(const Duration(seconds: 20));
    final back = Session.fromJson(jsonDecode(jsonEncode(s.toJson())));
    expect((back.restStartedAt, back.restSeconds, back.restPausedAt), (t, 90, t.add(const Duration(seconds: 20))));
    expect(back.restLeft(t.add(const Duration(hours: 1))), 70, reason: 'paused: the clock stands');
    expect((back..restPausedAt = null).restLeft(t.add(const Duration(seconds: 100))), -10);
  });

  testWidgets('change the training: swap, add, sets, order; saved each time, the plan stays', (tester) async {
    final w = Workout(name: 'Pull', exercises: [
      Exercise(name: 'Rudern', weight: 50, sets: 3, reps: 6, maxReps: 8, restSeconds: 120),
      Exercise(name: 'Klimmzüge', weight: 0, sets: 3, reps: 6, setReps: [6, 7, 8], restSeconds: 150),
    ]);
    await store.saveWorkout(w);
    final s = Session.start(w);
    await store.saveActive(s);
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SessionPage(s)));
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> menu(int card, String action) async {
      await tester.tap(find.byTooltip('Übung bearbeiten').at(card));
      await settle();
      await tester.tap(find.text(action));
      await settle();
    }

    Future<void> pick(String name) async {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.pump();
      await tester.tap(find.text('Hinzufügen'));
      await settle();
    }

    /// "Bearbeiten" with another name: the editor opens with the exercise as it is.
    Future<void> rename(String name, {bool useSuggestion = false}) async {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.pump();
      if (useSuggestion) {
        await tester.tap(find.widgetWithText(ChoiceChip, name));
        await tester.pump();
      }
      await tester.tap(find.text('Übernehmen'));
      await settle();
    }

    List<String> names() => [for (final l in store.active!.exercises) '${l.name} ${l.reps.length}'];

    // Machine taken before the first set: swapped in place, with its own rest.
    await menu(0, 'Bearbeiten');
    expect(find.text('Automatisch'), findsOneWidget, reason: 'progression and rests go into the plan from here too');
    expect(find.text('Sätze nur heute, Gewicht auch im Plan · antippen'), findsOneWidget);
    await rename('Kabelrudern', useSuggestion: true);
    expect(names(), ['Kabelrudern 3', 'Klimmzüge 3']);
    expect(find.text('statt Rudern'), findsOneWidget);
    expect(s.exercises.first.replaces, 'Rudern');
    expect(s.exercises.first.weight, 40, reason: 'equipment defaults come from the replacement');
    expect(s.exercises.first.targets, [6, 6, 6]);
    expect(s.exercises.first.maxReps, 8);

    // Same name: a set more on the pull-ups; another exercise's name is refused.
    await menu(1, 'Bearbeiten');
    await tester.enterText(find.byType(TextField).first, 'Kabelrudern');
    await tester.pump();
    expect(find.textContaining('Steht schon in diesem Workout'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Klimmzüge');
    await tester.pump();
    await tester.tap(find.text('Satz').last); // dashed "+ Satz"
    await tester.pump();
    await tester.tap(find.text('Übernehmen'));
    await settle();
    expect(names(), ['Kabelrudern 3', 'Klimmzüge 4']);
    expect(s.exercises[1].replaces, isNull);
    expect((w.exercises[1].sets, w.exercises[1].restSeconds), (3, 150), reason: 'a set more is for today only');

    // Order: pull-ups first.
    await menu(1, 'Nach oben');
    expect(names(), ['Klimmzüge 4', 'Kabelrudern 3']);

    // Added at the end; the same name again is refused.
    await tester.tap(find.text('Übung'));
    await settle();
    await pick('Facepulls');
    expect(names(), ['Klimmzüge 4', 'Kabelrudern 3', 'Facepulls 3']);
    expect(s.exercises.last.added, isTrue);
    await tester.tap(find.text('Übung'));
    await settle();
    await pick('Facepulls');
    expect(find.text('Schon im Training'), findsOneWidget);
    expect(names(), hasLength(3));

    // One set of pull-ups done, then the rest swapped: the done set stays, the new one follows.
    await tester.tap(find.text('–/7', findRichText: true));
    await tester.pump();
    await menu(0, 'Bearbeiten');
    await rename('Latziehen');
    expect(names(), ['Klimmzüge 1', 'Latziehen 3', 'Kabelrudern 3', 'Facepulls 3']);
    expect(s.exercises[0].reps, [7]);
    expect(s.exercises[1].replaces, 'Klimmzüge');
    expect(s.exercises[1].targets, [6, 8, 8]);

    // An added exercise can go again while nothing is logged; a planned one can't.
    await menu(3, 'Entfernen');
    expect(names(), hasLength(3));
    await tester.tap(find.byTooltip('Übung bearbeiten').at(1));
    await settle();
    expect(find.text('Entfernen'), findsNothing);
    await tester.tapAt(const Offset(10, 10)); // closes the menu
    await settle();

    // All of it survives a restart, and the time estimate still shows.
    expect([for (final l in (await Store.open()).active!.exercises) l.name], ['Klimmzüge', 'Latziehen', 'Kabelrudern']);
    expect(leftLabel(s, currentPace(), DateTime.now()), startsWith('noch ≈'), reason: 'the strip shows the rest now');
    expect((w.exercises.map((e) => '${e.name} ${e.sets}')), ['Rudern 3', 'Klimmzüge 3'], reason: 'the plan is untouched');
    await tester.pumpWidget(const SizedBox());
  });
}
