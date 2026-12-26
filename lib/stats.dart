import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'balance_card.dart';
import 'body_map.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'findings.dart';
import 'language.dart';
import 'main.dart';
import 'model.dart';
import 'muscles.dart';
import 'pulse_compare.dart';
import 'rest_learning.dart' show preloadOf;
import 'stats_colors.dart';
import 'timing.dart' show median;
import 'units.dart';

/// Series colors, fixed order (a colorblind-safe categorical palette); an exercise keeps its color
/// however the period changes. Past six exercises the chart folds the rest away.
const _seriesLight = [Color(0xFF2A78D6), Color(0xFFEB6834), Color(0xFF1BAF7A), Color(0xFFEDA100), Color(0xFFE87BA4), Color(0xFF008300)];
const _seriesDark = [Color(0xFF3987E5), Color(0xFFD95926), Color(0xFF199E70), Color(0xFFC98500), Color(0xFFD55181), Color(0xFF008300)];

/// Dash pattern per series, so lines differ by more than color.
const _dashes = <List<double>>[[], [6, 3], [2, 2], [8, 3, 2, 3], [1, 3], [10, 4]];

/// The muscles listed under the body map; the small ones show on the map only.
const _mainMuscles = [
  Muscle.chest, Muscle.shoulders, Muscle.triceps, Muscle.biceps, Muscle.lats, Muscle.middleBack,
  Muscle.lowerBack, Muscle.abdominals, Muscle.quadriceps, Muscle.hamstrings, Muscle.glutes, Muscle.calves,
];

/// Period picked on the statistics (days, 0 = all), shared by the overview and the exercise page.
int get statsDays => prefs.getInt('stats.days') ?? 90;

DateTime? periodStart(int days) => days == 0 ? null : DateTime.now().subtract(Duration(days: days));

/// Where the statistics tab goes the next time it opens, set by a finding ("In der Statistik ansehen").
final statsFocus = ValueNotifier<StatsTarget?>(null);

Widget periodPicker(int days, ValueChanged<int> onChanged) => SegmentedButton<int>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: 30, label: Text(tr.days30)),
        ButtonSegment(value: 90, label: Text(tr.days90)),
        ButtonSegment(value: 365, label: Text(tr.year1)),
        ButtonSegment(value: 0, label: Text(tr.allTime)),
      ],
      selected: {days},
      onSelectionChanged: (v) {
        prefs.setInt('stats.days', v.single);
        onChanged(v.single);
      },
    );

/// Strength exercises with weight, most trained first (ties by name): this order picks the colors.
List<String> _strengthExercises(Map<String, ExerciseHistory> histories) => [
      for (final MapEntry(key: name, value: history) in histories.entries)
        if (history.last.$2 case final l when !l.cardio && !l.timed && l.weight > 0) name,
    ]..sort((a, b) => switch (histories[b]!.length.compareTo(histories[a]!.length)) {
        0 => a.compareTo(b),
        final c => c,
      });

