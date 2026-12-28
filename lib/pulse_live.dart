import 'dart:math';

import 'package:flutter/material.dart';

import 'language.dart';
import 'edit.dart' show clock;
import 'pulse_chart.dart' show pulseGap;
import 'pulse_quality.dart';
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

/// A running cardio exercise on the live chart, in seconds since the training started: when it began
/// and its time goal (null with a distance goal only).
typedef PulseCardioWindow = ({int start, int? goal});

/// The seconds the chart spans, relative to the set's end during a rest (or the cardio's start):
/// that point sits at 10 % from the left, the planned end (or the cardio's goal) at 10 % from the
/// right. Once the time runs past it, the now takes that place, so a tenth on the right always stays
/// free. Without a time goal the cardio counts as 30 s at least. Without either the last three minutes.
(int, int) pulseWindow(int now, PulseRestWindow? rest, [PulseCardioWindow? cardio]) {
  (int, int) around(int end) => (-(end + 4) ~/ 8, end + (end + 4) ~/ 8);
  if (cardio != null) return around(max(cardio.goal ?? 30, now - cardio.start));
  if (rest == null) return (now - 180, now + 5);
  return around(max(rest.planEnd - rest.setEnd, now - rest.setEnd));
}

/// How long the training runs at [seconds] since its start: "54 Min.", from an hour "1:05 Std.".
String trainingTime(int seconds) {
  final m = seconds ~/ 60;
  return m < 60 ? tr.elapsedMinutes(m) : tr.elapsedHours('${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}');
}

/// How fast the scale lets go of a value that has left the chart: beats per second.
const _scaleDrag = 10 / 60;

/// The heart rate range the chart shows, fitted to the curve with 5 beats of air and at least 30
/// beats tall. Values before [from] (the window's start) still count, but less the longer they've
/// been out of view ([_scaleDrag]), so the scale follows a falling or rising pulse slowly instead of
/// jumping when a peak scrolls off. [points]: (seconds, bpm), same clock as [from].
(double, double) pulseScale(List<(int, int)> points, int from) {
  var lo = double.infinity, hi = double.negativeInfinity;
  for (final (t, bpm) in points) {
    final drag = t >= from ? 0.0 : (from - t) * _scaleDrag;
    if (drag >= 60) continue;
    hi = max(hi, bpm + 5 - drag);
    lo = min(lo, bpm - 5 + drag);
  }
  if (hi == double.negativeInfinity) return (60, 120);
  if (hi - lo < 30) {
    final mid = (hi + lo) / 2;
    (lo, hi) = (mid - 15, mid + 15);
  }
  return (max(0, lo), hi);
}

/// The live strip with a heart rate sensor: the timer (a rest, a timed set or cardio) with the heart
/// rate and its trend, and the curve under it. Always [height] tall, so the list below doesn't move
/// while training. The training's progress sits in the app bar.
class PulsePanel extends StatelessWidget {
  static const height = 172.0;

  /// The big timer, null between rests (then how long the training runs takes its place). [detail]
  /// beside it only where the chart doesn't show it (a timed set's goal), [icon] e.g. paused.
  final String? time;
  final String detail;
  final IconData? icon;
  final Color color;

  /// Tap on the timer, e.g. the rest's menu (pause, restart).
  final VoidCallback? onTimeTap;
  final List<Widget> buttons;

  /// Under the heart rate: e.g. waiting for the pulse to come down.
  final String? hint;

  /// The connected sensor's name, under the heart rate while there's nothing more important to say.
  final String? sensor;

  /// Heart rate so far, [seconds since the training started, bpm].
  final List<(int, int)> samples;
  final int now;

  /// The heart rate now, null while the sensor has no signal; [bpmLabel] formats it with its unit.
  final int? bpm;
  final String Function(int) bpmLabel;
  final PulseRestWindow? rest;
  final PulseCardioWindow? cardio;

