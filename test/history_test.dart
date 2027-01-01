import 'package:ferrolog/history_groups.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('calendar counts the month and filters by tapped day', (tester) async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    final now = DateTime.now();
    final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Bankdrücken')]);
    // Two trainings this month on different days: the 1st and today, or the 2nd when today is the 1st.
    for (final d in [DateTime(now.year, now.month, 1, 9), now.day == 1 ? DateTime(now.year, now.month, 2, 9) : now]) {
      await store.finishSession(Session(workoutId: w.id, workoutName: 'Push A', date: d, exercises: [
        ExerciseLog(name: 'Bankdrücken', weight: 60, targetReps: 5, reps: [5, 5, 5]),
      ]));
    }
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HistoryList())));

    expect(find.text('Push A'), findsNWidgets(2));
    expect(find.textContaining('2 Trainings an 2 Tagen im'), findsOneWidget);

    await tester.tap(find.text('1').first);
    await tester.pump();
    expect(find.text('Push A'), findsOneWidget);
  });

  // Only a time zone with daylight saving can fail here; the checks on GitHub run in Europe/Berlin for it.
  test('the day after is yesterday all year, also when the clocks change', () {
    for (var i = 0; i < 366; i++) {
      final day = DateTime(2027, 1, 1 + i, 18);
      expect(ago(day, DateTime(2027, 1, 1 + i, 23)), 'heute', reason: '$day');
      expect(ago(day, DateTime(2027, 1, 2 + i, 9)), 'gestern', reason: '$day');
      expect(ago(day, DateTime(2027, 1, 8 + i, 9)), 'vor 7 Tagen', reason: '$day');
    }
  });

  group('11D combine in history', () {
    final today = DateTime.now();
    DateTime at(int h, int m) => DateTime(today.year, today.month, today.day, h, m);
    Session part(Workout w, DateTime from, DateTime to) => Session(
          workoutId: w.id,
          workoutName: w.name,
          date: from,
          finishedAt: to,
          exercises: [ExerciseLog(name: 'Kniebeuge', weight: 100, targetReps: 5, reps: [5, 5])],
        );

    test('groups hold while same day and workout; deleting or moving one dissolves a pair', () {
      final w = Workout(name: 'A', exercises: []);
      final a = part(w, at(9, 0), at(9, 40)), b = part(w, at(10, 5), at(10, 30));
      final refs = [[a.id, b.id]];
      expect(liveGroups(refs, [a, b]).$1.single, [a, b]);
      expect(liveGroups(refs, [a]).$2, isEmpty, reason: 'one deleted');
      b.date = b.date.add(const Duration(days: 1));
      expect(liveGroups(refs, [a, b]).$2, isEmpty, reason: 'one moved to another day');
    });

    test('durations sum unless the parts overlap; totals per exercise', () {
      final w = Workout(name: 'A', exercises: []);
      final a = part(w, at(9, 0), at(9, 40)), b = part(w, at(10, 5), at(10, 30));
      expect(groupDuration([a, b]), const Duration(minutes: 65));
      expect(groupDuration([a, part(w, at(9, 30), at(10, 0))]), isNull);
      expect(groupTotals([a, b]).single, (name: 'Kniebeuge', sets: 4, volume: 2000.0, cardio: false));
      expect(combinable([a, b, part(Workout(name: 'B', exercises: []), at(11, 0), at(11, 30))], []).single, [a, b]);
    });

    testWidgets('History: two parts, combine after a preview, ungroup; nothing in the export', (tester) async {
      // store is opened once per file (late final): start from an empty history.
      for (final s in [...store.sessions]) {
        await store.deleteSession(s);
      }
      await historyGroups.load();
      final w = Workout(name: 'Push A', exercises: [Exercise(name: 'Kniebeuge')]);
      await store.saveWorkout(w);
      final a = part(w, at(0, 10), at(0, 40)), b = part(w, at(0, 50), at(1, 20));
      await store.finishSession(a);
      await store.finishSession(b);
      a.finishedAt = at(0, 40); // finishing stamps now
      b.finishedAt = at(1, 20);
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: HistoryList()),
      ));
      expect(find.textContaining('2 Trainings an 1 Tag im'), findsOneWidget);

      await tester.tap(find.text('Im Verlauf zusammenfassen'));
      await tester.pumpAndSettle();
      expect(find.text('„Push A“ zusammenfassen?'), findsOneWidget);
      expect(find.textContaining(RegExp(r'0?0:10–0?0:40 · 1 Übung')), findsOneWidget);
      expect(find.text('1:00 h'), findsOneWidget, reason: 'no overlap: 30 + 30 min');
      expect(find.textContaining('Kniebeuge · 4 Sätze'), findsOneWidget);
      await tester.tap(find.text('Zusammenfassen'));
      await tester.pumpAndSettle();
      expect(find.text('Push A · 2 Teile zusammengefasst'), findsOneWidget);
      expect(find.text('Push A'), findsNWidgets(2), reason: 'both still there, ids and all');
      expect(store.sessions, hasLength(2));
      expect(store.exportJson(), isNot(contains(HistoryGroups.key)));
      expect((await SharedPreferences.getInstance()).getString(HistoryGroups.key), contains(a.id));

      // Deleting one part dissolves the pair, right in the list.
      await store.deleteSession(b);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: HistoryList())));
      await tester.pumpAndSettle();
      expect(find.textContaining('zusammengefasst'), findsNothing);
      expect((await SharedPreferences.getInstance()).getString(HistoryGroups.key), isNull);
      await store.finishSession(b);
      await historyGroups.combine([a, b]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Trennen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('zusammengefasst'), findsNothing);
      expect(find.text('Im Verlauf zusammenfassen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
