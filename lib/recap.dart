import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import 'edit.dart';
import 'edit_session.dart';
import 'language.dart';
import 'live_logging.dart';
import 'main.dart';
import 'model.dart';
import 'next_target.dart' show planTargetLabel;
import 'pulse_chart.dart';
import 'pulse_compare.dart';
import 'pulse_reaction_card.dart';
import 'rest_learning.dart';
import 'timing.dart';
import 'units.dart';

/// After a training (and from the history): the same card as in the history with next time's
/// weights, key figures, then mood, body weight and a note. Edits are saved when the page closes.
class RecapPage extends StatefulWidget {
  final Session session;
  const RecapPage(this.session, {super.key});

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> {
  /// Replaced by the stored copy after an edit on [EditSessionPage].
  late Session s = widget.session;
  late double? bodyWeight = s.bodyWeight;
  late final note = TextEditingController(text: s.note ?? '');
  late int? mood = s.mood;
  late final tags = {...s.tags};
  late bool noteOpen = s.tags.isNotEmpty || s.note != null;

  /// The rests smart rests changed on their own after this training, by exercise (only while it's the
  /// latest of its workout); shown with an undo.
  final restSteps = <String, RestStep>{};

  /// Exercises whose "next time" line is open: the plan before and the load step.
  final expanded = <String>{};

  /// Exercises whose missing reserve was left unanswered here.
  final rirLeftOpen = <int>{};

  @override
  void initState() {
    super.initState();
    final plan = store.workouts.where((w) => w.id == s.workoutId).firstOrNull;
    if (plan == null || store.lastSessionOf(plan) != s) return;
    var changed = false;
    for (final e in plan.exercises) {
      // A test planned by an earlier version: rests change right away now.
      if (e.restTrial != null) {
        e.restTrial = null;
        changed = true;
      }
      if (!s.exercises.any((l) => l.name == e.name && !l.cardio)) continue;
      if (autoRestStep(store.sessions, e, s.date) case final step?) restSteps[e.name] = step;
    }
    if (changed || restSteps.isNotEmpty) store.saveWorkout(plan);
  }

  @override
  void dispose() {
    final text = note.text.trim();
    final tagList = [for (final t in noteTags.keys) if (tags.contains(t)) t];
    final tagsChanged = tagList.join('|') != s.tags.join('|');
    // Only a bad day and pain steer the auto mode, not the other tags nor the mood.
    final replan = circumstancesOf(tagList) != circumstancesOf(s.tags);
    if (bodyWeight != s.bodyWeight || (text.isEmpty ? null : text) != s.note || mood != s.mood || tagsChanged) {
      s.bodyWeight = bodyWeight;
      s.note = text.isEmpty ? null : text;
      s.mood = mood;
      s.tags = tagList;
      store.updateSession(s, replan: replan);
    }
    note.dispose();
    super.dispose();
  }

  /// The earlier training with a body weight entered, if any.
  Session? get lastWeighed => store.sessions.where((x) => x != s && x.bodyWeight != null).firstOrNull;

  /// Body weight entered on an earlier training.
  double? get lastWeight => lastWeighed?.bodyWeight;

  /// Days since the body weight was last entered, once that's over a month (only if it's tracked at all).
  int? get weightStale => switch (lastWeighed) {
        final x? when s.date.difference(x.date).inDays > 30 => s.date.difference(x.date).inDays,
        _ => null,
      };

  /// ±0.1 in the shown unit. The first tap starts from the last body weight entered.
  void nudge(int dir) => setState(() {
        final base = bodyWeight ?? lastWeight;
        bodyWeight = base == null
            ? toKg(unit.value == WeightUnit.kg ? 75 : 165)
            : bodyWeight == null
                ? base
                : toKg(((shown(base) * 10).round() + dir) / 10);
      });

  /// Smart rests for [e] after this training ([l] its log): how a rest test went, then what's next:
  /// adopt it, test a shorter or longer rest once, the test already planned, or that other rests are missing.
  Widget? restNote(ExerciseLog l, Exercise e, TextStyle small) {
    final sessions = store.sessions;
    final result = switch ((l.trialSet, l.trialSeconds)) {
      (final set?, final seconds?) when set < l.reps.length && l.reps[set] != null => tr.restTrialOutcome(
        set + 1,
        restAboutLabel(
          restObservations(s, l, plan: e).where((o) => o.set == set).firstOrNull?.rest ?? Duration(seconds: seconds),
        ),
        clock(restBefore(e, set)),
        l.reps.fold(0, (sum, r) => sum + (r ?? 0)),
        l.targets.fold(0, (sum, t) => sum + t),
      ),
      _ => null,
    };
    // Whether the test counts: compared only with trainings that had the same preload.
    final judged = result == null ? null : trialOutcomeOf(sessions, l, e);
    String after(PreloadInfo p) => p.by == null ? tr.restNoPreload : tr.restAfterSets(p.sets, p.by!);
    final verdict = switch (judged) {
      (TrialOutcome.worked, final p) when p.stage == Preload.loaded && p.by != null => tr.restTrialWorkedAfter(after(p)),
      (TrialOutcome.worked, _) => tr.restTrialWorked,
      (TrialOutcome.failed, _) => tr.restTrialFailed,
      (TrialOutcome.noComparison, final p) when p.stage == Preload.unknown => tr.restTrialUnclear,
      (TrialOutcome.noComparison, final p) =>
        tr.restTrialNoComparison(p.stage == Preload.loaded ? after(p) : tr.restNoPreload),
      null => null,
    };
    final step = restSteps[e.name];
    final (String? text, List<(String, VoidCallback)> actions) = switch (step) {
      null => (null, const <(String, VoidCallback)>[]),
      (why: final g?, set: _, seconds: _, before: _, worked: _) => (
        [
          ?switch (g.stage) {
            Preload.loaded when g.by != null => tr.restStageAfter(g.by!),
            Preload.none => tr.restStageFresh,
            _ => null,
          },
          switch (g.change) {
            RestChange.longer => tr.restSuggest(
              g.set + 1,
              restAboutLabel(Duration(seconds: g.before)),
              g.beforeMet,
              g.beforeN,
              restAboutLabel(Duration(seconds: g.seconds)),
              g.met,
              g.n,
              clock(g.seconds),
            ),
            RestChange.shorter => tr.restSuggestShorter(
              g.set + 1,
              g.n,
              restAboutLabel(Duration(seconds: g.before)),
              clock(g.seconds),
              clock(g.current),
            ),
            RestChange.back => tr.restSuggestBack(g.set + 1, clock(g.current), g.n - g.met, g.n, clock(g.seconds)),
            RestChange.tryShorter => tr.restSuggestTryShorter(g.n, g.set + 1, clock(g.seconds), clock(g.current)),
          },
        ].join(' '),
        [(tr.undo, () => undoRestStep(e, restSteps.remove(e.name)!))],
      ),
      final a => (
        tr.restAdopted(a.worked ?? 2, clock(a.seconds), a.set + 1),
        [(tr.undo, () => undoRestStep(e, restSteps.remove(e.name)!))],
      ),
    };
    if (result == null && text == null) return null;
    final plan = store.workouts.where((w) => w.id == s.workoutId).firstOrNull;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.av_timer, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (result != null) Text(verdict == null ? result : '$result\n$verdict', style: small),
            if (text != null) ...[if (result != null) const SizedBox(height: 4), Text(text)],
            if (actions.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    // The first action is the main one, on the right.
                    for (final (i, (label, act)) in actions.indexed.toList().reversed)
                      if (plan == null)
                        TextButton(onPressed: null, child: Text(label))
                      else if (i == 0)
                        FilledButton.tonal(onPressed: () => apply(act, plan), child: Text(label))
                      else
                        TextButton(onPressed: () => apply(act, plan), child: Text(label)),
                  ],
                ),
              ),
            if (actions.isEmpty) const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Future<void> apply(VoidCallback act, Workout plan) async {
    setState(act);
    await store.saveWorkout(plan);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final r = sessionRecap(s, store.sessions);
    final strength = s.exercises.where((e) => !e.cardio).toList();
    // What the progression did: only meaningful while this is the latest training of its workout.
    final plan = store.workouts.where((w) => w.id == s.workoutId).firstOrNull;
    final nextOf = plan != null && store.lastSessionOf(plan) == s
        ? {
            for (final l in strength)
              if (plan.exercises.where((e) => e.name == l.name && !e.noWeight).firstOrNull case final e?) l.name: (l, e),
          }
        : const <String, (ExerciseLog, Exercise)>{};
    final delta = switch (r.volumeBefore) {
      final b? when b > 0 => ((r.volume / b - 1) * 100).round(),
      _ => null,
    };
    final headline = r.records.isNotEmpty
        ? tr.recapRecord
        : r.succeeded == s.exercises.length
            ? tr.recapAllDone
            : null;
    final records = {for (final (name, _) in r.records) name};
    final heaviest = strength.fold(0.0, (m, e) => max(m, e.topLoad));
    final small = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    const title = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    final pulses = recapPulses(s, store.sessions);

    // How the exercise compares: its peak pulse against usual, then its trend over four weeks up to this training.
    Widget? compareLine(String name) {
      final log = s.exercises.where((l) => l.name == name).firstOrNull;
      if (log == null || log.cardio) return null;
      final spans = <InlineSpan>[];
      if (pulses[name] case (:final peak?, :final note, sets: _, dirs: _)) {
        spans.addAll([
          WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(Icons.favorite, size: 11, color: c.onSurfaceVariant)),
          TextSpan(text: ' ${tr.cmpPulseMax(peak)}'),
        ]);
        if (note != null) {
          final d = note.bpm - note.median;
          final (text, color) = switch (note.kind) {
            PulseNoteKind.higher => (tr.cmpPulseAbove(d), c.tertiary),
            PulseNoteKind.lower => (tr.cmpPulseBelow(-d), c.primary),
            PulseNoteKind.similar => (tr.cmpPulseUsual, null),
            PulseNoteKind.heavierSimilar => (tr.cmpPulseHeavier, c.primary),
          };
          spans.add(TextSpan(
              text: ' · $text',
              style: color == null ? null : TextStyle(color: color, fontWeight: FontWeight.w600)));
        }
      }
      final history = [for (final h in store.historyOf(name)) if (!h.$1.isAfter(s.date)) h];
      if (store.exerciseTrend(history, s.date) case (final t, final change)) {
        final (label, color) = switch (t) {
          Trend.up => (tr.trendRising, c.primary),
          Trend.down => (tr.trendDeclining, null),
          Trend.flat => (tr.trendSteady, null),
          Trend.stuck => (tr.trendStuck, c.tertiary),
        };
        final pct = change.round();
        if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
        spans.add(TextSpan(
            text: tr.recapTrend(label, '${pct >= 0 ? '+' : '−'}${pct.abs()} %'),
            style: color == null ? null : TextStyle(color: color, fontWeight: FontWeight.w600)));
      }
      return spans.isEmpty ? null : Text.rich(TextSpan(children: spans), style: small);
    }

