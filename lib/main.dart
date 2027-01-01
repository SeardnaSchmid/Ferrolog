import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'body_shapes.dart';
import 'derived.dart';
import 'edit.dart';
import 'edit_session.dart';
import 'history_groups.dart';
import 'language.dart';
import 'model.dart';
import 'muscles.dart';
import 'notify.dart';
import 'plan_import.dart';
import 'recap.dart';
import 'session.dart';
import 'settings.dart';
import 'stats.dart';
import 'sync.dart';
import 'training_card.dart';
import 'timing.dart';
import 'units.dart';

late final Store store;
late final GitHubSync sync;
late final SharedPreferences prefs;

/// Trainings per week the streak asks for; set in the settings.
final weeklyGoal = ValueNotifier(3);

/// Selected bottom tab; finishing a training switches back to the workouts.
final homeTab = ValueNotifier(0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() => Stream.value(const LicenseEntryWithLineBreaks(['react-native-body-highlighter'], bodyShapesLicense)));
  store = await Store.open();
  prefs = await SharedPreferences.getInstance();
  loadBalanceGuides();
  weeklyGoal.value = prefs.getInt('streak.perWeek') ?? 3;
  await historyGroups.load();
  language.value = languageFromSetting(prefs.getString('language'));
  await initializeDateFormatting();
  unit.value = unitFromSetting(prefs.getString('unit'), WidgetsBinding.instance.platformDispatcher.locale.countryCode);
  sync = GitHubSync(prefs);
  // Only build the export (with its statistics) when there's somewhere to send it.
  store.onSaved = () {
    if (sync.configured) sync.push(store.exportJson());
  };
  store.exportExtras = analysisExtras;
  // Installs from before the overwrite guard know no sha yet: they keep pushing as long as GitHub holds
  // nothing they lack, else the user decides.
  sync.remoteCovered = store.covers;
  await store.autoFinish();
  initNotifications();
  runApp(const Ferrolog());
}

/// The prompt that goes with the export, in the app's language: German, else English, asking for an
/// answer in the language of [locale].
String analysisPrompt([Locale? locale]) {
  // A language picked in the settings wins over the system's. No binding needed, so tests can export too.
  final l = locale ?? language.value ?? PlatformDispatcher.instance.locale;
  return switch (l.languageCode) {
    'de' => 'Hier sind meine Trainingsdaten aus FerroLog als JSON. Die Felder oben in der Datei:\n'
        '- "instructions": diese Anleitung\n'
        '- "capabilities": was ein FerroLog-Plan kann und was nicht\n'
        '- "planImport": das Format, in dem ich einen Plan zurück in die App übernehme\n'
        '- "derived": Statistiken, die FerroLog berechnet hat (Beschreibung in "derived.about"). Nimm sie als Grundlage.\n'
        '- "format": Beschreibung der Rohdaten ("workouts" = Pläne, "sessions" = Trainings). Prüf die Statistiken '
        'bei Bedarf daran.\n\n'
        '## Schritt 1: Analyse (jetzt)\n'
        '1. Kurzer Überblick: Frequenz, Volumen, welche Übungen steigen, welche stagnieren oder Rückschritte haben.\n'
        '2. Auffälligkeiten: Plateaus und Kraftverlauf (strength90d), Ungleichgewichte (balance28d), vernachlässigte Muskeln, Zusammenhänge mit '
        'Stimmung, Notizen und Umständen (tags), etwa Schlaf oder Stress.\n'
        'In diesem Schritt keine Planänderungen. Hör nach der Analyse auf, frag mich „Soll ich dir eine Optimierung '
        'deines Trainingsplans vorschlagen?“ und warte auf meine Antwort.\n\n'
        '## Schritt 2: Plan (nur wenn ich Ja sage)\n'
        '1. Konkrete Änderungen für die nächsten 4 Wochen: pro Workout Übung, Sätze, Wiederholungen und Gewicht, '
        'jeweils mit einem Satz Begründung. Nur was laut "capabilities" geht.\n'
        '2. Was FerroLog dafür nicht kann, getrennt aufgeführt.\n'
        '3. Zum Schluss genau ein JSON-Codeblock im Format "planImport" (siehe "planImport.about" und '
        '"planImport.example"), damit ich ihn in FerroLog übernehmen kann.\n\n'
        '## Allgemein\n'
        'Die Richtwerte in den Daten stammen aus der Trainingspraxis, keine medizinischen Grenzen. '
        'Antworte auf Deutsch und knapp.',
    _ => 'Here is my training data from FerroLog as JSON. The fields at the top of the file:\n'
        '- "instructions": these instructions\n'
        '- "capabilities": what a FerroLog plan can and can\'t express\n'
        '- "planImport": the format in which I take a plan back into the app\n'
        '- "derived": statistics FerroLog computed (described in "derived.about"). Take them as the basis.\n'
        '- "format": describes the raw data ("workouts" = plans, "sessions" = trainings). Check the statistics '
        'against it where needed.\n\n'
        '## Step 1: analysis (now)\n'
        '1. Short overview: frequency, volume, which exercises are going up, which are stuck or going backwards.\n'
        '2. Things that stand out: plateaus and strength trend (strength90d), imbalances (balance28d), neglected muscles, links with mood, notes and '
        'circumstances (tags), such as sleep or stress.\n'
        'No plan changes in this step. Stop after the analysis, ask me "Shall I suggest an optimised training plan?" '
        'and wait for my answer.\n\n'
        '## Step 2: plan (only if I say yes)\n'
        '1. Concrete changes for the next 4 weeks: per workout exercise, sets, reps and weight, each with one '
        'sentence why. Only what "capabilities" allows.\n'
        '2. What FerroLog can\'t do for it, listed separately.\n'
        '3. Finally exactly one JSON code block in the "planImport" format (see "planImport.about" and '
        '"planImport.example"), so I can take it over into FerroLog.\n\n'
        '## General\n'
        'The guide values in the data come from training practice, not medical limits. Exercise and workout '
        'names are the user\'s own and may be in German. Answer briefly, in the language of my system (${l.toLanguageTag()}).',
  };
}

