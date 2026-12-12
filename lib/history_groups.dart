import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';

/// Same-day entries of one workout shown together in History, e.g. a training saved in two parts.
/// Only a view: the trainings stay as they are (IDs, pulse, decisions, snapshots), and the group is
/// a list of session IDs kept on this device under its own key, never in the export. A restore
/// therefore loses it.
class HistoryGroups extends ChangeNotifier {
  static const key = 'history.groups';

  List<List<String>> refs = [];

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    try {
      refs = raw == null
          ? []
          : [for (final g in jsonDecode(raw) as List) [for (final id in g as List) id as String]];
    } catch (_) {
      refs = []; // a broken entry only costs the grouping
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    if (refs.isEmpty) {
      await p.remove(key);
    } else {
      await p.setString(key, jsonEncode(refs));
    }
  }

  Future<void> combine(List<Session> members) {
    final ids = {for (final s in members) s.id};
    refs = [
      for (final g in refs) if (!g.any(ids.contains)) g,
      ids.toList(),
    ];
    return _save();
  }

  Future<void> split(List<Session> members) {
    final ids = {for (final s in members) s.id};
    refs = [for (final g in refs) if (!g.any(ids.contains)) g];
    return _save();
  }

  /// After a restore: the grouping is local and doesn't survive it.
  Future<void> clear() {
    refs = [];
    return _save();
  }

  /// The groups that still hold: members deleted or moved to another day (or workout) drop out, and a
  /// group with fewer than two left is gone. Saves the pruned list when something changed.
  List<List<Session>> live(List<Session> sessions) {
    final (groups, pruned) = liveGroups(refs, sessions);
    if (!listEquals([for (final g in pruned) g.join(',')], [for (final g in refs) g.join(',')])) {
      refs = pruned;
      _persist(); // called while building: no notify, the caller shows the pruned groups already
    }
    return groups;
  }
}

final historyGroups = HistoryGroups();

(int, int, int) _day(DateTime d) => (d.year, d.month, d.day);

/// The groups of [refs] that still hold in [sessions], ordered by date, and the refs to keep.
(List<List<Session>>, List<List<String>>) liveGroups(List<List<String>> refs, List<Session> sessions) {
  final byId = {for (final s in sessions) s.id: s};
  final groups = <List<Session>>[];
  final kept = <List<String>>[];
  for (final g in refs) {
    final present = [for (final id in g) ?byId[id]];
    if (present.isEmpty) continue;
    // The biggest same-day, same-workout part stays; whatever moved away leaves the group.
    final buckets = <(int, int, int, String), List<Session>>{};
    for (final s in present) {
      (buckets[_day(s.date) + s.workoutId] ??= []).add(s);
    }
    final best = buckets.values.reduce((a, b) => b.length > a.length ? b : a)
      ..sort((a, b) => a.date.compareTo(b.date));
    if (best.length < 2) continue;
    groups.add(best);
    kept.add([for (final s in best) s.id]);
  }
  return (groups, kept);
}

extension on (int, int, int) {
  (int, int, int, String) operator +(String w) => ($1, $2, $3, w);
}

/// Same-day entries of one workout in [sessions] not yet grouped, two or more each.
List<List<Session>> combinable(List<Session> sessions, List<List<Session>> groups) {
  final grouped = {for (final g in groups) for (final s in g) s.id};
  final buckets = <(int, int, int, String), List<Session>>{};
  for (final s in sessions) {
    if (grouped.contains(s.id) || s.workoutId.isEmpty) continue;
    (buckets[_day(s.date) + s.workoutId] ??= []).add(s);
  }
  return [
    for (final b in buckets.values)
      if (b.length >= 2) b..sort((a, b) => a.date.compareTo(b.date)),
  ];
}

/// Total time of [members], or null when one has no end or two overlap: then summing would count
/// time twice.
Duration? groupDuration(List<Session> members) {
  final spans = <(DateTime, DateTime)>[];
  for (final s in members) {
    final end = s.finishedAt;
    if (end == null) return null;
    spans.add((s.date, end));
  }
  spans.sort((a, b) => a.$1.compareTo(b.$1));
  for (var i = 1; i < spans.length; i++) {
    if (spans[i].$1.isBefore(spans[i - 1].$2)) return null;
  }
  return spans.fold<Duration>(Duration.zero, (sum, s) => sum + s.$2.difference(s.$1));
}

/// Per exercise over [members], in order of first appearance: sets done and volume (kg).
List<({String name, int sets, double volume, bool cardio})> groupTotals(List<Session> members) {
  final out = <String, ({String name, int sets, double volume, bool cardio})>{};
  for (final s in members) {
    for (final l in s.exercises) {
      final done = l.reps.whereType<int>().where((r) => r > 0).length;
      final prev = out[l.name];
      out[l.name] = (
        name: l.name,
        sets: (prev?.sets ?? 0) + done,
        volume: (prev?.volume ?? 0) + l.volume,
        cardio: l.cardio,
      );
    }
  }
  return out.values.toList();
}