    // Under each exercise's name: 🏆 for a record (the headline says so), then its weight next time
    // (explained once above the card, so long names stay short).
    Widget? detail(String name) {
      final record = records.contains(name);
      final next = nextOf[name];
      final log = s.exercises.where((l) => l.name == name).firstOrNull;
      final time = [
        ?timeTaken(s, name, perSet: true),
        if (log?.rir case final r?) rirLabel(r, timed: log!.timed),
      ].join(' · ');
      final compare = compareLine(name);
      if (!record && next == null && log?.decision == null && time.isEmpty && compare == null) return null;
      final parts = <InlineSpan>[if (record) const TextSpan(text: '🏆 ')];
      final d = log?.decision;
      // What the progression decided, as recorded when it ran; for older trainings the plan now (latest only).
      final (String? after, List<double>? plannedWeights, Exercise? planNow) = switch ((d, next)) {
        (final d?, _)
            when !_noWeight(d.before) ||
                !_noWeight(d.after) ||
                const {Progression.moreReps, Progression.addWeight}.contains(d.outcome) =>
          (_targetLabel(d.after, timed: log!.timed), d.before.setWeights ?? List.filled(d.before.sets, d.before.weight), null),
        (null, (final l, final e)) => (
            weightLabel(e.weight),
            switch (s.planBefore?[name]) {
              final p? => p.setWeights ?? List.filled(l.weights.length, p.weight),
              null => null,
            },
            e,
          ),
        _ => (null, null, null),
      };
      if (after != null && log != null) {
        final l = log;
        final kgAfter = d != null ? (d.after.setWeights ?? [d.after.weight]).reduce(max) : planNow!.weight;
        final kgBefore = d != null ? (d.before.setWeights ?? [d.before.weight]).reduce(max) : s.planBefore?[name]?.weight;
        int total(PlanTarget t) => (t.setReps ?? List.filled(t.sets, t.reps)).fold(0, (a, b) => a + b);
        final cmp = kgBefore == null
            ? null
            : kgAfter != kgBefore
                ? kgAfter.compareTo(kgBefore)
                : d == null
                    ? 0
                    : total(d.after).compareTo(total(d.before));
        final (icon, color) = switch (cmp) {
          null => (null, c.onSurfaceVariant),
          > 0 => (Icons.arrow_upward, c.primary),
          < 0 => (Icons.arrow_downward, c.tertiary),
          _ => (Icons.arrow_forward, c.onSurfaceVariant),
        };
        final lowered = plannedWeights == null ? <int>[] : [
          for (final (i, reps) in l.reps.indexed)
            if (reps != null && i < plannedWeights.length && l.weights[i] < plannedWeights[i]) i,
        ];
        final lighterLabel = lowered.isNotEmpty && l.weights[lowered.first] < 0
            ? tr.progMoreAssistance
            : lowered.length == 1 && l.setsDone > 1
                ? tr.progSetLighter
                : tr.progLighter;
        final outcome = d != null ? d.outcome : l.progression;
        final why = [
          if (l.backoff case final pct?) tr.recapBackoff(pct),
          if (outcome case final p?)
            p == Progression.lighter
                ? lighterLabel
                : p == Progression.deload && (kgBefore == null || kgAfter >= kgBefore)
                    ? tr.progDeloadNoChange(autoFails)
                    : progressionLabel(p, planNow, d?.after),
        ].join(', ');
        final open = expanded.contains(name);
        final line = Text.rich(
          TextSpan(children: [
            if (record) const TextSpan(text: '🏆 '),
            TextSpan(text: '${tr.recapNextInline} '),
            if (icon != null) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(icon, size: 14, color: color)),
            // The target in one piece where it fits (no-break spaces), yet free to wrap on a narrow screen.
            TextSpan(
              text: '\u00a0${after.replaceAll(' ', '\u00a0')}',
              style: small.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
            if (why.isNotEmpty) TextSpan(text: ' · $why'),
            if (d != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(open ? Icons.expand_less : Icons.expand_more, size: 14, color: c.onSurfaceVariant),
              ),
          ]),
          style: small,
        );
        final decisionLine = d == null
            ? line
            : InkWell(
                onTap: () => setState(() => open ? expanded.remove(name) : expanded.add(name)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  line,
                  // The plan before and the step it went by, only when asked for.
                  if (open) ...[
                    Text(tr.decisionBefore(_targetLabel(d.before, timed: l.timed)), style: small),
                    Text(tr.decisionStep(weightLabel(d.step), _sourceLabel(d.stepSource)), style: small),
                  ],
                ]),
              );
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          decisionLine,
          if (time.isNotEmpty) Text(time, style: small),
          ?compare,
        ]);
      }
      // The time on a line of its own, so it never breaks in the middle.
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (parts.isNotEmpty) Text.rich(TextSpan(children: parts), style: small),
        if (time.isNotEmpty) Text(time, style: small),
        ?compare,
      ]);
    }

    // One strip of key figures.
    Widget figure(String value, String label, [String? extra, Color? extraColor]) => Expanded(
          child: Column(children: [
            Text(value, maxLines: 1, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: label),
                if (extra != null) TextSpan(text: ' $extra', style: TextStyle(color: extraColor, fontWeight: FontWeight.w600)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          ]),
        );
    final figures = [
      if (r.volume > 0) ...[
        figure(volumeLabel(r.volume), tr.recapVolume, delta == null ? null : '${delta >= 0 ? '+' : ''}$delta %',
            delta != null && delta < 0 ? c.tertiary : c.primary),
        figure(weightLabel(heaviest), tr.recapHeaviest),
      ],
      if (s.duration case final d? when d.inMinutes > 0) figure(durationLabel(d), tr.recapDuration),
    ];

    // Big tap targets: a sweaty thumb right after training.
    Widget moodTile(int value, String emoji, String label) {
      final on = mood == value;
      return Expanded(
        child: Material(
          color: on ? c.primaryContainer : c.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: on ? c.primary : Colors.transparent, width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => mood = on ? null : value), // tap again to clear
            child: Container(
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(emoji, style: const TextStyle(fontSize: 30)),
                const SizedBox(height: 2),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                        color: on ? c.onPrimaryContainer : c.onSurfaceVariant)),
              ]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr.recapTitle), actions: [
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: tr.editTraining,
          onPressed: () async {
            final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => EditSessionPage(s)));
            if (saved == true && mounted) setState(() => s = store.sessions.where((x) => x.id == s.id).firstOrNull ?? s);
          },
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (headline != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Text(headline, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
          // The same card as in the history, so a training always looks the same.
          OverviewCard(
            title: s.workoutName,
            subtitle: dayLabel(s.date),
            rows: [for (final l in s.exercises) (l.name, l.weights, l.reps, l.targets, null, l.cardio ? l.km ?? l.targetKm : null, l.cardio)],
            detail: detail,
            perSet: true,
            timed: {for (final l in s.exercises) if (l.timed) l.name},
            setPulse: (name) => switch (pulses[name]) { final p? => (sets: p.sets, dirs: p.dirs), null => null },
            actions: const [],
          ),
          // The auto mode held for want of a reserve: it can be given here, never guessed.
          for (final (i, l) in s.exercises.indexed)
            if (l.rir == null &&
                rirEligible(l) &&
                (l.decision?.outcome ?? l.progression) == Progression.reserveNeeded &&
                !rirLeftOpen.contains(i)) ...[
              const SizedBox(height: 5),
              _RirRecovery(
                key: ValueKey('rir:${s.id}:$i'),
                session: s,
                index: i,
                onLeaveOpen: () => setState(() => rirLeftOpen.add(i)),
                onSaved: () => setState(() => s = store.sessions.where((x) => x.id == s.id).firstOrNull ?? s),
              ),
            ],
          for (final (l, e) in nextOf.values)
            if (restNote(l, e, small) case final note?) ...[const SizedBox(height: 5), note],
          if (figures.isNotEmpty) ...[
            const SizedBox(height: 5),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: figures)),
            ),
          ],
          if (s.pulse.length >= 2) ...[
            const SizedBox(height: 10),
            PulseCard(s),
          ],
          if (s.pulse.isNotEmpty && strength.any((l) => l.setsDone > 0)) ...[
            const SizedBox(height: 10),
            PulseReactionCard(s),
          ],
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr.recapHowWasIt, style: title),
                const SizedBox(height: 10),
                Row(children: [
                  moodTile(1, '😣', tr.moodBad),
                  const SizedBox(width: 8),
                  moodTile(2, '😐', tr.moodOkay),
                  const SizedBox(width: 8),
                  moodTile(3, '😄', tr.moodGood),
                ]),
                const SizedBox(height: 20),
                Center(
                  child: SizedBox(
                    width: 220,
                    // Last time's weight stays a grey placeholder until ± or typing takes it over.
                    child: BigStepper(tr.bodyWeight(unitLabel), bodyWeight == null ? '' : weightNum(bodyWeight!),
                        () => nudge(-1), () => nudge(1),
                        decimal: true,
                        hint: lastWeight == null ? null : weightNum(lastWeight!),
                        // Typing doesn't rebuild, so the field keeps focus; empty = not entered.
                        onTyped: (v) => bodyWeight = switch (parseWeight(v)) { final kg? when kg > 0 => kg, _ => null }),
                  ),
                ),
                if (bodyWeight == null) ...[
                  const SizedBox(height: 6),
                  if (weightStale case final days?)
                    Text(tr.bodyWeightStale(days),
                        textAlign: TextAlign.center,
                        style: small.copyWith(color: c.tertiary, fontWeight: FontWeight.w600))
                  else
                    Text(lastWeight == null ? tr.optional : tr.bodyWeightSame,
                        textAlign: TextAlign.center, style: small),
                ],
                const SizedBox(height: 12),
                if (!noteOpen)
                  Align(
                    child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(tr.recapAddNote),
                      onPressed: () => setState(() => noteOpen = true),
                    ),
                  )
                else ...[
                  Text(tr.recapCircumstances, style: title),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final MapEntry(key: tag, value: emoji) in noteTags.entries)
                      FilterChip(
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        label: Text('$emoji ${tagLabel(tag)}'),
                        selected: tags.contains(tag),
                        onSelected: (on) => setState(() => on ? tags.add(tag) : tags.remove(tag)),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: note,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: tr.recapNoteHint,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
      // Always in reach, however long the list.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.pop(context),
            child: Text(tr.done),
          ),
        ),
      ),
    );
  }
}

