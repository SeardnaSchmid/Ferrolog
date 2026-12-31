import 'package:ferrolog/findings.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/muscles.dart';
import 'package:ferrolog/stats.dart';
import 'package:ferrolog/sync.dart';
import 'package:ferrolog/training_card.dart';
import 'package:ferrolog/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String dump(Iterable<Finding> fs) => [for (final f in fs) '${f.type.name}: ${f.title} | ${f.evidence}'].join('\n');

final now = DateTime(2026, 11, 4, 12); // Wednesday: the weekly goal isn't tight yet

/// A training of [w] [daysAgo] days before [now], every set as planned.
Session at(Workout w, int daysAgo) => Session(
      workoutId: w.id,
      workoutName: w.name,
      date: now.subtract(Duration(days: daysAgo)),
      exercises: [
        for (final e in w.exercises)
          ExerciseLog(name: e.name, weight: e.weight, cardio: e.cardio, targetReps: e.reps, maxReps: e.maxReps, reps: List.filled(e.sets, e.reps)),
      ],
    );

/// Eight trainings of [w] over 15 days, newest first; [change] edits each one (0 = newest).
List<Session> eight(Workout w, [void Function(Session s, int i)? change]) {
  final list = [for (var i = 0; i < 8; i++) at(w, 1 + 2 * i)];
  for (final (i, s) in list.indexed) {
    change?.call(s, i);
  }
  return list;
}

/// Only the classic pairs judge: rear delts, rotators and core flag nearly every plan without face
/// pulls or ab work, the test about them sets its own.
void classicPairs() => balanceGuides.value = {
      for (final p in [Pair.rearDelts, Pair.rotators, Pair.core]) p: (0, double.infinity),
    };