/// Overview, top to bottom: period, key figures with trainings per week, strength of every exercise in
/// one chart, the exercises with their trend, balance, muscles, cardio.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int days = statsDays;

  /// A finding's target: its card scrolled into view and outlined for a moment, the pair in it too.
  StatsTarget? focus;
  final balanceKey = GlobalKey(), weeksKey = GlobalKey();

  /// The key figure whose course is open below the tiles.
  _Kpi? kpi;
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  /// Scrolls [key]'s card to the top. The list only builds what's near the screen, so it pages down
  /// until the card exists.
  void reveal(GlobalKey key, [int tries = 12]) {
    final card = key.currentContext;
    if (card != null && card.mounted) {
      Scrollable.ensureVisible(card, duration: const Duration(milliseconds: 400), curve: Curves.easeOut, alignment: .05);
      return;
    }
    if (tries == 0 || !scroll.hasClients) return;
    final p = scroll.position;
    scroll.jumpTo(min(p.pixels + p.viewportDimension * .8, p.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) => reveal(key, tries - 1));
  }

  @override
  void initState() {
    super.initState();
    final target = statsFocus.value;
    if (target == null) return;
    statsFocus.value = null;
    focus = target;
    days = 30; // the findings look at four weeks (the balance card always does); the remembered period stays
    if (target.view == StatsView.weeks) kpi = _Kpi.perWeek;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      reveal(target.view == StatsView.balance ? balanceKey : weeksKey);
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) setState(() => focus = null);
      });
    });
  }

  /// What the strength chart shows. Remembered.
  _ChartMode mode = _ChartMode.values.asNameMap()[prefs.getString('stats.chart')] ?? _ChartMode.percent;

  /// Exercises switched off in the chart's legend.
  final hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final sessions = store.sessions;
    final goals = {
      for (final muscle in Muscle.values)
        muscle: ?prefs.getInt(_muscleGoalKey(muscle)),
    };
    if (sessions.isEmpty && goals.isEmpty) return Center(child: Text(tr.statsEmpty));
    final now = DateTime.now();
    final from = periodStart(days);
    final inPeriod = [for (final s in sessions) if (from == null || s.date.isAfter(from)) s];
    final p = periodStats(sessions, now, days: days == 0 ? null : days);
    late final histories = store.exerciseHistories();
    late final strengthNames = _strengthExercises(histories);
    final c = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: c.onSurfaceVariant);

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.all(12),
      children: [
        periodPicker(days, (d) => setState(() => days = d)),
        const SizedBox(height: 8),
        if (inPeriod.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(sessions.isEmpty ? tr.statsEmpty : tr.noTrainingInPeriod, textAlign: TextAlign.center, style: small),
          ),
        if (inPeriod.isNotEmpty) ...[
          // By the question asked: do I keep at it, do I get stronger, what do I train, how evenly. The
          // details further down start folded.
          KeyedSubtree(key: weeksKey, child: figures(sessions, now, p, c, small)),
          ?progressSection(histories, strengthNames, from, c, small),
        ],
        musclesSection(inPeriod, p.weeks, sessions, now, goals, c, small),
        if (inPeriod.isNotEmpty) ...[
          if (balanceSection(sessions, now) case final b?) KeyedSubtree(key: balanceKey, child: b),
          exercisesSection(histories, strengthNames, from, now, c, small),
          ?cardioSection(sessions, now, p.weeks, c),
        ],
      ],
    );
  }

  /// A card with a title. With [fold] it folds on a tap of its title, open or not by [openByDefault]
  /// until the user changes it (remembered); folded it shows [summary]. A card a finding points to
  /// ([highlight]) is always open.
  Widget section(String title, String? trailing, List<Widget> Function() buildChildren,
      {VoidCallback? onTap,
      VoidCallback? onInfo,
      bool highlight = false,
      String? fold,
      bool openByDefault = true,
      String? summary}) {
    final c = Theme.of(context).colorScheme;
    final open = fold == null || highlight || (prefs.getBool('stats.open.$fold') ?? openByDefault);
    final head = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: Row(children: [
          Flexible(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          if (onInfo != null)
            IconButton(
              icon: Icon(Icons.info_outline, size: 18, color: c.onSurfaceVariant),
              tooltip: tr.background,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: onInfo,
            ),
        ]),
      ),
      if (trailing != null) Text(trailing, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
      if (fold != null) ...[
        const SizedBox(width: 4),
        Icon(open ? Icons.expand_less : Icons.expand_more, size: 20, color: c.onSurfaceVariant),
      ],
    ]);
    if (fold != null) {
      return Card(
        clipBehavior: Clip.antiAlias,
        shape: highlight
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.tertiary, width: 2))
            : null,
        child: InkWell(
          onTap: open ? onTap : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InkWell(
              onTap: () {
                prefs.setBool('stats.open.$fold', !open);
                setState(() {});
              },
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 12, open || summary == null ? 10 : 2),
                child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 32), child: head),
              ),
            ),
            if (!open && summary != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(summary, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
              ),
            if (open)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: buildChildren()),
              ),
          ]),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: highlight
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.tertiary, width: 2))
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(
                child: Row(children: [
                  Flexible(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                  if (onInfo != null)
                    IconButton(
                      icon: Icon(Icons.info_outline, size: 18, color: c.onSurfaceVariant),
                      tooltip: tr.background,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                      onPressed: onInfo,
                    ),
                ]),
              ),
              if (trailing != null) Text(trailing, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ]),
            const SizedBox(height: 10),
            ...buildChildren(),
          ]),
        ),
      ),
    );
  }

  /// Every strength exercise in one chart: the 1RM's change since the start of the period (the baseline)
  /// in percent (comparable across light and heavy lifts) or kg, or the working weight; setbacks as
  /// triangles. The legend names each exercise's change. Tap: details.
  Widget? progressSection(
    Map<String, ExerciseHistory> histories,
    List<String> names,
    DateTime? from,
    ColorScheme c,
    TextStyle small,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final series = <ChartSeries>[];
    final deltas = <String, (double, double)>{}; // 1RM change since the baseline: (kg, %)
    for (final (i, name) in names.take(6).indexed) {
      final history = histories[name]!;
      final out = setbacks(history);
      final points = [
        for (final (j, (date, log)) in history.indexed)
          if (!log.incomplete && (from == null || date.isAfter(from)))
            (date, estimated1rm(log), log.weight, out.contains(j)),
      ];
      if (points.isEmpty) continue;
      final base = points.first.$2;
      deltas[name] = (shown(points.last.$2) - shown(base), base == 0 ? 0.0 : (points.last.$2 / base - 1) * 100);
      series.add(ChartSeries(
        name,
        (dark ? _seriesDark : _seriesLight)[i],
        _dashes[i],
        [
          for (final (d, e1, kg, _) in points)
            (
              d,
              switch (mode) {
                _ChartMode.percent => base == 0 ? 0.0 : (e1 / base - 1) * 100,
                _ChartMode.deltaKg => shown(e1) - shown(base),
                _ChartMode.weight => shown(kg),
              }
            ),
        ],
        {for (final (j, pt) in points.indexed) if (pt.$4) j},
        hidden: hidden.contains(name),
      ));
    }
    if (series.isEmpty) return null;
    final first = series.map((s) => s.points.first.$1).reduce((a, b) => a.isBefore(b) ? a : b);
    final movers = deltas.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    return section(tr.strengthProgress, null,
        onTap: () => openExercise(series.first.name),
        fold: 'progress',
        summary: [for (final e in movers.take(3)) '${e.key} ${signed(e.value.$2.roundToDouble())} %'].join(' · '), () => [
      SegmentedButton<_ChartMode>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          const ButtonSegment(value: _ChartMode.percent, label: Text('Δ %')),
          ButtonSegment(value: _ChartMode.deltaKg, label: Text('Δ $unitLabel')),
          ButtonSegment(value: _ChartMode.weight, label: Text(unitLabel)),
        ],
        selected: {mode},
        onSelectionChanged: (v) {
          prefs.setString('stats.chart', v.single.name);
          setState(() => mode = v.single);
        },
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 14, runSpacing: 6, children: [
        for (final s in series)
          InkWell(
            onTap: () => setState(() => hidden.contains(s.name) ? hidden.remove(s.name) : hidden.add(s.name)),
            child: Opacity(
              opacity: s.hidden ? .35 : 1,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                CustomPaint(size: const Size(18, 8), painter: _LegendLine(s.color, s.dash)),
                const SizedBox(width: 5),
                Flexible(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: s.name),
                    if (deltas[s.name] case (final kg, final pct))
                      TextSpan(
                        text: '  ${signed(kg)} $unitLabel · ${signed(pct.roundToDouble())} %',
                        style: TextStyle(fontWeight: FontWeight.w600, color: kg < 0 ? c.tertiary : c.onSurface),
                      ),
                  ]), style: small),
                ),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: 220,
        child: CustomPaint(
          size: Size.infinite,
          painter: ProgressChart(
            series,
            from ?? first,
            DateTime.now(),
            unit: switch (mode) { _ChartMode.percent => '%', _ChartMode.deltaKg => unitLabel, _ChartMode.weight => '' },
            signed: mode != _ChartMode.weight,
            grid: c.outlineVariant.withValues(alpha: .5),
            label: c.onSurfaceVariant,
            surface: c.surfaceContainerLow,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        switch (mode) {
          _ChartMode.weight => tr.chartWeightHint,
          _ => tr.chartE1rmHint,
        },
        style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
      ),
    ]);
  }

  void openExercise(String name) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ExerciseStats(name))).then((_) => setState(() => days = statsDays));

  /// Exercises trained in the period, most often first; with weight: 1RM line, best 1RM and the trend
  /// of the last four weeks.
  Widget exercisesSection(
    Map<String, ExerciseHistory> histories,
    List<String> colored,
    DateTime? from,
    DateTime now,
    ColorScheme c,
    TextStyle small,
  ) {
    final rows = <(String, ExerciseHistory, List<ExerciseLog>, (Trend, double)?)>[];
    for (final name in histories.keys.toList()..sort()) {
      final history = histories[name]!;
      final logs = [for (final (d, l) in history) if (from == null || d.isAfter(from)) l];
      if (logs.isNotEmpty) rows.add((name, history, logs, store.exerciseTrend(history, now)));
    }
    rows.sort((a, b) => b.$3.length.compareTo(a.$3.length));
    final palette = Theme.of(context).brightness == Brightness.dark ? _seriesDark : _seriesLight;
    final stuck = [for (final (_, _, logs, trend) in rows) if (!logs.last.cardio && trend?.$1 == Trend.stuck) 1].length;
    return section(tr.exercises, tr.statusLast4Weeks,
        fold: 'exercises',
        openByDefault: false,
        summary: [tr.exercisesCount(rows.length), if (stuck > 0) tr.stuckCount(stuck)].join(' · '), () => rows.map<Widget>((row) {
        final (name, history, logs, trend) = row;
        final last = logs.last;
        final estimates = last.cardio || last.timed || last.weight <= 0 || last.assisted
            ? const <double>[]
            : logs.map(estimated1rm).where((estimate) => estimate > 0).toList();
        return InkWell(
          onTap: () => openExercise(name),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 15)),
                  Text(
                    estimates.isEmpty
                        ? exerciseLine(logs)
                        : '${logs.length}× · 1RM ${weightLabel(roundedKg(estimates.reduce(max)))}',
                    style: small,
                  ),
                ]),
              ),
              if (estimates.isNotEmpty) ...[
                CustomPaint(
                  size: const Size(64, 26),
                  // Same color as in the chart above.
                  painter: Sparkline(estimates.skip(max(0, estimates.length - 12)).toList(),
                      switch (colored.indexOf(name)) { final i when i >= 0 && i < 6 => palette[i], _ => c.primary }),
                ),
                const SizedBox(width: 10),
              ],
              if (!last.cardio && (trend != null || (history.length == 1 && !last.incomplete)))
                SizedBox(
                  width: 118,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(fit: BoxFit.scaleDown, child: TrendChip(trend)),
                  ),
                ) else
                Icon(Icons.chevron_right, color: c.onSurfaceVariant),
            ]),
          ),
        );
    }).followedBy([
        const SizedBox(height: 4),
        Text(tr.trendHint, style: small),
      ]).toList());
  }

  /// Four tiles: trainings per week against the goal, typical duration, volume against the period
  /// before, records (how many lifts set one, and the latest; a count of records would only grow with
  /// linear progression). A tap on a tile opens its course over the period below them.
  Widget figures(List<Session> sessions, DateTime now, PeriodStats p, ColorScheme c, TextStyle small) {
    String num1(double v) => decimal(v.toStringAsFixed(1));
    final marked = focus?.view == StatsView.weeks;
    Widget tile(_Kpi k, IconData icon, String label, String value, String? sub, [Color? subColor]) {
      final selected = kpi == k;
      final border = marked && k == _Kpi.perWeek ? c.tertiary : selected ? c.primary : null;
      return Expanded(
        child: Card(
          margin: const EdgeInsets.all(4),
          clipBehavior: Clip.antiAlias,
          shape: border == null
              ? null
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border, width: 2)),
          child: InkWell(
            onTap: () => setState(() => kpi = selected ? null : k),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 16, color: c.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, overflow: TextOverflow.ellipsis, style: small)),
                  Icon(selected ? Icons.expand_less : Icons.show_chart, size: 16, color: c.onSurfaceVariant),
                ]),
                const SizedBox(height: 4),
                Text(value,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                Text(sub ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: subColor)),
              ]),
            ),
          ),
        ),
      );
    }

    final delta = switch (p.volumeBefore) {
      final b? when b > 0 => ((p.volume / b - 1) * 100).round(),
      _ => null,
    };
    final goal = weeklyGoal.value;
    final weeks = weeklySummary(sessions, now, weeks: max(1, p.weeks.ceil()));
    final hit = weeks.where((w) => w.$2 >= goal).length;
    return Column(children: [
      Row(children: [
        tile(_Kpi.perWeek, Icons.calendar_view_week, tr.perWeek, num1(p.perWeek),
            tr.goalWeeksHit(goal, hit, weeks.length), p.perWeek >= goal ? c.primary : null),
        tile(_Kpi.duration, Icons.timer_outlined, tr.avgDuration, switch (p.typicalDuration) { final d? => durationLabel(d), null => '–' },
            tr.trainingsCount(p.trainings)),
      ]),
      Row(children: [
        tile(_Kpi.volume, Icons.stacked_bar_chart, tr.recapVolume, volumeLabel(p.volume),
            delta == null ? null : tr.volumeVsBefore('${delta >= 0 ? '+' : '−'}${delta.abs()}'),
            delta != null && delta < 0 ? c.tertiary : c.primary),
        tile(_Kpi.records, Icons.emoji_events_outlined, tr.withRecord, p.lifts == 0 ? '–' : tr.xOfY(p.recordLifts, p.lifts),
            switch (p.lastRecord) {
              (final name, _, final d)? => '${ago(d)[0].toUpperCase()}${ago(d).substring(1)}: $name',
              null => tr.noNewBest,
            }),
      ]),
      if (kpi case final k?) kpiCourse(k, sessions, now, p, c, small),
    ]);
  }

  /// The period in bars: weeks up to 90 days, months beyond, so the bars don't get too thin.
  List<(DateTime, DateTime, String)> buckets(List<Session> sessions, DateTime now) {
    final from = periodStart(days) ?? sessions.last.date;
    if (days != 0 && days <= 90) {
      return [
        for (var m = mondayOf(from); !m.isAfter(now); m = DateTime(m.year, m.month, m.day + 7))
          (m, DateTime(m.year, m.month, m.day + 7), weekLabel(m)),
      ];
    }
    final names = DateFormat.LLL(appLocale.languageCode);
    return [
      for (var m = DateTime(from.year, from.month); !m.isAfter(now); m = DateTime(m.year, m.month + 1))
        (m, DateTime(m.year, m.month + 1), m.month == 1 ? '${m.year}' : names.format(m)),
    ];
  }

  /// A key figure over the period, as bars per week or month.
  Widget kpiCourse(_Kpi k, List<Session> sessions, DateTime now, PeriodStats p, ColorScheme c, TextStyle small) {
    final from = periodStart(days);
    final slots = buckets(sessions, now);
    final byWeek = days != 0 && days <= 90;
    final per = byWeek ? tr.week : tr.month;
    List<Session> inSlot((DateTime, DateTime, String) b) => [
          for (final s in sessions)
            if (!s.date.isBefore(b.$1) && s.date.isBefore(b.$2) && (from == null || s.date.isAfter(from))) s,
        ];
    int daysIn((DateTime, DateTime, String) b) => trainingDays(inSlot(b).map((s) => s.date)).length;
    // Records: a heavier weight than ever before, counted where it happened.
    final records = <DateTime>[];
    if (k == _Kpi.records) {
      final best = <String, double>{};
      for (final s in sessions.reversed) {
        for (final e in s.exercises) {
          final kg = e.topLoad;
          if (e.cardio || kg <= 0) continue;
          if (best[e.name] case final b? when kg > b) records.add(s.date);
          if (kg > (best[e.name] ?? 0)) best[e.name] = kg;
        }
      }
    }
    final goal = weeklyGoal.value.toDouble();
    final (title, values, line, judge, caption) = switch (k) {
      _Kpi.perWeek => (
          tr.trainingsPerWeek,
          [
            for (final b in slots)
              byWeek
                  ? daysIn(b).toDouble()
                  : daysIn(b) / (min(b.$2.difference(b.$1).inDays, now.difference(b.$1).inDays + 1) / 7).clamp(1 / 7, 5),
          ],
          goal,
          true,
          byWeek ? tr.lineGoalWeek(goal.round()) : tr.lineGoalMonth(goal.round()),
        ),
      _Kpi.duration => (
          tr.avgDuration,
          [
            for (final b in slots)
              switch ([for (final s in inSlot(b)) ?s.duration].where((d) => d > Duration.zero).toList()) {
                final ds when ds.isNotEmpty => median([for (final d in ds) d.inMinutes.toDouble()]).roundToDouble(),
                _ => 0.0,
              },
          ],
          p.typicalDuration?.inMinutes.toDouble(),
          false,
          tr.minutesPerTrainingAvg(per),
        ),
      _Kpi.volume => (
          tr.recapVolume,
          [
            for (final b in slots)
              (shown(inSlot(b).fold(0.0, (v, s) => v + s.exercises.fold(0.0, (v, e) => v + e.volume))) / 100).round() / 10,
          ],
          null,
          false,
          unit.value == WeightUnit.kg ? tr.tonnesPer(per) : tr.kLbPer(per),
        ),
      _Kpi.records => (
          tr.records,
          [
            for (final b in slots)
              records.where((d) => !d.isBefore(b.$1) && d.isBefore(b.$2) && (from == null || d.isAfter(from))).length.toDouble(),
          ],
          null,
          false,
          tr.recordsPer(per),
        ),
    };
    return Card(
      margin: const EdgeInsets.all(4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: CustomPaint(
              size: Size.infinite,
              painter: BarChart(values, [for (final b in slots) b.$3],
                  goal: line, judge: judge, hit: c.primary, miss: c.outlineVariant, label: c.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 6),
          Text(caption, style: small),
        ]),
      ),
    );
  }

  /// The balance card: four-week scales, their history over the selected period, and the strength
  /// ratios over 90 days.
  Widget? balanceSection(List<Session> sessions, DateTime now) {
    final recent = [
      for (final s in sessions)
        if (!s.date.isAfter(now) && now.difference(s.date).inDays < balanceDays) s,
    ];
    final pairs = balances(recent, weeks: weeksCoveredBy(sessions, now, days: balanceDays));
    if (pairs.isEmpty) return null;
    final off = pairs.where((b) => b.lagging != null).length;
    final period = days == 0 ? sessions.last.date : now.subtract(Duration(days: days));
    final historyFrom = period.isBefore(sessions.last.date) ? sessions.last.date : period;
    return section('Balance', tr.balanceDaysLabel(balanceDays),
        onInfo: () => showBalanceInfo(context),
        highlight: focus?.view == StatsView.balance,
        fold: 'balance',
        summary: off == 0 ? tr.allPairsBalanced : '${tr.hintsCount(off)}${tr.pairsBalanced(pairs.length - off, pairs.length)}', () => [
      BalanceBody(
        pairs,
        recent,
        strengthTrends([for (final s in sessions) if (now.difference(s.date).inDays < 90) s]),
        sessions: sessions,
        from: historyFrom,
        now: now,
        focus: focus?.pair,
      ),
    ]);
  }

  String _muscleGoalKey(Muscle muscle) => 'stats.muscleGoal.${muscle.name}';

  /// Period averages for the bars, calendar-week totals for personal goals.
  Widget musclesSection(List<Session> sessions, double weeks, List<Session> allSessions, DateTime now,
      Map<Muscle, int> goals, ColorScheme c, TextStyle small) {
    final perWeek = {
      for (final e in setsPerSingleMuscle(sessions).entries) e.key: weeks > 0 ? e.value / weeks : 0.0,
    };
    if (goals.isEmpty && perWeek.values.every((v) => v == 0)) return const SizedBox();
    final thisWeek = setsPerMuscleThisWeek(allSessions, now);
    final rows = {..._mainMuscles, ...goals.keys};
    final never = [for (final m in rows) if (perWeek[m] == 0) m.label];
    const referenceMin = 10.0, referenceMax = 20.0;
    final below = [
      for (final m in Muscle.values)
        if (perWeek[m]! > 0 && perWeek[m]! < referenceMin) m.label,
    ];
    final maxSets = [
      25.0,
      ...goals.values.map((goal) => goal.toDouble()),
    ].reduce(max);
    Color muscleColor(double sets) => switch (sets) {
          < 5 => c.referenceAmber.withValues(alpha: .64),
          < referenceMin => c.referenceAmber,
          <= referenceMax => c.referenceGreen,
          _ => c.volumeColor,
        };
    String n(double v) => v == 0 ? '–' : decimal(v.toStringAsFixed(v < 10 ? 1 : 0));
    Widget swatch(double sets, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: muscleColor(sets), borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 4),
          Text(text, style: small),
        ]);
    return section(tr.setsPerMuscle, tr.muscleAvgPerWeek,
        fold: 'muscles',
        onInfo: showMuscleVolumeInfo,
        summary: never.isEmpty ? null : tr.notTrained(never.join(', ')), () => [
      Center(
        child: BodyMap.heat(
          {for (final e in perWeek.entries) if (e.value > 0) e.key: muscleColor(e.value)},
          height: 220,
          onTap: (m) => showMuscle(m, perWeek[m] ?? 0, thisWeek[m]!, sessions),
        ),
      ),
      const SizedBox(height: 4),
      Text(tr.tapMuscle, textAlign: TextAlign.center, style: small),
      const SizedBox(height: 10),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 4, children: [
        swatch(1, tr.under5),
        swatch(5, '5–<10'),
        swatch(referenceMin, '10–20'),
        swatch(referenceMax + 1, tr.over20),
      ]),
      if (below.isNotEmpty || never.isNotEmpty) const SizedBox(height: 12),
      if (below.isNotEmpty) Text(tr.musclesBelowReference(below.join(', ')), style: small),
      if (never.isNotEmpty) Text(tr.notTrained(never.join(', ')), style: small),
      const SizedBox(height: 14),
      Text(tr.muscleBarsHint, style: small),
      const SizedBox(height: 8),
      for (final m in rows)
        InkWell(
          onTap: () => showMuscle(m, perWeek[m]!, thisWeek[m]!, sessions),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SizedBox(width: 118, child: Text(m.label, style: const TextStyle(fontSize: 14))),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    double x(double v) => box.maxWidth * min(v, maxSets) / maxSets;
                    final v = perWeek[m]!;
                    final goal = goals[m];
                    return SizedBox(
                      height: 12,
                      child: Stack(children: [
                        Positioned.fill(
                          child: DecoratedBox(
                              decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(4))),
                        ),
                        // Reference range for hypertrophy.
                        Positioned(
                          left: x(referenceMin),
                          width: x(referenceMax) - x(referenceMin),
                          top: 0,
                          bottom: 0,
                          child: DecoratedBox(
                              decoration: BoxDecoration(color: c.volumeColor.withValues(alpha: .16), borderRadius: BorderRadius.circular(2))),
                        ),
                        Positioned(
                          left: 0,
                          width: x(v),
                          top: 3,
                          bottom: 3,
                          child: DecoratedBox(
                              decoration: BoxDecoration(color: muscleColor(v), borderRadius: BorderRadius.circular(3))),
                        ),
                        if (goal != null)
                          Positioned(
                            left: (x(goal.toDouble()) - 1).clamp(0.0, max(0.0, box.maxWidth - 2)),
                            top: 0,
                            bottom: 0,
                            width: 2,
                            child: ColoredBox(color: c.onSurfaceVariant),
                          ),
                      ]),
                    );
                  }),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    n(perWeek[m]!),
                    textAlign: TextAlign.end,
                    style: small,
                  ),
                ),
              ]),
              if (goals[m] case final goal?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    tr.muscleGoalProgress(_formatMuscleSets(thisWeek[m]!), goal),
                    style: thisWeek[m]! >= goal
                        ? small.copyWith(color: c.personalGoal, fontWeight: FontWeight.w600)
                        : small,
                  ),
                ),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        tr.musclesNote,
        style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
      ),
    ]);
  }

  void showMuscleVolumeInfo() {
    const sources = [
      ('Heaselgrave et al.', 'https://pubmed.ncbi.nlm.nih.gov/30160627/'),
      ('Pelland et al.', 'https://pubmed.ncbi.nlm.nih.gov/41343037/'),
      ('Baz-Valle et al.', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC8884877/'),
    ];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.muscleVolumeInfoTitle),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.muscleVolumeInfoEvidence),
            const SizedBox(height: 12),
            Text(tr.muscleVolumeInfoRange),
            const SizedBox(height: 8),
            Wrap(
              children: [
                for (final (name, url) in sources)
                  TextButton(onPressed: () => launchUrl(Uri.parse(url)), child: Text(name)),
              ],
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.close))],
      ),
    );
  }

  Future<String?> editMuscleGoal(BuildContext context, int? goal) {
    final form = GlobalKey<FormState>();
    var input = goal?.toString() ?? '';
    return showDialog<String>(
      context: context,
      builder: (context) {
        void save() {
          if (form.currentState!.validate()) Navigator.pop(context, input);
        }

        return AlertDialog(
          scrollable: true,
          title: Text(tr.muscleGoal),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: input,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: tr.muscleGoalInput,
                helperText: tr.muscleGoalHelp,
                helperMaxLines: 2,
              ),
              onChanged: (value) => input = value,
              onFieldSubmitted: (_) => save(),
              validator: (value) => value == null || value.isEmpty || (int.tryParse(value) ?? 0) > 0
                  ? null
                  : tr.muscleGoalInvalid,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.cancel)),
            FilledButton(onPressed: save, child: Text(tr.save)),
          ],
        );
      },
    );
  }

  String _formatMuscleSets(double v) => decimal(v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1));

  void showMuscle(Muscle m, double perWeek, double thisWeek, List<Session> sessions) {
    final c = Theme.of(context).colorScheme;
    final exercises = exercisesFor(m, sessions);
    final goalKey = _muscleGoalKey(m);
    var goal = prefs.getInt(goalKey);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, updateSheet) {
          final target = goal;
          final reached = target != null && thisWeek >= target;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                Text(tr.setsPerWeek(_formatMuscleSets(perWeek)), style: TextStyle(color: c.onSurfaceVariant)),
                TextButton.icon(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(target == null ? tr.muscleGoal : tr.muscleGoalValue(target)),
                  onPressed: () async {
                    final value = await editMuscleGoal(context, goal);
                    if (value == null) return;
                    final next = int.tryParse(value);
                    if (next == null) {
                      await prefs.remove(goalKey);
                    } else {
                      await prefs.setInt(goalKey, next);
                    }
                    if (mounted) setState(() {});
                    if (context.mounted) updateSheet(() => goal = next);
                  },
                ),
                if (target != null)
                  Text(tr.muscleGoalProgress(_formatMuscleSets(thisWeek), target)),
                if (reached)
                  Text(tr.muscleGoalReached, style: TextStyle(color: c.personalGoal, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (exercises.isEmpty)
                  Text(tr.noExerciseForMuscle)
                else
                  for (final (name, sets) in exercises)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Expanded(child: Text(name)),
                        Text(tr.setsN(_formatMuscleSets(sets)), style: TextStyle(color: c.onSurfaceVariant)),
                      ]),
                    ),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget? cardioSection(List<Session> sessions, DateTime now, double periodWeeks, ColorScheme c) {
    final weeks = weeklySummary(sessions, now, weeks: periodWeeks.ceil().clamp(4, 26));
    if (!weeks.any((w) => w.$3 > 0)) return null;
    final avg = weeks.fold(0, (n, w) => n + w.$3) / weeks.length;
    return section(tr.cardioPerWeek, tr.minutesTitle,
        fold: 'cardio', openByDefault: false, summary: tr.avgMinPerWeek(avg.round()), () => [
      SizedBox(
        height: 130,
        child: CustomPaint(
          size: Size.infinite,
          painter: BarChart(
            [for (final w in weeks) w.$3.toDouble()],
            [for (final w in weeks) weekLabel(w.$1)],
            hit: c.tertiary,
            miss: c.tertiary,
            label: c.onSurfaceVariant,
          ),
        ),
      ),
    ]);
  }

  /// "12× · Gesamt 7,2 t", cardio "8× · 240 Min · 35 km gesamt", without weight "6× · 18 Sätze".
  static String exerciseLine(List<ExerciseLog> logs) {
    final n = '${logs.length}×';
    final sets = tr.setsCount(logs.fold(0, (s, l) => s + l.setsDone));
    if (logs.last.cardio) {
      final km = logs.fold(0.0, (k, l) => k + (l.km ?? 0));
      return tr.lineCardioTotal(n, cardioLabel(logs.fold<int>(0, (m, l) => m + (l.reps.first ?? 0)), km > 0 ? km : null));
    }
    if (logs.last.timed) {
      final best = logs.map((l) => l.topLoad).reduce(max); // load records of holds, apart from any 1RM
      return best > 0 ? tr.lineSetsUpTo(n, sets, weightLabel(best)) : tr.lineSets(n, sets);
    }
    if (logs.last.weight < 0) return tr.lineSetsLast(n, sets, weightLabel(logs.last.weight));
    if (logs.last.weight == 0) return tr.lineSets(n, sets);
    return tr.lineVolume(n, volumeLabel(logs.fold(0.0, (v, l) => v + l.volume)));
  }
}