/// What the export adds for the AI: the prompt, the statistics and what a plan can be changed to.
Map<String, dynamic> analysisExtras() => {
      'instructions': analysisPrompt(),
      'capabilities': capabilities,
      'planImport': planImport,
      'derived': derivedStats(DateTime.now()),
    };

/// Shares all data plus a ready-made prompt, e.g. straight into the Claude app. The prompt also goes to
/// the clipboard: many apps take only the file from a share and drop its text.
Future<void> export() async {
  await Clipboard.setData(ClipboardData(text: analysisPrompt()));
  final name = 'ferrolog-${DateTime.now().toIso8601String().substring(0, 10)}.json';
  final file = XFile.fromData(utf8.encode(store.exportJson()), mimeType: 'application/json', name: name);
  await SharePlus.instance.share(ShareParams(
    files: [file],
    fileNameOverrides: [name],
    text: analysisPrompt(),
  ));
}

class Ferrolog extends StatelessWidget {
  const Ferrolog({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) {
      // Design "FerroLog Final": Material 3 roles from seed #426372.
      // Tertiary (partial sets, rest over) is the design's orange, not the seed's derived hue.
      final light = b == Brightness.light;
      final c = ColorScheme.fromSeed(seedColor: const Color(0xFF426372), brightness: b).copyWith(
        tertiary: Color(light ? 0xFF8B5000 : 0xFFFFB876),
        onTertiary: Color(light ? 0xFFFFFFFF : 0xFF4A2800),
        tertiaryContainer: Color(light ? 0xFFFFDCC0 : 0xFF6A3C00),
        onTertiaryContainer: Color(light ? 0xFF2D1600 : 0xFFFFDCC0),
      );
      return ThemeData(
        colorScheme: c,
        scaffoldBackgroundColor: c.surface,
        appBarTheme: AppBarTheme(backgroundColor: c.surface, scrolledUnderElevation: 0),
        cardTheme: CardThemeData(
          elevation: 0,
          color: c.surfaceContainerLow,
          margin: const EdgeInsets.symmetric(vertical: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: c.outlineVariant.withValues(alpha: .6)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: c.surfaceContainer,
          indicatorColor: c.secondaryContainer,
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: c.primaryContainer,
          foregroundColor: c.onPrimaryContainer,
        ),
      );
    }

    // A new language rebuilds everything: the texts come from the global [tr], not from the context.
    return ValueListenableBuilder(
      valueListenable: language,
      builder: (context, _, _) => MaterialApp(
        title: 'FerroLog',
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        locale: appLocale,
        supportedLocales: L10n.supportedLocales,
        localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
        home: Home(key: ValueKey(appLocale)),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int get tab => homeTab.value;
  set tab(int i) => homeTab.value = i;

  /// Back in the app after a long break: a training left running ends on its own.
  late final lifecycle = AppLifecycleListener(onResume: store.autoFinish);

  @override
  void initState() {
    super.initState();
    lifecycle; // start listening
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // Settings (unit, weekly goal) change what every tab shows.
      listenable: Listenable.merge([store, unit, weeklyGoal, homeTab, findingsVersion]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Logo(),
          actions: [
            Streak(
              weekStreak(store.sessions.map((s) => s.date), DateTime.now(), perWeek: weeklyGoal.value),
              onTap: () => tab = 2, // history highlights the streak weeks
            ),
          ],
        ),
        // Not const: const widgets are skipped on rebuild, so store changes wouldn't show.
        body: [WorkoutList(), StatsPage(), HistoryList(), SyncSettings()][tab],
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The workouts tab shows the running training as its first card; elsewhere this bar.
            if (store.active case final active? when tab != 0) ActiveBar(active),
            NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => tab = i,
              destinations: [
                NavigationDestination(icon: const Icon(Icons.fitness_center), label: tr.navWorkouts),
                NavigationDestination(icon: const Icon(Icons.bar_chart), label: tr.navStats),
                NavigationDestination(icon: const Icon(Icons.history), label: tr.navHistory),
                NavigationDestination(icon: const Icon(Icons.settings_outlined), label: tr.navSettings),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WorkoutList extends StatelessWidget {
  const WorkoutList({super.key});

  @override
  Widget build(BuildContext context) {
    final active = store.active;
    if (store.workouts.isEmpty && active == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr.noWorkoutsYet),
            const SizedBox(height: 16),
            const AddWorkoutButton(),
          ]),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        if (active != null) ...[
          ActiveTrainingCard(active, key: ValueKey(active.id)),
          const SizedBox(height: 12),
        ],
        // What the statistics found; not while training, then only "Fortsetzen" counts.
        if (active == null) TrainingCard(),
        if (active == null) if (store.shareOffer case final offer?) ShareOfferCard(offer, key: ValueKey('share:${offer.name}')),
        if (store.workouts.isNotEmpty) SectionHeader(tr.navWorkouts, ''),
        for (final w in store.workouts) WorkoutCard(w),
        const SizedBox(height: 8),
        const AddWorkoutButton(),
      ],
    );
  }
}

/// Asks once whether an exercise planned alike in several workouts moves its weight in all of them.
class ShareOfferCard extends StatelessWidget {
  final ({String name, List<Workout> workouts, double weight}) offer;
  const ShareOfferCard(this.offer, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr.shareOfferTitle(offer.name), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(tr.shareOfferText(offer.workouts.map((w) => w.name).join(', '), weightLabel(offer.weight)),
              style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(spacing: 8, children: [
              TextButton(onPressed: () => store.declineSharing(offer.name), child: Text(tr.shareOfferNo)),
              FilledButton.tonal(
                  onPressed: () => store.shareWeight(offer.name, offer.workouts), child: Text(tr.shareOfferYes)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Slim "training running" bar above the navigation, for tabs other than Workouts.
class ActiveBar extends StatelessWidget {
  final Session session;
  const ActiveBar(this.session, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.primaryContainer,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionPage(session))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(children: [
            const LiveDot(),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: session.workoutName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  TextSpan(text: tr.workoutRunning),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: Elapsed(session.date, style: TextStyle(color: c.onPrimaryContainer)),
                  ),
                ]),
                style: TextStyle(color: c.onPrimaryContainer),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionPage(session))),
              child: Text(tr.resume),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Pulsing dot that marks something as live.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key});

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .35, end: 1.0).animate(pulse),
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
        ),
      );
}

/// Time since [start] as "18 Min." or "1:05 Std.", refreshed every few seconds.
class Elapsed extends StatelessWidget {
  final DateTime start;
  final TextStyle? style;
  const Elapsed(this.start, {super.key, this.style});

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: Stream.periodic(const Duration(seconds: 5)),
        builder: (context, _) {
          final m = DateTime.now().difference(start).inMinutes;
          return Text(m < 60 ? tr.elapsedMinutes(m) : tr.elapsedHours('${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}'), style: style);
        },
      );
}

