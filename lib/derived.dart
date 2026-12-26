import 'dart:math';

import 'main.dart';
import 'model.dart';
import 'muscles.dart';
import 'training_card.dart';
import 'timing.dart';

/// What [derivedStats] contains, for the AI reading the export.
const derivedFormat = 'derived = statistics FerroLog computed from workouts and sessions at exportedAt; read-only, '
    'recomputed on every export and sync, weights in kg. periods: key figures for the last 30/90/365 days and all '
    '(perWeek = training days per week, several trainings on one day count once, medianMinutes = median training time, volume = kg × reps of sets done, volumeBefore = the same span before, '
    'missing unless the whole span lies after the very first training and has at least half as many training days, recordLifts = lifts '
    'whose heaviest set actually done beat every earlier one, an exercise\'s first training sets no record, a tie none, '
    'a skipped heavier set none). lastWeight / bestWeight = heaviest set actually done. Per week everywhere (perWeek, '
    'setsPerMuscleWeek, balance) divides by the weeks of the period (breaks included), or since the very first training '
    'when that is later, at least 1. exercises: per strength exercise (timed = held for seconds; bodyweight = no added weight; assisted = negative weights, a machine taking weight off, more is less help, no 1RM; '
    'both without 1RM, with repsLast / repsBest = reps or seconds of all sets of a training) e1rm = estimated one-rep '
    'max (Epley per set, kg × (1 + reps / 30), the best set of a complete exercise; before 0.11 it used the heaviest '
    'planned weight and the mean reps), '
    'e1rmNow = best of the latest 4 complete logs. Incomplete exercises still contribute their logged work to volume '
    'but are excluded from 1RM, strength trends and setbacks. trend / trendChangePct: the mean of up to 3 trainings in the '
    'last 28 days (the latest) against up to 3 before (without any before: the first against the latest ones), each training as '
    'the mean over all its sets of the estimated 1RM (reps without load; seconds, times the load if any, for holds). So it can '
    'differ from e1rmNow and e1rmBest, which take the best set. When assistance is involved or only some of these trainings had a load, '
    'the 1RM goes by body weight + signed set weight and only trainings with a body weight count. Missing without a training in the '
    'last 28 days, or fewer than 2 complete logs; comeback sessions marked backoff are left out. '
    'Up = more than +2 %, otherwise stuck = missed reps in at least 2 of the latest 3 eligible trainings, '
    'otherwise down = below −2 %, else flat. setbacks90d counts missed targets with fewer reps than a target already managed at that weight or more, '
    'or missed targets with a 1RM drop of more than 3 % versus the previous complete log when the current weight '
    'is at least as heavy. '
    'next = planned weight for next time. setsPerMuscleWeek: done sets per muscle and week, '
    'helpers counting half (10–20 is a common guide for muscle growth). balance: opposing sides, b against a, '
    'by done sets per week (helpers half), with the guide range (training practice, not a medical limit, the user '
    'can change it) and the side that lags (at least 10 % and one set a week below the guide), over the last 28 days (balance28d); strength90d: rows to bench press and '
    'deadlift to squat by 1RM in percent, the mean of the first up to three trainings of a lift in the window vs. the mean of its last ones '
    '(the strongest lift of each family now). findings: what the app shows the user on the home '
    'card "Dein Training" right now, as switched on in the settings (kind action = something to act on, at most one '
    'piece of training advice at a time; positive = a success of the last training). Balance advice needs at least '
    '6 trainings over 14 days. The weekly goal appears when the current week is nearly over and the goal is still '
    'reachable with one training a day. type weekGoal, skipped (no sets logged in '
    'at least two eligible workouts in 4 weeks), balance, plateau, record, gain, milestone or month; title and evidence as shown (in the unit the user picked, the only place not in kg), '
    'why and advice as in the sheet that actions open, fix = the one-tap change offered (moveUp, dropSet; it never adds '
    'work), source = where the statistics show it (view balance with pair, exercise with the dates marked, weeks, history). minutesTypical / secondsSetToSet: median time an exercise took (setup '
    'included, from the set logged before it to its last set) and from one of its sets to the next (rest plus the set), '
    'from per-set timestamps (sessions[].exercises[].doneAt), latest 10 trainings. workoutMinutesEstimated: the app estimate '
    'per workout. weeks: training days per calendar week (Monday) against goalPerWeek. rirLast / rirLastDate: the latest '
    'reps in reserve answered for an exercise (sessions[].exercises[].rir) and when; missing = no recorded answer.';