enum _ChartMode { percent, deltaKg, weight }

/// The key figures whose course opens below the tiles.
enum _Kpi { perWeek, duration, volume, records }

/// "+4,5", "−2", "0" with one decimal at most.
String signed(double v) {
  final n = (v.abs() * 10).round() / 10;
  final text = n == n.roundToDouble() ? n.toStringAsFixed(0) : decimal(n.toStringAsFixed(1));
  return n == 0 ? '0' : '${v > 0 ? '+' : '−'}$text';
}

/// "2.11." / "11/2"
String weekLabel(DateTime monday) => DateFormat.Md(appLocale.languageCode).format(monday);

/// An estimate shown to the half unit (±0,5).
double roundedKg(double kg) => toKg((shown(kg) * 2).round() / 2);

/// "steigt +4 %", "stabil +1 %", "hängt fest −2 %" for the last four weeks.
class TrendChip extends StatelessWidget {
  final (Trend, double)? trend;
  const TrendChip(this.trend, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = trend;
    if (t == null) return Text(tr.trendNew, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant));
    final (label, bg, fg) = switch (t.$1) {
      Trend.up => (tr.trendRising, c.primaryContainer, c.onPrimaryContainer),
      Trend.down => (tr.trendDeclining, c.surfaceContainerHighest, c.onSurfaceVariant),
      Trend.flat => (tr.trendSteady, c.surfaceContainerHighest, c.onSurfaceVariant),
      Trend.stuck => (tr.trendStuck, c.tertiaryContainer, c.onTertiaryContainer),
    };
    final pct = t.$2.round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (t.$1 == Trend.stuck) ...[Icon(Icons.warning_amber_rounded, size: 13, color: fg), const SizedBox(width: 3)],
        Text('$label ${pct >= 0 ? '+' : '−'}${pct.abs()} %',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
      ]),
    );
  }
}