/// What's left of a running training, "noch ≈ 25 Min · fertig gegen 19:40", refreshed every few
/// seconds; nothing once every set is done.
class Remaining extends StatefulWidget {
  final Session session;
  final TextStyle? style;
  const Remaining(this.session, {super.key, this.style});

  @override
  State<Remaining> createState() => _RemainingState();
}

class _RemainingState extends State<Remaining> {
  final pace = currentPace(); // from the trainings before this one

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: Stream.periodic(const Duration(seconds: 10)),
        builder: (context, _) => switch (leftLabel(widget.session, pace, DateTime.now())) {
          final text? => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style),
          null => const SizedBox(),
        },
      );
}

/// The rest of a running training, "Pause 1:23" or "Pause angehalten", ticking every second;
/// nothing once it's over, the training page has the signal for that.
class RestLeft extends StatelessWidget {
  final Session session;
  final TextStyle? style;
  const RestLeft(this.session, {super.key, this.style});

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: Stream.periodic(const Duration(seconds: 1)),
        builder: (context, _) {
          final left = session.restLeft(DateTime.now());
          if (left == null) return const SizedBox();
          if (session.restPausedAt != null) return Text(tr.restPaused, style: style);
          if (showPulseRecovery(session, left)) {
            return Text(' · ${tr.stripWaitingForPulse}', style: style);
          }
          if (left <= 0) return const SizedBox();
          return Text(tr.restLeft(clock(left)), style: style);
        },
      );
}

/// Dashed "+ Workout" button at the end of the workout list.
class AddWorkoutButton extends StatelessWidget {
  const AddWorkoutButton({super.key});

  @override
  Widget build(BuildContext context) => DashedAddButton(
        tr.workout,
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditWorkout(Workout(name: '')))),
      );
}

/// Inline "+ label" button with a dashed outline, placed at the end of a list.
class DashedAddButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final double height;
  const DashedAddButton(this.label, this.onTap, {super.key, this.height = 44});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _DashedBorder(c.outline),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: height,
          // Wraps the label under the icon when narrow (the "+ Satz" tile).
          child: Center(
            child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Icon(Icons.add, color: c.primary),
              Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  final Color color;
  _DashedBorder(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)).deflate(.75));
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// The running training on the overview: a compact banner that expands into the full card on tap.
class ActiveTrainingCard extends StatefulWidget {
  final Session session;
  const ActiveTrainingCard(this.session, {super.key});

  @override
  State<ActiveTrainingCard> createState() => _ActiveTrainingCardState();
}

class _ActiveTrainingCardState extends State<ActiveTrainingCard> {
  bool expanded = false;

  void resume() => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionPage(widget.session)));

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final c = Theme.of(context).colorScheme;
    final Widget child;
    if (!expanded) {
      child = Material(
        key: const ValueKey('collapsed'),
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => expanded = true),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Icon(Icons.timer_outlined, color: c.onPrimaryContainer),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(tr.trainingRunning,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.onPrimaryContainer)),
                    Icon(Icons.expand_more, size: 18, color: c.onPrimaryContainer.withValues(alpha: .7)),
                    RestLeft(s,
                        style: TextStyle(
                            fontSize: 15, fontFeatures: const [FontFeature.tabularFigures()], color: c.onPrimaryContainer)),
                  ]),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: tr.runningSince(s.workoutName)),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: Elapsed(s.date, style: TextStyle(fontSize: 13, color: c.onPrimaryContainer)),
                      ),
                    ]),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.onPrimaryContainer),
                  ),
                  Remaining(s, style: TextStyle(fontSize: 13, color: c.onPrimaryContainer.withValues(alpha: .8))),
                ]),
              ),
              FilledButton(onPressed: resume, child: Text(tr.resume)),
            ]),
          ),
        ),
      );
    } else {
      child = OverviewCard(
        key: const ValueKey('expanded'),
        title: s.workoutName,
        live: s,
        timed: {for (final l in s.exercises) if (l.timed) l.name},
        rows: [for (final l in s.exercises) (l.name, l.weights, l.reps, l.targets, null, l.cardio ? l.km ?? l.targetKm : null, l.cardio)],
        onTap: () => setState(() => expanded = false), // tap anywhere to collapse
        headerActions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: tr.discardTraining,
            onPressed: () async {
              if (await confirm(context, tr.discardTrainingAsk)) store.saveActive(null);
            },
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            icon: const Icon(Icons.play_circle_outline),
            label: Text(tr.resumeTraining),
            onPressed: resume,
          ),
        ],
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(duration: const Duration(milliseconds: 150), child: child),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title, trailing;
  const SectionHeader(this.title, this.trailing, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
        Text(trailing, style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    ),
  );
}

/// Opens the exercise editor for [name] in [w] and saves what comes back.
Future<void> editExerciseIn(BuildContext context, Workout w, String name) async {
  final i = w.exercises.indexWhere((e) => e.name == name);
  if (i < 0) return;
  final result = await Navigator.push<Exercise>(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ExerciseEditor(w.exercises[i].copy(), workout: w, taken: {for (final (j, e) in w.exercises.indexed) if (j != i) e.name}),
    ),
  );
  if (result == null || !context.mounted) return;
  if (await transferHistory(context, w, name, result.name)) await store.renameExercise(name, result.name);
  await store.saveWorkout(w.copy()..exercises[i] = result);
}

class WorkoutCard extends StatelessWidget {
  final Workout workout;
  const WorkoutCard(this.workout, {super.key});