  /// Shown below the chart in place of the time axis (a timed set's progress).
  final Widget? footer;

  const PulsePanel({
    super.key,
    required this.time,
    required this.detail,
    this.icon,
    required this.color,
    this.onTimeTap,
    required this.buttons,
    this.hint,
    this.sensor,
    required this.samples,
    required this.now,
    required this.bpm,
    required this.bpmLabel,
    required this.rest,
    this.cardio,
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
    final unsure = !lost && samples.isNotEmpty && unsurePulse(samples).last;
    final notice = lost ? trendText : unsure ? tr.pulseUnsure : hint;
    final below = notice ?? sensor;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        height: height,
        color: Color.alphaBlend(c.primaryContainer.withValues(alpha: .45), c.surface),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Left what to do (the timer; between rests how long the training runs), right how the body
          // is doing (the heart rate).
          SizedBox(
            height: 46,
            child: Row(children: [
              if (time case final t?)
                // Narrow screens and large text: the detail gives way first, never the heart rate or a button.
                Flexible(
                  flex: 3,
                  child: InkWell(
                    key: const Key('restTimer'),
                    onTap: onTimeTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          flex: 3,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(t,
                                style: TextStyle(
                                    fontSize: 38,
                                    height: 1,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                    fontFeatures: const [FontFeature.tabularFigures()])),
                          ),
                        ),
                        if (icon case final i?) ...[const SizedBox(width: 6), Icon(i, size: 18, color: color)],
                        if (detail.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Flexible(flex: 2, child: Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
                        ],
                      ]),
                    ),
                  ),
                )
              else
                Text(trainingTime(now),
                    style: TextStyle(
                        fontSize: 28,
                        height: 1,
                        fontWeight: FontWeight.w500,
                        color: c.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(children: [
                      Icon(Icons.favorite, size: 15, color: lost ? c.outlineVariant : c.pulseColor),
                      const SizedBox(width: 4),
                      Text.rich(TextSpan(
                        text: number,
                        style: TextStyle(
                            fontSize: 26,
                            height: 1,
                            fontWeight: FontWeight.w500,
                            color: lost ? c.outline : c.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()]),
                        children: [
                          if (label.startsWith(number))
                            TextSpan(text: label.substring(number.length), style: muted),
                        ],
                      )),
                      if (trendArrow != null) ...[
                        const SizedBox(width: 4),
                        Icon(trendArrow.$1, size: 17, color: trendArrow.$2),
                      ],
                    ]),
                  ),
                  if (below case final b? when b.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(b,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: notice == null ? c.onSurfaceVariant : lost ? c.onSurface : c.pulseColor)),
                  ],
                ]),
              ),
              for (final button in buttons) ...[const SizedBox(width: 8), button],
            ]),
          ),
          const SizedBox(height: 4),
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
                      cardio: cardio,
                      axis: rest != null || cardio != null || footer != null,
                      lost: lost,
                      colors: c,
                      plateau: trend?.steady,
                      setLabel: tr.pulseChartSet,
                      restEndLabel: tr.pulseChartRestEnd,
                      goalLabel: tr.restGoal,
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
/// a bracket over a plateau. During cardio: the time so far as an amber band and the goal as a line.
class LivePulseChart extends CustomPainter {
  final List<(int, int)> points;
  final int now;
  final PulseRestWindow? rest;
  final PulseCardioWindow? cardio;

  /// Room for the time axis under the chart.
  final bool axis;
  final bool lost;
  final ColorScheme colors;
  final int? plateau;
  final String setLabel, restEndLabel;
  final String Function(String) plateauLabel, goalLabel;

  LivePulseChart(
    this.points, {
    required this.now,
    required this.rest,
    this.cardio,
    this.axis = true,
    required this.lost,
    required this.colors,
    required this.plateau,
    required this.setLabel,
    required this.restEndLabel,
    required this.goalLabel,
    required this.plateauLabel,
  });

  static const _axis = 16.0, _gutter = 24.0;