/// One exercise: switch exercise, period and measure (weight, 1RM, volume), its chart with setbacks
/// and every training of the period.
class ExerciseStats extends StatefulWidget {
  final String name;

  /// Trainings a finding points to: tinted in the list; those without a set of it (left out) named on top.
  final List<DateTime> marked;
  const ExerciseStats(this.name, {super.key, this.marked = const []});

  @override
  State<ExerciseStats> createState() => _ExerciseStatsState();
}

enum _Measure { weight, e1rm, volume, pulse }

class _ExerciseStatsState extends State<ExerciseStats> {
  late String name = widget.name;
  // Wide enough for the marked trainings.
  late int days = widget.marked.every((d) => !d.isBefore(periodStart(statsDays) ?? DateTime(0))) ? statsDays : 0;
  // Holds have no 1RM: their weight is what counts.
  late _Measure measure = store.historyOf(name).lastOrNull?.$2.timed ?? false ? _Measure.weight : _Measure.e1rm;

  /// A training a finding points to, for the exercise it was about.
  bool isMarked(DateTime d) => name == widget.name && widget.marked.contains(d);

  /// Marked trainings without a set of this exercise: left out.
  List<DateTime> skippedOn(List<(DateTime, ExerciseLog)> history) => name != widget.name
      ? const []
      : ([for (final d in widget.marked) if (!history.any((h) => h.$1 == d)) d]..sort());