  @override
  Widget build(BuildContext context) {
    final last = store.lastSessionOf(workout);
    final c = Theme.of(context).colorScheme;
    // Own exercises with no muscles known don't count in the balance and the muscle map: say so here.
    final unknown = {for (final e in workout.exercises) if (!e.cardio && musclesOf(e.name) == null) e.name};
    // Auto exercises back after a break start lighter; the card shows the weights the training will start with.
    final comeback = {for (final e in workout.exercises) e.name: ?store.comebackOf(e)};
    return OverviewCard(
      title: workout.name,
      timed: {for (final e in workout.exercises) if (e.timed) e.name},
      detail: (name) => !unknown.contains(name)
          ? switch (comeback[name]) {
              final pct? => Text(tr.comebackLighter(pct),
                  style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
              null => null,
            }
          : InkWell(
              onTap: () => editExerciseIn(context, workout, name),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Icon(Icons.help_outline, size: 14, color: c.tertiary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(tr.setMuscles,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.tertiary, fontWeight: FontWeight.w500)),
                  ),
                ]),
              ),
            ),
      subtitle: [
        if (last != null) tr.lastDone(ago(last.date)),
        if (workout.exercises.isNotEmpty) aboutLabel(currentPace().ofWorkout(workout)),
      ].join(' · '),
      rows: [
        for (final e in workout.exercises)
          (e.name, comeback.containsKey(e.name) ? store.comebackWeights(e, comeback[e.name]!) : e.weights,
              List<int?>.filled(e.sets, null), e.repsPerSet, _changes(last, e, showWeight: !comeback.containsKey(e.name)), e.km, e.cardio),
      ],
      headerActions: [
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: tr.edit,
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditWorkout(workout.copy()))),
        ),
        const SizedBox(width: 4),
        FilledButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: Text(tr.start),
          // Starting another training would replace the running one.
          onPressed: workout.exercises.isEmpty || store.active != null
              ? null
              : () {
                  // Persist before opening, so a killed app can resume it.
                  final session = store.startSession(workout);
                  store.saveActive(session);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => SessionPage(session)));
                },
        ),
      ],
    );
  }

  PlanChanges? _changes(Session? last, Exercise e, {required bool showWeight}) {
    if (last == null || e.cardio) return null;
    final log = last.exercises
        .where((l) => identical(planEntryOf(workout, last.exercises, l), e))
        .firstOrNull;
    if (log == null || log.setsDone == 0) return null;

    // The local snapshot compares against the plan, not against a lighter set done on the day.
    // Older/synced sessions have no snapshot. For weight, only compare when the result supports it.
    final before =
        workout.exercises.where((entry) => entry.name == e.name).length == 1
        ? (last.planBefore?[e.name])
        : null;
    final weights = e.weights;
    final targets = e.repsPerSet;
    final beforeWeights =
        before?.setWeights ??
        (before == null
            ? log.weights
            : List.filled(log.weights.length, before.weight));
    final beforeReps =
        before?.auto?['setReps'] as List? ??
        switch (before?.auto?['reps']) {
          final int reps => List.filled(log.targets.length, reps),
          _ => log.targets,
        };
    final fixedDelta = log.succeeded && e.up ? e.increment : !log.succeeded && e.down ? -e.decrement : 0.0;
    final compareWeight = showWeight && (before != null || switch (log.progression) {
      Progression.up || Progression.up2 || Progression.half || Progression.deload => true,
      null => !e.auto && fixedDelta != 0 && weights.length == log.weights.length &&
          weights.indexed.every((entry) => (entry.$2 - log.weights[entry.$1] - fixedDelta).abs() < 1e-6),
      _ => false,
    });
    return (
      weights: {
        if (compareWeight)
          for (final (i, w) in weights.indexed)
            if (i < beforeWeights.length && (w - beforeWeights[i]).abs() > 1e-6)
              i,
      },
      reps: {
        for (final (i, r) in targets.indexed)
          if (i < beforeReps.length && r != beforeReps[i]) i,
      },
    );
  }
}

/// The planned set indexes with a new weight or target after the last workout.
typedef PlanChanges = ({Set<int> weights, Set<int> reps});

