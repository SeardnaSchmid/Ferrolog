import 'dart:math';

import 'package:flutter/material.dart';

import 'language.dart';
import 'edit.dart' show clock;
import 'pulse_chart.dart' show pulseGap;
import 'stats_colors.dart';

/// The running rest on the live chart, all in seconds since the training started: the set before it
/// (when it began and ended) and when the planned rest ends.
typedef PulseRestWindow = ({int setStart, int setEnd, int planEnd});

/// Steady: highest and lowest heart rate at most [_steadyBeats] apart (a resting pulse jitters by
/// 7 beats). Less change than [_trendBeats] in 30 s is that jitter too, not a trend.
const _steadyBeats = 8, _steadySeconds = 30, _trendBeats = 8;

/// What the heart rate is doing at the last sample: [steady] seconds within a few beats (a plateau,
/// from 30 s on), else the change over the last 30 s. Null without enough unbroken samples.
({int? steady, int change})? pulseTrend(List<(int, int)> samples) {
  if (samples.length < 2) return null;
  final (end, now) = samples.last;
  var i = samples.length - 1;
  var lo = now, hi = now;
  while (i > 0 && samples[i].$1 - samples[i - 1].$1 <= pulseGap) {
    final bpm = samples[i - 1].$2;
    if (max(hi, bpm) - min(lo, bpm) > _steadyBeats) break;
    (lo, hi) = (min(lo, bpm), max(hi, bpm));
    i--;
  }
  final steady = end - samples[i].$1;
  if (steady >= _steadySeconds) return (steady: steady, change: 0);
  for (var j = samples.length - 2; j >= 0; j--) {
    if (samples[j + 1].$1 - samples[j].$1 > pulseGap) return null;
    if (end - samples[j].$1 >= 30) {
      final change = now - samples[j].$2;
      return (steady: null, change: change.abs() >= _trendBeats ? change : 0);
    }
  }
  return null;
}

/// The seconds the chart spans, relative to the set's end during a rest: from 30 s before (earlier
/// for a longer set) to 30 s after the planned rest, growing in steps of 30 s once the rest runs over.
/// Without a rest the last three minutes.
(int, int) pulseWindow(int now, PulseRestWindow? rest) {
  if (rest == null) return (now - 180, now + 5);
  final plan = rest.planEnd - rest.setEnd;
  final over = max(0, now - rest.setEnd + 5 - (plan + 30));
  return (min(-30, rest.setStart - rest.setEnd - 5), plan + 30 + (over + 29) ~/ 30 * 30);
}

/// The live strip with a heart rate sensor: status, the timer with the heart rate and its trend, and
/// the curve. Always [height] tall, so the list below doesn't move while training.
class PulsePanel extends StatelessWidget {
  static const height = 196.0;

  final Widget statusIcon;
  final String word, sub, info;
  final String? recoveryHint;
  final Color color;

  /// The big timer; null between rests, then [idle] takes its place.
  final String? time;
  final String idle;
  final List<Widget> buttons;

  /// Heart rate so far, [seconds since the training started, bpm].
  final List<(int, int)> samples;
  final int now;

  /// The heart rate now, null while the sensor has no signal; [bpmLabel] formats it with its unit.
  final int? bpm;
  final String Function(int) bpmLabel;
  final PulseRestWindow? rest;

  /// Shown below the chart in place of the time axis (a timed set's progress).
  final Widget? footer;

