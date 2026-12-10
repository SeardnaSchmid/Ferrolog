import 'dart:math';

import 'package:flutter/material.dart';

import 'edit.dart' show clock;
import 'language.dart';
import 'model.dart';
import 'pulse_chart.dart';
import 'pulse_reaction.dart';
import 'stats_colors.dart';

class PulseReactionCard extends StatefulWidget {
  final Session session;
  const PulseReactionCard(this.session, {super.key});

  @override
  State<PulseReactionCard> createState() => _PulseReactionCardState();
}

class _PulseReactionCardState extends State<PulseReactionCard> {
  late var reactions = setPulseReactions(widget.session);
  late var samples = pulseReactionSamples(widget.session);
  ExerciseLog? selected;

  @override
  void didUpdateWidget(PulseReactionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.session == oldWidget.session) return;
    final index = oldWidget.session.exercises.indexWhere((e) => e == selected);
    final replacement = index < 0
        ? null
        : widget.session.exercises.elementAtOrNull(index);
    selected = replacement?.name == selected?.name ? replacement : null;
    reactions = setPulseReactions(widget.session);
    samples = pulseReactionSamples(widget.session);
  }

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final log = reactions.containsKey(selected)
        ? selected!
        : reactions.keys.first;
    final sets = reactions[log]!;
    final timed = sets.where((s) => s.done != null).toList()
      ..sort((a, b) {
        final order = a.done!.compareTo(b.done!);
        return order == 0 ? a.set.compareTo(b.set) : order;
      });
    final covered = sets.where((s) => s.delta != null).length;
    final counts = <String, int>{};
    for (final l in reactions.keys) {
      counts.update(l.name, (n) => n + 1, ifAbsent: () => 1);
    }
    final seen = <String, int>{};

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr.setPulseTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (reactions.length > 1)
              DropdownButton<ExerciseLog>(
                value: log,
                isExpanded: true,
                items: [
                  for (final l in reactions.keys)
                    DropdownMenuItem(
                      value: l,
                      child: Text(
                        counts[l.name] == 1
                            ? l.name
                            : '${l.name} (${seen.update(l.name, (n) => n + 1, ifAbsent: () => 1)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => selected = value),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  log.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            Text(tr.setPulseCoverage(covered, sets.length), style: small),
            if (timed.isNotEmpty) ...[
              const SizedBox(height: 12),
              _chart(timed, c),
              const SizedBox(height: 6),
              Text(tr.setPulseChartKey, style: small),
            ] else ...[
              const SizedBox(height: 8),
              Text(tr.setPulseNoTimestamps, style: small),
            ],
            if (samples.isEmpty) ...[
              const SizedBox(height: 4),
              Text(tr.setPulseNoCurve, style: small),
            ],
            const SizedBox(height: 10),
            Text(tr.setPulseValuesKey, style: small),
            for (final s in sets) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    tr.setPulseSet(s.set + 1),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(_values(s)),
                ],
              ),
              if (s.recovery case final recovery?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    tr.setPulseRecovery(
                      recovery.from,
                      recovery.to,
                      clock(recovery.pause.inSeconds),
                    ),
                    style: small,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _values(SetPulseReaction set) {
    final values = tr.setPulseValues(
      set.baseline?.toString() ?? '–',
      set.peak?.toString() ?? '–',
    );
    final d = set.delta;
    return d == null
        ? values
        : '$values (${d > 0
              ? '+$d'
              : d < 0
              ? '−${-d}'
              : '0'})';
  }

  Widget _chart(List<SetPulseReaction> sets, ColorScheme c) {
    final from = max(
      0,
      sets.map((s) => s.start!).reduce(min).floor() - pulseBaselineSeconds,
    );
    final lastTap = sets.last.done!.ceil();
    final lastWindow = sets.map((s) => s.end!).reduce(max).ceil();
    final to = max(
      lastTap,
      min(lastWindow, widget.session.duration?.inSeconds ?? lastWindow),
    );
    final curve = [
      for (final p in samples)
        if (p.$1 >= from && p.$1 <= to) p,
    ];
    return Semantics(
      image: true,
      label: tr.setPulseChartDescription(
        sets
            .map(
              (s) => tr.setPulseChartMarker(
                s.set + 1,
                clock(max(0, s.start!.round())),
                clock(s.done!.round()),
              ),
            )
            .join(' '),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = max(constraints.maxWidth, 32.0 + 24 * sets.length);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              height: 140,
              child: CustomPaint(
                painter: PulseChart(
                  curve,
                  origin: from,
                  end: to,
                  focused: true,
                  markers: const [],
                  sets: const [],
                  setEnds: [
                    for (final s in sets) (at: s.done!, number: s.set + 1),
                  ],
                  estimatedStarts: [for (final s in sets) s.start!],
                  line: c.pulseColor,
                  threshold: c.referenceAmber,
                  grid: c.outlineVariant,
                  label: c.onSurfaceVariant,
                  marker: c.surfaceContainerHighest,
                  markerText: c.onSurface,
                  thresholdLabel: '',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