  /// Repairs a history split by a rename: every training of this exercise goes under another name.
  Future<void> merge() async {
    final candidates = [
      for (final n in store.loggedExercises)
        if (n != name && !store.shareAWorkout(name, n)) n,
    ];
    final target = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(tr.mergeWith(name)),
        children: [
          for (final n in candidates) SimpleDialogOption(onPressed: () => Navigator.pop(context, n), child: Text(n)),
          if (candidates.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(tr.noOtherExercise)),
        ],
      ),
    );
    if (target == null || !mounted) return;
    if (!await confirm(context,
        tr.mergeAsk(name, target))) {
      return;
    }
    await store.renameExercise(name, target);
    if (mounted) setState(() => name = target);
  }

  @override
  Widget build(BuildContext context) {
    final history = store.historyOf(name);
    if (history.lastOrNull?.$2.cardio ?? false) return _cardioStats(context, name, history);
    final c = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final from = periodStart(days);
    final out = setbacks(history);
    final shownHistory = [for (final (i, h) in history.indexed) if (from == null || h.$1.isAfter(from)) (i, h)];
    double value(ExerciseLog l) => switch (measure) {
          _Measure.weight => shown(l.liftedWeight ?? 0),
          _Measure.e1rm => shown(estimated1rm(l)),
          _Measure.volume => shown(l.volume),
          _Measure.pulse => 0,
        };
    // Heart rate: offered once any training has a curve; per training of the period, its pulse.
    final hasPulse = store.sessions.any((s) => s.pulse.isNotEmpty);
    if (!hasPulse && measure == _Measure.pulse) measure = _Measure.e1rm;
    final pulseView = measure == _Measure.pulse;
    final chartHistory = measure == _Measure.e1rm
        ? shownHistory.where((entry) => !entry.$2.$2.incomplete).toList()
        : shownHistory;
    final entries = <PulseEntry>[];
    if (pulseView) {
      final sessionOf = Map<ExerciseLog, Session>.identity();
      for (final s in store.sessions) {
        for (final l in s.exercises) {
          sessionOf[l] = s;
        }
      }
      for (final (_, (d, l)) in shownHistory) {
        final s = sessionOf[l]!;
        entries.add((
          date: d,
          log: l,
          pulse: s.pulse.isEmpty ? null : exercisePulses(s)[l],
          preload: preloadOf(s, l).stage,
        ));
      }
    }
    final pulsePoints = [for (final e in entries) e.pulse?.peak];
    final note = pulseView ? pulseNote(entries) : null;
    final names = _strengthExercises(store.exerciseHistories());
    final colorIndex = max(0, names.indexOf(name)) % 6;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final trend = store.exerciseTrend(history, DateTime.now());
    final best = history.isEmpty ? 0.0 : history.map((h) => estimated1rm(h.$2)).reduce(max);
    return Scaffold(
      appBar: AppBar(title: Text(name), actions: [
        PopupMenuButton<void>(
          tooltip: tr.more,
          itemBuilder: (_) => [PopupMenuItem(onTap: merge, child: Text(tr.mergeMenu))],
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (names.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final n in names)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(n),
                      selected: n == name,
                      onSelected: (_) => setState(() => name = n),
                    ),
                  ),
              ]),
            ),
          if (skippedOn(history) case final skipped when skipped.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.tertiaryContainer.withValues(alpha: .35), borderRadius: BorderRadius.circular(12)),
              child: Text(tr.skippedOn(skipped.map(weekLabel).join(', ')),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
          const SizedBox(height: 12),
          periodPicker(days, (d) => setState(() => days = d)),
          const SizedBox(height: 8),
          SegmentedButton<_Measure>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Measure.weight, label: Text(tr.weight)),
              const ButtonSegment(value: _Measure.e1rm, label: Text('1RM')),
              ButtonSegment(value: _Measure.volume, label: Text(tr.recapVolume)),
              if (hasPulse) ButtonSegment(value: _Measure.pulse, label: Text(tr.measurePulse)),
            ],
            selected: {measure},
            onSelectionChanged: (v) => setState(() => measure = v.single),
          ),
          const SizedBox(height: 16),
          if (!pulseView) Row(children: [
            Expanded(child: Text(tr.bestE1rm(best > 0 ? weightLabel(roundedKg(best)) : '–'),
                style: const TextStyle(fontWeight: FontWeight.w600))),
            if (trend != null || (history.length == 1 && best > 0)) TrendChip(trend),
          ]),
          const SizedBox(height: 12),
          if (shownHistory.isEmpty)
            Text(tr.noTrainingInPeriod, style: small)
          else if (pulseView && pulsePoints.every((p) => p == null))
            Text(tr.pulseNoneInPeriod, style: small)
          else if (pulseView)
            Semantics(
              label: '${tr.measurePulse}: ${tr.pulseBpmSpoken(pulsePoints.lastWhere((p) => p != null)!)}',
              child: SizedBox(
                height: 220,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: ProgressChart(
                    [
                      // Broken where a training has no value: one line per run of measured ones.
                      for (final run in _runs(entries))
                        ChartSeries(name, (dark ? _seriesDark : _seriesLight)[colorIndex], const [], run, const {}, dots: true),
                    ],
                    from ?? shownHistory.first.$2.$1,
                    DateTime.now(),
                    minSpan: 20,
                    grid: c.outlineVariant.withValues(alpha: .5),
                    label: c.onSurfaceVariant,
                    surface: c.surface,
                  ),
                ),
              ),
            )
          else if (chartHistory.isEmpty)
            Text(tr.noCompleteExerciseInPeriod, style: small)
          else
            SizedBox(
              height: 220,
              child: CustomPaint(
                size: Size.infinite,
                painter: ProgressChart(
                  [
                    ChartSeries(
                      name,
                      (dark ? _seriesDark : _seriesLight)[colorIndex],
                      const [],
                      [for (final (_, (d, l)) in chartHistory) (d, value(l))],
                      {for (final (j, (i, _)) in chartHistory.indexed) if (out.contains(i)) j},
                      dots: true,
                    ),
                  ],
                  from ?? chartHistory.first.$2.$1,
                  DateTime.now(),
                  grid: c.outlineVariant.withValues(alpha: .5),
                  label: c.onSurfaceVariant,
                  surface: c.surface,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            switch (measure) {
              _Measure.weight => tr.measureWeightHint(unitLabel),
              _Measure.e1rm => tr.measureE1rmHint(unitLabel),
              _Measure.volume => tr.measureVolumeHint(unitLabel),
              _Measure.pulse => tr.measurePulseHint,
            },
            style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
          ),
          if (note != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.secondaryContainer.withValues(alpha: .5), borderRadius: BorderRadius.circular(12)),
              child: Text(pulseNoteText(note, DateTime.now())),
            ),
          ],
          const Divider(height: 32),
          if (pulseView)
            for (final e in entries.reversed) _pulseRow(e, c)
          else
          for (final (i, (date, log)) in shownHistory.reversed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: isMarked(date) ? 8 : 0),
              tileColor: isMarked(date) ? c.tertiaryContainer.withValues(alpha: .35) : null,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              title: Text('${log.weight != 0 ? '${log.weights.toSet().length == 1 ? weightLabel(log.weight) : log.weights.map(weightNum).join('/')} × ' : ''}${log.reps.map((r) => r ?? '–').join('/')}'),
              subtitle: Text([
                dateLabel(date),
                // Which set the estimate comes from, so the chart point can be traced to a set.
                if (measure == _Measure.e1rm)
                  if (bestSetEstimate(log) case final b?)
                    '${tr.bestSetLabel(b.set.index + 1, weightLabel(b.set.kg), b.set.reps)} → ${weightLabel(roundedKg(b.kg))}',
              ].join(' · ')),
              trailing: out.contains(i)
                  ? Icon(Icons.change_history, color: c.tertiary)
                  : Icon(log.succeeded ? Icons.check_circle : Icons.remove_circle_outline,
                      color: log.succeeded ? c.primary : c.outline),
            ),
        ],
      ),
    );
  }
}

