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

  test('chart window: the set end at 10 % from the left, the rest end (or now, once past it) at 10 % from the right', () {
    const rest = (setStart: 75, setEnd: 100, planEnd: 220);
    expect(pulseWindow(120, rest), (-15, 135));
    expect(pulseWindow(220, rest), (-15, 135));
    expect(pulseWindow(250, rest), (-19, 169), reason: 'grows with the overrun');
    expect(pulseWindow(500, null), (320, 505));
  });

  test('chart window during cardio: start at 10 %, goal (or now) at 90 %', () {
    expect(pulseWindow(160, null, (start: 100, goal: 300)), (-38, 338));
    expect(pulseWindow(500, null, (start: 100, goal: 300)), (-50, 450));
    expect(pulseWindow(160, null, (start: 100, goal: null)), (-8, 68));
    expect(pulseWindow(105, null, (start: 100, goal: null)), (-4, 34));
  });

  test('chart scale: fits the curve, at least 30 beats, lets go of old peaks slowly', () {
    expect(pulseScale([(0, 80), (10, 84)], 0), (67.0, 97.0), reason: 'at least 30 beats tall');
    expect(pulseScale([(0, 80), (10, 140)], 0), (75.0, 145.0));
    // A peak 60 s out of view pulls 10 beats less, after 6 min it's gone.
    expect(pulseScale([(0, 140), (100, 80), (110, 84)], 60).$2, 135.0);
    expect(pulseScale([(0, 140), (400, 80), (410, 84)], 360).$2, 97.0);
    expect(pulseScale([], 0), (60.0, 120.0));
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
