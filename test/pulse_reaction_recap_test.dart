import 'package:ferrolog/language.dart';
import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_chart.dart';
import 'package:ferrolog/pulse_reaction_card.dart';
import 'package:ferrolog/recap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pulse_reaction_test.dart' show lift, trace, training, repsTrace;

List<({double at, int number})> displayedMarks(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<PulseChart>()
    .singleWhere((chart) => chart.focused)
    .setEnds;

Future<void> showPulseCard(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(PulseReactionCard),
    160,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = Store(prefs);
  });

  testWidgets(
    'review on a small screen: selection, markers, reaction and recovery in German',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      language.value = const Locale('de');
      addTearDown(() => language.value = null);
      final s = training([
        lift('Kniebeuge', [60, 220, 380]),
        lift('Rudern', [460]),
      ], trace(until: 500, bpm: repsTrace));
      await tester.pumpWidget(MaterialApp(home: RecapPage(s)));
      await showPulseCard(tester);

      expect(find.text('Pulsreaktion pro Satz'), findsOneWidget);
      expect(find.text('3 von 3 Sätzen auswertbar'), findsOneWidget);
      expect(find.text('115 → 145 bpm (+30)'), findsOneWidget);
      expect(find.text('115 → 115 bpm (0)'), findsOneWidget);
      expect(
        find.text('Erholung: 145 → 118 bpm bei ca. 2:10 min Pause'),
        findsOneWidget,
      );
      expect(displayedMarks(tester), [
        (at: 60.0, number: 1),
        (at: 220.0, number: 2),
        (at: 380.0, number: 3),
      ]);

      await tester.ensureVisible(find.byType(DropdownButton<ExerciseLog>));
      await tester.tap(find.byType(DropdownButton<ExerciseLog>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rudern').last);
      await tester.pumpAndSettle();
      expect(find.text('1 von 1 Satz auswertbar'), findsOneWidget);
      expect(displayedMarks(tester), [(at: 460.0, number: 1)]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'English review keeps legacy sets and redraws markers after a logged set is removed',
    (tester) async {
      language.value = const Locale('en');
      addTearDown(() => language.value = null);
      final legacy = training([
        lift('Squat', [null, null]),
      ], const []);
      await tester.pumpWidget(MaterialApp(home: RecapPage(legacy)));
      await tester.pumpAndSettle();
      expect(
        find.byType(PulseReactionCard),
        findsNothing,
        reason: 'no heart rate recorded, so the recap leaves the card out',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ListView(children: [PulseReactionCard(legacy)])),
        ),
      );
      expect(find.text('Heart rate response by set'), findsOneWidget);
      expect(find.text('0 of 2 sets with a measurable change'), findsOneWidget);
      expect(find.text('No set timestamps available.'), findsOneWidget);
      expect(find.text('No heart rate recorded.'), findsOneWidget);

      final original = training([
        lift('Squat', [60, 220, 380]),
      ], trace(until: 500, bpm: repsTrace));
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit'),
          home: Scaffold(
            body: ListView(children: [PulseReactionCard(original)]),
          ),
        ),
      );
      expect(displayedMarks(tester).map((m) => m.number), [1, 2, 3]);

      final edited = original.copy();
      edited.exercises.first.reps[1] =
          null; // A stale stamp in an older export cannot show a marker.
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit'),
          home: Scaffold(body: ListView(children: [PulseReactionCard(edited)])),
        ),
      );
      expect(displayedMarks(tester).map((m) => m.number), [1, 3]);
      expect(find.text('2 of 2 sets with a measurable change'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a single heart rate sample still shows the set markers', (
    tester,
  ) async {
    language.value = const Locale('en');
    addTearDown(() => language.value = null);
    final s = training(
      [
        lift('Squat', [60, 220, 380]),
      ],
      const [(10, 110)],
    );
    await tester.pumpWidget(MaterialApp(home: RecapPage(s)));
    await showPulseCard(tester);
    expect(displayedMarks(tester).map((m) => m.number), [1, 2, 3]);
    expect(find.text('0 of 3 sets with a measurable change'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