/// A workout as compact rows: exercise name left, weight and joined rep pills right.
class OverviewCard extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// (name, weight per set, reps done or null per set, target reps per set, plan changes, km, cardio).
  /// Cardio rows have one "set" whose reps are minutes; they show "25 Min · 5 km" instead of weights.
  /// A weight of 0 is shown as reps only.
  final List<(String, List<double>, List<int?>, List<int>, PlanChanges?, double?, bool)> rows;
  final List<Widget> actions;

  /// Buttons right of the title, the subtitle then under it; e.g. edit and start of a workout.
  final List<Widget> headerActions;

  /// The running training, if this card shows it: highlighted, with elapsed time and progress.
  final Session? live;

  /// Tap anywhere on the card (buttons inside keep their own taps).
  final VoidCallback? onTap;

  /// Small text left of the actions, e.g. mood, body weight and note of a past training.
  final String? footer;

  /// Extra line under an exercise's row, e.g. its weight next time on the recap.
  final Widget? Function(String name)? detail;

  /// A done training: every set as a small tile, reps over weight, below the exercise's name.
  final bool perSet;

  /// Exercises held for a time: their sets show seconds ("30s").
  final Set<String> timed;

  /// With [perSet]: an exercise's peak pulse per set and 1 / -1 where it is clearly above / below usual,
  /// as a third line in its set tiles; null for none.
  final ({List<int?> sets, List<int> dirs})? Function(String name)? setPulse;
  const OverviewCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.rows,
    this.actions = const [],
    this.headerActions = const [],
    this.live,
    this.onTap,
    this.footer,
    this.detail,
    this.perSet = false,
    this.timed = const {},
    this.setPulse,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final line = BorderSide(color: c.outlineVariant.withValues(alpha: .6));
    final live = this.live;
    final done = live?.exercises.fold(0, (n, e) => n + e.setsDone) ?? 0;
    final total = live?.exercises.fold(0, (n, e) => n + e.reps.length) ?? 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: live == null ? null : Color.alphaBlend(c.primaryContainer.withValues(alpha: .45), c.surfaceContainerLow),
      shape: live == null
          ? null
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.primary, width: 2)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (live != null) ...[
                Row(children: [
                  const LiveDot(),
                  const SizedBox(width: 8),
                  Text(tr.running, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: c.primary)),
                  Text(' · ', style: TextStyle(color: c.onSurfaceVariant)),
                  Elapsed(live.date, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  const Spacer(),
                  Text(tr.setsDone(done, total), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.onSurface)),
                  if (onTap != null) Icon(Icons.expand_less, size: 20, color: c.onSurfaceVariant),
                ]),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  backgroundColor: c.surface,
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Remaining(live, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                ),
                const SizedBox(height: 4),
              ],
              if (headerActions.isNotEmpty)
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                    ]),
                  ),
                  ...headerActions,
                ])
              else
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 4),
              for (final (name, weights, reps, targets, changes, km, cardio) in rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(border: Border(bottom: line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (perSet && !cardio)
                    // Name (and detail) left, wrapping if long; sets always right, in two rows when there are many.
                    LayoutBuilder(builder: (context, box) {
                      final pulse = setPulse?.call(name);
                      return Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(name, style: const TextStyle(fontSize: 16)),
                            if (detail?.call(name) case final d?) ...[const SizedBox(height: 2), d],
                          ]),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: box.maxWidth * .7),
                          child: Wrap(alignment: WrapAlignment.end, spacing: 3, runSpacing: 3, children: [
                            for (final (i, r) in reps.indexed)
                              MiniSetTile(r, targets[i], weights[i],
                                  unit: timed.contains(name) ? tr.secondsUnit : '',
                                  pulse: pulse == null ? null : (bpm: pulse.sets.elementAtOrNull(i), dir: pulse.dirs.elementAtOrNull(i) ?? 0)),
                          ]),
                        ),
                      ]);
                    })
                  else
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
                      ),
                      if (cardio)
                        CardioPill(reps.first, targets.first, km)
                      else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (weight, sets) in groupByWeight(weights, changed: changes?.weights ?? const {}))
                            _plannedSetGroup(context, weight, sets, reps, targets, changes,
                                unit: timed.contains(name) ? tr.secondsUnit : ''),
                        ],
                      ),
                    ],
                  ),
                  if (!perSet || cardio) ?detail?.call(name),
                  ]),
                ),
              if (footer != null || actions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: Text(footer ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                ),
                ...actions,
              ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Widget _plannedSetGroup(
  BuildContext context,
  double weight,
  List<int> sets,
  List<int?> reps,
  List<int> targets,
  PlanChanges? changes, {
  required String unit,
}) {
  final c = Theme.of(context).colorScheme;
  final newWeight = changes?.weights.contains(sets.first) ?? false;
  final newReps = {
    for (final (i, set) in sets.indexed)
      if (changes?.reps.contains(set) ?? false) i,
  };
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: newWeight || newReps.isNotEmpty
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        if (weight != 0 || newWeight)
          _withPlanChangeBadge(
            context,
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 30),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: weightNum(weight)),
                      TextSpan(
                        text: ' $unitLabel',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    color: c.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            newWeight,
          ),
        const SizedBox(width: 8),
        RepPills(
          [for (final j in sets) reps[j]],
          [for (final j in sets) targets[j]],
          unit: unit,
          changed: newReps,
        ),
      ],
    ),
  );
}

Widget _withPlanChangeBadge(BuildContext context, Widget value, bool changed) =>
    changed
    ? Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          value,
          Text(
            tr.changeNew,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      )
    : value;

/// Cardio in a card row: "25 Min · 5 km", colored like a set pill (open / done / short).
class CardioPill extends StatelessWidget {
  final int? minutes;
  final int target;
  final double? km;
  const CardioPill(this.minutes, this.target, this.km, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final m = minutes;
    final (bg, fg) = m == null
        ? (c.surface, c.onSurface)
        : m >= target
            ? (c.primary, c.onPrimary)
            : (c.tertiaryContainer, c.onTertiaryContainer);
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.directions_run, size: 16, color: fg),
        const SizedBox(width: 6),
        Text(cardioLabel(m ?? target, km),
            style: TextStyle(fontSize: 14, fontWeight: m == null ? FontWeight.w400 : FontWeight.w600, color: fg)),
      ]),
    );
  }
}

/// Consecutive sets with the same weight, as set indexes, e.g. 72.5: [0, 1], 70: [2].
/// Split equal weights with different change flags so one label never covers an unchanged set.
List<(double, List<int>)> groupByWeight(
  List<double> weights, {
  Set<int> changed = const {},
}) {
  final groups = <(double, List<int>)>[];
  for (final (i, w) in weights.indexed) {
    if (groups.isEmpty ||
        groups.last.$1 != w ||
        changed.contains(i - 1) != changed.contains(i)) {
      groups.add((w, []));
    }
    groups.last.$2.add(i);
  }
  return groups;
}

/// A set on a done training's card: reps on top, colored like a [RepPills] pill, weight below.
class MiniSetTile extends StatelessWidget {
  final int? reps;
  final int target;
  final double weight;
  final String unit; // after the reps, "s" for seconds

  /// A third line with the set's peak pulse ("–" unmeasured), colored and with an arrow when clearly
  /// above (dir 1) or below (-1) usual; null for no line.
  final ({int? bpm, int dir})? pulse;
  const MiniSetTile(this.reps, this.target, this.weight, {super.key, this.unit = '', this.pulse});