  const PulsePanel({
    super.key,
    required this.statusIcon,
    required this.word,
    required this.sub,
    required this.info,
    this.recoveryHint,
    required this.color,
    required this.time,
    required this.idle,
    required this.buttons,
    required this.samples,
    required this.now,
    required this.bpm,
    required this.bpmLabel,
    required this.rest,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final points = [
      ...samples,
      if (bpm case final b? when samples.isEmpty || now > samples.last.$1) (now, b),
    ];
    final lost = bpm == null;
    final shown = bpm ?? points.lastOrNull?.$2;
    final trend = lost ? null : pulseTrend(points);
    final trendText = lost
        ? (points.isEmpty ? tr.pulseNoSignal : tr.pulseLost(max(0, now - points.last.$1)))
        : switch (trend) {
            null => '',
            (steady: final s?, change: _) => tr.pulseSteadyFor(clock(s)),
            (steady: _, change: 0) => tr.pulseSteady,
            (steady: _, change: final d) => d < 0 ? tr.pulseFalling(-d) : tr.pulseRising(d),
          };
    final trendArrow = switch (trend?.change) {
      null => null,
      < 0 => (Icons.arrow_downward, c.personalGoal),
      > 0 => (Icons.arrow_upward, c.pulseColor),
      _ => (Icons.arrow_forward, c.onPulseWork),
    };
    final label = shown == null ? '–' : bpmLabel(shown);
    final number = shown == null ? '–' : '$shown';

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        height: height,
        color: Color.alphaBlend(c.primaryContainer.withValues(alpha: .45), c.surface),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 18,
            child: Row(children: [
              statusIcon,
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: word,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .6, color: color),
                    children: [TextSpan(text: ' $sub', style: muted.copyWith(fontWeight: FontWeight.w400, letterSpacing: 0))],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(info, style: muted),
            ]),
          ),
          if (recoveryHint case final hint?)
            Text(hint, style: muted.copyWith(color: c.pulseColor, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SizedBox(
            height: 52,
            child: Row(children: [
              if (time case final t?) ...[
                Text(t,
                    style: TextStyle(
                        fontSize: 42,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: color,
                        fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(children: [
                      Icon(Icons.favorite, size: 14, color: lost ? c.outlineVariant : c.pulseColor),
                      const SizedBox(width: 4),
                      Text.rich(TextSpan(
                        text: number,
                        style: TextStyle(
                            fontSize: 28,
                            height: 1,
                            fontWeight: FontWeight.w500,
                            color: lost ? c.outline : c.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()]),
                        children: [
                          if (label.startsWith(number))
                            TextSpan(text: label.substring(number.length), style: muted),
                        ],
                      )),
                      if (trendArrow case final (icon, color)?) ...[
                        const SizedBox(width: 6),
                        Icon(icon, size: 18, color: color),
                      ],
                    ]),
                  ),
                  if (lost) ...[
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(trendText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.onSurface)),
                    ),
                  ],
                ]),
              ),
              if (time == null) Text(idle, style: muted),
              for (final button in buttons) ...[const SizedBox(width: 8), button],
            ]),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: Semantics(
                  label: [if (shown != null) label, if (trendText.isNotEmpty) trendText].join(', '),
                  child: CustomPaint(
                    painter: LivePulseChart(
                      points,
                      now: now,
                      rest: rest,
                      lost: lost,
                      colors: c,
                      plateau: trend?.steady,
                      setLabel: tr.pulseChartSet,
                      setEndLabel: tr.pulseChartSetEnd,
                      restEndLabel: tr.pulseChartRestEnd,
                      plateauLabel: tr.pulsePlateau,
                    ),
                  ),
                ),
              ),
              if (footer case final f?) Positioned(left: 0, right: 0, bottom: 2, child: f),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The live curve. During a rest: the set as an amber band, the rest so far in blue up to the planned
/// end, hatched amber past it; the set's end and the planned end as lines; the peak since the set and
/// a bracket over a plateau.
class LivePulseChart extends CustomPainter {
  final List<(int, int)> points;
  final int now;
  final PulseRestWindow? rest;
  final bool lost;
  final ColorScheme colors;
  final int? plateau;
  final String setLabel, setEndLabel, restEndLabel;
  final String Function(String) plateauLabel;

  LivePulseChart(
    this.points, {
    required this.now,
    required this.rest,
    required this.lost,
    required this.colors,
    required this.plateau,
    required this.setLabel,
    required this.setEndLabel,
    required this.restEndLabel,
    required this.plateauLabel,
  });

  static const _axis = 16.0;

  TextPainter _text(String s, Color color, {double size = 9.5, FontWeight? weight}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: weight)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    final w = size.width, h = size.height - _axis;
    final r = rest;
    final zero = r?.setEnd ?? 0;
    final (from, to) = pulseWindow(now, r);
    double x(num t) => ((t - from) / (to - from) * w).clamp(0.0, w);
    final visible = [
      for (final (t, bpm) in points)
        if (t - zero >= from - pulseGap) (t - zero, bpm),
    ];
    // At least 100 to 170, so a few beats don't look like a cliff.
    var lo = 100, hi = 170;
    for (final (_, bpm) in visible) {
      lo = min(lo, (bpm - 5) ~/ 10 * 10);
      hi = max(hi, (bpm + 14) ~/ 10 * 10);
    }
    double y(num bpm) => h - (bpm - lo) / (hi - lo) * h;

    final card = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(card);
    canvas.drawRRect(card, Paint()..color = c.surfaceContainerLowest);
    void band(num a, num b, Color color) => canvas.drawRect(Rect.fromLTRB(x(a), 0, x(b), h), Paint()..color = color);

    final elapsed = now - zero, plan = r == null ? 0 : r.planEnd - zero;
    if (r != null) {
      band(r.setStart - zero, 0, c.pulseWork);
      _text(setLabel, c.onPulseWork, weight: FontWeight.w700).paint(canvas, Offset(x(r.setStart - zero) + 2, 3));
      band(0, min(elapsed, plan), c.primaryContainer.withValues(alpha: .55));
      if (elapsed > plan) {
        final area = Rect.fromLTRB(x(plan), 0, x(elapsed), h);
        canvas.save();
        canvas.clipRect(area);
        canvas.drawRect(area, Paint()..color = c.pulseWork.withValues(alpha: .35));
        final stripe = Paint()
          ..color = c.pulseHatch
          ..strokeWidth = 2;
        for (var xx = area.left - h; xx < area.right; xx += 7) {
          canvas.drawLine(Offset(xx, 0), Offset(xx + h, h), stripe);
        }
        canvas.restore();
      }
    }

