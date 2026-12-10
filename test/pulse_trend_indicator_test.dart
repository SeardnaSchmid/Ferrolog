import 'package:ferrolog/language.dart';
import 'package:ferrolog/pulse_live.dart';
import 'package:ferrolog/stats_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => language.value = const Locale('en'));
  tearDown(() => language.value = null);

  Future<ColorScheme> showPanel(
    WidgetTester tester,
    List<int> readings, {
    bool lost = false,
    Brightness brightness = Brightness.dark,
  }) async {
    final colors = ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: brightness,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: colors),
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: PulsePanel(
              statusIcon: const Icon(Icons.timer),
              word: 'REST',
              sub: 'of 1:30',
              info: '9/24 sets',
              color: colors.primary,
              time: '0:40',
              idle: '',
              buttons: const [Icon(Icons.pause), Icon(Icons.replay)],
              samples: [for (final (i, bpm) in readings.indexed) (5 * i, bpm)],
              now: lost ? 50 : 5 * (readings.length - 1),
              bpm: lost ? null : readings.last,
              bpmLabel: (value) => '$value bpm',
              rest: (setStart: 0, setEnd: 10, planEnd: 100),
            ),
          ),
        ),
      ),
    );
    return colors;
  }

  for (final brightness in Brightness.values) {
    testWidgets('pulse direction and color in $brightness mode', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);
      for (final (step, icon, description) in [
        (0, Icons.arrow_forward, tr.pulseSteadyFor('0:30')),
        (5, Icons.arrow_upward, tr.pulseRising(30)),
        (-5, Icons.arrow_downward, tr.pulseFalling(30)),
      ]) {
        final colors = await showPanel(
          tester,
          List.generate(7, (i) => 130 + step * i),
          brightness: brightness,
        );
        final expectedColor = switch (step) {
          < 0 => colors.personalGoal,
          > 0 => colors.pulseColor,
          _ => colors.onPulseWork,
        };
        expect(tester.widget<Icon>(find.byIcon(icon)).color, expectedColor);
        expect(find.text(description), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(description))),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is LivePulseChart,
          ),
          findsOneWidget,
        );
      }
    });
  }

  testWidgets('no arrow without a trend, and signal loss remains visible', (
    tester,
  ) async {
    final arrows = find.byWidgetPredicate(
      (widget) =>
          widget is Icon &&
          [
            Icons.arrow_forward,
            Icons.arrow_upward,
            Icons.arrow_downward,
          ].contains(widget.icon),
    );
    await showPanel(tester, [145, 137]);
    expect(arrows, findsNothing);
    await showPanel(tester, [145, 137], lost: true);
    expect(arrows, findsNothing);
    expect(find.text(tr.pulseLost(45)), findsOneWidget);
  });
}
