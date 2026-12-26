import 'dart:convert';

import 'package:ferrolog/history_groups.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/settings.dart';
import 'package:ferrolog/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('restore from a file', () {
    late List<String> puts;
    String backup({int version = 1}) => jsonEncode({
          'app': 'ferrolog',
          'version': version,
          'exportedAt': '2026-11-20T10:00:00',
          'instructions': 'ignored',
          'derived': {'about': 'ignored'},
          'workouts': [Workout(id: 'b', name: 'B', exercises: [Exercise(name: 'Kniebeuge', weight: 90)]).toJson()],
          'sessions': [
            // A file from before 0.11: no weightOverride, no planWeights, no planBefore.
            {'id': 'old1', 'workoutId': 'b', 'workoutName': 'B', 'date': '2025-03-02T18:00:00',
             'exercises': [{'name': 'Kniebeuge', 'weight': 80, 'targetReps': 5, 'reps': [5, 5, 5]}]},
            {'id': 'old2', 'workoutId': 'b', 'workoutName': 'B', 'date': '2026-11-19T18:00:00', 'exercises': []},
          ],
        });

    var ready = false;
    Future<void> setUpData(WidgetTester tester) async {
      // prefs, store and sync are late final globals: set once per file, the data reset per test.
      if (!ready) {
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        store = Store(prefs);
        sync = GitHubSync(prefs, MockClient((req) async {
          if (req.method == 'GET' && req.url.path.contains('contents')) return http.Response(jsonEncode({'sha': 'x'}), 200);
          if (req.method == 'PUT') puts.add(req.body);
          return http.Response(jsonEncode({'content': {'sha': 'x2'}, 'installations': [], 'repositories': []}), 200);
        }));
        ready = true;
      }
      puts = [];
      store.onSaved = null; // the reset itself isn't pushed
      await store.saveActive(null);
      await prefs.setString('sync.token', 't0k');
      await prefs.setString('sync.repo', 'me/data');
      await sync.adopt('x');
      await store.importJson({
        'app': 'ferrolog',
        'version': 1,
        'workouts': [Workout(id: 'a', name: 'A', exercises: [Exercise(name: 'Bankdrücken')]).toJson()],
        'sessions': [Session(id: 'mine', workoutId: 'a', workoutName: 'A', date: DateTime(2026, 12, 1), exercises: []).toJson()],
      }, merge: false);
      await historyGroups.load();
      store.onSaved = () => sync.push(store.exportJson());
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SyncSettings())));
      await tester.pumpAndSettle();
    }

    Future<void> restore(WidgetTester tester, String text) async {
      // ignore: avoid_dynamic_calls
      final done = (tester.state(find.byType(SyncSettings)) as dynamic).restoreText(text) as Future<void>;
      await tester.pumpAndSettle();
      if (find.byType(RestoreDialog).evaluate().isNotEmpty) {
        await tester.tap(find.text('Ersetzen'));
        await tester.pumpAndSettle();
      }
      await done;
    }

    testWidgets('11.5 a valid backup: preview, replace, GitHub held until a side is picked', (tester) async {
      await setUpData(tester);
      final state = tester.state(find.byType(SyncSettings)) as dynamic;
      // ignore: avoid_dynamic_calls
      final done = state.restoreText(backup()) as Future<void>;
      await tester.pumpAndSettle();
      expect(find.text('In der Datei: 2 Trainings, 1 Workout'), findsOneWidget);
      expect(find.text('Zeitraum: 02.03.2025 – 19.11.2026'), findsOneWidget);
      expect(find.text('Auf diesem Gerät: 1 Training, letztes am 01.12.2026'), findsOneWidget);
      expect(find.text('Erst Sicherung teilen'), findsOneWidget);
      expect(find.textContaining('keinen Rückgängig-Stand'), findsOneWidget);
      await tester.tap(find.text('Ersetzen'));
      await tester.pumpAndSettle();
      await done;

      expect([for (final s in store.sessions) s.id], ['old2', 'old1'], reason: '11.6: the old file opens');
      expect(store.workouts.single.exercises.single.weight, 90);
      expect(puts, isEmpty, reason: 'no automatic overwrite of GitHub');
      expect(sync.conflict.value, isTrue);
      expect(prefs.getBool('sync.hold'), isTrue);
    });

    testWidgets('11.5 malformed JSON or a future schema change nothing here or on GitHub', (tester) async {
      await setUpData(tester);
      final before = prefs.getString('ferrolog');
      for (final bad in ['{"app": "ferrolog", "version": 1, "work', backup(version: dataVersion + 1), '[]',
          jsonEncode({'app': 'ferrolog', 'version': 1, 'workouts': [{'name': 3}], 'sessions': []})]) {
        await restore(tester, bad);
        expect(find.byType(RestoreDialog), findsNothing);
        // ignore: avoid_dynamic_calls
        expect((tester.state(find.byType(SyncSettings)) as dynamic).error, isNotNull, reason: 'the reason is shown');
        expect(prefs.getString('ferrolog'), before);
        expect([for (final s in store.sessions) s.id], ['mine']);
      }
      expect(puts, isEmpty);
      expect(sync.conflict.value, isFalse);
    });

    testWidgets('a parsed backup with mismatched set lengths cannot replace data', (tester) async {
      await setUpData(tester);
      final before = prefs.getString('ferrolog');
      for (final field in ['weights', 'targets', 'doneAt']) {
        final candidate = jsonDecode(backup()) as Map<String, dynamic>;
        final sessions = candidate['sessions'] as List<dynamic>;
        final first = sessions.first as Map<String, dynamic>;
        final exercises = first['exercises'] as List<dynamic>;
        (exercises.first as Map<String, dynamic>)[field] = [];
        await restore(tester, jsonEncode(candidate));
        expect(find.byType(RestoreDialog), findsNothing, reason: field);
        expect(prefs.getString('ferrolog'), before);
        expect(store.sessions.single.id, 'mine');
      }
      expect(puts, isEmpty);
    });

    testWidgets('not while a training runs', (tester) async {
      await setUpData(tester);
      await store.saveActive(Session.start(store.workouts.first));
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SyncSettings())));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Aus Datei wiederherstellen'), 300);
      expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Aus Datei wiederherstellen')).enabled, isFalse);
      expect(find.text('Nicht während eines laufenden Trainings. Erst beenden oder verwerfen.'), findsOneWidget);
      expect(() => store.restoreBackup(store.stageRestore(backup())), throwsFormatException);
      expect(store.sessions.single.id, 'mine');
    });

    testWidgets('11.6 a failed write is shown and keeps the data that was here', (tester) async {
      await setUpData(tester);
      final p = store.stageRestore(backup());
      await expectLater(
        store.restoreBackup(p, beforeSave: () async => throw Exception('disk full')),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('unverändert'))),
      );
      expect([for (final s in store.sessions) s.id], ['mine']);
      expect(store.workouts.single.id, 'a');
      expect(puts, isEmpty);
    });
  });
}