void main() {
  setUp(classicPairs);
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    unit.value = WeightUnit.kg;
    store = await Store.open();
    prefs = await SharedPreferences.getInstance();
    sync = GitHubSync(prefs);
  });

  test('nothing trained: nothing found', () {
    expect(findings([], [Workout(name: 'A')], now), isEmpty);
  });

  test('unlogged sets rank above balance without claiming to explain it', () {
    final b = Workout(name: 'B', exercises: [
      Exercise(name: 'Radfahren', weight: 0, sets: 1, reps: 5, cardio: true),
      Exercise(name: 'Langhantelrudern', weight: 40, sets: 3, reps: 5),
      Exercise(name: 'Schulterdrücken', weight: 50, sets: 3, reps: 5),
      Exercise(name: 'Bizepscurls', weight: 20, sets: 3, reps: 10),
      Exercise(name: 'Klimmzüge', weight: 0, sets: 3, reps: 5),
    ]);
    final s = eight(b, (s, i) {
      if (i.isEven) s.exercises.last.reps.fillRange(0, 3, null);
    });
    final all = findings(s, [b], now);
    expect(all.where((f) => f.kind == FindingKind.action), hasLength(1), reason: 'one piece of advice at a time');
    final f = all.first;
    expect((f.type, f.title, f.evidence), (FindingType.skipped, 'Klimmzüge: 4× keine Sätze geloggt', 'In 4 Wochen, jedes Mal als letzte Übung'));
    expect((f.fix, f.workout, f.exercise), (Fix.moveUp, b, 'Klimmzüge'));
    expect(earlierSlot(b, 4), 3, reason: 'the move stays behind the warm-up and main lifts');
    expect(f.why, 'In 4 von 8 berücksichtigten Trainings sind keine Sätze gespeichert, jedes Mal als letzte Übung.');
    expect((f.source.view, f.source.exercise), (StatsView.exercise, 'Klimmzüge'));
    expect(f.source.dates, hasLength(4));

    // Snoozing one observation does not hide an independent balance finding.
    final snoozed = findings(s, [b], now, snoozed: {f.id: now.add(const Duration(days: 9))});
    expect(snoozed.single.type, FindingType.balance);
    // The pause after the last advice.
    expect(findings(s, [b], now, lastAdvice: now.subtract(const Duration(days: 3))), isEmpty);
  });

  test('skipped without a gap points to the exercise; once is no pattern', () {
    final a = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5),
      Exercise(name: 'Bizepscurls', weight: 20, sets: 3, reps: 10),
      Exercise(name: 'Wadenheben', weight: 40, sets: 3, reps: 12),
    ]);
    final twice = findings(eight(a, (s, i) {
      if (i < 2) s.exercises[1].reps.fillRange(0, 3, null);
    }), [a], now);
    final f = twice.first;
    expect((f.title, f.evidence, f.source.view, f.source.exercise), ('Bizepscurls: 2× keine Sätze geloggt', 'In 4 Wochen', StatsView.exercise, 'Bizepscurls'));
    expect(f.source.dates, hasLength(2));
    expect(f.fix, isNull, reason: 'already before the other accessories');
    final once = findings(eight(a, (s, i) {
      if (i == 0) s.exercises[1].reps.fillRange(0, 3, null);
    }), [a], now);
    expect(once.where((f) => f.type == FindingType.skipped), isEmpty, reason: dump(once));
  });

  group('unlogged-set insight for fragmented workouts (#16)', () {
    final workout = Workout(name: 'Full Body', exercises: [
      Exercise(name: 'Radfahren', weight: 0, sets: 1, reps: 5, cardio: true),
      Exercise(name: 'Langhantelrudern', weight: 40, sets: 3, reps: 7),
      Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5),
      Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5),
      Exercise(name: 'Kreuzheben', weight: 110, sets: 3, reps: 5),
      Exercise(name: 'Schulterdrücken', weight: 50, sets: 3, reps: 5),
      Exercise(name: 'Face Pulls', weight: 10, sets: 3, reps: 12),
    ]);
    void omit(Session s, String name) {
      final log = s.exercises.singleWhere((e) => e.name == name);
      log.reps.fillRange(0, log.reps.length, null);
    }

    Session fragment(int hours) {
      final s = at(workout, 5);
      s.date = s.date.add(Duration(hours: hours));
      for (final name in ['Langhantelrudern', 'Bankdrücken', 'Kreuzheben', 'Schulterdrücken', 'Face Pulls']) {
        omit(s, name);
      }
      return s;
    }

    List<Finding> missing(List<Session> sessions) =>
        findings(sessions, [workout], now).where((f) => f.type == FindingType.skipped).toList();

    test('two fragments and a completed workout on the same day do not form a missed pattern', () {
      final regular = at(workout, 3);
      omit(regular, 'Kreuzheben');
      expect(missing([at(workout, 1), regular, fragment(4), at(workout, 5), fragment(-1)]), isEmpty);
      expect([regular, fragment(4)].map((s) => s.exercises.singleWhere((e) => e.name == 'Kreuzheben').setsDone), [0, 0],
          reason: 'the filtering only applies to the insight, not the history');
    });

    test('a second regular same-day workout counts, with neutral text and no unnecessary move', () {
      final earlier = at(workout, 5);
      earlier.date = earlier.date.subtract(const Duration(hours: 2));
      omit(earlier, 'Kreuzheben');
      final later = at(workout, 3);
      omit(later, 'Kreuzheben');
      final f = missing([at(workout, 1), later, fragment(4), at(workout, 5), earlier, fragment(-3)]).single;
      expect(f.title, 'Kreuzheben: 2× keine Sätze geloggt');
      expect(f.why, 'In 2 von 4 berücksichtigten Trainings sind keine Sätze gespeichert.');
      expect(f.source.dates, [later.date, earlier.date]);
      expect(f.advice, 'Prüfe im Verlauf, ob für Kreuzheben Sätze fehlen oder die Übung nicht dran war.');
      expect(f.fix, isNull, reason: 'already before the accessories, even with a cardio warm-up');
    });

    testWidgets('the details sheet has no move button for a main lift already before accessories', (tester) async {
      final first = at(workout, 1);
      final second = at(workout, 3);
      omit(first, 'Kreuzheben');
      omit(second, 'Kreuzheben');
      final f = missing([first, second, at(workout, 5)]).single;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(builder: (context) => TextButton(
            onPressed: () => showFinding(context, f),
            child: const Text('Open details'),
          )),
        ),
      ));
      await tester.tap(find.text('Open details'));
      await tester.pumpAndSettle();
      expect(find.text('Kreuzheben: 2× keine Sätze geloggt'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.textContaining('Folge für die Balance'), findsNothing);
    });

    test('one workout split over two entries of a day is no pattern, however it is split', () {
      const names = ['Langhantelrudern', 'Kniebeuge', 'Bankdrücken', 'Kreuzheben', 'Schulterdrücken', 'Face Pulls'];
      for (final cut in [2, 3, 4]) {
        Session part(int day, List<String> missingHere, int hours) {
          final s = at(workout, day);
          s.date = s.date.subtract(Duration(hours: hours));
          for (final name in missingHere) {
            omit(s, name);
          }
          return s;
        }

        final split = [
          for (final day in [3, 5]) ...[part(day, names.sublist(0, cut), 0), part(day, names.sublist(cut), 2)],
        ];
        expect(missing([...split, at(workout, 8), at(workout, 10)]), isEmpty, reason: 'split after $cut');
      }
    });

    test('a main lift behind accessories can move ahead of them, right after the main lifts before it', () {
      final late = Workout(name: 'Late', exercises: [
        for (final name in ['Kniebeuge', 'Bizepscurls', 'Face Pulls', 'Kreuzheben', 'Langhantelrudern', 'Schulterdrücken'])
          Exercise(name: name, weight: 40, sets: 3, reps: 5),
      ]);
      final sessions = [for (var i = 0; i < 4; i++) at(late, i * 2 + 1)];
      omit(sessions[0], 'Kreuzheben');
      omit(sessions[1], 'Kreuzheben');
      final f = findings(sessions, [late], now).singleWhere((f) => f.type == FindingType.skipped);
      expect((f.fix, f.workout, f.exercise), (Fix.moveUp, late, 'Kreuzheben'));
      expect(earlierSlot(late, 3), 1);
      expect(earlierSlot(workout, 4), 4, reason: 'directly behind the other main lifts: nothing to gain');
    });

    test('another plan on the same day does not cancel a sparse entry', () {
      final other = Workout(name: 'Other', exercises: workout.exercises);
      final short = [
        for (final hour in [-1, -2])
          Session(
            workoutId: workout.id,
            workoutName: workout.name,
            date: at(workout, 5).date.add(Duration(hours: hour)),
            exercises: [
              ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5, 5]),
              ExerciseLog(name: 'Kreuzheben', weight: 110, targetReps: 5, reps: [null, null, null]),
              ExerciseLog(name: 'Alte Übung', weight: 20, targetReps: 5, reps: [null, null, null]),
            ],
          ),
      ];
      final f = missing([at(workout, 1), at(other, 5), ...short]).single;
      expect(f.title, 'Kreuzheben: 2× keine Sätze geloggt');
    });
  });

  group('unlogged sets across workout plans', () {
    Workout plan(String name, {bool rowFirst = false}) {
      final row = Exercise(name: 'Langhantelrudern', weight: 40, sets: 3, reps: 8);
      return Workout(name: name, exercises: [
        Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5),
        if (rowFirst) row,
        Exercise(name: 'Bizepscurls', weight: 20, sets: 3, reps: 10),
        if (!rowFirst) row,
      ]);
    }

    final latePlan = plan('Late row');
    final earlyPlan = plan('Early row', rowFirst: true);
    final secondLatePlan = plan('Another late row');
    Session withoutRow(Workout w, int daysAgo) {
      final s = at(w, daysAgo);
      final row = s.exercises.singleWhere((e) => e.name == 'Langhantelrudern');
      row.reps.fillRange(0, row.reps.length, null);
      return s;
    }

    Finding insight(List<Session> sessions, List<Workout> plans) =>
        findings(sessions, plans, now).singleWhere((f) => f.type == FindingType.skipped);

    test('one unlogged workout per plan reports both dates but does not offer a plan edit', () {
      for (final (first, second) in [(latePlan, earlyPlan), (earlyPlan, latePlan)]) {
        final s = [withoutRow(first, 1), withoutRow(second, 2)];
        final f = insight(s, [latePlan, earlyPlan]);
        expect(f.title, 'Langhantelrudern: 2× keine Sätze geloggt');
        expect(f.source.dates, s.map((x) => x.date).toList());
        expect((f.fix, f.workout), (null, null));
      }
    });

    test('the eligible plan gets the move even if another plan has the newest missing entry', () {
      final f = insight(
          [withoutRow(earlyPlan, 1), withoutRow(latePlan, 2), withoutRow(latePlan, 3)], [earlyPlan, latePlan]);
      expect((f.fix, f.workout), (Fix.moveUp, latePlan));
    });

    test('two eligible plans do not produce an arbitrary one-tap edit', () {
      final f = insight([
        withoutRow(secondLatePlan, 1), withoutRow(latePlan, 2),
        withoutRow(secondLatePlan, 3), withoutRow(latePlan, 4),
      ], [latePlan, secondLatePlan]);
      expect((f.fix, f.workout), (null, null));
    });
  });

  test('a swapped exercise is not skipped: it isn\'t in the training any more', () {
    final a = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5),
      Exercise(name: 'Bizepscurls', weight: 20, sets: 3, reps: 10),
      Exercise(name: 'Wadenheben', weight: 40, sets: 3, reps: 12),
    ]);
    final all = findings(eight(a, (s, i) {
      if (i < 3) s.exercises[1] = ExerciseLog(name: 'Hammercurls', weight: 16, targetReps: 10, reps: [10, 10, 10], replaces: 'Bizepscurls');
    }), [a], now);
    expect(all.where((f) => f.type == FindingType.skipped), isEmpty, reason: dump(all));
  });

  test('balance by cause: one set less of an accessory ahead, never more work; else name what trains it', () {
    final push = Workout(name: 'P', exercises: [
      Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5),
      Exercise(name: 'Dips', weight: 0, sets: 3, reps: 10),
      Exercise(name: 'Langhantelrudern', weight: 70, sets: 3, reps: 5),
    ]);
    final f = findings(eight(push), [push], now).single;
    expect((f.type, f.title, f.fix, f.exercise), (FindingType.balance, 'Oberer Rücken kommt zu kurz', Fix.dropSet, 'Dips'));
    expect(f.evidence, '50 % · Brust 22,4 : Oberer Rücken 11,2 Sätze/Woche', reason: 'per week as on the statistics: since the first training, 15 days ago');
    expect(f.advice, 'Ein Satz weniger Dips in P gleicht aus, ohne mehr Arbeit.');

    final weak = Workout(name: 'S', exercises: [
      Exercise(name: 'Bankdrücken', weight: 80, sets: 5, reps: 5),
      Exercise(name: 'Langhantelrudern', weight: 40, sets: 3, reps: 5),
    ]);
    balanceGuides.value = {for (final p in [Pair.rearDelts, Pair.core]) p: (0, double.infinity)};
    final s = findings(eight(weak), [weak], now).single;
    expect((s.source.pair, s.fix), (Pair.rotators, null), reason: 'furthest off: nothing rotates outwards');
    expect(s.advice, startsWith('Nichts im Plan trainiert die Außenrotation direkt, zum Beispiel Face Pulls.'));
    expect(s.why, contains('Gezählt werden die gemachten Sätze der letzten 28 Tage, Drückübungen zählen halb.'));
  });

  test('plateau: three trainings at one weight without more reps, explained, no button', () {
    final b = Workout(name: 'B', exercises: [
      Exercise(name: 'Schulterdrücken', weight: 42.5, sets: 5, reps: 5, down: false),
    ]);
    final s = [
      at(b, 1)..exercises.single.weights[4] = 40,
      at(b, 3)..exercises.single.reps.setAll(0, [5, 5, 4, 4, 3]),
      at(b, 5)..exercises.single.reps.setAll(0, [5, 5, 5, 4, 4]),
    ];
    final pl = findings(s, [b], now).where((f) => f.kind == FindingKind.action);
    expect(pl.length, 1, reason: dump(pl));
    final f = pl.first;
    expect((f.type, f.title, f.evidence, f.fix), (FindingType.plateau, 'Schulterdrücken steht bei 42,5 kg', '3 Trainings ohne Steigerung', null));
    expect(f.why, '30.10.: 5 · 5 · 5 · 4 · 4\n1.11.: 5 · 5 · 4 · 4 · 3\n3.11.: 5 · 5 · 5 · 5 · 5 @ 40\n'
        'Ziel in 3 der letzten 3 Trainings verfehlt.\n'
        'Zuletzt einen Satz leichter gemacht, das hält das Gewicht.\nAutomatischer Deload ist aus.');
    expect((f.source.view, f.source.dates.length), (StatsView.exercise, 3));

    // A range climbing in reps is progress, not a plateau.
    final curls = Workout(name: 'C', exercises: [Exercise(name: 'Bizepscurls', weight: 20, sets: 3, reps: 8, maxReps: 12)]);
    final climbing = [
      for (final (i, r) in [10, 9, 8].indexed) at(curls, 1 + 2 * i)..exercises.single.reps.fillRange(0, 3, r),
    ];
    expect(findings(climbing, [curls], now).where((f) => f.kind == FindingKind.action), isEmpty);
  });

  test('plateau with reps in reserve: reps left say technique, twice at the limit says deload', () {
    final b = Workout(name: 'B', exercises: [Exercise(name: 'Schulterdrücken', weight: 42.5, sets: 3, reps: 5, down: false)]);
    List<Session> stuck(int? newest, int? before) => [
          at(b, 1)
            ..exercises.single.reps.setAll(0, [5, 5, 4])
            ..exercises.single.rir = newest,
          at(b, 3)
            ..exercises.single.reps.setAll(0, [5, 5, 4])
            ..exercises.single.rir = before,
          at(b, 5)..exercises.single.reps.setAll(0, [5, 5, 4]),
        ];
    Finding plateau(List<Session> s) => findings(s, [b], now).firstWhere((f) => f.type == FindingType.plateau);

    final left = plateau(stuck(2, null));
    expect(left.why, contains('Zuletzt gingen noch 2 Wiederholungen.'));
    expect(left.advice, startsWith('Das Gewicht ist nicht die Grenze'));
    expect(plateau(stuck(4, null)).why, contains('noch 4 oder mehr Wiederholungen'));

    final limit = plateau(stuck(0, 0));
    expect(limit.why, contains('Die letzten 2 Trainings am Limit'));
    expect(limit.advice, startsWith('Zweimal am Limit: ein Deload um etwa 10 %'));

    for (final s in [stuck(0, null), stuck(1, 1), stuck(null, null)]) {
      expect(plateau(s).advice, startsWith('Gewicht halten'), reason: 'once at the limit, or not answered');
    }
  });

  group('0.13 plateau causes from the record', () {
    PlanDecision decided(Progression o, {double step = 5}) {
      final t = (sets: 3, weight: 100.0, setWeights: null, reps: 5, setReps: null, maxReps: null, fails: 0, base: null);
      return PlanDecision(before: t, after: t, step: step, stepSource: LoadSource.set, outcome: o);
    }

    List<Session> held(Workout w, Progression? o) => [
          for (final d in [1, 3, 5]) at(w, d)..exercises.single.decision = o == null ? null : decided(o),
        ];

    Finding? plateau(List<Session> s, Workout w) =>
        findings(s, [w], now).where((f) => f.type == FindingType.plateau).firstOrNull;

    test('the load step held it: an equipment limit, not a loss of strength', () {
      final w = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, loadStep: 5)]);
      final f = plateau(held(w, Progression.stepTooLarge), w)!;
      expect(f.why, contains('3 von 3 Mal gehalten, weil der nächste Schritt (5 kg) größer war'));
      expect(f.why, contains('kein Kraftverlust'));
      expect(f.advice, startsWith('Prüfe Schritt und Scheiben'));
      expect(f.source.dates.length, 3, reason: 'links the trainings');
      expect(f.why, isNot(contains('Deload')), reason: 'nothing about deloads or fatigue');
    });

    test('old load-step outcomes without a decision do not invent the step or crash', () {
      final w = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)]);
      final old = held(w, null);
      for (final s in old) {
        s.exercises.single.progression = Progression.stepTooLarge;
      }
      final f = plateau(old, w)!;
      expect(f.why, contains('3 von 3 Mal gehalten, weil der nächste Schritt größer war'));
      expect(f.advice, startsWith('Prüfe Schritt und Scheiben'));
    });

    test('auto mode: old holds are no plateau, missed goals point to the goal that follows', () {
      final w = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, auto: true)]);
      expect(plateau(held(w, Progression.reserveNeeded), w), isNull);
      expect(plateau(held(w, Progression.stepTooLarge), w), isNull);
      final missed = held(w, Progression.miss);
      for (final s in missed) {
        s.exercises.single.reps[2] = 4;
      }
      expect(plateau(missed, w)!.why, isNot(contains('Deload')));
    });

    test('the increase switched off on purpose: its own title, ranked last, dismissable', () {
      final w = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5, up: false)]);
      final f = plateau(held(w, Progression.limit), w)!;
      expect((f.title, f.weight), ('Kniebeuge bleibt bei 100 kg', 0.0));
      expect(f.why, contains('Die Steigerung ist für diese Übung ausgeschaltet.'));
      expect(findings(held(w, Progression.limit), [w], now, snoozed: {f.id: now.add(const Duration(days: 7))})
          .where((x) => x.type == FindingType.plateau), isEmpty);
    });

    test('every target met with the increase on: no evidence, no finding', () {
      final w = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)]);
      expect(plateau(held(w, null), w), isNull);
      expect(plateauCause(w.exercises.single, [for (final s in held(w, Progression.up)) s.exercises.single], 100), isNull);
    });
  });

  test('weekly goal comes first; positives of the last training fill the lines below', () {
    final a = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)]);
    final sunday = DateTime(2026, 11, 8, 12);
    // Nine trainings before, the tenth on Friday with a record.
    final s = [
      Session(workoutId: a.id, workoutName: 'A', date: DateTime(2026, 11, 6, 18), exercises: [
        ExerciseLog(name: 'Kniebeuge', weight: 110, targetReps: 5, reps: [5, 5, 5]),
      ]),
      for (var i = 0; i < 9; i++) at(a, 6 + 3 * i),
    ];
    // Advice paused (only squats would flag the hamstrings): weekly goal and positives don't pause.
    final all = findings(s, [a], sunday, perWeek: 2, lastAdvice: sunday.subtract(const Duration(days: 2)));
    expect([for (final f in all) f.type], [FindingType.weekGoal, FindingType.record, FindingType.milestone], reason: dump(all));
    expect((all[0].title, all[0].evidence), ('Noch 1 Training diese Woche', '1 von 2 geschafft, heute ist der letzte Tag'));
    expect((all[1].title, all[1].source.exercise), ('Rekord: Kniebeuge 110 kg', 'Kniebeuge'));
    expect(all[2].title, '10. Training geschafft');

    final (top, rows) = homeSelection(all);
    expect(top?.type, FindingType.weekGoal);
    expect([for (final f in rows) f.type], [FindingType.record, FindingType.milestone]);
    final (none, onlyGood) = homeSelection(all.skip(1).toList());
    expect((none, onlyGood.length), (null, 2), reason: 'no action: positives only, no top');
  });

  test('progress over 90 days where the last training moved it; a record month broken by it', () {
    final a = Workout(name: 'A', exercises: [Exercise(name: 'Rudern', weight: 60, sets: 3, reps: 5)]);
    Session row(DateTime d, double kg) => Session(workoutId: a.id, workoutName: 'A', date: d, exercises: [
          ExerciseLog(name: 'Rudern', weight: kg, targetReps: 5, reps: [5, 5, 5]),
        ]);
    final s = [
      row(DateTime(2026, 11, 3), 60),
      row(DateTime(2026, 11, 2), 60),
      row(DateTime(2026, 11, 1), 57.5),
      row(DateTime(2026, 10, 5), 55),
      row(DateTime(2026, 10, 1), 50),
    ];
    final all = findings(s, [a], now, perWeek: 1);
    expect([for (final f in all) f.title], ['Fortschritt: Rudern 50 → 60 kg', 'Rekordmonat: 3 Trainings']);
    expect(all.first.evidence, 'Seit 1.10.');
  });

  test('weekly goal: only when tight and still doable one a day, not right after training, not in the first week', () {
    final a = Workout(name: 'A', exercises: [Exercise(name: 'Kniebeuge', weight: 100, sets: 3, reps: 5)]);
    final saturday = DateTime(2026, 11, 7, 12), sunday = DateTime(2026, 11, 8, 12);
    List<Finding> week(List<int> daysAgo, DateTime when, int perWeek) => [
          for (final f in findings([for (final d in daysAgo) at(a, d)], [a], when, perWeek: perWeek))
            if (f.type == FindingType.weekGoal) f,
        ];
    final due = week([6, 8], sunday, 1).single;
    expect((due.title, due.evidence), ('Noch 1 Training diese Woche', '0 von 1 geschafft, heute ist der letzte Tag'));
    expect((due.source.view, due.fix), (StatsView.weeks, null));
    expect(week([6, 8], sunday, 3), isEmpty, reason: 'three on the last day: not doable');
    expect(week([-4, 6, 8], sunday, 2), isEmpty, reason: 'trained today: no second one');
    expect(week([-3, 6, 8], saturday, 2).single.evidence, '1 von 2 geschafft, morgen ist der letzte Tag');
    expect(week([-2], sunday, 2), isEmpty, reason: 'first week of training');
  });

  test('an exercise skipped in every training breaks nothing', () {
    final a = Workout(name: 'A', exercises: [
      Exercise(name: 'Kniebeuge', weight: 100, sets: 2, reps: 5),
      Exercise(name: 'Rudern', weight: 50, sets: 2, reps: 5),
    ]);
    final s = eight(a, (s, i) => s.exercises[1].reps.fillRange(0, 2, null));
    expect(findings(s, [a], now).map((f) => f.title), contains('Rudern: 8× keine Sätze geloggt'));
  });

  testWidgets('card → sheet → fix changes the plan and puts the finding away; undo brings both back', (tester) async {
    final push = Workout(name: 'P', exercises: [
      Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5),
      Exercise(name: 'Dips', weight: 0, sets: 3, reps: 10),
      Exercise(name: 'Langhantelrudern', weight: 70, sets: 3, reps: 5),
    ]);
    await tester.runAsync(() async {
      for (final w in [...store.workouts]) {
        await store.deleteWorkout(w);
      }
      await store.saveWorkout(push);
    });
    // Eight trainings up to yesterday, whatever day the test runs.
    final shift = DateTime.now().difference(now);
    store.sessions
      ..clear()
      ..addAll([for (final s in eight(push)) Session.fromJson({...s.toJson(), 'date': s.date.add(shift).toIso8601String()})]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ListenableBuilder(listenable: Listenable.merge([store, findingsVersion]), builder: (_, _) => TrainingCard())),
    ));
    expect(find.text('Oberer Rücken kommt zu kurz'), findsOneWidget);

    await tester.tap(find.text('Oberer Rücken kommt zu kurz'));
    await tester.pumpAndSettle();
    expect(find.text('BALANCE · LETZTE 28 TAGE'), findsOneWidget);
    expect(find.text('Ein Satz weniger Dips in P gleicht aus, ohne mehr Arbeit.'), findsOneWidget);
    await tester.tap(find.text('1 Satz weniger Dips'));
    await tester.pumpAndSettle();
    Exercise dips() => store.workouts.single.exercises.firstWhere((e) => e.name == 'Dips');
    expect(dips().sets, 2);
    expect(find.text('Oberer Rücken kommt zu kurz'), findsNothing, reason: 'done until the numbers can move');

    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(dips().sets, 3);
    expect(find.text('Oberer Rücken kommt zu kurz'), findsOneWidget);

    // Put off from the sheet.
    await tester.tap(find.text('Oberer Rücken kommt zu kurz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();
    expect(find.text('Oberer Rücken kommt zu kurz'), findsNothing);
    expect(snoozedFindings.keys, contains('balance:pushPullFlat'));
  });

  testWidgets('into the statistics: the balance card outlined with its pair, the weekly goal as a course; folded cards; the exercise names the trainings left out', (tester) async {
    final push = Workout(name: 'P', exercises: [
      Exercise(name: 'Bankdrücken', weight: 80, sets: 3, reps: 5),
      Exercise(name: 'Langhantelrudern', weight: 70, sets: 3, reps: 5),
    ]);
    final shift = DateTime.now().difference(now);
    final s = [
      for (final x in eight(push, (s, i) {
        if (i < 2) s.exercises[1].reps.fillRange(0, 3, null);
      }))
        Session.fromJson({...x.toJson(), 'date': x.date.add(shift).toIso8601String()}),
    ];
    store.sessions
      ..clear()
      ..addAll(s);
    tester.view.physicalSize = const Size(500, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    statsFocus.value = statsAt(StatsView.balance, pair: Pair.pushPullFlat);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatsPage())));
    await tester.pumpAndSettle();
    expect(statsFocus.value, isNull, reason: 'used once');
    final card = tester.widget<Card>(find.ancestor(of: find.text('Balance'), matching: find.byType(Card)).first);
    expect((card.shape as RoundedRectangleBorder).side.width, 2, reason: 'outlined');
    final top = tester.getRect(find.text('Balance')).top;
    expect(top, inInclusiveRange(0, 200), reason: 'scrolled to the top of the screen');
    await tester.pump(const Duration(seconds: 5));
    expect(tester.widget<Card>(find.ancestor(of: find.text('Balance'), matching: find.byType(Card)).first).shape, isNull,
        reason: 'only for a moment');

    final chart = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Balanceverlauf');
    expect(chart, findsOneWidget, reason: 'the focused pair opens with its chart');
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    expect(find.textContaining('Oberer Rücken / Brust 75 %'), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(chart) + const Offset(7, 45));
    await tester.pumpAndSettle();
    expect(find.textContaining('Oberer Rücken / Brust 100 %'), findsOneWidget);

    // The weekly goal opens the course of trainings per week below the tiles.
    statsFocus.value = statsAt(StatsView.weeks);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatsPage())));
    await tester.pumpAndSettle();
    expect(find.text('Trainingstage pro Woche'), findsOneWidget);
    await tester.tap(find.text('Übliche Dauer'));
    await tester.pump();
    expect(find.text('Trainingstage pro Woche'), findsNothing, reason: 'one course at a time');
    expect(find.textContaining('Minuten pro Training'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    // Folded cards: exercises start folded with a summary, a tap on the title opens them and it's kept.
    await tester.scrollUntilVisible(find.text('2 Übungen'), 300);
    await tester.pumpAndSettle();
    expect(find.text('2 Übungen'), findsOneWidget);
    await tester.tap(find.text('Übungen'));
    await tester.pump();
    expect(find.text('2 Übungen'), findsNothing);
    expect(prefs.getBool('stats.open.exercises'), isTrue);
    await prefs.remove('stats.open.exercises');

    final skipped = [s[0].date, s[1].date];
    await tester.pumpWidget(MaterialApp(home: ExerciseStats('Langhantelrudern', marked: skipped)));
    await tester.pump();
    expect(find.textContaining('Keine Sätze geloggt am ${skipped[1].day}.${skipped[1].month}., ${skipped[0].day}.'), findsOneWidget);
  });
  testWidgets('a long exercise name wraps in the strength chart legend on a phone', (tester) async {
    const name = 'Langhantelrudern mit engem Griff und Oberkörperauflage auf der Flachbank';
    store.sessions = [
      Session(
        workoutId: 'pull',
        workoutName: 'Pull',
        date: DateTime.now().subtract(const Duration(days: 1)),
        exercises: [ExerciseLog(name: name, weight: 80, targetReps: 5, reps: [5, 5, 5])],
      ),
    ];
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatsPage())));

    expect(find.textContaining(name, findRichText: true), findsOneWidget);
  });
  testWidgets('muscle volume separates personal calendar-week goals from the average', (tester) async {
    final monday = mondayOf(DateTime.now());
    Session bench(DateTime date, int sets) => Session(
          workoutId: 'push',
          workoutName: 'Push',
          date: date,
          exercises: [ExerciseLog(name: 'Bankdrücken', weight: 80, targetReps: 5, reps: List.filled(sets, 5))],
        );
    store.sessions
      ..clear()
      ..addAll([bench(monday, 3), bench(monday.subtract(const Duration(minutes: 1)), 40)]);
    await prefs.setInt('stats.days', 30);
    addTearDown(() => prefs.remove('stats.days'));
    const goalKey = 'stats.muscleGoal.chest';
    addTearDown(() => prefs.remove(goalKey));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatsPage())));

    final title = find.text('Sätze je Muskel');
    await tester.scrollUntilVisible(title, 250);
    await tester.pumpAndSettle();
    final card = find.ancestor(of: title, matching: find.byType(Card));
    final info = find.descendant(of: card, matching: find.byType(IconButton));
    await tester.tap(info);
    await tester.pumpAndSettle();
    expect(find.text('Warum 10–20 Sätze?'), findsOneWidget);
    expect(find.textContaining('neun Sätzen pro Woche'), findsOneWidget);
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();

    final chest = find.descendant(of: card, matching: find.text('Brust'));
    await tester.scrollUntilVisible(chest, 150);
    await tester.pumpAndSettle();
    await tester.tap(chest);
    await tester.pumpAndSettle();
    expect(find.text('✓ Wochenziel erreicht'), findsNothing);
    await tester.tap(find.text('Persönliches Wochenziel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '1');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(prefs.getInt(goalKey), 1);
    Finder inSheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: find.text(text));
    expect(inSheet('Diese Woche: 3/1 Sätze'), findsOneWidget);
    expect(inSheet('✓ Wochenziel erreicht'), findsOneWidget);
    expect(find.textContaining('im gewählten Zeitraum'), findsOneWidget);

    await tester.tap(find.text('Wochenziel · 1 Satz'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '5');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    // The 30-day average is above 5, but only 3 sets belong to this week.
    expect(inSheet('Diese Woche: 3/5 Sätze'), findsOneWidget);
    expect(inSheet('✓ Wochenziel erreicht'), findsNothing);

    await tester.tap(find.text('Wochenziel · 5 Sätze'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(prefs.getInt(goalKey), isNull);
    expect(find.textContaining('Diese Woche:'), findsNothing);
    expect(find.text('✓ Wochenziel erreicht'), findsNothing);
  });

  testWidgets('a saved muscle goal stays editable after the last workout is deleted', (tester) async {
    store.sessions.clear();
    const goalKey = 'stats.muscleGoal.chest';
    await prefs.setInt(goalKey, 10);
    addTearDown(() => prefs.remove(goalKey));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StatsPage())));

    final progress = find.text('Diese Woche: 0/10 Sätze');
    await tester.scrollUntilVisible(progress, 200);
    await tester.pumpAndSettle();
    await tester.tap(progress);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wochenziel · 10 Sätze'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '8');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(prefs.getInt(goalKey), 8);
    expect(find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Diese Woche: 0/8 Sätze'),
    ), findsOneWidget);
    expect(find.text('✓ Wochenziel erreicht'), findsNothing);
  });

}
