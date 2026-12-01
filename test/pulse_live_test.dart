import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_live.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<(int, int)> every5(List<int> bpm) => [for (final (i, b) in bpm.indexed) (i * 5, b)];

  test('pulse trend: plateau from 30 s, else the change over 30 s', () {
    expect(pulseTrend(every5([150, 140, 130, 128, 129, 127, 128, 130, 129])), (steady: 30, change: 0));
    // A real resting pulse: jitter of 7 beats is still one plateau.
    expect(pulseTrend(every5([81, 81, 85, 86, 88, 84, 83, 82, 84, 86, 88])), (steady: 50, change: 0));
    expect(pulseTrend(every5([93, 83, 84, 85, 86, 88, 89])), (steady: null, change: 0), reason: 'jitter is no trend');
    expect(pulseTrend(every5([160, 155, 150, 145, 140, 135, 130])), (steady: null, change: -30));
    expect(pulseTrend(every5([100, 105, 110, 115, 120, 125, 130])), (steady: null, change: 30));
    expect(pulseTrend(every5([150, 140])), isNull, reason: 'not 30 s yet');
    expect(pulseTrend([(0, 128), (5, 128), (60, 128), (65, 128)]), isNull, reason: 'a gap breaks the plateau');
  });

  test('chart window: to 30 s past the planned rest, then growing in steps of 30 s', () {
    const rest = (setStart: 75, setEnd: 100, planEnd: 220);
    expect([for (final elapsed in [20, 140, 145, 146, 165]) pulseWindow(100 + elapsed, rest).$2], [150, 150, 150, 180, 180]);
    expect(pulseWindow(120, rest).$1, -30);
    expect(pulseWindow(120, (setStart: 40, setEnd: 100, planEnd: 220)).$1, -65, reason: 'a long set fits');
    expect(pulseWindow(500, null), (320, 505));
  });

  test('the planned rest end holds still between seconds and moves on while paused', () {
    final start = DateTime(2026, 1, 1, 10);
    final s = Session(id: 's', workoutId: 'w', workoutName: 'A', date: start, exercises: [])
      ..restStartedAt = start.add(const Duration(milliseconds: 60700))
      ..restSeconds = 90;
    expect({for (var ms = 61000; ms < 64000; ms += 100) s.restEndsAt(start.add(Duration(milliseconds: ms)))}, {150});

    s.restPausedAt = s.restStartedAt!.add(const Duration(seconds: 30));
    expect(s.restEndsAt(start.add(const Duration(seconds: 100))), 160);
    expect(s.restEndsAt(start.add(const Duration(seconds: 110))), 170);
  });
}