/// Asks after the fact how many reps were left after the exercise's last set, where the auto mode held for want of
/// an answer: 0 to 4+, or left open. A choice is staged with what it would make of the plan, and saved only
/// on "Apply". For the newest training of its workout, whose plan of this exercise is still as it left it, that
/// exercise's progression is redone once from the plan before it, nothing else ([Store.replanExercise]); else only
/// the history changes, and it says so.
class _RirRecovery extends StatefulWidget {
  final Session session;
  final int index;
  final VoidCallback onLeaveOpen, onSaved;
  const _RirRecovery({super.key, required this.session, required this.index, required this.onLeaveOpen, required this.onSaved});

  String get name => session.exercises[index].name;

  @override
  State<_RirRecovery> createState() => _RirRecoveryState();
}

class _RirRecoveryState extends State<_RirRecovery> {
  int? choice;
  bool busy = false;

  /// The training as it was stored when the choice was made: a change meanwhile makes the draft stale.
  String? base;

  ({Session edited, bool replan, ({PlanTarget target, Progression? outcome})? preview})? draft;

  void clear() {
    choice = null;
    draft = null;
    base = null;
  }

  Session? get stored => store.sessions.where((x) => x.id == widget.session.id).firstOrNull;

  void choose(int? n) {
    final s = stored;
    if (n == null || s == null || s.exercises.elementAtOrNull(widget.index)?.name != widget.name) {
      setState(clear);
      return;
    }
    final edited = s.copy();
    edited.exercises[widget.index].rir = n;
    final replan = store.planAsLeftBy(s, only: widget.name);
    setState(() {
      choice = n;
      base = jsonEncode(s.toJson());
      draft = (edited: edited, replan: replan, preview: replan ? store.previewReplan(edited, widget.name) : null);
    });
  }

