import 'package:ferrolog/model.dart';
import 'package:ferrolog/pulse_chart.dart';
import 'package:ferrolog/pulse_quality.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<(int, int)> every5(List<int> bpm) => [for (final (i, b) in bpm.indexed) (i * 5, b)];

  test('a sudden fall is implausible until the heart rate is back up', () {
    final pulse = every5([157, 158, 153, 156, 84, 78, 82, 84, 150, 148]);
    expect(unsurePulseRanges(pulse), [(20, 35)]);
    expect(surePulse(pulse).map((p) => p.$2), [157, 158, 153, 156, 150, 148]);
    expect(pulseSummary(pulse)!.avg, 154);
  });

  test('a gap in between does not make the low values right', () {
    final pulse = [...every5([148, 151, 148, 143, 75, 73]), (45, 72), (50, 75), (55, 94), (60, 102)];
    expect(unsurePulseRanges(pulse), [(20, 55)]);
  });

  test('recovery, a fall across a gap and a single spike stay', () {
    expect(unsurePulseRanges(every5([160, 158, 150, 135, 120, 108, 98, 92])), isEmpty);
    expect(unsurePulseRanges([...every5([160, 158, 159, 157]), (75, 95), (80, 92)]), isEmpty);
    expect(unsurePulseRanges(every5([90, 92, 91, 150, 93, 92])), isEmpty);
    expect(unsurePulse(const []), isEmpty);
  });

  test('a training keeps which sensors its heart rate came from', () {
    final start = DateTime(2026, 12, 28, 15);
    final s = Session(workoutId: 'w', workoutName: 'A', date: start, exercises: []);
    s.recordPulseSensor('Helio', 'C0:11:22:33:A1:B2', start.add(const Duration(seconds: 1)));
    s.recordPulseSensor('Helio', 'C0:11:22:33:A1:B2', start.add(const Duration(seconds: 6)));
    s.recordPulseSensor('', 'C0:11:22:33:C3:D4', start.add(const Duration(seconds: 90)));
    expect(s.pulseSensors, [(at: 1, name: 'Helio', id: 'A1:B2'), (at: 90, name: '', id: 'C3:D4')]);
    expect(s.copy().pulseSensors, s.pulseSensors);
  });
}