/// The measured trainings in runs without a gap, for a line broken where one has no pulse.
List<List<(DateTime, double)>> _runs(List<PulseEntry> entries) {
  final out = <List<(DateTime, double)>>[[]];
  for (final e in entries) {
    if (e.pulse?.peak case final p?) {
      out.last.add((e.date, p.toDouble()));
    } else if (out.last.isNotEmpty) {
      out.add([]);
    }
  }
  return [for (final r in out) if (r.isNotEmpty) r];
}

/// A training in the heart rate view: "163 bpm · 3×8 mit 80 kg", the coverage when not every set was
/// measured, no record marks.
Widget _pulseRow(PulseEntry e, ColorScheme c) {
  final p = e.pulse;
  final work = pulseWorkLabel(e.log);
  final (title, spoken) = switch (p?.peak) {
    final bpm? => ('${tr.pulseBpm(bpm)} · $work', '${tr.pulseBpmSpoken(bpm)} · $work'),
    _ => ('${tr.pulseNone} · $work', null),
  };
  return ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(title, semanticsLabel: spoken),
    subtitle: Text([
      dateLabel(e.date),
      if (p != null && p.peak != null && !p.complete) tr.pulseCoverage(p.covered, p.sets),
    ].join(' · ')),
    trailing: Icon(e.log.succeeded ? Icons.check_circle : Icons.remove_circle_outline,
        color: e.log.succeeded ? c.primary : c.outline),
  );
}

