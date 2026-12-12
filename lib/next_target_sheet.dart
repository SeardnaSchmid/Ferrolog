import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'language.dart';
import 'main.dart' show confirm, prefs, store;
import 'model.dart';
import 'next_target.dart';
import 'units.dart';

/// When the user chose to keep the plan despite a step hint, by exercise name ([stepHintOf] stays quiet then).
DateTime? stepHintKept(String name) {
  final raw = prefs.getString('stepHint.kept');
  if (raw == null) return null;
  final at = (jsonDecode(raw) as Map<String, dynamic>)[name];
  return at is String ? DateTime.tryParse(at) : null;
}

Future<void> keepStepHint(String name, [DateTime? now]) async {
  final raw = prefs.getString('stepHint.kept');
  final map = raw == null ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
  map[name] = (now ?? DateTime.now()).toIso8601String();
  await prefs.setString('stepHint.kept', jsonEncode(map));
}

/// The sheet behind the line "Nächstes Mal": the target now, what the line goes by and assumes, the step and where it
/// comes from, why, and the note that it's no forecast. Without a reserve it lets the user try 0–4+ (nothing saved).
/// With a [NextTarget.stepHint] one action, "Ausrüstung prüfen": what the saved plates would make of it next time,
/// changed only after a confirmation ([onUsePlatesStep]), or keep the plan.
Future<bool?> showNextTargetSheet(
  BuildContext context, {
  required Session session,
  required ExerciseLog log,
  required NextTarget next,
  required Future<void> Function() onUsePlatesStep,
}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _NextTargetSheet(session: session, log: log, next: next, onUsePlatesStep: onUsePlatesStep),
    );

class _NextTargetSheet extends StatefulWidget {
  final Session session;
  final ExerciseLog log;
  final NextTarget next;
  final Future<void> Function() onUsePlatesStep;

  const _NextTargetSheet({required this.session, required this.log, required this.next, required this.onUsePlatesStep});

  @override
  State<_NextTargetSheet> createState() => _NextTargetSheetState();
}

class _NextTargetSheetState extends State<_NextTargetSheet> {
  int? tryRir;
  bool reviewing = false;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 14, color: c.onSurfaceVariant);
    final next = widget.next, hint = next.stepHint;
    final tried = tryRir == null
        ? null
        : store.previewProgression(widget.session, widget.log, reps: next.scenario, rir: tryRir, setRir: true);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.nextSheetTitle, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text(widget.log.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(next.line, style: TextStyle(fontSize: 15, color: c.onSurface, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (final line in next.details)
              Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(line, style: small)),
            if (next.needsReserve) ...[
              const SizedBox(height: 8),
              Text(tr.nextExploreRir, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, children: [
                for (var r = 0; r <= 4; r++)
                  ChoiceChip(
                    label: Text(r == 4 ? '4+' : '$r'),
                    selected: tryRir == r,
                    onSelected: (on) => setState(() => tryRir = on ? r : null),
                  ),
              ]),
              if (tried != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(resultLabel(tried), key: const Key('nextTried'), style: TextStyle(color: c.onSurface)),
                ),
            ],
            if (hint != null) ..._hint(hint, c, small),
          ],
        ),
      ),
    );
  }

  List<Widget> _hint(StepHint hint, ColorScheme c, TextStyle small) {
    final name = widget.log.name;
    final plan = planEntryOf(
        store.workouts.where((w) => w.id == widget.session.workoutId).firstOrNull, widget.session.exercises, widget.log);
    String dates(List<DateTime> d) => d.map((x) => DateFormat.Md(appLocale.languageCode).format(x)).join(', ');
    final alt = hint.platesStep;
    final preview = alt == null || plan == null
        ? null
        : store.previewProgression(widget.session, widget.log,
            reps: widget.next.scenario, plan: plan.copy()..loadStep = null, keepSessionStep: false);
    return [
      const Divider(height: 24),
      if (hint.repeated) Text(tr.nextStepRepeated(weightLabel(hint.step), dates(hint.dates)), style: small),
      if (hint.conflict && plan?.loadStep != null && platesStepOf(plan!) != null)
        Text(tr.nextStepConflict(weightLabel(plan.loadStep!), weightLabel(platesStepOf(plan)!)), style: small),
      const SizedBox(height: 8),
      if (!reviewing)
        OutlinedButton.icon(
          icon: const Icon(Icons.fitness_center, size: 18),
          onPressed: () => setState(() => reviewing = true),
          label: Text(tr.reviewEquipment),
        )
      else ...[
        Text(tr.reviewTitle(name), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        if (alt == null)
          Text(tr.reviewNoAlternative, style: small)
        else ...[
          Text(tr.reviewAlternative(weightLabel(alt)), style: small),
          if (preview != null) Text(tr.reviewPreview(resultShort(preview)), style: small),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (alt != null)
            FilledButton.tonal(
              onPressed: () async {
                final navigator = Navigator.of(context);
                if (!await confirm(context, tr.reviewConfirm(name, weightLabel(alt)))) return;
                await widget.onUsePlatesStep();
                navigator.pop();
              },
              child: Text(tr.reviewUse(weightLabel(alt))),
            ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await keepStepHint(name);
              if (context.mounted) navigator.pop(true);
            },
            child: Text(tr.reviewKeep),
          ),
        ]),
      ],
    ];
  }
}