    for (var bpm = (lo ~/ 20 + 1) * 20; bpm < hi; bpm += 20) {
      canvas.drawLine(Offset(0, y(bpm)), Offset(w, y(bpm)), Paint()..color = c.onSurface.withValues(alpha: .08));
      final tp = _text('$bpm', c.onSurfaceVariant);
      if (y(bpm) >= tp.height) tp.paint(canvas, Offset(w - tp.width - 4, y(bpm) - tp.height));
    }

    // The curve with a light fill, broken where the sensor had no signal.
    final line = Path(), fill = Path();
    for (var i = 0; i < visible.length; i++) {
      final (t, bpm) = visible[i];
      final px = (t - from) / (to - from) * w; // unclamped: the clip cuts the part before the window
      if (i == 0 || t - visible[i - 1].$1 > pulseGap) {
        line.moveTo(px, y(bpm));
        fill
          ..moveTo(px, h)
          ..lineTo(px, y(bpm));
      } else {
        line.lineTo(px, y(bpm));
        fill.lineTo(px, y(bpm));
      }
      if (i == visible.length - 1 || visible[i + 1].$1 - t > pulseGap) {
        fill
          ..lineTo(px, h)
          ..close();
      }
    }
    canvas.drawPath(fill, Paint()..color = c.pulseColor.withValues(alpha: .1));
    canvas.drawPath(
      line,
      Paint()
        ..color = c.pulseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    if (r != null) {
      canvas.drawLine(Offset(x(0), 0), Offset(x(0), h), Paint()..color = c.onSurfaceVariant..strokeWidth = 1.5);
      final dash = Paint()..color = c.primary..strokeWidth = 1.5;
      for (var yy = 0.0; yy < h; yy += 6) {
        canvas.drawLine(Offset(x(plan), yy), Offset(x(plan), min(yy + 3.5, h)), dash);
      }
      void chip(String s, double left, Color background, Color color) {
        final tp = _text(s, color, weight: FontWeight.w500);
        final box = Rect.fromLTWH(left, h - tp.height - 5, tp.width + 8, tp.height + 2);
        canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(5)), Paint()..color = background);
        tp.paint(canvas, Offset(box.left + 4, box.top + 1));
      }

      chip(setEndLabel, x(0) + 4, c.surfaceContainerHighest, c.onSurface);
      chip(restEndLabel, x(plan) - _text(restEndLabel, c.onSurface, weight: FontWeight.w500).width - 12,
          c.primaryContainer, c.onPrimaryContainer);
    }

    if (visible.isNotEmpty) {
      final (end, last) = visible.last;
      if (r != null) {
        if (plateau case final s?) {
          final left = x(max(0, end - s)), right = x(end), top = max(13.0, y(visible.where((p) => p.$1 >= end - s).map((p) => p.$2).reduce(max) + 7));
          if (right - left > 8) {
            canvas.drawPath(
              Path()
                ..moveTo(left, top + 5)
                ..lineTo(left, top)
                ..lineTo(right, top)
                ..lineTo(right, top + 5),
              Paint()
                ..color = c.onSurface
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5,
            );
            final tp = _text(plateauLabel(clock(s)), c.onSurface, weight: FontWeight.w700);
            tp.paint(canvas, Offset(min(left, w - tp.width - 2), top - tp.height));
          }
        }
        // The peak since the set, once the curve has moved on from it.
        final since = visible.where((p) => p.$1 >= 0);
        if (since.isNotEmpty) {
          final peak = since.reduce((a, b) => b.$2 > a.$2 ? b : a);
          if (end - peak.$1 >= 6 && peak.$2 > last) {
            final p = Offset(x(peak.$1), y(peak.$2));
            canvas.drawCircle(p, 4, Paint()..color = c.pulseColor);
            final tp = _text('${peak.$2}', c.pulseColor, size: 11, weight: FontWeight.w700);
            tp.paint(canvas, Offset(p.dx + 7, max(0, p.dy - tp.height / 2)));
          }
        }
      }
    }
    canvas.restore();

    // The newest value; hollow and grey once the signal is gone.
    if (visible.isNotEmpty) {
      final p = Offset(x(visible.last.$1), y(visible.last.$2));
      canvas.drawCircle(p, 6, Paint()..color = lost ? c.outline : c.surfaceContainerLowest);
      canvas.drawCircle(p, 3.5, Paint()..color = lost ? c.surfaceContainerLowest : c.pulseColor);
    }

    // Time since the set, every 30 s (further apart once the rest ran long).
    if (r != null) {
      final step = max(1, (to / 180).ceil()) * 30;
      for (var t = 0; t <= from + (to - from) * .95; t += step) {
        final tp = _text(clock(t), c.onSurfaceVariant, size: 10);
        tp.paint(canvas, Offset((x(t) - tp.width / 2).clamp(0.0, w - tp.width), h + 3));
      }
    }
  }

  @override
  bool shouldRepaint(LivePulseChart old) => true; // repainted once a second at most
}