  TextPainter _text(String s, Color color, {double size = 9.5, FontWeight? weight}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: weight)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    final w = size.width, h = size.height - (axis ? _axis : 0);
    final cardio = this.cardio;
    final r = cardio == null ? rest : null;
    final zero = cardio?.start ?? r?.setEnd ?? 0;
    final (from, to) = pulseWindow(now, r, cardio);
    // The heart rate labels get a column of their own on the right, so no line runs through them.
    final pw = w - _gutter;
    double x(num t) => ((t - from) / (to - from) * pw).clamp(0.0, pw);
    final visible = [
      for (final (t, bpm) in points)
        if (t - zero >= from - pulseGap) (t - zero, bpm),
    ];
    final (lo, hi) = pulseScale(points, zero + from);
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
    if (cardio != null) band(0, now - zero, c.pulseWork.withValues(alpha: .6));

    final grid = hi - lo <= 40 ? 10 : (hi - lo <= 100 ? 20 : 40);
    for (var bpm = (lo ~/ grid + 1) * grid; bpm < hi; bpm += grid) {
      canvas.drawLine(Offset(0, y(bpm)), Offset(pw, y(bpm)), Paint()..color = c.onSurface.withValues(alpha: .08));
      final tp = _text('$bpm', c.onSurfaceVariant);
      if (y(bpm) >= tp.height / 2 && y(bpm) <= h - tp.height / 2) tp.paint(canvas, Offset(w - tp.width - 4, y(bpm) - tp.height / 2));
    }

    // The curve with a light fill, broken where the sensor had no signal.
    final line = Path(), fill = Path();
    for (var i = 0; i < visible.length; i++) {
      final (t, bpm) = visible[i];
      final px = (t - from) / (to - from) * pw; // unclamped: the clip cuts the part before the window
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
        final box = Rect.fromLTWH(left, 3, tp.width + 8, tp.height + 2);
        canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(5)), Paint()..color = background);
        tp.paint(canvas, Offset(box.left + 4, box.top + 1));
      }

      // The set's end needs no label: the line and "0:00" under it say it.
      chip(restEndLabel, x(plan) - _text(restEndLabel, c.onSurface, weight: FontWeight.w500).width - 12,
          c.primaryContainer, c.onPrimaryContainer);
    }
    if (cardio?.goal case final goal?) {
      final dash = Paint()..color = c.tertiary..strokeWidth = 1.5;
      for (var yy = 0.0; yy < h; yy += 6) {
        canvas.drawLine(Offset(x(goal), yy), Offset(x(goal), min(yy + 3.5, h)), dash);
      }
      final tp = _text(goalLabel(clock(goal)), c.onTertiaryContainer, weight: FontWeight.w500);
      final box = Rect.fromLTWH(x(goal) - tp.width - 12, 3, tp.width + 8, tp.height + 2);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(5)), Paint()..color = c.tertiaryContainer);
      tp.paint(canvas, Offset(box.left + 4, box.top + 1));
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
            tp.paint(canvas, Offset(min(left, pw - tp.width - 2), top - tp.height));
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
            // Right of the peak, left of it when the newest value sits there.
            final room = x(end) - p.dx - 14 > tp.width;
            tp.paint(canvas, Offset(room ? p.dx + 7 : p.dx - tp.width - 7, max(0, p.dy - tp.height / 2)));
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

    // Time since the set (or the cardio's start), every 30 s (further apart once it ran long).
    if (axis && (r != null || cardio != null)) {
      final step = max(1, (to / 180).ceil()) * 30;
      for (var t = 0; t <= to; t += step) {
        final tp = _text(clock(t), c.onSurfaceVariant, size: 10);
        tp.paint(canvas, Offset((x(t) - tp.width / 2).clamp(0.0, w - tp.width), h + 3));
      }
    }
  }

  @override
  bool shouldRepaint(LivePulseChart old) => true; // repainted once a second at most
}