  static const double width = 40;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final r = reps;
    final (bg, fg) = r == null
        ? (c.surface, c.onSurfaceVariant)
        : r >= target
            ? (c.primary, c.onPrimary)
            : (c.tertiaryContainer, c.onTertiaryContainer);
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: width,
        child: Column(children: [
          Container(
            height: 30,
            color: bg,
            alignment: Alignment.center,
            child: Text(r == null ? '–' : '$r$unit',
                style: TextStyle(fontSize: 15, fontWeight: r == null ? FontWeight.w400 : FontWeight.w600, color: fg)),
          ),
          if (weight != 0) ...[
            const SizedBox(height: 1),
            Container(
              height: 18,
              color: c.surfaceContainerHigh,
              alignment: Alignment.center,
              child: Text(weightNum(weight),
                  style: TextStyle(fontSize: 11, color: c.onSurfaceVariant, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ],
          if (pulse case (:final bpm, :final dir)?) ...[
            const SizedBox(height: 1),
            Container(
              height: 16,
              color: c.surfaceContainerHigh,
              alignment: Alignment.center,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  bpm == null ? '–' : '$bpm',
                  semanticsLabel: bpm == null ? null : tr.recapSetPulse(bpm),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: dir != 0 ? FontWeight.w700 : FontWeight.w400,
                    color: dir > 0 ? c.tertiary : dir < 0 ? c.primary : c.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (dir != 0)
                  Icon(dir > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 10, color: dir > 0 ? c.tertiary : c.primary),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Sets as a joined row of pills: open sets show the target, logged ones their reps.
class RepPills extends StatelessWidget {
  final List<int?> reps;
  final List<int> targets;
  final String unit; // after each number, "s" for seconds
  final Set<int> changed;
  const RepPills(
    this.reps,
    this.targets, {
    super.key,
    this.unit = '',
    this.changed = const {},
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, r) in reps.indexed)
          if (targets[i] case final target) ...[
            if (i > 0) const SizedBox(width: 2),
            _withPlanChangeBadge(
              context,
              Container(
                constraints: const BoxConstraints(minWidth: 30),
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: r == null
                      ? c.surface
                      : (r >= target ? c.primary : c.tertiaryContainer),
                  borderRadius: BorderRadius.horizontal(
                    left: i == 0 ? const Radius.circular(9) : Radius.zero,
                    right: i == reps.length - 1
                        ? const Radius.circular(9)
                        : Radius.zero,
                  ),
                ),
                child: Text(
                  '${r ?? target}$unit',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: r == null ? FontWeight.w400 : FontWeight.w600,
                    color: r == null
                        ? c.onSurface
                        : (r >= target ? c.onPrimary : c.onTertiaryContainer),
                  ),
                ),
              ),
              changed.contains(i),
            ),
          ],
      ],
    );
  }
}

/// A set as a two-part tile: reps on top (open / done / partial colors), weight below.
class SetTile extends StatelessWidget {
  final int? reps;
  final int target;

  /// Top of a rep range: shows "/5–8".
  final int? targetMax;
  final String weight;
  final bool selected;

  /// The set that's on now, framed.
  final bool current;

  /// After the target ("/30 Min") and after the bottom value (default: the weight unit).
  final String repsUnit;
  final String? weightUnit;

  /// A timed set being held: the seconds left, shown big instead of the reps.
  final String? live;
  final VoidCallback? onTapReps, onTapWeight;

  /// What a screen reader says for the two halves instead of the bare numbers ("Satz 2 von 3, 5 von 5, erledigt").
  final String? repsSemantics, weightSemantics;
  const SetTile({
    super.key,
    required this.reps,
    required this.target,
    this.targetMax,
    required this.weight,
    this.repsUnit = '',
    this.weightUnit,
    this.live,
    this.selected = false,
    this.current = false,
    this.onTapReps,
    this.onTapWeight,
    this.repsSemantics,
    this.weightSemantics,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final r = reps;
    final (bg, fg) = live != null
        ? (c.primaryContainer, c.onPrimaryContainer)
        : r == null
            ? (c.surfaceContainerHigh, c.outline)
            : r >= target
                ? (c.primary, c.onPrimary)
                : (c.tertiaryContainer, c.onTertiaryContainer);
    final radius = BorderRadius.circular(14);
    final top = Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: live ?? r?.toString() ?? '–',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
              TextSpan(
                text: '/$target${targetMax != null && targetMax! > target ? '–$targetMax' : ''}$repsUnit',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: fg.withValues(alpha: .7)),
              ),
            ]),
            style: TextStyle(color: fg),
          );
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: selected ? Border.all(color: c.primary, width: 2) : null,
      ),
      // Drawn over the tile, so it doesn't change its size.
      foregroundDecoration: current
          ? BoxDecoration(borderRadius: radius, border: Border.all(color: c.onSurface, width: 2))
          : null,
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          children: [
            Material(
              color: bg,
              child: InkWell(
                onTap: onTapReps,
                child: Semantics(
                  label: repsSemantics,
                  child: ExcludeSemantics(
                    excluding: repsSemantics != null,
                    child: SizedBox(height: 56, child: Center(child: top)),
                  ),
                ),
              ),
            ),
            SizedBox(height: 2),
            Material(
              color: selected ? c.secondaryContainer : c.surfaceContainer,
              child: InkWell(
                onTap: onTapWeight,
                child: Semantics(
                  label: weightSemantics,
                  child: ExcludeSemantics(
                    excluding: weightSemantics != null,
                    child: SizedBox(
                  height: 36,
                  child: Center(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: weight),
                        if (weightUnit != '')
                          TextSpan(text: ' ${weightUnit ?? unitLabel}', style: TextStyle(fontSize: 11, color: c.onSurfaceVariant)),
                      ]),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: c.onSurface,
                      ),
                    ),
                  ),
                ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Flame badge with the number of weeks trained in a row.
class Streak extends StatelessWidget {
  final int weeks;
  final VoidCallback? onTap;
  const Streak(this.weeks, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final active = weeks > 0;
    return Tooltip(
      message: tr.streakTooltip(tr.weeksCount(weeks), weeklyGoal.value),
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Material(
          color: active ? c.tertiaryContainer : c.surfaceContainerHigh,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Container(
              height: 36,
              padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.local_fire_department, size: 22, color: active ? c.tertiary : c.outline),
                const SizedBox(width: 2),
                Text('$weeks',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: active ? c.onTertiaryContainer : c.onSurfaceVariant)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ferrolog wordmark: a ring in a rounded square, "log" in primary.
class Logo extends StatelessWidget {
  const Logo({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(8)),
        child: CustomPaint(painter: _PlatePainter(plate: c.primaryContainer, cut: c.primary)),
      ),
      const SizedBox(width: 9),
      Text.rich(
        TextSpan(children: [const TextSpan(text: 'Ferro'), TextSpan(text: 'Log', style: TextStyle(color: c.primary))]),
        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -.4, color: c.onSurface),
      ),
    ]);
  }
}

/// Tri-grip weight plate, same geometry as the app icon (72-unit view of the 108dp grid, centre 36).
class _PlatePainter extends CustomPainter {
  const _PlatePainter({required this.plate, required this.cut});
  final Color plate, cut;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 72, c = size.center(Offset.zero);
    canvas.drawCircle(c, 24 * u, Paint()..color = plate);
    final slot = Paint()
      ..color = cut
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..strokeCap = StrokeCap.round;
    for (final a in [-90, 30, 150]) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: 16 * u), (a - 32) * pi / 180, 64 * pi / 180, false, slot);
    }
    canvas.drawCircle(c, 6 * u, Paint()..color = cut);
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.plate != plate || old.cut != cut;
}

