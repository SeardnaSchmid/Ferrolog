import 'model.dart';
import 'muscles.dart';

/// What came before an exercise in a training, from the timestamps, not the plan's order (machines
/// taken, the order changes).
enum Preload {
  /// No relevant preload: at most one set before that shared a primary muscle, and the data rules out two.
  none,

  /// At least [preloadMinSets] sets before that shared a primary muscle.
  loaded,

  /// Missing timestamps or muscles could change it, or it changed within the exercise (another exercise
  /// sharing a muscle in between).
  unknown,
}

/// Pilot threshold: sets of other exercises sharing a primary muscle that make an exercise preloaded.
const preloadMinSets = 2;

/// The preload of one exercise in one training; [by] the other exercise with the most such sets
/// ([sets]) before it, for the recap's "after 3 sets of squats".
typedef PreloadInfo = ({Preload stage, String? by, int sets});

const PreloadInfo _unknown = (stage: Preload.unknown, by: null, sets: 0);

/// The preload of [log] in [s]: the sets of other exercises logged before its first set that share a
/// primary muscle with it, each set once. Taken at its first and at its last set; when they differ
/// (an exercise sharing a muscle in between), unknown. [muscles] looks up an exercise's muscles.
PreloadInfo preloadOf(Session s, ExerciseLog log, [Muscles? Function(String)? muscles]) {
  final of = muscles ?? musclesOf;
  final mine = of(log.name)?.$1 ?? 0;
  final (first, last) = (log.doneAt.nonNulls.firstOrNull, log.doneAt.nonNulls.lastOrNull);
  if (mine == 0 || first == null || last == null) return _unknown;
  PreloadInfo at(DateTime t) {
    final per = <String, int>{};
    var uncertain = 0;
    for (final o in s.exercises) {
      if (identical(o, log) || o.cardio) continue;
      final theirs = of(o.name)?.$1 ?? 0;
      for (final (i, r) in o.reps.indexed) {
        if (r == null) continue;
        final done = i < o.doneAt.length ? o.doneAt[i] : null;
        if (done != null && !done.isBefore(t)) continue;
        if (theirs == 0 || done == null) {
          // Unknown muscles before, or a set of a related exercise at an unknown time.
          if (theirs == 0 || theirs & mine != 0) uncertain++;
          continue;
        }
        if (theirs & mine != 0) per[o.name] = (per[o.name] ?? 0) + 1;
      }
    }
    final count = per.values.fold(0, (a, b) => a + b);
    final top = per.entries.fold<MapEntry<String, int>?>(null, (b, x) => b == null || x.value > b.value ? x : b);
    final stage = count >= preloadMinSets
        ? Preload.loaded
        : count + uncertain >= preloadMinSets
            ? Preload.unknown
            : Preload.none;
    return (stage: stage, by: top?.key, sets: top?.value ?? 0);
  }

  final (a, b) = (at(first), at(last));
  return a.stage == b.stage ? a : _unknown;
}