/// One line of a [ProgressChart]: (date, value) oldest first; [setbacks] are point indexes drawn as
/// triangles.
class ChartSeries {
  final String name;
  final Color color;
  final List<double> dash;
  final List<(DateTime, double)> points;
  final Set<int> setbacks;
  final bool hidden, dots;
  const ChartSeries(this.name, this.color, this.dash, this.points, this.setbacks, {this.hidden = false, this.dots = false});
}

/// Lines over real time (gaps like a holiday stay visible) on one y-axis with a few round ticks.
class ProgressChart extends CustomPainter {
  final List<ChartSeries> series;
  final DateTime from, to;

  /// After the tick labels, e.g. "%".
  final String unit;

  /// Changes around a baseline: ticks with a sign and a stronger zero line.
  final bool signed;

  /// The least the y-axis spans, so small differences don't look large (heart rate).
  final double minSpan;
  final Color grid, label, surface;
  ProgressChart(this.series, this.from, this.to,
      {this.unit = '', this.signed = false, this.minSpan = 1, required this.grid, required this.label, required this.surface});

  @override
  void paint(Canvas canvas, Size size) {
    final visible = series.where((s) => !s.hidden && s.points.isNotEmpty).toList();
    final values = [for (final s in visible) for (final p in s.points) p.$2, if (signed) 0.0];
    if (values.isEmpty) return;
    var lo = values.reduce(min), hi = values.reduce(max);
    if (hi - lo < minSpan) (lo, hi) = ((lo + hi - minSpan) / 2, (lo + hi + minSpan) / 2);
    // Round step giving about four ticks.
    final raw = (hi - lo) / 4;
    final mag = pow(10, (log(raw) / ln10).floor()).toDouble();
    final step = [1, 2, 2.5, 5, 10].map((m) => m * mag).firstWhere((s) => s >= raw);
    lo = (lo / step).floor() * step;
    hi = (hi / step).ceil() * step;

    TextPainter text(String s) => TextPainter(
          text: TextSpan(text: s, style: TextStyle(color: label, fontSize: 10)),
          textDirection: TextDirection.ltr,
        )..layout();
    String tick(double v) {
      final n = v == v.roundToDouble() ? v.toStringAsFixed(0) : decimal(v.toStringAsFixed(1));
      return '${signed && v > 0 ? '+' : ''}$n${unit.isEmpty ? '' : ' $unit'}';
    }

    final left = [for (var v = lo; v <= hi + step / 2; v += step) text(tick(v)).width].reduce(max) + 6;
    const bottom = 16.0, top = 6.0;
    final w = size.width - left - 4, h = size.height - bottom - top;
    final span = max(1, to.difference(from).inHours);
    double x(DateTime d) => left + w * (d.difference(from).inHours / span).clamp(0, 1);
    double y(double v) => top + h * (1 - (v - lo) / (hi - lo));

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var v = lo; v <= hi + step / 2; v += step) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)),
          signed && v.abs() < step / 2 ? (Paint()..color = label.withValues(alpha: .6)) : gridPaint);
      final tp = text(tick(v));
      tp.paint(canvas, Offset(left - 6 - tp.width, y(v) - tp.height / 2));
    }
    // Four dates along the bottom.
    for (var i = 0; i <= 3; i++) {
      final d = from.add(Duration(hours: (span * i / 3).round()));
      final tp = text(weekLabel(d));
      final cx = (x(d) - tp.width / 2).clamp(left, size.width - tp.width);
      tp.paint(canvas, Offset(cx, size.height - tp.height));
    }

    for (final s in visible) {
      final pts = [for (final p in s.points) Offset(x(p.$1), y(p.$2))];
      final line = Paint()
        ..color = s.color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      final path = Path()..addPolygon(pts, false);
      if (s.dash.isEmpty) {
        canvas.drawPath(path, line);
      } else {
        for (final metric in path.computeMetrics()) {
          var d = 0.0, k = 0;
          while (d < metric.length) {
            final len = s.dash[k % s.dash.length];
            if (k.isEven) canvas.drawPath(metric.extractPath(d, d + len), line);
            d += len;
            k++;
          }
        }
      }
      final fill = Paint()..color = s.color;
      if (s.dots || pts.length == 1) {
        for (final p in pts) {
          canvas.drawCircle(p, 3, fill);
        }
      }
      // Setbacks: a triangle with a ring of the background, so it stands out on crossing lines.
      for (final i in s.setbacks) {
        if (i >= pts.length) continue;
        final p = pts[i];
        final tri = Path()
          ..moveTo(p.dx, p.dy - 6)
          ..lineTo(p.dx + 5.5, p.dy + 4)
          ..lineTo(p.dx - 5.5, p.dy + 4)
          ..close();
        canvas.drawPath(
            tri,
            Paint()
              ..color = surface
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3);
        canvas.drawPath(tri, fill);
      }
    }
  }

  @override
  bool shouldRepaint(ProgressChart old) => true;
}