/// "02.11.2026" / "11/2/2026"
String dateLabel(DateTime d) => DateFormat(tr.dateFormat, appLocale.languageCode).format(d);

/// "Montag, 2. November" / "Monday, November 2"
String dayLabel(DateTime d) => DateFormat.MMMMEEEEd(appLocale.languageCode).format(d);

/// "November" / "November"
String monthLabel(DateTime d) => DateFormat.LLLL(appLocale.languageCode).format(d);

String ago(DateTime d, [DateTime? at]) {
  final now = at ?? DateTime.now();
  // In UTC every day has 24 hours; a local one has 23 when the clocks go forward, which inDays drops.
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  return switch (days) { <= 0 => tr.today, 1 => tr.yesterday, _ => tr.daysAgo(days) };
}

/// Month calendar with training days marked; below it the month's (or the tapped day's) trainings.
class HistoryList extends StatefulWidget {
  const HistoryList({super.key});

  @override
  State<HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<HistoryList> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? day;

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    historyGroups.addListener(_changed);
  }

  @override
  void dispose() {
    historyGroups.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (store.sessions.isEmpty) return Center(child: Text(tr.noTrainingsYet));
    final c = Theme.of(context).colorScheme;
    final inMonth = <Session>[];
    final countsByDay = <(int, int, int), int>{};
    final year = month.year, monthNumber = month.month;
    for (final session in store.sessions) {
      final date = session.date;
      final dayKey = (date.year, date.month, date.day);
      if (dayKey.$1 == year && dayKey.$2 == monthNumber) inMonth.add(session);
      countsByDay.update(dayKey, (count) => count + 1, ifAbsent: () => 1);
    }
    final shown = day == null ? inMonth : inMonth.where((s) => sameDay(s.date, day!)).toList();
    final first = month.subtract(Duration(days: month.weekday - 1)); // Monday on or before the 1st
    final today = DateTime.now();
    final goal = weeklyGoal.value;
    final streak = streakWeeks(store.sessions.map((s) => s.date), today, perWeek: goal);
    final monday = mondayOf(today);
    final thisWeek = trainingDays([for (final s in store.sessions) if (mondayOf(s.date) == monday) s.date]).length;

    Widget cell(DateTime d) {
      // Days of the neighbouring months show their trainings too (dimmed), so a streak week
      // spanning two months doesn't look empty.
      final count = countsByDay[(d.year, d.month, d.day)] ?? 0;
      final other = d.month != month.month;
      var (bg, fg) = count == 0
          ? (Colors.transparent, other ? c.outlineVariant : c.onSurfaceVariant)
          : count == 1
              ? (c.secondaryContainer, c.onSecondaryContainer)
              : (c.primary, c.onPrimary);
      if (other && count > 0) (bg, fg) = (bg.withValues(alpha: .45), fg.withValues(alpha: .7));
      final selected = day != null && sameDay(d, day!);
      return Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: selected || sameDay(d, today)
                ? BorderSide(color: selected ? c.primary : c.onSurface, width: selected ? 2.5 : 1.5)
                : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: count == 0
                ? null
                : () => setState(() {
                      if (other) month = DateTime(d.year, d.month); // jump to that month, day selected
                      day = selected ? null : d;
                    }),
            child: SizedBox(
              height: 44,
              child: Center(
                child: Text('${d.day}',
                    style: TextStyle(
                        fontSize: 17, color: fg, fontWeight: count > 0 ? FontWeight.w600 : FontWeight.w400)),
              ),
            ),
          ),
        ),
      );
    }

    // Same-day parts of one workout the user combined: shown under one header, still saved one by one.
    final groups = historyGroups.live(store.sessions);
    final groupOf = {for (final g in groups) for (final m in g) m.id: g};
    final groupAt = <String, List<Session>>{}; // header above the group's first card shown
    final combineAt = <String, List<Session>>{}; // offer above the first of same-day parts
    final seen = <List<Session>>{};
    for (final s in shown) {
      if (groupOf[s.id] case final g? when seen.add(g)) groupAt[s.id] = g;
    }
    for (final parts in combinable(shown, groups)) {
      combineAt[shown.firstWhere(parts.contains).id] = parts;
    }

    Widget card(Session s) => OverviewCard(
        title: s.workoutName,
        subtitle: dayLabel(s.date),
        rows: [for (final l in s.exercises) (l.name, l.weights, l.reps, l.targets, null, l.cardio ? l.km ?? l.targetKm : null, l.cardio)],
        perSet: true,
        timed: {for (final l in s.exercises) if (l.timed) l.name},
        // Time taken and the reserve answered after the last set.
        detail: (name) => switch ([
          ?timeTaken(s, name),
          if (s.exercises.where((l) => l.name == name).firstOrNull case final log? when log.rir != null)
            rirLabel(log.rir!, timed: log.timed),
        ]) {
          [] => null,
          final parts => Text(parts.join(' · '), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
        },
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecapPage(s))),
        footer: [
          if (s.mood case final m?) const ['😣', '😐', '😄'][m - 1],
          if (s.bodyWeight case final kg?) weightLabel(kg),
          for (final t in s.tags) '${noteTags[t] ?? ''} ${tagLabel(t)}'.trim(),
          if (s.note case final n?) '„$n“',
        ].join(' · '),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: tr.edit,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditSessionPage(s))),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: tr.delete,
            onPressed: () async {
              final ok = await confirm(
                  context,
                  tr.deleteTrainingAsk(dateLabel(s.date)) + (store.movesPlan(s) ? tr.deleteTrainingMovesPlan : ''));
              if (ok) store.deleteSession(s);
            },
          ),
        ],
      );

    Widget groupHeader(List<Session> g) {
      final total = groupDuration(g);
      return Container(
        margin: const EdgeInsets.only(top: 8, bottom: 2),
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(color: c.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.link, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${g.first.workoutName} · ${tr.combinedHeader(g.length)}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                  [timeRanges(g), total == null ? tr.combinedOverlap : durationLabel(total)].join(' · '),
                  style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ]),
          ),
          TextButton(onPressed: () => historyGroups.split(g), child: Text(tr.ungroup)),
        ]),
      );
    }

    void go(int delta) => setState(() {
          month = DateTime(month.year, month.month + delta);
          day = null;
        });

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      children: [
        if (streak.isNotEmpty || thisWeek > 0)
          Container(
            margin: const EdgeInsets.only(top: 4, bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(color: c.tertiaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(Icons.local_fire_department, color: c.tertiary, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    streak.isEmpty
                        ? tr.streakGoal(goal)
                        : tr.streakWeeks(tr.weeksCount(streak.length), goal),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.onTertiaryContainer),
                  ),
                  Text(
                    thisWeek >= goal
                        ? tr.streakWeekDone(thisWeek, goal)
                        : (streak.isEmpty ? tr.streakWeekOpen : tr.streakWeekOpenKeep)(
                            thisWeek, goal, tr.trainingsCount(goal - thisWeek)),
                    style: TextStyle(fontSize: 13, color: c.onTertiaryContainer.withValues(alpha: .8)),
                  ),
                ]),
              ),
            ]),
          ),
        Row(children: [
          const SizedBox(width: 6),
          Expanded(
            child: Text('${monthLabel(month)}${month.year == today.year ? '' : ' ${month.year}'}',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
          ),
          // Back to the current month; hidden while it's already shown.
          if (month.year != today.year || month.month != today.month || day != null)
            TextButton(
              onPressed: () => setState(() {
                month = DateTime(today.year, today.month);
                day = null;
              }),
              child: Text(tr.todayButton),
            ),
          IconButton.filledTonal(icon: const Icon(Icons.chevron_left), tooltip: tr.previousMonth, onPressed: () => go(-1)),
          IconButton.filledTonal(
            icon: const Icon(Icons.chevron_right),
            tooltip: tr.nextMonth,
            onPressed: month.year == today.year && month.month == today.month ? null : () => go(1),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          // Narrow weekday names from a known Monday: M D M D F S S / M T W T F S S.
          for (final w in [for (var i = 0; i < 7; i++) DateFormat('EEEEE', appLocale.languageCode).format(DateTime(2024, 1, 1 + i))])
            Expanded(
              child: Center(child: Text(w, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))),
            ),
        ]),
        const SizedBox(height: 4),
        for (var week = 0; week < 6; week++)
          if (first.add(Duration(days: week * 7)).month == month.month || week == 0)
            // Weeks of the current streak get an orange band.
            Container(
              decoration: streak.contains(DateTime(first.year, first.month, first.day + week * 7))
                  ? BoxDecoration(
                      color: c.tertiaryContainer.withValues(alpha: .6), borderRadius: BorderRadius.circular(17))
                  : null,
              child: Row(children: [
                for (var i = 0; i < 7; i++)
                  // DateTime(…, day + n) rather than add(), so DST switches don't shift the date.
                  Expanded(child: cell(DateTime(first.year, first.month, first.day + week * 7 + i))),
              ]),
            ),
        SectionHeader(
          day == null
              ? tr.trainingsInMonth(
                  tr.trainingsOnDays(tr.trainingsCount(inMonth.length), {for (final s in inMonth) dayKey(s.date)}.length),
                  monthLabel(month))
              : '${dayLabel(day!)} · ${tr.trainingsCount(shown.length)}',
          '',
        ),
        for (final s in shown) ...[
          if (combineAt[s.id] case final members?)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.merge_type),
                label: Text(tr.combineInHistory),
                onPressed: () => combineDialog(context, members),
              ),
            ),
          if (groupAt[s.id] case final g?) groupHeader(g),
          if (groupOf.containsKey(s.id))
            Padding(padding: const EdgeInsets.only(left: 14), child: card(s))
          else
            card(s),
        ],
      ],
    );
  }
}