/// Statistics for the export: the numbers behind the statistics page, balance and the findings,
/// so an AI doesn't have to recompute them (and get them wrong).
Map<String, dynamic> derivedStats(DateTime now) {
  final sessions = store.sessions;
  double r1(double v) => (v * 10).round() / 10;
  String day(DateTime d) => d.toIso8601String().substring(0, 10);

  Map<String, dynamic> period(int? days) {
    final p = periodStats(sessions, now, days: days);
    return {
      'trainings': p.trainings,
      'perWeek': r1(p.perWeek),
      'volume': p.volume.round(),
      if (p.volumeBefore != null) 'volumeBefore': p.volumeBefore!.round(),
      if (p.typicalDuration != null) 'medianMinutes': p.typicalDuration!.inMinutes,
      'lifts': p.lifts,
      'recordLifts': p.recordLifts,
      if (p.lastRecord case (final name, final kg, final d)?) 'lastRecord': {'exercise': name, 'kg': kg, 'date': day(d)},
    };
  }

  final plannedNext = {
    for (final w in store.workouts)
      for (final e in w.exercises)
        if (!e.cardio && !e.noWeight) e.name: e.weight,
  };
  final histories = store.exerciseHistories();
  final exercises = [
    for (final name in histories.keys.toList()..sort())
      if (histories[name] case final h? when !h.last.$2.cardio)
        () {
          final e1rm = [for (final (_, l) in h) if (!l.incomplete) estimated1rm(l)];
          final bodyweight = h.every((x) => x.$2.weight == 0);
          final assisted = h.any((x) => x.$2.assisted);
          final total = [for (final (_, l) in h) l.reps.fold(0, (n, r) => n + (r ?? 0))];
          final out = setbacks(h);
          final lifted = [for (final (_, l) in h) ?l.liftedWeight]; // sets done, not the planned heaviest
          final trend = store.exerciseTrend(h, now);
          final times = [
            for (final s in sessions)
              for (final l in s.exercises)
                if (l.name == name) ?measured(s, l),
          ].take(10).toList();
          final gaps = [for (final m in times) ...m.gaps.map((g) => g.inSeconds.toDouble())];
          return {
            'name': name,
            if (h.last.$2.timed) 'timed': true,
            if (bodyweight && !assisted) 'bodyweight': true,
            if (assisted) 'assisted': true,
            'trainings': h.length,
            'first': day(h.first.$1),
            'last': day(h.last.$1),
            if (!bodyweight || assisted) 'lastWeight': ?h.last.$2.liftedWeight,
            if ((!bodyweight || assisted) && lifted.isNotEmpty) 'bestWeight': lifted.reduce(max),
            if (!assisted && e1rm.any((v) => v > 0)) ...{
              'e1rmNow': r1(e1rm.reversed.take(4).reduce(max)),
              'e1rmBest': r1(e1rm.reduce(max)),
            } else ...{
              'repsLast': total.last,
              'repsBest': total.reduce(max),
            },
            if (trend != null) 'trend': trend.$1.name,
            if (trend != null) 'trendChangePct': r1(trend.$2),
            'setbacks90d': [for (final i in out) if (now.difference(h[i].$1).inDays <= 90) i].length,
            'next': ?plannedNext[name],
            if (times.isNotEmpty) 'minutesTypical': r1(median([for (final m in times) m.total.inSeconds / 60])),
            if (gaps.isNotEmpty) 'secondsSetToSet': median(gaps).round(),
            if (h.where((x) => x.$2.rir != null).lastOrNull case (final d, final l)) ...{
              'rirLast': l.rir,
              'rirLastDate': day(d),
            },
          };
        }(),
  ];

  Map<String, double> perMuscle(int days) {
    final recent = [for (final s in sessions) if (now.difference(s.date).inDays < days) s];
    final weeks = weeksCoveredBy(sessions, now, days: days);
    return {for (final e in setsPerSingleMuscle(recent).entries) e.key.label: r1(e.value / weeks)};
  }

  final pace = currentPace();
  final recent = [for (final s in sessions) if (now.difference(s.date).inDays < balanceDays) s];
  final weeks = weeksCoveredBy(sessions, now, days: balanceDays);
  return {
    'about': derivedFormat,
    'periods': {'30d': period(30), '90d': period(90), '365d': period(365), 'all': period(null)},
    'exercises': exercises,
    'setsPerMuscleWeek': {'last28d': perMuscle(28), 'last90d': perMuscle(90)},
    'balance28d': [
      for (final b in balances(recent, weeks: weeks))
        {
          'pair': b.title,
          'a': {'group': b.aGroup, 'label': b.a, 'value': r1(b.aValue)},
          'b': {'group': b.bGroup, 'label': b.b, 'value': r1(b.bValue)},
          'ratio': b.ratio.isFinite ? (b.ratio * 100).round() / 100 : null,
          'guide': {'low': b.low, 'high': b.high.isFinite ? b.high : null},
          'lagging': b.lagging,
        },
    ],
    'strength90d': [
      for (final (name, start, current) in strengthTrends([for (final s in sessions) if (now.difference(s.date).inDays < 90) s]))
        {'pair': name, 'startPct': start.round(), 'nowPct': current.round()},
    ],
    'findings': [
      for (final f in openFindings())
        {
          'type': f.type.name,
          'kind': f.kind.name,
          'title': f.title,
          'evidence': f.evidence,
          'why': ?f.why,
          'advice': ?f.advice,
          if (f.fix case final fix?) 'fix': {'action': fix.name, 'exercise': f.exercise, 'workout': f.workout?.name},
          'source': {
            'view': f.source.view.name,
            'pair': ?f.source.pair?.name,
            'exercise': ?f.source.exercise,
            if (f.source.dates.isNotEmpty) 'dates': [for (final d in f.source.dates) day(d)],
          },
        },
    ],
    'goalPerWeek': weeklyGoal.value,
    'workoutMinutesEstimated': {for (final w in store.workouts) w.name: (pace.ofWorkout(w).inSeconds / 60).round()},
    'weeks': [for (final (monday, n, cardio) in weeklySummary(sessions, now, weeks: 12)) {'week': day(monday), 'trainings': n, if (cardio > 0) 'cardioMinutes': cardio}],
  };
}