  Future<void> apply() async {
    final d = draft, s = stored;
    if (busy || d == null) return;
    // Taps twice, a retry or a view behind the stored training: only once, and only on what was previewed.
    if (s == null || jsonEncode(s.toJson()) != base || s.exercises[widget.index].rir != null) {
      setState(clear);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.rirRecoverStale)));
      return;
    }
    busy = true;
    try {
      d.replan ? await store.replanExercise(d.edited, widget.name) : await store.replaceSession(d.edited, replan: false);
    } finally {
      busy = false;
    }
    if (mounted) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final log = widget.session.exercises[widget.index];
    final d = draft;
    final before = log.decision?.after;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(tr.rirRecoverWhy, style: small),
            const SizedBox(height: 8),
            Text(tr.rirRecoverQuestion),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final n in const [0, 1, 2, 3, 4])
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(n == 4 ? '4+' : '$n'),
                  selected: choice == n,
                  onSelected: busy ? null : (on) => choose(on ? n : null),
                ),
            ]),
            if (d != null) ...[
              const SizedBox(height: 8),
              Text(
                switch ((d.replan, d.preview)) {
                  (true, (:final target, outcome: _)) when before != null =>
                    jsonEncode(planTargetToJson(target)) == jsonEncode(planTargetToJson(before))
                        ? tr.rirRecoverSame(_targetLabel(target, timed: log.timed))
                        : tr.rirRecoverPreview(_targetLabel(target, timed: log.timed), _targetLabel(before, timed: log.timed)),
                  (true, (:final target, outcome: _)) => tr.rirRecoverSame(_targetLabel(target, timed: log.timed)),
                  _ => tr.rirRecoverHistoryOnly,
                },
                style: small.copyWith(color: c.onSurface),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(spacing: 8, children: [
                if (d == null)
                  TextButton(onPressed: widget.onLeaveOpen, child: Text(tr.rirLeaveOpen))
                else ...[
                  TextButton(onPressed: busy ? null : () => choose(null), child: Text(tr.cancel)),
                  FilledButton.tonal(onPressed: busy ? null : apply, child: Text(tr.rirRecoverApply)),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

bool _noWeight(PlanTarget t) => (t.setWeights ?? [t.weight]).every((w) => w == 0);

/// A plan target: "3×5 mit 80 kg", per set "5/5/3 mit 80/80/70 kg", without weight "3×8", assistance "3×5 · 10 kg
/// Unterstützung" (never a negative load).
String _targetLabel(PlanTarget t, {required bool timed}) => planTargetLabel(t, timed: timed, full: true);

String _sourceLabel(LoadSource source) => switch (source) {
      LoadSource.set => tr.loadSourceSet,
      LoadSource.plates => tr.loadSourcePlates,
      LoadSource.learned => tr.loadSourceLearned,
      LoadSource.guess => tr.loadSourceGuess,
      LoadSource.list => tr.loadSourceList,
    };
