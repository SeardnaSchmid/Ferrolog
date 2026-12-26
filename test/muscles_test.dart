import 'package:ferrolog/main.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/muscles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('catalogue: every exercise has defaults and muscles, every name finds just one', () {
    expect(exerciseCatalogue.length, greaterThan(90));
    final seen = <String, String>{};
    for (final name in [...exerciseCatalogue.keys, ...cardioCatalogue.keys]) {
      if (exerciseCatalogue.containsKey(name)) expect(defaultMuscles(name), isNotNull, reason: name);
      for (final n in [name, ...?exerciseAliases[name]]) {
        expect(seen[searchKey(n)] ?? name, name, reason: '$n: $name and ${seen[searchKey(n)]}');
        seen[searchKey(n)] = name;
      }
    }
    expect(searchExercises('farmer', exerciseCatalogue.keys), ['Farmers Walk']);
    expect(defaultMuscles("Farmer's Walk")!.$1, Muscle.forearms.bit | Muscle.traps.bit);
  });

  test('muscles: own choice, catalogue, databases, word parts; secondary counts half', () async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    expect(musclesOf('Kreuzheben')!.$1, Muscle.lowerBack.bit | Muscle.hamstrings.bit | Muscle.glutes.bit,
        reason: 'catalogue');
    expect(musclesOf('deadlift'), musclesOf('Kreuzheben'), reason: 'catalogue alias');
    expect(musclesIn(musclesOf('Frontkniebeuge')!.$1), contains(Muscle.quadriceps), reason: 'from the databases');
    expect(musclesOf('Barbell Shrug')!.$1 & Muscle.traps.bit, isNonZero, reason: 'free-exercise-db name');
    expect(musclesOf('Meine Spezial-Curls'), (Muscle.biceps.bit, 0), reason: 'word part');
    expect(musclesOf('Meditation'), isNull);

    final dips = (Muscle.chest.bit, Muscle.triceps.bit);
    await setMuscles('Dips', dips);
    expect(musclesOf('dips'), dips);
    final reopened = await Store.open();
    expect(reopened.muscles['Dips'], {'primary': ['chest'], 'secondary': ['triceps']}, reason: 'in the training data');
    await setMuscles('Dips', defaultMuscles('Dips')!); // back to the default: nothing stored
    expect(store.muscles, isEmpty);

    final s = Session(workoutId: 'w', workoutName: 'A', exercises: [
      ExerciseLog(name: 'Bankdrücken', weight: 60, targetReps: 5, reps: [5, 5, null]), // 2 sets
      ExerciseLog(name: 'Laufen', weight: 0, targetReps: 30, reps: [30], cardio: true),
    ]);
    final sets = setsPerSingleMuscle([s]);
    expect(sets[Muscle.chest], 2);
    expect(sets[Muscle.triceps], 1, reason: 'secondary: half');
    expect(sets[Muscle.quadriceps], 0, reason: 'cardio does not count');
    expect(exercisesFor(Muscle.triceps, [s]), [('Bankdrücken', 1.0)]);
  });

  test('weekly muscle sets reset at local Monday midnight and ignore future entries', () {
    final monday = DateTime(2026, 11, 2);
    Session bench(DateTime date, int sets) => Session(
          workoutId: 'w',
          workoutName: 'A',
          date: date,
          exercises: [ExerciseLog(name: 'Bankdrücken', weight: 60, targetReps: 5, reps: List.filled(sets, 5))],
        );
    final sessions = [
      bench(monday.subtract(const Duration(seconds: 1)), 8),
      bench(monday.toUtc(), 3),
      bench(monday.add(const Duration(hours: 2)), 5),
    ];
    final sets = setsPerMuscleThisWeek(sessions, monday.add(const Duration(hours: 1)));
    expect(sets[Muscle.chest], 3);
    expect(sets[Muscle.triceps], 1.5);
    expect(setsPerMuscleThisWeek(sessions, DateTime(2026, 11, 9))[Muscle.chest], 0);
  });

  // Uses the store from the test above (it can only be set once), with no own muscle choices left.
  test('balance: six pairs by sets, helpers and presses half, own guide values; strength as a course', () async {
    Session s(List<ExerciseLog> logs, [int daysAgo = 0]) =>
        Session(workoutId: 'w', workoutName: 'A', exercises: logs, date: DateTime(2026, 11, 8).subtract(Duration(days: daysAgo)));
    ExerciseLog log(String name, double kg, [int sets = 3]) =>
        ExerciseLog(name: name, weight: kg, targetReps: 5, reps: List.filled(sets, 5));
    final sessions = [
      s([log('Bankdrücken', 100), log('Langhantelrudern', 60), log('Kniebeuge', 100), log('Kreuzheben', 120, 1)]),
      s([log('Bankdrücken', 90), log('Kurzhantel-Bankdrücken', 40)]),
    ];
    final b = {for (final x in balances(sessions)) x.pair: x};
    final flat = b[Pair.pushPullFlat]!;
    expect((flat.aValue, flat.bValue, flat.lagging), (9, 3, 'Oberer Rücken'), reason: 'every chest press, rows pull');
    expect((b[Pair.rearDelts]!.aValue, b[Pair.rearDelts]!.bValue, b[Pair.rearDelts]!.lagging), (4.5, 1.5, null),
        reason: 'presses and rows count half for the delts; less than a set a week short of 50 %');
    expect((b[Pair.quadsHamstrings]!.aValue, b[Pair.quadsHamstrings]!.bValue), (3.5, 2.5),
        reason: 'helpers count half: squat and deadlift each help the other side');
    expect(b[Pair.quadsHamstrings]!.lagging, isNull, reason: '71 % is above 60 %');
    expect((b[Pair.rotators]!.aValue, b[Pair.rotators]!.lagging), (4.5, 'Außenrotation'), reason: 'nothing rotates outwards');
    expect((b[Pair.core]!.aValue, b[Pair.core]!.bValue, b[Pair.core]!.lagging), (0, 4, 'Bauch'),
        reason: 'squat and rows count half, deadlift counts as primary');
    await setMuscles('Farmers Walk', (Muscle.forearms.bit, Muscle.lowerBack.bit));
    final coreSessions = [...sessions, s([log('Farmers Walk', 44)])];
    final core = balances(coreSessions).firstWhere((b) => b.pair == Pair.core);
    expect(core.bValue, 5.5);
    expect(core.bValue, setsPerSingleMuscle(coreSessions)[Muscle.lowerBack]);
    await setMuscles('Farmers Walk', defaultMuscles('Farmers Walk')!);
    expect(b.containsKey(Pair.pushPullOverhead), isFalse, reason: 'nothing pressed overhead, no pull-ups');

    final overhead = balances([s([log('Schulterdrücken', 50, 5), log('Klimmzüge', 0)])]);
    final o = {for (final x in overhead) x.pair: x};
    expect((o[Pair.pushPullOverhead]!.aValue, o[Pair.pushPullOverhead]!.bValue, o[Pair.pushPullOverhead]!.lagging),
        (5, 3, 'Latissimus'));
    expect(balances([s([log('Bizepscurls', 20)])]), isEmpty, reason: 'nothing to compare');
    expect(sideOf(Pair.rotators, 'Face Pulls'), 1);
    expect(sideOf(Pair.rearDelts, 'Face Pulls'), 1);

    // Own guide values, kept in the settings.
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await setBalanceGuide(Pair.pushPullFlat, .3, 1.5);
    expect(balances(sessions).firstWhere((x) => x.pair == Pair.pushPullFlat).lagging, isNull, reason: '33 % within 30–150 %');
    balanceGuides.value = {};
    loadBalanceGuides();
    expect(guideOf(Pair.pushPullFlat), (.3, 1.5));
    await setBalanceGuide(null);
    expect(guideOf(Pair.pushPullFlat), (1, 1.5));

    // Strength: the first up to three trainings against the last ones, both as a mean.
    final trend = strengthTrends([
      for (var i = 0; i < 4; i++) s([log('Bankdrücken', 100), log('Langhantelrudern', 65)], i * 2),
      for (var i = 0; i < 4; i++) s([log('Bankdrücken', 80), log('Langhantelrudern', 60)], 60 + i * 2),
    ]);
    expect(trend.single.$1, 'Rudern : Bankdrücken');
    expect((trend.single.$2.round(), trend.single.$3.round()), (75, 65));
    final short = strengthTrends([
      s([log('Bankdrücken', 100), log('Langhantelrudern', 55)]),
      s([log('Bankdrücken', 80), log('Langhantelrudern', 45)], 14),
    ]);
    expect((short.single.$2.round(), short.single.$3.round()), (56, 55));
    final steady = strengthTrends([
      for (final (i, kg) in [97.0, 103.0, 100.0, 100.0, 103.0, 97.0].indexed)
        s([log('Bankdrücken', kg), log('Langhantelrudern', 60)], i * 7),
    ]);
    expect(steady.single.$2, closeTo(steady.single.$3, 1e-9), reason: 'ups and downs around the same level are no gain');
    final swapped = strengthTrends([
      s([log('Bankdrücken eng', 120), log('Bankdrücken', 100), log('Langhantelrudern', 60)]),
      s([log('Bankdrücken', 100), log('Langhantelrudern', 60)], 7),
    ]);
    expect(swapped.single.$2, closeTo(swapped.single.$3, 1e-9), reason: 'another lift does not count as progress');
  });

  test('balance: a side falls behind only a tenth and a set a week below the guide', () {
    int? lag(double a, double b) => Balance(Pair.pushPullFlat, a, b).laggingSide; // 100–150 %
    expect(lag(5, 4.75), isNull, reason: '20 against 19 sets in four weeks');
    expect(lag(5, 4.1), isNull, reason: 'less than a set a week short');
    expect(lag(5, 4), 1);
    expect(lag(15, 13.6), isNull, reason: 'more than a set, less than a tenth');
    expect(lag(15, 13), 1);
    expect(lag(10, 16), isNull);
    expect(lag(10, 17), 0);
  });

  test('balance guides have two inclusive limits and upgrade older minimum-only guides', () async {
    expect(Pair.values.every((pair) => pair.high.isFinite && pair.low < pair.high), isTrue);
    final pair = Pair.rotators;
    for (final (sets, lagging) in [(0.0, 1), (2.0, null), (4.0, null), (5.0, 0)]) {
      expect(Balance(pair, 4, sets).laggingSide, lagging);
    }

    addTearDown(() => setBalanceGuide(null));
    await prefs.setString('balance.guides', '{"rotators":[0.7,null],"rearDelts":[2,null],"core":[0.8,1.4]}');
    loadBalanceGuides();
    expect(guideOf(pair), (.7, 1.0), reason: 'the custom minimum survives');
    expect(guideOf(Pair.rearDelts), (2.0, 2.05), reason: 'a high custom minimum still has a usable range');
    expect(guideOf(Pair.core), (.8, 1.4), reason: 'existing bounded guides stay as saved');
  });

  test('balance history uses trailing windows and leaves gaps when neither side trained', () {
    final now = DateTime(2026, 11, 24, 12);
    DateTime ago(int days) => now.subtract(Duration(days: days));
    ExerciseLog log(String name, {bool cardio = false, bool skipped = false}) =>
        ExerciseLog(name: name, weight: 60, targetReps: 5, reps: [5, 5, skipped ? null : 5], cardio: cardio);
    Session session(int days, List<ExerciseLog> exercises) =>
        Session(workoutId: 'w', workoutName: 'A', date: ago(days), exercises: exercises);
    final sessions = [
      session(-1, [log('Langhantelrudern')]),
      session(0, [log('Bankdrücken', skipped: true), log('Langhantelrudern', cardio: true)]),
      session(14, [log('Bankdrücken')]),
      session(28, [log('Langhantelrudern')]),
      session(70, [log('Langhantelrudern')]),
    ];

    final history = Map.fromEntries(
      balanceHistory(Pair.pushPullFlat, sessions, ago(70), now).map((point) => MapEntry(point.$1, point.$2)),
    );
    expect(history.keys, [for (var days = 70; days >= 0; days -= 7) ago(days)]);
    expect(history[ago(70)]!.laggingSide, isNull, reason: 'only upper back, but three sets in four weeks are too few');
    expect(history[ago(42)], isNull, reason: 'exactly 28 days back is outside the window');
    expect(history[ago(14)]!.ratio, 1);
    expect(history[ago(14)]!.laggingSide, isNull);
    expect(history[now]!.aValue, 1.25, reason: 'only five completed strength sets count over four weeks');
    expect(history[now]!.laggingSide, 1, reason: 'cardio and future workouts stay outside the sample');
    final short = balanceHistory(Pair.pushPullFlat, sessions, ago(3), now);
    expect(short.map((point) => point.$1), [ago(3), now]);
    expect(short.first.$2!.ratio, 1, reason: 'the window includes sessions before the displayed period');
  });

  test('balance guides have two inclusive limits and upgrade older minimum-only guides', () async {
    expect(Pair.values.every((pair) => pair.high.isFinite && pair.low < pair.high), isTrue);
    final pair = Pair.rotators;
    for (final (sets, lagging) in [(0.0, 1), (2.0, null), (4.0, null), (5.0, 0)]) {
      expect(Balance(pair, 4, sets).laggingSide, lagging);
    }

    addTearDown(() => setBalanceGuide(null));
    await prefs.setString('balance.guides', '{"rotators":[0.7,null],"rearDelts":[2,null],"core":[0.8,1.4]}');
    loadBalanceGuides();
    expect(guideOf(pair), (.7, 1.0), reason: 'the custom minimum survives');
    expect(guideOf(Pair.rearDelts), (2.0, 2.05), reason: 'a high custom minimum still has a usable range');
    expect(guideOf(Pair.core), (.8, 1.4), reason: 'existing bounded guides stay as saved');
  });

  test('balance history uses trailing windows and leaves gaps when neither side trained', () {
    final now = DateTime(2026, 11, 24, 12);
    DateTime ago(int days) => now.subtract(Duration(days: days));
    ExerciseLog log(String name, {bool cardio = false, bool skipped = false}) =>
        ExerciseLog(name: name, weight: 60, targetReps: 5, reps: [5, 5, skipped ? null : 5], cardio: cardio);
    Session session(int days, List<ExerciseLog> exercises) =>
        Session(workoutId: 'w', workoutName: 'A', date: ago(days), exercises: exercises);
    final sessions = [
      session(-1, [log('Langhantelrudern')]),
      session(0, [log('Bankdrücken', skipped: true), log('Langhantelrudern', cardio: true)]),
      session(14, [log('Bankdrücken')]),
      session(28, [log('Langhantelrudern')]),
      session(70, [log('Langhantelrudern')]),
    ];

    final history = Map.fromEntries(
      balanceHistory(Pair.pushPullFlat, sessions, ago(70), now).map((point) => MapEntry(point.$1, point.$2)),
    );
    expect(history.keys, [for (var days = 70; days >= 0; days -= 7) ago(days)]);
    expect(history[ago(70)]!.laggingSide, isNull, reason: 'only upper back, but three sets in four weeks are too few');
    expect(history[ago(42)], isNull, reason: 'exactly 28 days back is outside the window');
    expect(history[ago(14)]!.ratio, 1);
    expect(history[ago(14)]!.laggingSide, isNull);
    expect(history[now]!.aValue, 1.25, reason: 'only five completed strength sets count over four weeks');
    expect(history[now]!.laggingSide, 1, reason: 'cardio and future workouts stay outside the sample');
    final short = balanceHistory(Pair.pushPullFlat, sessions, ago(3), now);
    expect(short.map((point) => point.$1), [ago(3), now]);
    expect(short.first.$2!.ratio, 1, reason: 'the window includes sessions before the displayed period');
  });
}