(int, int, int) dayKey(DateTime d) => (d.year, d.month, d.day);

String hourMinute(DateTime d) => DateFormat.Hm(appLocale.languageCode).format(d.toLocal());

/// "9:00–9:40, 10:05–10:30"; a part without an end shows its start only.
String timeRanges(List<Session> parts) => [
      for (final s in parts) s.finishedAt == null ? hourMinute(s.date) : '${hourMinute(s.date)}–${hourMinute(s.finishedAt!)}',
    ].join(', ');

/// Preview of the parts, their times and what was done in all, then the user confirms.
Future<void> combineDialog(BuildContext context, List<Session> parts) async {
  final total = groupDuration(parts);
  final small = TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr.combineTitle(parts.first.workoutName)),
      content: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          for (final s in parts)
            Text('${s.finishedAt == null ? hourMinute(s.date) : '${hourMinute(s.date)}–${hourMinute(s.finishedAt!)}'}'
                ' · ${tr.exercisesCount(s.exercises.length)}'),
          Text(total == null ? tr.combinedOverlap : durationLabel(total), style: small),
          const Divider(height: 20),
          for (final t in groupTotals(parts))
            Text([t.name, tr.setsCount(t.sets), if (!t.cardio && t.volume > 0) volumeLabel(t.volume)].join(' · ')),
          const SizedBox(height: 12),
          Text(tr.combineNote, style: small),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.combineConfirm)),
      ],
    ),
  );
  if (ok == true) await historyGroups.combine(parts);
}

Future<bool> confirm(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.yes)),
        ],
      ),
    ) ??
    false;