/// The short line in the chart legend, dashed like its series.
class _LegendLine extends CustomPainter {
  final Color color;
  final List<double> dash;
  const _LegendLine(this.color, this.dash);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    final y = size.height / 2;
    if (dash.isEmpty) return canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    var x = 0.0, k = 0;
    while (x < size.width) {
      final len = dash[k % dash.length];
      if (k.isEven) canvas.drawLine(Offset(x, y), Offset(min(x + len, size.width), y), paint);
      x += len;
      k++;
    }
  }

  @override
  bool shouldRepaint(_LegendLine old) => old.color != color;
}

/// Tiny line of the last values, scaled to its own range.
class Sparkline extends CustomPainter {
  final List<double> values;
  final Color color;
  const Sparkline(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(min), hi = values.reduce(max);
    final range = hi - lo == 0 ? 1 : hi - lo;
    final pts = [
      for (final (i, v) in values.indexed)
        Offset(size.width * i / (values.length - 1), 2 + (size.height - 4) * (1 - (v - lo) / range)),
    ];
    canvas.drawPath(
      Path()..addPolygon(pts, false),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(Sparkline old) => old.values != values || old.color != color;
}

/// Bars for e.g. trainings per week: [hit] color when the value reaches [goal] (or always without
/// one), a dashed goal line, the value above each bar and a label below.
class BarChart extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final double? goal;

  /// Bars below [goal] in [miss]; without, [goal] is only a line (an average).
  final bool judge;
  final Color hit, miss, label;
  BarChart(this.values, this.labels,
      {this.goal, this.judge = true, required this.hit, required this.miss, required this.label});

  @override
  void paint(Canvas canvas, Size size) {
    const bottom = 18.0, top = 16.0;
    final top0 = max(values.fold(0.0, max), goal ?? 0);
    final hi = top0 == 0 ? 1 : top0;
    final h = size.height - bottom - top;
    final slot = size.width / values.length;
    final barW = min(28.0, slot * .6);
    double y(double v) => top + h * (1 - v / hi);
    void text(String s, Offset center, {bool bold = false}) {
      final tp = TextPainter(
        text: TextSpan(
            text: s, style: TextStyle(color: label, fontSize: 10, fontWeight: bold ? FontWeight.w600 : FontWeight.w400)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    // Labels on every bar while they fit, else on every n-th (and the last).
    final every = max(1, (36 / slot).ceil());
    for (final (i, v) in values.indexed) {
      final x = slot * i + slot / 2;
      final reached = goal == null || !judge || v >= goal!;
      if (v > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(x - barW / 2, y(v), x + barW / 2, top + h),
              topLeft: const Radius.circular(5), topRight: const Radius.circular(5)),
          Paint()..color = reached ? hit : miss,
        );
        if (slot >= 14) {
          text(v == v.roundToDouble() ? v.toStringAsFixed(0) : decimal(v.toStringAsFixed(1)), Offset(x, y(v) - 8),
              bold: true);
        }
      }
      if ((values.length - 1 - i) % every == 0) text(labels[i], Offset(x, size.height - bottom / 2));
    }
    if (goal case final g?) {
      final paint = Paint()
        ..color = hit.withValues(alpha: .6)
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y(g)), Offset(min(x + 4, size.width), y(g)), paint);
      }
    }
    canvas.drawLine(Offset(0, top + h), Offset(size.width, top + h), Paint()..color = miss);
  }

  @override
  bool shouldRepaint(BarChart old) => true;
}

/// Cardio: minutes per session as the line, over time.
Widget _cardioStats(BuildContext context, String name, List<(DateTime, ExerciseLog)> history) {
  final scheme = Theme.of(context).colorScheme;
  final minutes = history.fold(0, (n, h) => n + (h.$2.reps.first ?? 0));
  return Scaffold(
    appBar: AppBar(title: Text(name)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr.minutesPerTraining, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        SizedBox(
          height: 220,
          child: CustomPaint(
            painter: ProgressChart(
              [
                ChartSeries(name, scheme.tertiary, const [], [for (final h in history) (h.$1, (h.$2.reps.first ?? 0).toDouble())], const {},
                    dots: true),
              ],
              history.first.$1,
              DateTime.now(),
              grid: scheme.outlineVariant.withValues(alpha: .5),
              label: scheme.onSurfaceVariant,
              surface: scheme.surface,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(tr.cardioTotal(tr.minutes(minutes), tr.trainingsCount(history.length))),
        const Divider(height: 32),
        for (final (date, log) in history.reversed)
          ListTile(
            dense: true,
            title: Text(cardioLabel(log.reps.first, log.km)),
            subtitle: Text(dateLabel(date)),
            trailing: Icon(log.succeeded ? Icons.check_circle : Icons.remove_circle_outline,
                color: log.succeeded ? scheme.primary : scheme.outline),
          ),
      ],
    ),
  );
}

