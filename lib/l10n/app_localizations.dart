import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In de, this message translates to:
  /// **'FerroLog'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @trainingsCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Training} other{{n} Trainings}}'**
  String trainingsCount(int n);

  /// No description provided for @syncNoFileYet.
  ///
  /// In de, this message translates to:
  /// **'Auf GitHub liegt noch keine {path}.'**
  String syncNoFileYet(Object path);

  /// No description provided for @syncRestored.
  ///
  /// In de, this message translates to:
  /// **'Von GitHub wiederhergestellt'**
  String get syncRestored;

  /// No description provided for @syncOverwriteMore.
  ///
  /// In de, this message translates to:
  /// **'Auf GitHub liegen mehr Trainings ({theirs}) als hier ({ours}). Wirklich überschreiben? Der alte Stand bleibt nur in der Git-Historie des Repos.'**
  String syncOverwriteMore(Object theirs, Object ours);

  /// No description provided for @settingsTraining.
  ///
  /// In de, this message translates to:
  /// **'Training'**
  String get settingsTraining;

  /// No description provided for @settingsSound.
  ///
  /// In de, this message translates to:
  /// **'Ton'**
  String get settingsSound;

  /// No description provided for @settingsSoundHint.
  ///
  /// In de, this message translates to:
  /// **'Countdown und langer Ton, wenn die Pause bei 0 ankommt'**
  String get settingsSoundHint;

  /// No description provided for @settingsVibrate.
  ///
  /// In de, this message translates to:
  /// **'Vibration'**
  String get settingsVibrate;

  /// No description provided for @settingsVibrateHint.
  ///
  /// In de, this message translates to:
  /// **'Bei jedem Ton mitvibrieren, auch ohne Ton'**
  String get settingsVibrateHint;

  /// No description provided for @settingsAutoFinish.
  ///
  /// In de, this message translates to:
  /// **'Automatisch beenden'**
  String get settingsAutoFinish;

  /// No description provided for @settingsAutoFinishHint.
  ///
  /// In de, this message translates to:
  /// **'Nach 30 Min ohne Aktivität endet das Training beim letzten Satz'**
  String get settingsAutoFinishHint;

  /// No description provided for @settingsKeepScreenOn.
  ///
  /// In de, this message translates to:
  /// **'Bildschirm anlassen'**
  String get settingsKeepScreenOn;

  /// No description provided for @settingsKeepScreenOnHint.
  ///
  /// In de, this message translates to:
  /// **'Während des Trainings geht das Display nicht aus'**
  String get settingsKeepScreenOnHint;

  /// No description provided for @settingsShowWhenLocked.
  ///
  /// In de, this message translates to:
  /// **'Über dem Sperrbildschirm zeigen'**
  String get settingsShowWhenLocked;

  /// No description provided for @settingsShowWhenLockedHint.
  ///
  /// In de, this message translates to:
  /// **'Während des Trainings ohne Entsperren auf die Pause schauen'**
  String get settingsShowWhenLockedHint;

  /// No description provided for @settingsAskRir.
  ///
  /// In de, this message translates to:
  /// **'Reserve abfragen'**
  String get settingsAskRir;

  /// No description provided for @settingsAskRirHint.
  ///
  /// In de, this message translates to:
  /// **'Nach dem letzten Satz einer Übung: Wie viele Wiederholungen gingen noch? Hilft bei Plateaus. Übungen im Auto-Modus fragen immer'**
  String get settingsAskRirHint;

  /// No description provided for @settingsLeadIn.
  ///
  /// In de, this message translates to:
  /// **'Vorlauf bei Zeitübungen'**
  String get settingsLeadIn;

  /// No description provided for @settingsLeadInHint.
  ///
  /// In de, this message translates to:
  /// **'Zeit zum Aufnehmen der Gewichte, bevor die Sekunden zählen'**
  String get settingsLeadInHint;

  /// No description provided for @settingsHome.
  ///
  /// In de, this message translates to:
  /// **'Startseite'**
  String get settingsHome;

  /// No description provided for @settingsTasks.
  ///
  /// In de, this message translates to:
  /// **'Hinweise zum Training'**
  String get settingsTasks;

  /// No description provided for @settingsTasksHint.
  ///
  /// In de, this message translates to:
  /// **'Wenn die Statistik etwas findet: Übungen ohne geloggte Sätze, Balance, Plateau, Wochenziel'**
  String get settingsTasksHint;

  /// No description provided for @settingsInsights.
  ///
  /// In de, this message translates to:
  /// **'Erfolge'**
  String get settingsInsights;

  /// No description provided for @settingsInsightsHint.
  ///
  /// In de, this message translates to:
  /// **'Rekorde, Fortschritt und Meilensteine des letzten Trainings'**
  String get settingsInsightsHint;

  /// No description provided for @settingsStreak.
  ///
  /// In de, this message translates to:
  /// **'Serie'**
  String get settingsStreak;

  /// No description provided for @settingsStreakHint.
  ///
  /// In de, this message translates to:
  /// **'Trainings pro Woche, damit die Woche für deine Serie zählt'**
  String get settingsStreakHint;

  /// No description provided for @settingsLanguage.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In de, this message translates to:
  /// **'System ({name})'**
  String settingsLanguageSystem(Object name);

  /// No description provided for @settingsUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit'**
  String get settingsUnit;

  /// No description provided for @settingsUnitAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch ({unit})'**
  String settingsUnitAuto(Object unit);

  /// No description provided for @settingsUnitHint.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert wird immer in kg, Umrechnung nur für die Anzeige.'**
  String get settingsUnitHint;

  /// No description provided for @settingsData.
  ///
  /// In de, this message translates to:
  /// **'Daten'**
  String get settingsData;

  /// No description provided for @settingsExport.
  ///
  /// In de, this message translates to:
  /// **'An KI senden / exportieren'**
  String get settingsExport;

  /// No description provided for @settingsExportHint.
  ///
  /// In de, this message translates to:
  /// **'Alle Daten als JSON, auch die Hinweise zu Übungen; der Analyse-Prompt kommt in die Zwischenablage'**
  String get settingsExportHint;

  /// No description provided for @settingsExportDone.
  ///
  /// In de, this message translates to:
  /// **'Prompt kopiert: im Chat einfügen, falls er fehlt'**
  String get settingsExportDone;

  /// No description provided for @settingsRestore.
  ///
  /// In de, this message translates to:
  /// **'Von GitHub wiederherstellen'**
  String get settingsRestore;

  /// No description provided for @settingsRestoreHint.
  ///
  /// In de, this message translates to:
  /// **'Trainings und Pläne aus {repo} holen, nach einer Neuinstallation oder vom anderen Gerät'**
  String settingsRestoreHint(Object repo);

  /// No description provided for @settingsRestoreNoSync.
  ///
  /// In de, this message translates to:
  /// **'Erst unten GitHub-Sync einrichten'**
  String get settingsRestoreNoSync;

  /// No description provided for @settingsPlanImport.
  ///
  /// In de, this message translates to:
  /// **'Plan von KI übernehmen'**
  String get settingsPlanImport;

  /// No description provided for @settingsPlanImportHint.
  ///
  /// In de, this message translates to:
  /// **'JSON-Block aus dem Chat einfügen, mit Vorschau vor dem Speichern'**
  String get settingsPlanImportHint;

  /// No description provided for @aboutTitle.
  ///
  /// In de, this message translates to:
  /// **'Über FerroLog'**
  String get aboutTitle;

  /// No description provided for @aboutVersion.
  ///
  /// In de, this message translates to:
  /// **'Version'**
  String get aboutVersion;

  /// No description provided for @aboutVersionLoading.
  ///
  /// In de, this message translates to:
  /// **'Wird geladen …'**
  String get aboutVersionLoading;

  /// No description provided for @aboutVersionUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Nicht verfügbar'**
  String get aboutVersionUnavailable;

  /// No description provided for @aboutVersionBuild.
  ///
  /// In de, this message translates to:
  /// **'{version} (Build {build})'**
  String aboutVersionBuild(String version, String build);

  /// No description provided for @aboutVersionCopy.
  ///
  /// In de, this message translates to:
  /// **'Version kopieren'**
  String get aboutVersionCopy;

  /// No description provided for @aboutVersionCopied.
  ///
  /// In de, this message translates to:
  /// **'Version kopiert'**
  String get aboutVersionCopied;

  /// No description provided for @aboutVersionCopyFailed.
  ///
  /// In de, this message translates to:
  /// **'Version konnte nicht kopiert werden.'**
  String get aboutVersionCopyFailed;

  /// No description provided for @aboutLicenses.
  ///
  /// In de, this message translates to:
  /// **'Open-Source-Lizenzen'**
  String get aboutLicenses;

  /// No description provided for @aboutSources.
  ///
  /// In de, this message translates to:
  /// **'Daten- & Grafikquellen'**
  String get aboutSources;

  /// No description provided for @aboutWger.
  ///
  /// In de, this message translates to:
  /// **'wger-Mitwirkende · Übungsnamen und Muskelzuordnungen. Für FerroLog normalisiert und teilweise neu zugeordnet. CC BY-SA 3.0/4.0 oder CC0, je nach Eintrag.'**
  String get aboutWger;

  /// No description provided for @aboutFreeExercises.
  ///
  /// In de, this message translates to:
  /// **'Übungsnamen und Muskelzuordnungen · Unlicense (gemeinfrei)'**
  String get aboutFreeExercises;

  /// No description provided for @aboutBodyShapes.
  ///
  /// In de, this message translates to:
  /// **'Körperkarte, an FerroLogs Muskeln angepasst · © 2022 ELABBASSI Hicham · MIT'**
  String get aboutBodyShapes;

  /// No description provided for @aboutSourceOpenFailed.
  ///
  /// In de, this message translates to:
  /// **'Quelle konnte nicht geöffnet werden.'**
  String get aboutSourceOpenFailed;

  /// No description provided for @syncTitle.
  ///
  /// In de, this message translates to:
  /// **'GitHub-Sync'**
  String get syncTitle;

  /// No description provided for @syncIntro.
  ///
  /// In de, this message translates to:
  /// **'FerroLog speichert deine Trainingsdaten als ferrolog.json in einem privaten GitHub-Repo. Dort kann deine KI sie lesen. FerroLog bekommt nur Zugriff auf diese eine Datei in dem Repo, das du freigibst.'**
  String get syncIntro;

  /// No description provided for @syncEnterCode.
  ///
  /// In de, this message translates to:
  /// **'Gib diesen Code auf GitHub ein (ist schon kopiert):'**
  String get syncEnterCode;

  /// No description provided for @syncThenBack.
  ///
  /// In de, this message translates to:
  /// **'Danach einfach zurück in die App wechseln.'**
  String get syncThenBack;

  /// No description provided for @syncLogin.
  ///
  /// In de, this message translates to:
  /// **'Mit GitHub anmelden'**
  String get syncLogin;

  /// No description provided for @syncConnected.
  ///
  /// In de, this message translates to:
  /// **'Mit GitHub verbunden'**
  String get syncConnected;

  /// No description provided for @syncLogout.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get syncLogout;

  /// No description provided for @syncStepRepo.
  ///
  /// In de, this message translates to:
  /// **'Daten-Repo anlegen'**
  String get syncStepRepo;

  /// No description provided for @syncStepRepoHint.
  ///
  /// In de, this message translates to:
  /// **'Privates Repo „ferrolog-data“ auf GitHub erstellen'**
  String get syncStepRepoHint;

  /// No description provided for @syncRepoDescription.
  ///
  /// In de, this message translates to:
  /// **'FerroLog+Trainingsdaten'**
  String get syncRepoDescription;

  /// No description provided for @syncStepAccess.
  ///
  /// In de, this message translates to:
  /// **'FerroLog Zugriff geben'**
  String get syncStepAccess;

  /// No description provided for @syncStepAccessHint.
  ///
  /// In de, this message translates to:
  /// **'„Only select repositories“ → ferrolog-data wählen'**
  String get syncStepAccessHint;

  /// No description provided for @syncFindsRepo.
  ///
  /// In de, this message translates to:
  /// **'Danach zurück in die App wechseln, FerroLog findet das Repo dann selbst.'**
  String get syncFindsRepo;

  /// No description provided for @sync404.
  ///
  /// In de, this message translates to:
  /// **'Zeigt GitHub beim Installieren eine 404? Dann Schritt 2 am PC öffnen: github.com/apps/{slug}/installations/new'**
  String sync404(Object slug);

  /// No description provided for @syncRepo.
  ///
  /// In de, this message translates to:
  /// **'Repo'**
  String get syncRepo;

  /// No description provided for @syncPickRepo.
  ///
  /// In de, this message translates to:
  /// **'Repo auswählen'**
  String get syncPickRepo;

  /// No description provided for @syncAnotherRepo.
  ///
  /// In de, this message translates to:
  /// **'Weiteres Repo freigeben'**
  String get syncAnotherRepo;

  /// No description provided for @syncNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt synchronisieren'**
  String get syncNow;

  /// No description provided for @syncResolve.
  ///
  /// In de, this message translates to:
  /// **'Konflikt lösen'**
  String get syncResolve;

  /// No description provided for @syncLastOn.
  ///
  /// In de, this message translates to:
  /// **'{count}, letztes am {date}'**
  String syncLastOn(Object count, Object date);

  /// No description provided for @syncDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Daten auf GitHub'**
  String get syncDialogTitle;

  /// No description provided for @syncDialogUnreadable.
  ///
  /// In de, this message translates to:
  /// **'Auf GitHub: nicht lesbar. {problem}'**
  String syncDialogUnreadable(Object problem);

  /// No description provided for @syncDialogRemote.
  ///
  /// In de, this message translates to:
  /// **'Auf GitHub: {count}'**
  String syncDialogRemote(Object count);

  /// No description provided for @syncDialogLocal.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät: {count}'**
  String syncDialogLocal(Object count);

  /// No description provided for @syncDialogRestoreAll.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen holt Trainings und Pläne von GitHub.'**
  String get syncDialogRestoreAll;

  /// No description provided for @syncDialogRestoreKeep.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen holt Trainings und Pläne von GitHub und behält die Trainings, die nur hier sind.'**
  String get syncDialogRestoreKeep;

  /// No description provided for @syncDialogPlansHere.
  ///
  /// In de, this message translates to:
  /// **'Hier neuer trainiert, dieser Plan bleibt: {names}'**
  String syncDialogPlansHere(String names);

  /// No description provided for @syncDialogPlansThere.
  ///
  /// In de, this message translates to:
  /// **'Plan kommt von GitHub: {names}'**
  String syncDialogPlansThere(String names);

  /// No description provided for @syncOverwrite.
  ///
  /// In de, this message translates to:
  /// **'GitHub überschreiben'**
  String get syncOverwrite;

  /// No description provided for @languageName.
  ///
  /// In de, this message translates to:
  /// **'Deutsch'**
  String get languageName;

  /// No description provided for @dateFormat.
  ///
  /// In de, this message translates to:
  /// **'dd.MM.yyyy'**
  String get dateFormat;

  /// No description provided for @minutes.
  ///
  /// In de, this message translates to:
  /// **'{n} Min'**
  String minutes(Object n);

  /// No description provided for @navWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Workouts'**
  String get navWorkouts;

  /// No description provided for @navStats.
  ///
  /// In de, this message translates to:
  /// **'Statistik'**
  String get navStats;

  /// No description provided for @navHistory.
  ///
  /// In de, this message translates to:
  /// **'Verlauf'**
  String get navHistory;

  /// No description provided for @navSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get navSettings;

  /// No description provided for @noWorkoutsYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Workouts. Leg eins an.'**
  String get noWorkoutsYet;

  /// No description provided for @workoutRunning.
  ///
  /// In de, this message translates to:
  /// **' läuft · '**
  String get workoutRunning;

  /// No description provided for @resume.
  ///
  /// In de, this message translates to:
  /// **'Fortsetzen'**
  String get resume;

  /// No description provided for @elapsedMinutes.
  ///
  /// In de, this message translates to:
  /// **'{n} Min.'**
  String elapsedMinutes(Object n);

  /// No description provided for @elapsedHours.
  ///
  /// In de, this message translates to:
  /// **'{time} Std.'**
  String elapsedHours(Object time);

  /// No description provided for @restPaused.
  ///
  /// In de, this message translates to:
  /// **' · Pause angehalten'**
  String get restPaused;

  /// No description provided for @restLeft.
  ///
  /// In de, this message translates to:
  /// **' · Pause {time}'**
  String restLeft(Object time);

  /// No description provided for @workout.
  ///
  /// In de, this message translates to:
  /// **'Workout'**
  String get workout;

  /// No description provided for @trainingRunning.
  ///
  /// In de, this message translates to:
  /// **'Training läuft'**
  String get trainingRunning;

  /// No description provided for @runningSince.
  ///
  /// In de, this message translates to:
  /// **'{name} · seit '**
  String runningSince(Object name);

  /// No description provided for @discardTraining.
  ///
  /// In de, this message translates to:
  /// **'Training verwerfen'**
  String get discardTraining;

  /// No description provided for @discardTrainingAsk.
  ///
  /// In de, this message translates to:
  /// **'Training verwerfen? Nichts wird gespeichert.'**
  String get discardTrainingAsk;

  /// No description provided for @resumeTraining.
  ///
  /// In de, this message translates to:
  /// **'Fortsetzen'**
  String get resumeTraining;

  /// No description provided for @comebackLighter.
  ///
  /// In de, this message translates to:
  /// **'Nach der Pause {pct} % leichter zum Einstieg'**
  String comebackLighter(Object pct);

  /// No description provided for @setMuscles.
  ///
  /// In de, this message translates to:
  /// **'Muskeln festlegen, sonst fehlt sie in der Statistik'**
  String get setMuscles;

  /// No description provided for @lastDone.
  ///
  /// In de, this message translates to:
  /// **'zuletzt {when}'**
  String lastDone(Object when);

  /// No description provided for @edit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get edit;

  /// No description provided for @start.
  ///
  /// In de, this message translates to:
  /// **'Starten'**
  String get start;

  /// No description provided for @running.
  ///
  /// In de, this message translates to:
  /// **'LÄUFT'**
  String get running;

  /// No description provided for @setsDone.
  ///
  /// In de, this message translates to:
  /// **'{done}/{total} Sätze'**
  String setsDone(Object done, Object total);

  /// No description provided for @weeksCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Woche} other{{n} Wochen}}'**
  String weeksCount(int n);

  /// No description provided for @streakTooltip.
  ///
  /// In de, this message translates to:
  /// **'{weeks} in Folge mindestens {goal, plural, =1{1 Training} other{{goal} Trainings}} pro Woche'**
  String streakTooltip(Object weeks, int goal);

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'heute'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In de, this message translates to:
  /// **'gestern'**
  String get yesterday;

  /// No description provided for @daysAgo.
  ///
  /// In de, this message translates to:
  /// **'vor {n} Tagen'**
  String daysAgo(Object n);

  /// No description provided for @noTrainingsYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Trainings geloggt.'**
  String get noTrainingsYet;

  /// No description provided for @streakGoal.
  ///
  /// In de, this message translates to:
  /// **'Ziel: {goal, plural, =1{1 Training} other{{goal} Trainings}} pro Woche'**
  String streakGoal(int goal);

  /// No description provided for @streakWeeks.
  ///
  /// In de, this message translates to:
  /// **'{weeks} in Folge · {goal, plural, =1{1 Training} other{{goal} Trainings}} pro Woche'**
  String streakWeeks(Object weeks, int goal);

  /// No description provided for @streakWeekDone.
  ///
  /// In de, this message translates to:
  /// **'Diese Woche geschafft ({done}/{goal} Trainings). Weiter so!'**
  String streakWeekDone(Object done, Object goal);

  /// No description provided for @streakWeekOpen.
  ///
  /// In de, this message translates to:
  /// **'Diese Woche {done}/{goal} Trainings · noch {left}'**
  String streakWeekOpen(Object done, Object goal, Object left);

  /// No description provided for @streakWeekOpenKeep.
  ///
  /// In de, this message translates to:
  /// **'Diese Woche {done}/{goal} Trainings · noch {left}, um die Serie zu halten'**
  String streakWeekOpenKeep(Object done, Object goal, Object left);

  /// No description provided for @todayButton.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get todayButton;

  /// No description provided for @previousMonth.
  ///
  /// In de, this message translates to:
  /// **'Voriger Monat'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In de, this message translates to:
  /// **'Nächster Monat'**
  String get nextMonth;

  /// No description provided for @trainingsInMonth.
  ///
  /// In de, this message translates to:
  /// **'{count} im {month}'**
  String trainingsInMonth(Object count, Object month);

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @deleteTrainingAsk.
  ///
  /// In de, this message translates to:
  /// **'Training vom {date} löschen?'**
  String deleteTrainingAsk(Object date);

  /// No description provided for @deleteTrainingMovesPlan.
  ///
  /// In de, this message translates to:
  /// **' Die Plan-Gewichte gehen auf den Stand davor zurück.'**
  String get deleteTrainingMovesPlan;

  /// No description provided for @yes.
  ///
  /// In de, this message translates to:
  /// **'Ja'**
  String get yes;

  /// No description provided for @secondsUnit.
  ///
  /// In de, this message translates to:
  /// **'s'**
  String get secondsUnit;

  /// No description provided for @progUp.
  ///
  /// In de, this message translates to:
  /// **'Ziel erreicht'**
  String get progUp;

  /// No description provided for @progUp2.
  ///
  /// In de, this message translates to:
  /// **'viel Reserve, doppelter Schritt'**
  String get progUp2;

  /// No description provided for @progHalf.
  ///
  /// In de, this message translates to:
  /// **'2× am Limit, halber Schritt'**
  String get progHalf;

  /// No description provided for @progLimit.
  ///
  /// In de, this message translates to:
  /// **'Gewicht gehalten'**
  String get progLimit;

  /// No description provided for @progBridge.
  ///
  /// In de, this message translates to:
  /// **'erst mehr Wiederholungen'**
  String get progBridge;

  /// No description provided for @progRange.
  ///
  /// In de, this message translates to:
  /// **'erst alle Wiederholungen'**
  String get progRange;

  /// No description provided for @progMiss.
  ///
  /// In de, this message translates to:
  /// **'Ziel nicht in allen Sätzen erreicht'**
  String get progMiss;

  /// No description provided for @progReset.
  ///
  /// In de, this message translates to:
  /// **'2× nicht geschafft, Wiederholungen zurück'**
  String get progReset;

  /// No description provided for @progBadDay.
  ///
  /// In de, this message translates to:
  /// **'schlechter Tag, zählt nicht'**
  String get progBadDay;

  /// No description provided for @progPain.
  ///
  /// In de, this message translates to:
  /// **'Schmerzen: Gewicht bleibt. Kommt es wieder, lass die Übung prüfen.'**
  String get progPain;

  /// No description provided for @progDeload.
  ///
  /// In de, this message translates to:
  /// **'Nach {fails} Trainings ohne Zielerreichung reduziert'**
  String progDeload(Object fails);

  /// No description provided for @progLighter.
  ///
  /// In de, this message translates to:
  /// **'Heute leichter als geplant'**
  String get progLighter;

  /// No description provided for @progFewer.
  ///
  /// In de, this message translates to:
  /// **'weniger Sätze'**
  String get progFewer;

  /// No description provided for @tagSleptBadly.
  ///
  /// In de, this message translates to:
  /// **'Schlecht geschlafen'**
  String get tagSleptBadly;

  /// No description provided for @tagWellRested.
  ///
  /// In de, this message translates to:
  /// **'Gut erholt'**
  String get tagWellRested;

  /// No description provided for @tagSore.
  ///
  /// In de, this message translates to:
  /// **'Muskelkater'**
  String get tagSore;

  /// No description provided for @tagPain.
  ///
  /// In de, this message translates to:
  /// **'Schmerzen'**
  String get tagPain;

  /// No description provided for @tagSick.
  ///
  /// In de, this message translates to:
  /// **'Krank'**
  String get tagSick;

  /// No description provided for @tagStress.
  ///
  /// In de, this message translates to:
  /// **'Stress'**
  String get tagStress;

  /// No description provided for @tagUnmotivated.
  ///
  /// In de, this message translates to:
  /// **'Unmotiviert'**
  String get tagUnmotivated;

  /// No description provided for @tagEnergetic.
  ///
  /// In de, this message translates to:
  /// **'Voller Energie'**
  String get tagEnergetic;

  /// No description provided for @tagAteLittle.
  ///
  /// In de, this message translates to:
  /// **'Wenig gegessen'**
  String get tagAteLittle;

  /// No description provided for @tagAlcohol.
  ///
  /// In de, this message translates to:
  /// **'Alkohol'**
  String get tagAlcohol;

  /// No description provided for @tagCaffeine.
  ///
  /// In de, this message translates to:
  /// **'Koffein'**
  String get tagCaffeine;

  /// No description provided for @tagLittleTime.
  ///
  /// In de, this message translates to:
  /// **'Wenig Zeit'**
  String get tagLittleTime;

  /// No description provided for @tagGymBusy.
  ///
  /// In de, this message translates to:
  /// **'Studio voll'**
  String get tagGymBusy;

  /// No description provided for @tagTravelling.
  ///
  /// In de, this message translates to:
  /// **'Unterwegs'**
  String get tagTravelling;

  /// No description provided for @tagTechnique.
  ///
  /// In de, this message translates to:
  /// **'Technik-Fokus'**
  String get tagTechnique;

  /// No description provided for @fileNotFerrolog.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine FerroLog-Datei (app \"ferrolog\" fehlt).'**
  String get fileNotFerrolog;

  /// No description provided for @fileNoVersion.
  ///
  /// In de, this message translates to:
  /// **'Die Datei hat keine gültige Version.'**
  String get fileNoVersion;

  /// No description provided for @fileTooNew.
  ///
  /// In de, this message translates to:
  /// **'Die Datei hat Version {version}, diese App kennt nur bis {known}. Bitte die App aktualisieren.'**
  String fileTooNew(Object version, Object known);

  /// No description provided for @fileNoData.
  ///
  /// In de, this message translates to:
  /// **'Workouts oder Trainings fehlen in der Datei.'**
  String get fileNoData;

  /// No description provided for @fileBroken.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist beschädigt: {error}'**
  String fileBroken(Object error);

  /// No description provided for @rirLimit.
  ///
  /// In de, this message translates to:
  /// **'am Limit'**
  String get rirLimit;

  /// No description provided for @rirLeft.
  ///
  /// In de, this message translates to:
  /// **'{n} Wdh. Reserve'**
  String rirLeft(Object n);

  /// No description provided for @platesNotLoadable.
  ///
  /// In de, this message translates to:
  /// **'Stange {bar} · mit deinen Scheiben nicht ladbar'**
  String platesNotLoadable(String bar);

  /// No description provided for @platesBarOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur die Stange ({bar})'**
  String platesBarOnly(String bar);

  /// No description provided for @platesPerSide.
  ///
  /// In de, this message translates to:
  /// **'Stange {bar} · pro Seite {plates}'**
  String platesPerSide(String bar, String plates);

  /// No description provided for @platesTitle.
  ///
  /// In de, this message translates to:
  /// **'Stange und Scheiben'**
  String get platesTitle;

  /// No description provided for @platesWith.
  ///
  /// In de, this message translates to:
  /// **'Mit Scheiben'**
  String get platesWith;

  /// No description provided for @platesWithout.
  ///
  /// In de, this message translates to:
  /// **'Gerät, Kabel oder Kurzhantel'**
  String get platesWithout;

  /// No description provided for @platesNone.
  ///
  /// In de, this message translates to:
  /// **'Keine · Gerät, Kabel oder Kurzhantel'**
  String get platesNone;

  /// No description provided for @platesNoneHint.
  ///
  /// In de, this message translates to:
  /// **'Das Training zeigt dann keine Scheiben an. Die Stufen des Geräts, z. B. 5 kg, trägst du beim Bearbeiten der Übung unter „{setting}“ ein, auch ungleichmäßige.'**
  String platesNoneHint(String setting);

  /// No description provided for @platesBar.
  ///
  /// In de, this message translates to:
  /// **'Stange'**
  String get platesBar;

  /// No description provided for @platesAvailable.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene Scheiben'**
  String get platesAvailable;

  /// No description provided for @platesUsual.
  ///
  /// In de, this message translates to:
  /// **'alle üblichen Scheiben'**
  String get platesUsual;

  /// No description provided for @platesSummary.
  ///
  /// In de, this message translates to:
  /// **'Stange {bar} · {plates}'**
  String platesSummary(String bar, String plates);

  /// No description provided for @platesStepHint.
  ///
  /// In de, this message translates to:
  /// **'Wählst du Scheiben ab, führt der vorgeschlagene Gewichtsschritt zum nächsten Gewicht, das mit den übrigen geht. Ein selbst eingestellter Schritt bleibt.'**
  String get platesStepHint;

  /// No description provided for @platesAllWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Gilt für diese Übung in allen Workouts.'**
  String get platesAllWorkouts;

  /// No description provided for @aboutMinutes.
  ///
  /// In de, this message translates to:
  /// **'≈ {n} Min'**
  String aboutMinutes(Object n);

  /// No description provided for @everySet.
  ///
  /// In de, this message translates to:
  /// **'{taken} · alle {time} Min ein Satz'**
  String everySet(Object taken, Object time);

  /// No description provided for @syncConflict.
  ///
  /// In de, this message translates to:
  /// **'Konflikt: Daten auf GitHub sind neuer oder fremd'**
  String get syncConflict;

  /// No description provided for @syncLoginFailed.
  ///
  /// In de, this message translates to:
  /// **'GitHub-Login fehlgeschlagen (HTTP {code})'**
  String syncLoginFailed(Object code);

  /// No description provided for @syncNoClientId.
  ///
  /// In de, this message translates to:
  /// **'githubClientId in lib/sync.dart ist nicht gesetzt (siehe README).'**
  String get syncNoClientId;

  /// No description provided for @syncCodeExpired.
  ///
  /// In de, this message translates to:
  /// **'Code abgelaufen, bitte neu anmelden.'**
  String get syncCodeExpired;

  /// No description provided for @syncDenied.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abgelehnt.'**
  String get syncDenied;

  /// No description provided for @syncLoginError.
  ///
  /// In de, this message translates to:
  /// **'GitHub-Login: {error}'**
  String syncLoginError(Object error);

  /// No description provided for @syncDone.
  ///
  /// In de, this message translates to:
  /// **'Synchronisiert {time}'**
  String syncDone(Object time);

  /// No description provided for @syncError.
  ///
  /// In de, this message translates to:
  /// **'Fehler {time}: {error}'**
  String syncError(Object time, Object error);

  /// No description provided for @syncExpired.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abgelaufen, bitte neu anmelden'**
  String get syncExpired;

  /// No description provided for @syncNoWrite.
  ///
  /// In de, this message translates to:
  /// **'Keine Schreibrechte – hat FerroLog Zugriff auf das Repo?'**
  String get syncNoWrite;

  /// No description provided for @syncNotFound.
  ///
  /// In de, this message translates to:
  /// **'Repo nicht gefunden – hat FerroLog Zugriff darauf?'**
  String get syncNotFound;

  /// No description provided for @recapRecord.
  ///
  /// In de, this message translates to:
  /// **'Neuer Rekord! 🏆'**
  String get recapRecord;

  /// No description provided for @recapAllDone.
  ///
  /// In de, this message translates to:
  /// **'Alles geschafft! 💪'**
  String get recapAllDone;

  /// No description provided for @recapBackoff.
  ///
  /// In de, this message translates to:
  /// **'nach der Pause −{pct} %'**
  String recapBackoff(Object pct);

  /// No description provided for @recapVolume.
  ///
  /// In de, this message translates to:
  /// **'Volumen'**
  String get recapVolume;

  /// No description provided for @recapHeaviest.
  ///
  /// In de, this message translates to:
  /// **'Schwerster'**
  String get recapHeaviest;

  /// No description provided for @recapDuration.
  ///
  /// In de, this message translates to:
  /// **'Dauer'**
  String get recapDuration;

  /// No description provided for @recapTitle.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfassung'**
  String get recapTitle;

  /// No description provided for @editTraining.
  ///
  /// In de, this message translates to:
  /// **'Training bearbeiten'**
  String get editTraining;

  /// No description provided for @recapNextWeight.
  ///
  /// In de, this message translates to:
  /// **'  Gewicht fürs nächste Mal'**
  String get recapNextWeight;

  /// No description provided for @recapHowWasIt.
  ///
  /// In de, this message translates to:
  /// **'Wie war’s?'**
  String get recapHowWasIt;

  /// No description provided for @moodBad.
  ///
  /// In de, this message translates to:
  /// **'Schlecht'**
  String get moodBad;

  /// No description provided for @moodOkay.
  ///
  /// In de, this message translates to:
  /// **'Okay'**
  String get moodOkay;

  /// No description provided for @moodGood.
  ///
  /// In de, this message translates to:
  /// **'Gut'**
  String get moodGood;

  /// No description provided for @bodyWeight.
  ///
  /// In de, this message translates to:
  /// **'Körpergewicht ({unit})'**
  String bodyWeight(Object unit);

  /// No description provided for @bodyWeightStale.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt vor {days} Tagen eingetragen. Einmal im Monat hält die Statistik aktuell.'**
  String bodyWeightStale(Object days);

  /// No description provided for @optional.
  ///
  /// In de, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @bodyWeightSame.
  ///
  /// In de, this message translates to:
  /// **'Wie zuletzt? ± übernimmt den Wert.'**
  String get bodyWeightSame;

  /// No description provided for @recapAddNote.
  ///
  /// In de, this message translates to:
  /// **'Notiz: Schlaf, Alkohol, Stress …'**
  String get recapAddNote;

  /// No description provided for @recapCircumstances.
  ///
  /// In de, this message translates to:
  /// **'Umstände'**
  String get recapCircumstances;

  /// No description provided for @recapNoteHint.
  ///
  /// In de, this message translates to:
  /// **'Sonst noch was? (optional)'**
  String get recapNoteHint;

  /// No description provided for @done.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get done;

  /// No description provided for @editDayHelp.
  ///
  /// In de, this message translates to:
  /// **'Tag des Trainings'**
  String get editDayHelp;

  /// No description provided for @next.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get next;

  /// No description provided for @editStartHelp.
  ///
  /// In de, this message translates to:
  /// **'Beginn'**
  String get editStartHelp;

  /// No description provided for @ok.
  ///
  /// In de, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @discardChanges.
  ///
  /// In de, this message translates to:
  /// **'Änderungen verwerfen?'**
  String get discardChanges;

  /// No description provided for @editStartAt.
  ///
  /// In de, this message translates to:
  /// **'{date} · Beginn {time}'**
  String editStartAt(Object date, Object time);

  /// No description provided for @cardioGoal.
  ///
  /// In de, this message translates to:
  /// **'Cardio · Ziel {goal}'**
  String cardioGoal(Object goal);

  /// No description provided for @insteadOf.
  ///
  /// In de, this message translates to:
  /// **'statt {name}'**
  String insteadOf(Object name);

  /// No description provided for @notDone.
  ///
  /// In de, this message translates to:
  /// **'Nicht gemacht'**
  String get notDone;

  /// No description provided for @rirQuestionShort.
  ///
  /// In de, this message translates to:
  /// **'Gingen noch'**
  String get rirQuestionShort;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @editReplans.
  ///
  /// In de, this message translates to:
  /// **'Die Plan-Gewichte werden neu berechnet.'**
  String get editReplans;

  /// No description provided for @editHistoryOnly.
  ///
  /// In de, this message translates to:
  /// **'Ältere Trainings ändern nur Verlauf und Statistik, nicht den Plan.'**
  String get editHistoryOnly;

  /// No description provided for @less.
  ///
  /// In de, this message translates to:
  /// **'Weniger'**
  String get less;

  /// No description provided for @more.
  ///
  /// In de, this message translates to:
  /// **'Mehr'**
  String get more;

  /// No description provided for @setOfGoal.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} von {total} · Ziel {goal}'**
  String setOfGoal(Object n, Object total, Object goal);

  /// No description provided for @cardWeekGoal.
  ///
  /// In de, this message translates to:
  /// **'WOCHENZIEL'**
  String get cardWeekGoal;

  /// No description provided for @cardSkipped.
  ///
  /// In de, this message translates to:
  /// **'KEINE SÄTZE GELOGGT · LETZTE 4 WOCHEN'**
  String get cardSkipped;

  /// No description provided for @cardBalance.
  ///
  /// In de, this message translates to:
  /// **'BALANCE · LETZTE 28 TAGE'**
  String get cardBalance;

  /// No description provided for @cardPlateau.
  ///
  /// In de, this message translates to:
  /// **'PLATEAU'**
  String get cardPlateau;

  /// No description provided for @cardAllGood.
  ///
  /// In de, this message translates to:
  /// **'Alles im Lot'**
  String get cardAllGood;

  /// No description provided for @cardSeeStats.
  ///
  /// In de, this message translates to:
  /// **' · Statistik ansehen'**
  String get cardSeeStats;

  /// No description provided for @cardTitle.
  ///
  /// In de, this message translates to:
  /// **'Dein Training'**
  String get cardTitle;

  /// No description provided for @cardFromStats.
  ///
  /// In de, this message translates to:
  /// **'aus deiner Statistik'**
  String get cardFromStats;

  /// No description provided for @cardWhyWhat.
  ///
  /// In de, this message translates to:
  /// **'Warum und was tun →'**
  String get cardWhyWhat;

  /// No description provided for @cardWhy.
  ///
  /// In de, this message translates to:
  /// **'WARUM'**
  String get cardWhy;

  /// No description provided for @cardAdvice.
  ///
  /// In de, this message translates to:
  /// **'EMPFEHLUNG'**
  String get cardAdvice;

  /// No description provided for @fixMoveUp.
  ///
  /// In de, this message translates to:
  /// **'In {workout} vorziehen'**
  String fixMoveUp(Object workout);

  /// No description provided for @fixDropSet.
  ///
  /// In de, this message translates to:
  /// **'1 Satz weniger {exercise}'**
  String fixDropSet(Object exercise);

  /// No description provided for @fixInEditor.
  ///
  /// In de, this message translates to:
  /// **'Im Editor anpassen'**
  String get fixInEditor;

  /// No description provided for @later.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get later;

  /// No description provided for @sourceBalance.
  ///
  /// In de, this message translates to:
  /// **'Balance in der Statistik ansehen'**
  String get sourceBalance;

  /// No description provided for @sourceWeeks.
  ///
  /// In de, this message translates to:
  /// **'Wochen in der Statistik ansehen'**
  String get sourceWeeks;

  /// No description provided for @sourceExercise.
  ///
  /// In de, this message translates to:
  /// **'{exercise} in der Statistik ansehen'**
  String sourceExercise(Object exercise);

  /// No description provided for @sourceHistory.
  ///
  /// In de, this message translates to:
  /// **'Im Verlauf ansehen'**
  String get sourceHistory;

  /// No description provided for @fixMovedUp.
  ///
  /// In de, this message translates to:
  /// **'{exercise} in {workout} vorgezogen'**
  String fixMovedUp(Object exercise, Object workout);

  /// No description provided for @setsCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Satz} other{{n} Sätze}}'**
  String setsCount(int n);

  /// No description provided for @fixDroppedSet.
  ///
  /// In de, this message translates to:
  /// **'{exercise} in {workout}: jetzt {sets}'**
  String fixDroppedSet(Object exercise, Object workout, Object sets);

  /// No description provided for @undo.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get undo;

  /// No description provided for @finishTrainingFirst.
  ///
  /// In de, this message translates to:
  /// **'Erst das laufende Training beenden'**
  String get finishTrainingFirst;

  /// No description provided for @planTaken.
  ///
  /// In de, this message translates to:
  /// **'Plan übernommen'**
  String get planTaken;

  /// No description provided for @fileUnreadable.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ließ sich nicht lesen: {error}'**
  String fileUnreadable(Object error);

  /// No description provided for @planPasteHint.
  ///
  /// In de, this message translates to:
  /// **'Füg den JSON-Codeblock aus dem Chat ein oder öffne ihn als Datei. Vor dem Speichern siehst du jede Änderung.'**
  String get planPasteHint;

  /// No description provided for @openFile.
  ///
  /// In de, this message translates to:
  /// **'Datei öffnen (.json, .txt)'**
  String get openFile;

  /// No description provided for @check.
  ///
  /// In de, this message translates to:
  /// **'Prüfen'**
  String get check;

  /// No description provided for @changeNew.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get changeNew;

  /// No description provided for @changeRemoved.
  ///
  /// In de, this message translates to:
  /// **'Fällt weg'**
  String get changeRemoved;

  /// No description provided for @changeChanged.
  ///
  /// In de, this message translates to:
  /// **'Geändert'**
  String get changeChanged;

  /// No description provided for @changeSame.
  ///
  /// In de, this message translates to:
  /// **'Unverändert'**
  String get changeSame;

  /// No description provided for @planFromAi.
  ///
  /// In de, this message translates to:
  /// **'Plan von KI'**
  String get planFromAi;

  /// No description provided for @planStale.
  ///
  /// In de, this message translates to:
  /// **'Seit dem Export hast du trainiert'**
  String get planStale;

  /// No description provided for @planStaleHint.
  ///
  /// In de, this message translates to:
  /// **'Der Plan beruht auf dem Stand vom {date}. Die Gewichte können veraltet sein.'**
  String planStaleHint(Object date);

  /// No description provided for @planEmpty.
  ///
  /// In de, this message translates to:
  /// **'Der Plan ändert nichts an deinen Workouts.'**
  String get planEmpty;

  /// No description provided for @planUnchanged.
  ///
  /// In de, this message translates to:
  /// **'Unverändert: {names}'**
  String planUnchanged(Object names);

  /// No description provided for @planKeepsTrainings.
  ///
  /// In de, this message translates to:
  /// **'Deine Trainings bleiben, wie sie sind. Nach dem Übernehmen kannst du es einmal rückgängig machen.'**
  String get planKeepsTrainings;

  /// No description provided for @takeOver.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get takeOver;

  /// No description provided for @movedTo.
  ///
  /// In de, this message translates to:
  /// **'Jetzt an Platz {n}'**
  String movedTo(Object n);

  /// No description provided for @front.
  ///
  /// In de, this message translates to:
  /// **'Vorne'**
  String get front;

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Hinten'**
  String get back;

  /// No description provided for @muscleChest.
  ///
  /// In de, this message translates to:
  /// **'Brust'**
  String get muscleChest;

  /// No description provided for @muscleShoulders.
  ///
  /// In de, this message translates to:
  /// **'Schultern'**
  String get muscleShoulders;

  /// No description provided for @muscleTriceps.
  ///
  /// In de, this message translates to:
  /// **'Trizeps'**
  String get muscleTriceps;

  /// No description provided for @muscleBiceps.
  ///
  /// In de, this message translates to:
  /// **'Bizeps'**
  String get muscleBiceps;

  /// No description provided for @muscleForearms.
  ///
  /// In de, this message translates to:
  /// **'Unterarme'**
  String get muscleForearms;

  /// No description provided for @muscleLats.
  ///
  /// In de, this message translates to:
  /// **'Latissimus'**
  String get muscleLats;

  /// No description provided for @muscleMiddleBack.
  ///
  /// In de, this message translates to:
  /// **'Mittlerer Rücken'**
  String get muscleMiddleBack;

  /// No description provided for @muscleLowerBack.
  ///
  /// In de, this message translates to:
  /// **'Unterer Rücken'**
  String get muscleLowerBack;

  /// No description provided for @muscleTraps.
  ///
  /// In de, this message translates to:
  /// **'Trapez'**
  String get muscleTraps;

  /// No description provided for @muscleNeck.
  ///
  /// In de, this message translates to:
  /// **'Nacken'**
  String get muscleNeck;

  /// No description provided for @muscleAbdominals.
  ///
  /// In de, this message translates to:
  /// **'Bauch'**
  String get muscleAbdominals;

  /// No description provided for @muscleQuadriceps.
  ///
  /// In de, this message translates to:
  /// **'Quadrizeps'**
  String get muscleQuadriceps;

  /// No description provided for @muscleHamstrings.
  ///
  /// In de, this message translates to:
  /// **'Beinbeuger'**
  String get muscleHamstrings;

  /// No description provided for @muscleGlutes.
  ///
  /// In de, this message translates to:
  /// **'Gesäß'**
  String get muscleGlutes;

  /// No description provided for @muscleCalves.
  ///
  /// In de, this message translates to:
  /// **'Waden'**
  String get muscleCalves;

  /// No description provided for @muscleAdductors.
  ///
  /// In de, this message translates to:
  /// **'Adduktoren'**
  String get muscleAdductors;

  /// No description provided for @muscleAbductors.
  ///
  /// In de, this message translates to:
  /// **'Abduktoren'**
  String get muscleAbductors;

  /// No description provided for @groupChest.
  ///
  /// In de, this message translates to:
  /// **'Brust'**
  String get groupChest;

  /// No description provided for @groupUpperBack.
  ///
  /// In de, this message translates to:
  /// **'Oberer Rücken'**
  String get groupUpperBack;

  /// No description provided for @groupShoulders.
  ///
  /// In de, this message translates to:
  /// **'Schultern'**
  String get groupShoulders;

  /// No description provided for @groupLats.
  ///
  /// In de, this message translates to:
  /// **'Latissimus'**
  String get groupLats;

  /// No description provided for @groupFrontDelts.
  ///
  /// In de, this message translates to:
  /// **'Vordere Schulter'**
  String get groupFrontDelts;

  /// No description provided for @groupRearDelts.
  ///
  /// In de, this message translates to:
  /// **'Hintere Schulter'**
  String get groupRearDelts;

  /// No description provided for @groupQuads.
  ///
  /// In de, this message translates to:
  /// **'Quadrizeps'**
  String get groupQuads;

  /// No description provided for @groupHamstrings.
  ///
  /// In de, this message translates to:
  /// **'Hintere Oberschenkel'**
  String get groupHamstrings;

  /// No description provided for @groupInternalRot.
  ///
  /// In de, this message translates to:
  /// **'Innenrotation'**
  String get groupInternalRot;

  /// No description provided for @groupExternalRot.
  ///
  /// In de, this message translates to:
  /// **'Außenrotation'**
  String get groupExternalRot;

  /// No description provided for @groupAbs.
  ///
  /// In de, this message translates to:
  /// **'Bauch'**
  String get groupAbs;

  /// No description provided for @groupLowerBack.
  ///
  /// In de, this message translates to:
  /// **'Unterer Rücken'**
  String get groupLowerBack;

  /// No description provided for @objChest.
  ///
  /// In de, this message translates to:
  /// **'die Brust'**
  String get objChest;

  /// No description provided for @objUpperBack.
  ///
  /// In de, this message translates to:
  /// **'den oberen Rücken'**
  String get objUpperBack;

  /// No description provided for @objShoulders.
  ///
  /// In de, this message translates to:
  /// **'die Schultern'**
  String get objShoulders;

  /// No description provided for @objLats.
  ///
  /// In de, this message translates to:
  /// **'den Latissimus'**
  String get objLats;

  /// No description provided for @objFrontDelts.
  ///
  /// In de, this message translates to:
  /// **'die vordere Schulter'**
  String get objFrontDelts;

  /// No description provided for @objRearDelts.
  ///
  /// In de, this message translates to:
  /// **'die hintere Schulter'**
  String get objRearDelts;

  /// No description provided for @objQuads.
  ///
  /// In de, this message translates to:
  /// **'den Quadrizeps'**
  String get objQuads;

  /// No description provided for @objHamstrings.
  ///
  /// In de, this message translates to:
  /// **'die hinteren Oberschenkel'**
  String get objHamstrings;

  /// No description provided for @objInternalRot.
  ///
  /// In de, this message translates to:
  /// **'die Innenrotation'**
  String get objInternalRot;

  /// No description provided for @objExternalRot.
  ///
  /// In de, this message translates to:
  /// **'die Außenrotation'**
  String get objExternalRot;

  /// No description provided for @objAbs.
  ///
  /// In de, this message translates to:
  /// **'den Bauch'**
  String get objAbs;

  /// No description provided for @objLowerBack.
  ///
  /// In de, this message translates to:
  /// **'den unteren Rücken'**
  String get objLowerBack;

  /// No description provided for @sidePush.
  ///
  /// In de, this message translates to:
  /// **'Drücken'**
  String get sidePush;

  /// No description provided for @sideRow.
  ///
  /// In de, this message translates to:
  /// **'Rudern'**
  String get sideRow;

  /// No description provided for @sideOverhead.
  ///
  /// In de, this message translates to:
  /// **'Über Kopf drücken'**
  String get sideOverhead;

  /// No description provided for @sidePullUps.
  ///
  /// In de, this message translates to:
  /// **'Klimmzüge, Latzug'**
  String get sidePullUps;

  /// No description provided for @sideFrontDelts.
  ///
  /// In de, this message translates to:
  /// **'Vordere Schulter'**
  String get sideFrontDelts;

  /// No description provided for @sideRearDelts.
  ///
  /// In de, this message translates to:
  /// **'hintere Schulter'**
  String get sideRearDelts;

  /// No description provided for @sideQuads.
  ///
  /// In de, this message translates to:
  /// **'Quadrizeps'**
  String get sideQuads;

  /// No description provided for @sideHamstrings.
  ///
  /// In de, this message translates to:
  /// **'hintere Oberschenkel'**
  String get sideHamstrings;

  /// No description provided for @sideInternalRot.
  ///
  /// In de, this message translates to:
  /// **'Innenrotation'**
  String get sideInternalRot;

  /// No description provided for @sideExternalRot.
  ///
  /// In de, this message translates to:
  /// **'Außenrotation'**
  String get sideExternalRot;

  /// No description provided for @sideAbs.
  ///
  /// In de, this message translates to:
  /// **'Bauch'**
  String get sideAbs;

  /// No description provided for @sideLowerBack.
  ///
  /// In de, this message translates to:
  /// **'unterer Rücken'**
  String get sideLowerBack;

  /// No description provided for @notePressHalf.
  ///
  /// In de, this message translates to:
  /// **'Drückübungen zählen halb'**
  String get notePressHalf;

  /// No description provided for @ratioRowBench.
  ///
  /// In de, this message translates to:
  /// **'Rudern : Bankdrücken'**
  String get ratioRowBench;

  /// No description provided for @ratioHingeSquat.
  ///
  /// In de, this message translates to:
  /// **'Kreuzheben : Kniebeuge'**
  String get ratioHingeSquat;

  /// No description provided for @weekDaysLeft.
  ///
  /// In de, this message translates to:
  /// **'noch {n} Tage'**
  String weekDaysLeft(Object n);

  /// No description provided for @weekTomorrowLast.
  ///
  /// In de, this message translates to:
  /// **'morgen ist der letzte Tag'**
  String get weekTomorrowLast;

  /// No description provided for @weekTodayLast.
  ///
  /// In de, this message translates to:
  /// **'heute ist der letzte Tag'**
  String get weekTodayLast;

  /// No description provided for @weekTitle.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Noch 1 Training diese Woche} other{Noch {n} Trainings diese Woche}}'**
  String weekTitle(int n);

  /// No description provided for @weekEvidence.
  ///
  /// In de, this message translates to:
  /// **'{done} von {goal} geschafft, {when}'**
  String weekEvidence(Object done, Object goal, Object when);

  /// No description provided for @weekWhy.
  ///
  /// In de, this message translates to:
  /// **'Dein Wochenziel sind {goal} Trainings.'**
  String weekWhy(Object goal);

  /// No description provided for @weekAdviceDays.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Training in den nächsten Tagen bleibt die Serie.'**
  String get weekAdviceDays;

  /// No description provided for @weekAdviceTomorrow.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Training morgen bleibt die Serie.'**
  String get weekAdviceTomorrow;

  /// No description provided for @weekAdviceToday.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Training heute bleibt die Serie.'**
  String get weekAdviceToday;

  /// No description provided for @skippedEndAlways.
  ///
  /// In de, this message translates to:
  /// **', jedes Mal als letzte Übung'**
  String get skippedEndAlways;

  /// No description provided for @skippedEndMostly.
  ///
  /// In de, this message translates to:
  /// **', meist als letzte Übung'**
  String get skippedEndMostly;

  /// No description provided for @skippedTitle.
  ///
  /// In de, this message translates to:
  /// **'{name}: {n}× keine Sätze geloggt'**
  String skippedTitle(Object name, Object n);

  /// No description provided for @skippedEvidence.
  ///
  /// In de, this message translates to:
  /// **'In 4 Wochen{end}'**
  String skippedEvidence(Object end);

  /// No description provided for @skippedWhy.
  ///
  /// In de, this message translates to:
  /// **'In {n} von {of} berücksichtigten Trainings sind keine Sätze gespeichert{end}.'**
  String skippedWhy(Object n, Object of, Object end);

  /// No description provided for @skippedAdviceMove.
  ///
  /// In de, this message translates to:
  /// **'Prüfe zuerst den Verlauf. Wenn die Übung tatsächlich zu kurz kommt, kannst du {name} vor die Zusatzübungen ziehen.'**
  String skippedAdviceMove(Object name);

  /// No description provided for @skippedAdvice.
  ///
  /// In de, this message translates to:
  /// **'Prüfe im Verlauf, ob für {name} Sätze fehlen oder die Übung nicht dran war.'**
  String skippedAdvice(Object name);

  /// No description provided for @remedyRearDelts.
  ///
  /// In de, this message translates to:
  /// **'Face Pulls oder Reverse Flys'**
  String get remedyRearDelts;

  /// No description provided for @remedyAbs.
  ///
  /// In de, this message translates to:
  /// **'Plank oder Ab Wheel'**
  String get remedyAbs;

  /// No description provided for @remedyNoteExternal.
  ///
  /// In de, this message translates to:
  /// **' Face Pulls decken beides ab: Außenrotation und hintere Schulter. Am Ende eines Oberkörper-Trainings einplanen.'**
  String get remedyNoteExternal;

  /// No description provided for @remedyNoteRearDelts.
  ///
  /// In de, this message translates to:
  /// **' Face Pulls decken beides ab: hintere Schulter und Außenrotation.'**
  String get remedyNoteRearDelts;

  /// No description provided for @balanceAdviceEarlier.
  ///
  /// In de, this message translates to:
  /// **'Geplant ist es ausgeglichen, aber Sätze fallen weg. {side} früher im Training einplanen.'**
  String balanceAdviceEarlier(Object side);

  /// No description provided for @balanceAdviceDrop.
  ///
  /// In de, this message translates to:
  /// **'Ein Satz weniger {exercise} in {workout} gleicht aus, ohne mehr Arbeit.'**
  String balanceAdviceDrop(Object exercise, Object workout);

  /// No description provided for @balanceAdviceKeep.
  ///
  /// In de, this message translates to:
  /// **'Grundübungen bleiben wie geplant, {exercise} nicht auslassen und weiter steigern.'**
  String balanceAdviceKeep(Object exercise);

  /// No description provided for @balanceAdviceNothing.
  ///
  /// In de, this message translates to:
  /// **'Nichts im Plan trainiert {group} direkt.'**
  String balanceAdviceNothing(Object group);

  /// No description provided for @balanceAdviceSuggest.
  ///
  /// In de, this message translates to:
  /// **'Nichts im Plan trainiert {group} direkt, zum Beispiel {suggest}.{note}'**
  String balanceAdviceSuggest(Object group, Object suggest, Object note);

  /// No description provided for @balanceEvidence.
  ///
  /// In de, this message translates to:
  /// **'{ratio} · {a} {aValue} : {b} {bValue} Sätze/Woche'**
  String balanceEvidence(
    Object ratio,
    Object a,
    Object aValue,
    Object b,
    Object bValue,
  );

  /// No description provided for @balanceWhy.
  ///
  /// In de, this message translates to:
  /// **'{a} gegen {b}, Richtwert {range}. Gezählt werden die gemachten Sätze der letzten 28 Tage{note}.'**
  String balanceWhy(Object a, Object b, Object range, Object note);

  /// No description provided for @balanceTitle.
  ///
  /// In de, this message translates to:
  /// **'{group} kommt zu kurz'**
  String balanceTitle(Object group);

  /// No description provided for @guideFrom.
  ///
  /// In de, this message translates to:
  /// **'ab {pct} %'**
  String guideFrom(Object pct);

  /// No description provided for @plateauDeloadAfter.
  ///
  /// In de, this message translates to:
  /// **'Automatischer Deload nach {n} Fehlschlägen in Folge (bisher {fails}).'**
  String plateauDeloadAfter(Object n, Object fails);

  /// No description provided for @plateauDeloadOff.
  ///
  /// In de, this message translates to:
  /// **'Automatischer Deload ist aus.'**
  String get plateauDeloadOff;

  /// No description provided for @plateauTitle.
  ///
  /// In de, this message translates to:
  /// **'{name} steht bei {weight}'**
  String plateauTitle(Object name, Object weight);

  /// No description provided for @plateauEvidence.
  ///
  /// In de, this message translates to:
  /// **'{n} Trainings ohne Steigerung'**
  String plateauEvidence(Object n);

  /// No description provided for @plateauLighter.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt einen Satz leichter gemacht, das hält das Gewicht.'**
  String get plateauLighter;

  /// No description provided for @plateauReserve.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt gingen noch {n} Wiederholungen.'**
  String plateauReserve(Object n);

  /// No description provided for @plateauReserveMany.
  ///
  /// In de, this message translates to:
  /// **'4 oder mehr'**
  String get plateauReserveMany;

  /// No description provided for @plateauLimit.
  ///
  /// In de, this message translates to:
  /// **'Die letzten 2 Trainings am Limit, keine Wiederholung mehr übrig.'**
  String get plateauLimit;

  /// No description provided for @plateauAdviceTechnique.
  ///
  /// In de, this message translates to:
  /// **'Das Gewicht ist nicht die Grenze: Technik, Konzentration und genug Pause prüfen und die Sätze ausreizen. Ein Deload ist nicht nötig.'**
  String get plateauAdviceTechnique;

  /// No description provided for @plateauAdviceDeload.
  ///
  /// In de, this message translates to:
  /// **'Zweimal am Limit: ein Deload um etwa 10 % hilft, danach wieder aufbauen.'**
  String get plateauAdviceDeload;

  /// No description provided for @plateauAdviceHold.
  ///
  /// In de, this message translates to:
  /// **'Gewicht halten, auf saubere Technik und genug Pause achten. Klappt es in 2 Trainings nicht, kann ein Deload helfen.'**
  String get plateauAdviceHold;

  /// No description provided for @recordTitle.
  ///
  /// In de, this message translates to:
  /// **'Rekord: {name} {weight}'**
  String recordTitle(Object name, Object weight);

  /// No description provided for @recordEvidence.
  ///
  /// In de, this message translates to:
  /// **'Schwerer als je zuvor'**
  String get recordEvidence;

  /// No description provided for @gainTitle.
  ///
  /// In de, this message translates to:
  /// **'Fortschritt: {name} {from} → {to}'**
  String gainTitle(Object name, Object from, Object to);

  /// No description provided for @since.
  ///
  /// In de, this message translates to:
  /// **'Seit {date}'**
  String since(Object date);

  /// No description provided for @milestoneTitle.
  ///
  /// In de, this message translates to:
  /// **'{n}. Training geschafft'**
  String milestoneTitle(Object n);

  /// No description provided for @monthTitle.
  ///
  /// In de, this message translates to:
  /// **'Rekordmonat: {n} Trainings'**
  String monthTitle(Object n);

  /// No description provided for @monthEvidence.
  ///
  /// In de, this message translates to:
  /// **'So viele wie noch nie'**
  String get monthEvidence;

  /// No description provided for @programFullBodyStrength.
  ///
  /// In de, this message translates to:
  /// **'Full Body Kraft'**
  String get programFullBodyStrength;

  /// No description provided for @programFullBodyNote.
  ///
  /// In de, this message translates to:
  /// **'Jedes Training gleich, 1–3× pro Woche, 48–72 h Erholung dazwischen. 8–12 Wochen dabei bleiben.'**
  String get programFullBodyNote;

  /// No description provided for @programStrongLiftsNote.
  ///
  /// In de, this message translates to:
  /// **'A und B abwechselnd, 3× pro Woche.'**
  String get programStrongLiftsNote;

  /// No description provided for @programPpl.
  ///
  /// In de, this message translates to:
  /// **'Push/Pull/Beine'**
  String get programPpl;

  /// No description provided for @dayLegs.
  ///
  /// In de, this message translates to:
  /// **'Beine'**
  String get dayLegs;

  /// No description provided for @programUpperLower.
  ///
  /// In de, this message translates to:
  /// **'Ober/Unter'**
  String get programUpperLower;

  /// No description provided for @dayUpper.
  ///
  /// In de, this message translates to:
  /// **'Oberkörper'**
  String get dayUpper;

  /// No description provided for @dayLower.
  ///
  /// In de, this message translates to:
  /// **'Unterkörper'**
  String get dayLower;

  /// No description provided for @programFullBody.
  ///
  /// In de, this message translates to:
  /// **'Ganzkörper'**
  String get programFullBody;

  /// No description provided for @replaceExercisesAsk.
  ///
  /// In de, this message translates to:
  /// **'Deine Änderungen an der Übungsliste ersetzen?'**
  String get replaceExercisesAsk;

  /// No description provided for @newWorkout.
  ///
  /// In de, this message translates to:
  /// **'Neues Workout'**
  String get newWorkout;

  /// No description provided for @editWorkout.
  ///
  /// In de, this message translates to:
  /// **'Workout bearbeiten'**
  String get editWorkout;

  /// No description provided for @deleteWorkout.
  ///
  /// In de, this message translates to:
  /// **'Workout löschen'**
  String get deleteWorkout;

  /// No description provided for @deleteWorkoutAsk.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Der Verlauf bleibt erhalten.'**
  String deleteWorkoutAsk(Object name);

  /// No description provided for @name.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @example.
  ///
  /// In de, this message translates to:
  /// **'z. B. {value}'**
  String example(Object value);

  /// No description provided for @workoutA.
  ///
  /// In de, this message translates to:
  /// **'Workout A'**
  String get workoutA;

  /// No description provided for @fixedSteps.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Übung steigert in festen Schritten} other{{n} Übungen steigern in festen Schritten}}'**
  String fixedSteps(int n);

  /// No description provided for @allAuto.
  ///
  /// In de, this message translates to:
  /// **'Alle automatisch'**
  String get allAuto;

  /// No description provided for @exercise.
  ///
  /// In de, this message translates to:
  /// **'Übung'**
  String get exercise;

  /// No description provided for @cardioLine.
  ///
  /// In de, this message translates to:
  /// **'Cardio · {goal}'**
  String cardioLine(Object goal);

  /// No description provided for @auto.
  ///
  /// In de, this message translates to:
  /// **'automatisch'**
  String get auto;

  /// No description provided for @onSuccess.
  ///
  /// In de, this message translates to:
  /// **'+{weight} bei Erfolg'**
  String onSuccess(Object weight);

  /// No description provided for @removeExercise.
  ///
  /// In de, this message translates to:
  /// **'Übung entfernen'**
  String get removeExercise;

  /// No description provided for @template.
  ///
  /// In de, this message translates to:
  /// **'Vorlage'**
  String get template;

  /// No description provided for @custom.
  ///
  /// In de, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @customHint.
  ///
  /// In de, this message translates to:
  /// **'Leg deine Übungen unten mit „+ Übung“ an.'**
  String get customHint;

  /// No description provided for @transferAsk.
  ///
  /// In de, this message translates to:
  /// **'Verlauf von „{from}“ auf „{to}“ übertragen?'**
  String transferAsk(Object from, Object to);

  /// No description provided for @transferHint.
  ///
  /// In de, this message translates to:
  /// **'Übertragen: Statistik, Rekorde und Trainings laufen unter „{to}“ weiter, auch in anderen Workouts. Neue Übung: „{to}“ beginnt ohne Verlauf, „{from}“ bleibt im Verlauf, wie es war.'**
  String transferHint(Object to, Object from);

  /// No description provided for @newExercise.
  ///
  /// In de, this message translates to:
  /// **'Neue Übung'**
  String get newExercise;

  /// No description provided for @transfer.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get transfer;

  /// No description provided for @set.
  ///
  /// In de, this message translates to:
  /// **'Satz'**
  String get set;

  /// No description provided for @setOf.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} von {total}'**
  String setOf(Object n, Object total);

  /// No description provided for @seconds.
  ///
  /// In de, this message translates to:
  /// **'Sekunden'**
  String get seconds;

  /// No description provided for @secondsAtLeast.
  ///
  /// In de, this message translates to:
  /// **'Sekunden mindestens'**
  String get secondsAtLeast;

  /// No description provided for @reps.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungen'**
  String get reps;

  /// No description provided for @repsAtLeast.
  ///
  /// In de, this message translates to:
  /// **'Wdh. mindestens'**
  String get repsAtLeast;

  /// No description provided for @weightIn.
  ///
  /// In de, this message translates to:
  /// **'Gewicht ({unit})'**
  String weightIn(Object unit);

  /// No description provided for @assistHint.
  ///
  /// In de, this message translates to:
  /// **'Unter 0: Unterstützung, z. B. am Klimmzug-Gerät. Steigern heißt weniger Hilfe, Richtung 0.'**
  String get assistHint;

  /// No description provided for @thisSet.
  ///
  /// In de, this message translates to:
  /// **'Dieser Satz'**
  String get thisSet;

  /// No description provided for @allSets.
  ///
  /// In de, this message translates to:
  /// **'Alle Sätze'**
  String get allSets;

  /// No description provided for @deleteSet.
  ///
  /// In de, this message translates to:
  /// **'Satz löschen'**
  String get deleteSet;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @muscles.
  ///
  /// In de, this message translates to:
  /// **'Muskeln'**
  String get muscles;

  /// No description provided for @unknownExercise.
  ///
  /// In de, this message translates to:
  /// **'Unbekannte Übung: Ohne Muskeln fehlt sie in Balance und Muskelkarte. Bitte antippen, was sie trainiert.'**
  String get unknownExercise;

  /// No description provided for @musclesHint.
  ///
  /// In de, this message translates to:
  /// **'Antippen: Hauptmuskel ✓ → hilft mit ½ → aus. Für die Statistik.'**
  String get musclesHint;

  /// No description provided for @addExercise.
  ///
  /// In de, this message translates to:
  /// **'Übung hinzufügen'**
  String get addExercise;

  /// No description provided for @editExercise.
  ///
  /// In de, this message translates to:
  /// **'Übung bearbeiten'**
  String get editExercise;

  /// No description provided for @add.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get add;

  /// No description provided for @searchExercise.
  ///
  /// In de, this message translates to:
  /// **'Übung suchen oder eigene eingeben'**
  String get searchExercise;

  /// No description provided for @duplicateExercise.
  ///
  /// In de, this message translates to:
  /// **'Steht schon in diesem Workout. Für mehr Sätze oder andere Gewichte pro Satz die vorhandene bearbeiten.'**
  String get duplicateExercise;

  /// No description provided for @noMatch.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer – eigener Name wird übernommen'**
  String get noMatch;

  /// No description provided for @defaultsFrom.
  ///
  /// In de, this message translates to:
  /// **'Standardwerte für {name} übernommen'**
  String defaultsFrom(Object name);

  /// No description provided for @strength.
  ///
  /// In de, this message translates to:
  /// **'Kraft'**
  String get strength;

  /// No description provided for @cardio.
  ///
  /// In de, this message translates to:
  /// **'Cardio'**
  String get cardio;

  /// No description provided for @durationGoal.
  ///
  /// In de, this message translates to:
  /// **'Dauer'**
  String get durationGoal;

  /// No description provided for @distance.
  ///
  /// In de, this message translates to:
  /// **'Distanz'**
  String get distance;

  /// No description provided for @goalIn.
  ///
  /// In de, this message translates to:
  /// **'Ziel ({unit})'**
  String goalIn(Object unit);

  /// No description provided for @goalMinutes.
  ///
  /// In de, this message translates to:
  /// **'Ziel (Min)'**
  String get goalMinutes;

  /// No description provided for @withWeight.
  ///
  /// In de, this message translates to:
  /// **'Mit Gewicht'**
  String get withWeight;

  /// No description provided for @withoutWeight.
  ///
  /// In de, this message translates to:
  /// **'Ohne Gewicht'**
  String get withoutWeight;

  /// No description provided for @time.
  ///
  /// In de, this message translates to:
  /// **'Zeit'**
  String get time;

  /// No description provided for @sets.
  ///
  /// In de, this message translates to:
  /// **'Sätze'**
  String get sets;

  /// No description provided for @tapSetToChange.
  ///
  /// In de, this message translates to:
  /// **'Satz antippen zum Ändern'**
  String get tapSetToChange;

  /// No description provided for @thisTrainingTap.
  ///
  /// In de, this message translates to:
  /// **'Sätze nur heute, Gewicht auch im Plan · antippen'**
  String get thisTrainingTap;

  /// No description provided for @nextTrainingTap.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Training · antippen zum Ändern'**
  String get nextTrainingTap;

  /// No description provided for @timeRange.
  ///
  /// In de, this message translates to:
  /// **'Zeit-Spanne'**
  String get timeRange;

  /// No description provided for @repRange.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungs-Spanne'**
  String get repRange;

  /// No description provided for @rangeOffTime.
  ///
  /// In de, this message translates to:
  /// **'Aus · feste Zeit'**
  String get rangeOffTime;

  /// No description provided for @rangeOffReps.
  ///
  /// In de, this message translates to:
  /// **'Aus · feste Wiederholungen'**
  String get rangeOffReps;

  /// No description provided for @rangeOnSeconds.
  ///
  /// In de, this message translates to:
  /// **'{sets} · Gewicht steigt erst, wenn alle Sätze {top} s schaffen'**
  String rangeOnSeconds(Object sets, Object top);

  /// No description provided for @rangeOnReps.
  ///
  /// In de, this message translates to:
  /// **'{sets} · Gewicht steigt erst, wenn alle Sätze {top} Wdh. schaffen'**
  String rangeOnReps(Object sets, Object top);

  /// No description provided for @upToSeconds.
  ///
  /// In de, this message translates to:
  /// **'Bis Sekunden'**
  String get upToSeconds;

  /// No description provided for @upToReps.
  ///
  /// In de, this message translates to:
  /// **'Bis Wiederholungen'**
  String get upToReps;

  /// No description provided for @rest.
  ///
  /// In de, this message translates to:
  /// **'Pause'**
  String get rest;

  /// No description provided for @minSecOrSec.
  ///
  /// In de, this message translates to:
  /// **'min:s oder s'**
  String get minSecOrSec;

  /// No description provided for @afterMissedSet.
  ///
  /// In de, this message translates to:
  /// **'Nach nicht geschafftem Satz'**
  String get afterMissedSet;

  /// No description provided for @sameAsAbove.
  ///
  /// In de, this message translates to:
  /// **'Wie oben'**
  String get sameAsAbove;

  /// No description provided for @adjustWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht und Steigerung'**
  String get adjustWeight;

  /// No description provided for @autoRangeTitle.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungs- oder Zeitspanne'**
  String get autoRangeTitle;

  /// No description provided for @autoWeightTitle.
  ///
  /// In de, this message translates to:
  /// **'Gewicht steigern'**
  String get autoWeightTitle;

  /// No description provided for @autoBridgeTitle.
  ///
  /// In de, this message translates to:
  /// **'Mehr Wiederholungen bei gleichem Gewicht'**
  String get autoBridgeTitle;

  /// No description provided for @autoDeloadTitle.
  ///
  /// In de, this message translates to:
  /// **'Gewicht senken'**
  String get autoDeloadTitle;

  /// No description provided for @autoHelp.
  ///
  /// In de, this message translates to:
  /// **'So funktioniert Auto'**
  String get autoHelp;

  /// No description provided for @autoHintReps.
  ///
  /// In de, this message translates to:
  /// **'Auto nutzt deine Wiederholungsreserve.'**
  String get autoHintReps;

  /// No description provided for @autoHintTimed.
  ///
  /// In de, this message translates to:
  /// **'Auto steigert das Gewicht in kleinen Schritten.'**
  String get autoHintTimed;

  /// No description provided for @automatic.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get automatic;

  /// No description provided for @fixed.
  ///
  /// In de, this message translates to:
  /// **'Fest'**
  String get fixed;

  /// No description provided for @increaseOnSuccess.
  ///
  /// In de, this message translates to:
  /// **'Steigerung bei Erfolg'**
  String get increaseOnSuccess;

  /// No description provided for @increaseOn.
  ///
  /// In de, this message translates to:
  /// **'+{weight}, wenn alle Sätze geschafft'**
  String increaseOn(Object weight);

  /// No description provided for @offWeightStays.
  ///
  /// In de, this message translates to:
  /// **'Aus · Gewicht bleibt gleich'**
  String get offWeightStays;

  /// No description provided for @decreaseOnMiss.
  ///
  /// In de, this message translates to:
  /// **'Senkung bei Misserfolg'**
  String get decreaseOnMiss;

  /// No description provided for @decreaseOn.
  ///
  /// In de, this message translates to:
  /// **'−{weight} nach {n}× nicht geschafft'**
  String decreaseOn(Object weight, Object n);

  /// No description provided for @decreaseAfter.
  ///
  /// In de, this message translates to:
  /// **'Senken nach Fehlversuchen in Folge'**
  String get decreaseAfter;

  /// No description provided for @summaryCardio.
  ///
  /// In de, this message translates to:
  /// **'{name}: Ziel {goal}. Im Training startest du die Stoppuhr mit einem Tipp.'**
  String summaryCardio(Object name, Object goal);

  /// No description provided for @planNoWeight.
  ///
  /// In de, this message translates to:
  /// **'{sets} ohne Gewicht'**
  String planNoWeight(Object sets);

  /// No description provided for @planWithWeight.
  ///
  /// In de, this message translates to:
  /// **'{sets} mit {weight}'**
  String planWithWeight(Object sets, Object weight);

  /// No description provided for @summaryTraining.
  ///
  /// In de, this message translates to:
  /// **'{name}: {plan}. Nur für dieses Training, der Plan bleibt, wie er ist.'**
  String summaryTraining(Object name, Object plan);

  /// No description provided for @summaryPlain.
  ///
  /// In de, this message translates to:
  /// **'{name}: {plan}.'**
  String summaryPlain(Object name, Object plan);

  /// No description provided for @summaryAuto.
  ///
  /// In de, this message translates to:
  /// **'{name}: {plan}. Gewicht passt sich automatisch an.'**
  String summaryAuto(Object name, Object plan);

  /// No description provided for @summaryUp.
  ///
  /// In de, this message translates to:
  /// **'Bei Erfolg +{weight}.'**
  String summaryUp(Object weight);

  /// No description provided for @summaryDown.
  ///
  /// In de, this message translates to:
  /// **'Nach {n}× Misserfolg −{weight}.'**
  String summaryDown(Object n, Object weight);

  /// No description provided for @summaryFixed.
  ///
  /// In de, this message translates to:
  /// **'Gewicht wird nicht automatisch angepasst.'**
  String get summaryFixed;

  /// No description provided for @autoRuleRange.
  ///
  /// In de, this message translates to:
  /// **'Auto prüft eine Steigerung erst, wenn alle Sätze das obere Ziel der Spanne erreichen. Ist die nächste Stufe dann noch zu groß, verlängert Auto eine Wiederholungsspanne um bis zu drei Wiederholungen. Danach steigt das Gewicht auch, wenn du damit voraussichtlich eine Wiederholung unter der Spanne anfängst.'**
  String get autoRuleRange;

  /// No description provided for @own.
  ///
  /// In de, this message translates to:
  /// **'Eigene'**
  String get own;

  /// No description provided for @leftAbout.
  ///
  /// In de, this message translates to:
  /// **'noch {about}'**
  String leftAbout(Object about);

  /// No description provided for @doneAround.
  ///
  /// In de, this message translates to:
  /// **'fertig gegen {time}'**
  String doneAround(Object time);

  /// No description provided for @timeLeftTitle.
  ///
  /// In de, this message translates to:
  /// **'Restzeit'**
  String get timeLeftTitle;

  /// No description provided for @timeLeftHint.
  ///
  /// In de, this message translates to:
  /// **'Geschätzt aus deinem eigenen Tempo: Für jede Übung zählen Aufbau und Zeit von Satz zu Satz aus deinen letzten bis zu 10 Trainings, jeweils der mittlere Wert.\n\nIst eine Übung noch neu, rechnet die App mit deiner eingestellten Pause und typischem Tempo, angepasst daran, wie schnell du sonst trainierst.\n\nLange Unterbrechungen zählen nicht.'**
  String get timeLeftHint;

  /// No description provided for @untilTime.
  ///
  /// In de, this message translates to:
  /// **'bis {time}'**
  String untilTime(Object time);

  /// No description provided for @alreadyInTraining.
  ///
  /// In de, this message translates to:
  /// **'Schon im Training'**
  String get alreadyInTraining;

  /// No description provided for @kindStays.
  ///
  /// In de, this message translates to:
  /// **'Nach dem ersten Satz bleibt die Art, wie sie ist'**
  String get kindStays;

  /// No description provided for @moveUp.
  ///
  /// In de, this message translates to:
  /// **'Nach oben'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In de, this message translates to:
  /// **'Nach unten'**
  String get moveDown;

  /// No description provided for @remove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get remove;

  /// No description provided for @noSetsDiscard.
  ///
  /// In de, this message translates to:
  /// **'Keine Sätze geloggt. Training verwerfen?'**
  String get noSetsDiscard;

  /// No description provided for @notAllSetsFinish.
  ///
  /// In de, this message translates to:
  /// **'Nicht alle Sätze erledigt. Trotzdem beenden?'**
  String get notAllSetsFinish;

  /// No description provided for @discard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get discard;

  /// No description provided for @finish.
  ///
  /// In de, this message translates to:
  /// **'Beenden'**
  String get finish;

  /// No description provided for @stripPickUp.
  ///
  /// In de, this message translates to:
  /// **'AUFNEHMEN'**
  String get stripPickUp;

  /// No description provided for @stripHold.
  ///
  /// In de, this message translates to:
  /// **'HALTEN'**
  String get stripHold;

  /// No description provided for @holdGoal.
  ///
  /// In de, this message translates to:
  /// **'Ziel {goal} s'**
  String holdGoal(Object goal);

  /// No description provided for @stop.
  ///
  /// In de, this message translates to:
  /// **'Stopp'**
  String get stop;

  /// No description provided for @pause.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get pause;

  /// No description provided for @resumeRest.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get resumeRest;

  /// No description provided for @restart.
  ///
  /// In de, this message translates to:
  /// **'Neu starten'**
  String get restart;

  /// No description provided for @restOf.
  ///
  /// In de, this message translates to:
  /// **'von {time}'**
  String restOf(Object time);

  /// No description provided for @restGoal.
  ///
  /// In de, this message translates to:
  /// **'Ziel {time}'**
  String restGoal(Object time);

  /// No description provided for @stripPaused.
  ///
  /// In de, this message translates to:
  /// **'ANGEHALTEN'**
  String get stripPaused;

  /// No description provided for @stripRest.
  ///
  /// In de, this message translates to:
  /// **'PAUSE'**
  String get stripRest;

  /// No description provided for @stripWaitingForPulse.
  ///
  /// In de, this message translates to:
  /// **'Puls noch hoch'**
  String get stripWaitingForPulse;

  /// No description provided for @simulatedPulse.
  ///
  /// In de, this message translates to:
  /// **'{bpm} bpm (sim.)'**
  String simulatedPulse(int bpm);

  /// No description provided for @pulseSensor.
  ///
  /// In de, this message translates to:
  /// **'Pulssensor verbinden'**
  String get pulseSensor;

  /// No description provided for @pulseDisconnect.
  ///
  /// In de, this message translates to:
  /// **'Pulssensor trennen'**
  String get pulseDisconnect;

  /// No description provided for @pulseSearching.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Pulssensoren …'**
  String get pulseSearching;

  /// No description provided for @pulseChooseSensor.
  ///
  /// In de, this message translates to:
  /// **'Wähle deinen Pulssensor aus.'**
  String get pulseChooseSensor;

  /// No description provided for @pulseNoDevices.
  ///
  /// In de, this message translates to:
  /// **'Kein Sensor gefunden. Aktiviere die Pulsübertragung am Sensor.'**
  String get pulseNoDevices;

  /// No description provided for @pulseScanFailed.
  ///
  /// In de, this message translates to:
  /// **'Bluetooth-Suche fehlgeschlagen. Prüfe Bluetooth und die App-Berechtigungen.'**
  String get pulseScanFailed;

  /// No description provided for @pulseConnectFailed.
  ///
  /// In de, this message translates to:
  /// **'Verbindung zum Pulssensor fehlgeschlagen.'**
  String get pulseConnectFailed;

  /// No description provided for @pulseNoSignal.
  ///
  /// In de, this message translates to:
  /// **'Puls: kein Signal'**
  String get pulseNoSignal;

  /// No description provided for @pulseUnnamed.
  ///
  /// In de, this message translates to:
  /// **'Unbenannter Sensor'**
  String get pulseUnnamed;

  /// No description provided for @pulseLastUsed.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt verbunden'**
  String get pulseLastUsed;

  /// No description provided for @pulseUnsure.
  ///
  /// In de, this message translates to:
  /// **'unsicher · Sitz prüfen'**
  String get pulseUnsure;

  /// No description provided for @livePulse.
  ///
  /// In de, this message translates to:
  /// **'{bpm} bpm'**
  String livePulse(int bpm);

  /// No description provided for @stripSoon.
  ///
  /// In de, this message translates to:
  /// **'GLEICH WEITER'**
  String get stripSoon;

  /// No description provided for @stripGo.
  ///
  /// In de, this message translates to:
  /// **'LOS'**
  String get stripGo;

  /// No description provided for @stripLate.
  ///
  /// In de, this message translates to:
  /// **'ÜBERZOGEN'**
  String get stripLate;

  /// No description provided for @rirQuestion.
  ///
  /// In de, this message translates to:
  /// **'Wie viele gingen noch?'**
  String get rirQuestion;

  /// No description provided for @restLine.
  ///
  /// In de, this message translates to:
  /// **'Pause {time}'**
  String restLine(Object time);

  /// No description provided for @now.
  ///
  /// In de, this message translates to:
  /// **'JETZT'**
  String get now;

  /// No description provided for @startStopwatch.
  ///
  /// In de, this message translates to:
  /// **' Start'**
  String get startStopwatch;

  /// No description provided for @enterDistance.
  ///
  /// In de, this message translates to:
  /// **'Distanz eintragen'**
  String get enterDistance;

  /// No description provided for @rangeGoalDone.
  ///
  /// In de, this message translates to:
  /// **'{goal} geschafft'**
  String rangeGoalDone(String goal);

  /// No description provided for @rangeDone.
  ///
  /// In de, this message translates to:
  /// **'{goal} geschafft · nächstes Mal schwerer'**
  String rangeDone(Object goal);

  /// No description provided for @rangeIncreaseAt.
  ///
  /// In de, this message translates to:
  /// **'Steigerung bei {goal}'**
  String rangeIncreaseAt(Object goal);

  /// No description provided for @rangeAllTop.
  ///
  /// In de, this message translates to:
  /// **'Steigerung bei {goal} · bisher alle oben'**
  String rangeAllTop(Object goal);

  /// No description provided for @rangeMissingReps.
  ///
  /// In de, this message translates to:
  /// **'Steigerung bei {goal} · noch {n} Wdh.'**
  String rangeMissingReps(Object goal, Object n);

  /// No description provided for @rangeMissingSeconds.
  ///
  /// In de, this message translates to:
  /// **'Steigerung bei {goal} · noch {n} s'**
  String rangeMissingSeconds(Object goal, Object n);

  /// No description provided for @weightBetween.
  ///
  /// In de, this message translates to:
  /// **'Gewicht zwischen {min} und {max}'**
  String weightBetween(Object min, Object max);

  /// No description provided for @applyTo.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen für'**
  String get applyTo;

  /// No description provided for @openSets.
  ///
  /// In de, this message translates to:
  /// **'Offene Sätze'**
  String get openSets;

  /// No description provided for @minutesUnit.
  ///
  /// In de, this message translates to:
  /// **'Min'**
  String get minutesUnit;

  /// No description provided for @distanceOptional.
  ///
  /// In de, this message translates to:
  /// **'Distanz (optional)'**
  String get distanceOptional;

  /// No description provided for @hintsCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Hinweis} other{{n} Hinweise}}'**
  String hintsCount(int n);

  /// No description provided for @pairsBalanced.
  ///
  /// In de, this message translates to:
  /// **'  · {ok} von {total} ausgewogen'**
  String pairsBalanced(Object ok, Object total);

  /// No description provided for @allPairsBalanced.
  ///
  /// In de, this message translates to:
  /// **'Alle Muskelpaare ausgewogen'**
  String get allPairsBalanced;

  /// No description provided for @balanceScaleHint.
  ///
  /// In de, this message translates to:
  /// **'Im markierten Bereich ist das Paar ausgewogen. Zu kurz kommt eine Seite erst, wenn ihr mindestens 10 % und ein Satz pro Woche fehlen. Tippe auf ein Paar für Verlauf und Details.'**
  String get balanceScaleHint;

  /// No description provided for @balanceHistory.
  ///
  /// In de, this message translates to:
  /// **'Balanceverlauf'**
  String get balanceHistory;

  /// No description provided for @balanceHistoryGuide.
  ///
  /// In de, this message translates to:
  /// **'Zielbereich · {range}'**
  String balanceHistoryGuide(Object range);

  /// No description provided for @balanceHistoryHint.
  ///
  /// In de, this message translates to:
  /// **'Jeder Wochenpunkt umfasst die letzten {days} Tage. Tippe auf einen Punkt für das Verhältnis.'**
  String balanceHistoryHint(Object days);

  /// No description provided for @balanceHistoryNoSets.
  ///
  /// In de, this message translates to:
  /// **'Keine Sätze in diesem Zeitraum'**
  String get balanceHistoryNoSets;

  /// No description provided for @balanceImbalance.
  ///
  /// In de, this message translates to:
  /// **'Ungleichgewicht · {group} kommt zu kurz'**
  String balanceImbalance(Object group);

  /// No description provided for @strengthTrend.
  ///
  /// In de, this message translates to:
  /// **'Kraft im Verlauf'**
  String get strengthTrend;

  /// No description provided for @trendUp.
  ///
  /// In de, this message translates to:
  /// **'↗ steigt'**
  String get trendUp;

  /// No description provided for @trendDown.
  ///
  /// In de, this message translates to:
  /// **'↘ sinkt'**
  String get trendDown;

  /// No description provided for @trendFlat.
  ///
  /// In de, this message translates to:
  /// **'→ stabil'**
  String get trendFlat;

  /// No description provided for @strengthTrendHint.
  ///
  /// In de, this message translates to:
  /// **'Verhältnis aus dem geschätzten 1RM über 90 Tage, am Anfang und am Ende jeweils der Schnitt aus bis zu 3 Trainings. Zeigt deine Entwicklung, keinen Vergleich mit Literaturwerten.'**
  String get strengthTrendHint;

  /// No description provided for @balanceDetail.
  ///
  /// In de, this message translates to:
  /// **'{a} {aSets} · {b} {bSets} Sätze pro Woche{note}. {group} bei {ratio}, Richtwert {range}.'**
  String balanceDetail(
    Object a,
    Object aSets,
    Object b,
    Object bSets,
    Object note,
    Object group,
    Object ratio,
    Object range,
  );

  /// No description provided for @balanced.
  ///
  /// In de, this message translates to:
  /// **'✓ Ausgewogen'**
  String get balanced;

  /// No description provided for @balanceInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'Balance: was dahintersteckt'**
  String get balanceInfoTitle;

  /// No description provided for @infoProven.
  ///
  /// In de, this message translates to:
  /// **'Was belegt ist'**
  String get infoProven;

  /// No description provided for @infoProven1.
  ///
  /// In de, this message translates to:
  /// **'Mehr Sätze pro Muskel und Woche bringen mehr Muskelwachstum, abgestuft nach unter 5, 5–9 und 10+ Sätzen [1].'**
  String get infoProven1;

  /// No description provided for @infoProven2.
  ///
  /// In de, this message translates to:
  /// **'Hilfsmuskeln anteilig zu zählen bildet das Volumen genauer ab: 5 Sätze Curls und 5 Sätze Rudern ergeben 7,5 Bizeps-Sätze [2].'**
  String get infoProven2;

  /// No description provided for @infoUncertain.
  ///
  /// In de, this message translates to:
  /// **'Was unsicher ist'**
  String get infoUncertain;

  /// No description provided for @infoUncertain1.
  ///
  /// In de, this message translates to:
  /// **'Ob Ungleichgewichte zwischen Drücken und Ziehen das Verletzungsrisiko erhöhen, ist nicht untersucht.'**
  String get infoUncertain1;

  /// No description provided for @infoUncertain2.
  ///
  /// In de, this message translates to:
  /// **'Für das Verhältnis Beinbeuger zu Quadrizeps gibt es nur sehr begrenzte Evidenz als Risikofaktor [3].'**
  String get infoUncertain2;

  /// No description provided for @infoUncertain3.
  ///
  /// In de, this message translates to:
  /// **'Deshalb zeigt FerroLog Hinweise, keine Warnungen.'**
  String get infoUncertain3;

  /// No description provided for @infoGuides.
  ///
  /// In de, this message translates to:
  /// **'Woher die Richtwerte kommen'**
  String get infoGuides;

  /// No description provided for @infoGuides1.
  ///
  /// In de, this message translates to:
  /// **'Drücken : Ziehen 1:1 bis 1:1,5 ist eine Trainerempfehlung, kein Studienwert. Regeln wie 2:1 oder 3:1 sind Faustregeln [4].'**
  String get infoGuides1;

  /// No description provided for @infoGuides2.
  ///
  /// In de, this message translates to:
  /// **'Beinbeuger ab 60 % lehnt sich an Labormessungen an (H:Q > 0,6) [5]. Die stammen aus der Isokinetik und lassen sich nicht direkt auf Kniebeuge und Kreuzheben übertragen.'**
  String get infoGuides2;

  /// No description provided for @infoGuides3.
  ///
  /// In de, this message translates to:
  /// **'Freizeitsportler drücken in Tests 1,5- bis 2,7-mal so viel, wie sie ziehen [6].'**
  String get infoGuides3;

  /// No description provided for @infoGuides4.
  ///
  /// In de, this message translates to:
  /// **'Bei der Schulter liegt die Außenrotation in Kraftmessungen bei 86–99 % der Innenrotation [7]. Für Sätze gibt es keinen Studienwert, der Richtwert ist bewusst niedrig angesetzt.'**
  String get infoGuides4;

  /// No description provided for @infoGuides5.
  ///
  /// In de, this message translates to:
  /// **'Bei Bauch und unterem Rücken widersprechen sich die Studien, welche Seite bei Rückenschmerzen schwächer ist [8, 9]. Der Richtwert ist deshalb breit und symmetrisch.'**
  String get infoGuides5;

  /// No description provided for @infoGuideRanges.
  ///
  /// In de, this message translates to:
  /// **'FerroLog verwendet einstellbare Zielbereiche für das Verhältnis der abgeschlossenen Sätze.'**
  String get infoGuideRanges;

  /// No description provided for @infoMath.
  ///
  /// In de, this message translates to:
  /// **'Wie FerroLog rechnet'**
  String get infoMath;

  /// No description provided for @infoMath1.
  ///
  /// In de, this message translates to:
  /// **'Jede Übung zählt voll für ihre Hauptgruppe und halb für Hilfsmuskeln.'**
  String get infoMath1;

  /// No description provided for @infoMath2.
  ///
  /// In de, this message translates to:
  /// **'Sätze pro Woche, gemittelt über die letzten 28 Tage, je Paar als Verhältnis.'**
  String get infoMath2;

  /// No description provided for @infoMath3.
  ///
  /// In de, this message translates to:
  /// **'Kraftverhältnisse (geschätztes 1RM) nur als Verlauf, nicht gegen Literaturwerte.'**
  String get infoMath3;

  /// No description provided for @infoMath4.
  ///
  /// In de, this message translates to:
  /// **'Alle Richtwerte kannst du anpassen.'**
  String get infoMath4;

  /// No description provided for @infoScale.
  ///
  /// In de, this message translates to:
  /// **'So liest du die Waage'**
  String get infoScale;

  /// No description provided for @infoScale1.
  ///
  /// In de, this message translates to:
  /// **'Im markierten Band liegt das Paar im Richtwert. Außerhalb zeigt der Punkt zur Seite mit mehr Sätzen relativ zum Richtwert.'**
  String get infoScale1;

  /// No description provided for @infoScale2.
  ///
  /// In de, this message translates to:
  /// **'Der Richtwert stammt aus der Trainingspraxis und ist keine medizinische Grenze. Hilfsmuskeln zählen halb.'**
  String get infoScale2;

  /// No description provided for @adjustGuides.
  ///
  /// In de, this message translates to:
  /// **'Richtwerte anpassen'**
  String get adjustGuides;

  /// No description provided for @sources.
  ///
  /// In de, this message translates to:
  /// **'QUELLEN'**
  String get sources;

  /// No description provided for @guides.
  ///
  /// In de, this message translates to:
  /// **'Richtwerte'**
  String get guides;

  /// No description provided for @guidesHint.
  ///
  /// In de, this message translates to:
  /// **'Seite rechts im Verhältnis zur Seite links, in Prozent der Sätze.'**
  String get guidesHint;

  /// No description provided for @resetDefaults.
  ///
  /// In de, this message translates to:
  /// **'Auf Standard zurücksetzen'**
  String get resetDefaults;

  /// No description provided for @sourceShoulderNorms.
  ///
  /// In de, this message translates to:
  /// **'Handdynamometer-Normwerte, Schulterrotation'**
  String get sourceShoulderNorms;

  /// No description provided for @sourceTrunk.
  ///
  /// In de, this message translates to:
  /// **'Rumpf-Ausdauer Flexion/Extension (MMU)'**
  String get sourceTrunk;

  /// No description provided for @piNoJson.
  ///
  /// In de, this message translates to:
  /// **'Kein JSON gefunden. Kopier den ganzen Codeblock aus dem Chat.'**
  String get piNoJson;

  /// No description provided for @piBrokenJson.
  ///
  /// In de, this message translates to:
  /// **'Das JSON ist unvollständig oder fehlerhaft: {error}'**
  String piBrokenJson(Object error);

  /// No description provided for @piIsExport.
  ///
  /// In de, this message translates to:
  /// **'Das ist ein Export mit allen Daten, kein Plan. Nimm den JSON-Block aus der Antwort der KI.'**
  String get piIsExport;

  /// No description provided for @piNotPlan.
  ///
  /// In de, this message translates to:
  /// **'Das ist kein FerroLog-Plan (app \"ferrolog\", kind \"plan\" fehlt).'**
  String get piNotPlan;

  /// No description provided for @piVersion.
  ///
  /// In de, this message translates to:
  /// **'Version {v} kennt diese App nicht.'**
  String piVersion(Object v);

  /// No description provided for @piNoWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Der Plan enthält keine Workouts.'**
  String get piNoWorkouts;

  /// No description provided for @piWorkoutNotObject.
  ///
  /// In de, this message translates to:
  /// **'Workout {n} ist kein Objekt.'**
  String piWorkoutNotObject(Object n);

  /// No description provided for @piWorkoutTwice.
  ///
  /// In de, this message translates to:
  /// **'Workout {id} steht zweimal im Plan.'**
  String piWorkoutTwice(Object id);

  /// No description provided for @piDeleteMissing.
  ///
  /// In de, this message translates to:
  /// **'Das Workout zum Löschen ({name}) gibt es nicht.'**
  String piDeleteMissing(Object name);

  /// No description provided for @piWorkoutNoName.
  ///
  /// In de, this message translates to:
  /// **'Workout {n} hat keinen Namen.'**
  String piWorkoutNoName(Object n);

  /// No description provided for @piNoExercises.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ hat keine Übungen.'**
  String piNoExercises(Object name);

  /// No description provided for @piExerciseWhere.
  ///
  /// In de, this message translates to:
  /// **'„{name}“, Übung {n}'**
  String piExerciseWhere(Object name, Object n);

  /// No description provided for @piExerciseTwice.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ hat „{exercise}“ zweimal. Mehr Sätze oder setWeights statt einer zweiten Übung.'**
  String piExerciseTwice(Object name, Object exercise);

  /// No description provided for @piNotObject.
  ///
  /// In de, this message translates to:
  /// **'{where} ist kein Objekt.'**
  String piNotObject(Object where);

  /// No description provided for @piNoName.
  ///
  /// In de, this message translates to:
  /// **'{where} hat keinen Namen.'**
  String piNoName(Object where);

  /// No description provided for @piQuoted.
  ///
  /// In de, this message translates to:
  /// **'„{name}“'**
  String piQuoted(Object name);

  /// No description provided for @piNotInt.
  ///
  /// In de, this message translates to:
  /// **'{label}: \"{key}\" fehlt oder ist keine ganze Zahl.'**
  String piNotInt(Object label, Object key);

  /// No description provided for @piNoWeight.
  ///
  /// In de, this message translates to:
  /// **'{label}: \"weight\" fehlt.'**
  String piNoWeight(Object label);

  /// No description provided for @piBadType.
  ///
  /// In de, this message translates to:
  /// **'{label}: Art \"{type}\" gibt es nicht.'**
  String piBadType(Object label, Object type);

  /// No description provided for @piBadSets.
  ///
  /// In de, this message translates to:
  /// **'{label}: Sätze oder Wiederholungen ungültig.'**
  String piBadSets(Object label);

  /// No description provided for @piSetWeights.
  ///
  /// In de, this message translates to:
  /// **'{label}: setWeights passt nicht zu {n} Sätzen.'**
  String piSetWeights(Object label, Object n);

  /// No description provided for @piSetReps.
  ///
  /// In de, this message translates to:
  /// **'{label}: setReps passt nicht zu {n} Sätzen.'**
  String piSetReps(Object label, Object n);

  /// No description provided for @piMaxReps.
  ///
  /// In de, this message translates to:
  /// **'{label}: maxReps muss über reps liegen.'**
  String piMaxReps(Object label);

  /// No description provided for @piMinWeight.
  ///
  /// In de, this message translates to:
  /// **'{label}: Gewicht unter {min} kg.'**
  String piMinWeight(Object label, Object min);

  /// No description provided for @piBadMuscle.
  ///
  /// In de, this message translates to:
  /// **'{label}: Muskel \"{muscle}\" gibt es nicht.'**
  String piBadMuscle(Object label, Object muscle);

  /// No description provided for @aspectName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get aspectName;

  /// No description provided for @aspectKind.
  ///
  /// In de, this message translates to:
  /// **'Art'**
  String get aspectKind;

  /// No description provided for @aspectWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht'**
  String get aspectWeight;

  /// No description provided for @aspectIncrease.
  ///
  /// In de, this message translates to:
  /// **'Steigerung'**
  String get aspectIncrease;

  /// No description provided for @aspectDeload.
  ///
  /// In de, this message translates to:
  /// **'Entlastung'**
  String get aspectDeload;

  /// No description provided for @off.
  ///
  /// In de, this message translates to:
  /// **'aus'**
  String get off;

  /// No description provided for @deloadAfter.
  ///
  /// In de, this message translates to:
  /// **'−{weight} nach {n} Fehlversuchen'**
  String deloadAfter(Object weight, Object n);

  /// No description provided for @restAfterMiss.
  ///
  /// In de, this message translates to:
  /// **'nach Fehlversuch {s} s'**
  String restAfterMiss(Object s);

  /// No description provided for @timedKind.
  ///
  /// In de, this message translates to:
  /// **'auf Zeit'**
  String get timedKind;

  /// No description provided for @noWeightShort.
  ///
  /// In de, this message translates to:
  /// **'ohne Gewicht'**
  String get noWeightShort;

  /// No description provided for @days30.
  ///
  /// In de, this message translates to:
  /// **'30 Tage'**
  String get days30;

  /// No description provided for @days90.
  ///
  /// In de, this message translates to:
  /// **'90 Tage'**
  String get days90;

  /// No description provided for @year1.
  ///
  /// In de, this message translates to:
  /// **'1 Jahr'**
  String get year1;

  /// No description provided for @allTime.
  ///
  /// In de, this message translates to:
  /// **'Gesamt'**
  String get allTime;

  /// No description provided for @statsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Statistiken gibt’s nach dem ersten Training.'**
  String get statsEmpty;

  /// No description provided for @noTrainingInPeriod.
  ///
  /// In de, this message translates to:
  /// **'Kein Training in diesem Zeitraum.'**
  String get noTrainingInPeriod;

  /// No description provided for @noCompleteExerciseInPeriod.
  ///
  /// In de, this message translates to:
  /// **'In diesem Zeitraum wurden bei dieser Übung nie alle Sätze erfasst.'**
  String get noCompleteExerciseInPeriod;

  /// No description provided for @background.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund'**
  String get background;

  /// No description provided for @strengthProgress.
  ///
  /// In de, this message translates to:
  /// **'Kraftentwicklung'**
  String get strengthProgress;

  /// No description provided for @chartWeightHint.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsgewicht aus Trainings, in denen alle Sätze der Übung erfasst wurden. ▲ = Rückschritt.'**
  String get chartWeightHint;

  /// No description provided for @chartE1rmHint.
  ///
  /// In de, this message translates to:
  /// **'Veränderung der Bester-Satz-Schätzung (1RM) seit dem ersten Training im Zeitraum mit allen Sätzen der Übung. ▲ = Rückschritt.'**
  String get chartE1rmHint;

  /// No description provided for @exercises.
  ///
  /// In de, this message translates to:
  /// **'Übungen'**
  String get exercises;

  /// No description provided for @statusLast4Weeks.
  ///
  /// In de, this message translates to:
  /// **'Status: letzte 4 Wochen'**
  String get statusLast4Weeks;

  /// No description provided for @exercisesCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Übung} other{{n} Übungen}}'**
  String exercisesCount(int n);

  /// No description provided for @stuckCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 hängt fest} other{{n} hängen fest}}'**
  String stuckCount(int n);

  /// No description provided for @perWeek.
  ///
  /// In de, this message translates to:
  /// **'Pro Woche'**
  String get perWeek;

  /// No description provided for @goalWeeksHit.
  ///
  /// In de, this message translates to:
  /// **'Ziel {goal} · {hit} von {weeks} Wochen'**
  String goalWeeksHit(Object goal, Object hit, Object weeks);

  /// No description provided for @avgDuration.
  ///
  /// In de, this message translates to:
  /// **'Übliche Dauer'**
  String get avgDuration;

  /// No description provided for @volumeVsBefore.
  ///
  /// In de, this message translates to:
  /// **'{delta} % zum Zeitraum davor'**
  String volumeVsBefore(Object delta);

  /// No description provided for @withRecord.
  ///
  /// In de, this message translates to:
  /// **'Mit Rekord'**
  String get withRecord;

  /// No description provided for @xOfY.
  ///
  /// In de, this message translates to:
  /// **'{x} von {y}'**
  String xOfY(Object x, Object y);

  /// No description provided for @noNewBest.
  ///
  /// In de, this message translates to:
  /// **'kein neues Höchstgewicht'**
  String get noNewBest;

  /// No description provided for @week.
  ///
  /// In de, this message translates to:
  /// **'Woche'**
  String get week;

  /// No description provided for @month.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get month;

  /// No description provided for @trainingsPerWeek.
  ///
  /// In de, this message translates to:
  /// **'Trainingstage pro Woche'**
  String get trainingsPerWeek;

  /// No description provided for @lineGoalWeek.
  ///
  /// In de, this message translates to:
  /// **'Linie: Ziel {goal}× pro Woche'**
  String lineGoalWeek(Object goal);

  /// No description provided for @lineGoalMonth.
  ///
  /// In de, this message translates to:
  /// **'Schnitt je Monat · Linie: Ziel {goal}× pro Woche'**
  String lineGoalMonth(Object goal);

  /// No description provided for @minutesPerTrainingAvg.
  ///
  /// In de, this message translates to:
  /// **'Minuten pro Training, Median je {per} · Linie: Median im Zeitraum'**
  String minutesPerTrainingAvg(Object per);

  /// No description provided for @tonnesPer.
  ///
  /// In de, this message translates to:
  /// **'Tonnen je {per}'**
  String tonnesPer(Object per);

  /// No description provided for @kLbPer.
  ///
  /// In de, this message translates to:
  /// **'Tausend lb je {per}'**
  String kLbPer(Object per);

  /// No description provided for @records.
  ///
  /// In de, this message translates to:
  /// **'Rekorde'**
  String get records;

  /// No description provided for @recordsPer.
  ///
  /// In de, this message translates to:
  /// **'Neue Höchstgewichte je {per}, über alle Übungen'**
  String recordsPer(Object per);

  /// No description provided for @balanceDaysLabel.
  ///
  /// In de, this message translates to:
  /// **'{n} Tage'**
  String balanceDaysLabel(Object n);

  /// No description provided for @setsPerMuscle.
  ///
  /// In de, this message translates to:
  /// **'Sätze je Muskel'**
  String get setsPerMuscle;

  /// No description provided for @perWeekLower.
  ///
  /// In de, this message translates to:
  /// **'pro Woche'**
  String get perWeekLower;

  /// No description provided for @notTrained.
  ///
  /// In de, this message translates to:
  /// **'Nicht trainiert: {names}'**
  String notTrained(Object names);

  /// No description provided for @musclesUnder10.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Muskel unter 10 Sätzen} other{{n} Muskeln unter 10 Sätzen}}'**
  String musclesUnder10(int n);

  /// No description provided for @tapMuscle.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf einen Muskel für seine Übungen'**
  String get tapMuscle;

  /// No description provided for @under5.
  ///
  /// In de, this message translates to:
  /// **'unter 5'**
  String get under5;

  /// No description provided for @over20.
  ///
  /// In de, this message translates to:
  /// **'über 20'**
  String get over20;

  /// No description provided for @musclesBelowReference.
  ///
  /// In de, this message translates to:
  /// **'Unter 10 Sätzen pro Woche · {names}'**
  String musclesBelowReference(Object names);

  /// No description provided for @muscleBarsHint.
  ///
  /// In de, this message translates to:
  /// **'Grün markiert den Orientierungsbereich für Muskelaufbau · 10–20 Sätze pro Woche.'**
  String get muscleBarsHint;

  /// No description provided for @muscleVolumeInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'Warum 10–20 Sätze?'**
  String get muscleVolumeInfoTitle;

  /// No description provided for @muscleVolumeInfoEvidence.
  ///
  /// In de, this message translates to:
  /// **'Die Forschung zeigt im Durchschnitt mehr Muskelwachstum mit mehr wöchentlichen Sätzen. Mit steigendem Volumen wird der Zusatznutzen kleiner. Auch weniger Sätze können reichen: In einer Studie mit trainierten Männern nahm die Bizepsdicke bereits mit neun Sätzen pro Woche zu.'**
  String get muscleVolumeInfoEvidence;

  /// No description provided for @muscleVolumeInfoRange.
  ///
  /// In de, this message translates to:
  /// **'10–20 Sätze pro Muskel und Woche sind eine grobe Orientierung. Eine Übersichtsarbeit fand 12–20 Sätze für junge, trainierte Männer plausibel, mit Unterschieden je nach Muskelgruppe. Welches Volumen zu dir passt, hängt auch von Trainingsstand, Anstrengung und Erholung ab.'**
  String get muscleVolumeInfoRange;

  /// No description provided for @muscleGoal.
  ///
  /// In de, this message translates to:
  /// **'Persönliches Wochenziel'**
  String get muscleGoal;

  /// No description provided for @muscleGoalInput.
  ///
  /// In de, this message translates to:
  /// **'Sätze pro Woche'**
  String get muscleGoalInput;

  /// No description provided for @muscleGoalHelp.
  ///
  /// In de, this message translates to:
  /// **'Leer lassen, um das Ziel zu entfernen.'**
  String get muscleGoalHelp;

  /// No description provided for @muscleGoalInvalid.
  ///
  /// In de, this message translates to:
  /// **'Gib eine ganze Zahl größer als null ein.'**
  String get muscleGoalInvalid;

  /// No description provided for @muscleGoalValue.
  ///
  /// In de, this message translates to:
  /// **'Wochenziel · {n, plural, =1{1 Satz} other{{n} Sätze}}'**
  String muscleGoalValue(num n);

  /// No description provided for @muscleAvgPerWeek.
  ///
  /// In de, this message translates to:
  /// **'Ø pro Woche'**
  String get muscleAvgPerWeek;

  /// No description provided for @muscleGoalProgress.
  ///
  /// In de, this message translates to:
  /// **'Diese Woche: {done}/{goal} Sätze'**
  String muscleGoalProgress(String done, int goal);

  /// No description provided for @muscleGoalReached.
  ///
  /// In de, this message translates to:
  /// **'✓ Wochenziel erreicht'**
  String get muscleGoalReached;

  /// No description provided for @musclesNote.
  ///
  /// In de, this message translates to:
  /// **'Kraftprogramme wie 5×5 lassen bewusst Muskeln aus. Hilfsmuskeln zählen halb.'**
  String get musclesNote;

  /// No description provided for @setsPerWeek.
  ///
  /// In de, this message translates to:
  /// **'Ø {n} Sätze pro Woche im gewählten Zeitraum'**
  String setsPerWeek(Object n);

  /// No description provided for @noExerciseForMuscle.
  ///
  /// In de, this message translates to:
  /// **'Keine Übung im Zeitraum trainiert diesen Muskel.'**
  String get noExerciseForMuscle;

  /// No description provided for @setsN.
  ///
  /// In de, this message translates to:
  /// **'{n} Sätze'**
  String setsN(Object n);

  /// No description provided for @cardioPerWeek.
  ///
  /// In de, this message translates to:
  /// **'Cardio pro Woche'**
  String get cardioPerWeek;

  /// No description provided for @minutesTitle.
  ///
  /// In de, this message translates to:
  /// **'Minuten'**
  String get minutesTitle;

  /// No description provided for @avgMinPerWeek.
  ///
  /// In de, this message translates to:
  /// **'Ø {n} Min pro Woche'**
  String avgMinPerWeek(Object n);

  /// No description provided for @lineCardioTotal.
  ///
  /// In de, this message translates to:
  /// **'{n} · {cardio} gesamt'**
  String lineCardioTotal(Object n, Object cardio);

  /// No description provided for @lineSets.
  ///
  /// In de, this message translates to:
  /// **'{n} · {sets}'**
  String lineSets(Object n, Object sets);

  /// No description provided for @lineSetsUpTo.
  ///
  /// In de, this message translates to:
  /// **'{n} · {sets} · bis {weight}'**
  String lineSetsUpTo(Object n, Object sets, Object weight);

  /// No description provided for @lineSetsLast.
  ///
  /// In de, this message translates to:
  /// **'{n} · {sets} · zuletzt {weight}'**
  String lineSetsLast(Object n, Object sets, Object weight);

  /// No description provided for @lineVolume.
  ///
  /// In de, this message translates to:
  /// **'{n} · Gesamt {volume}'**
  String lineVolume(Object n, Object volume);

  /// No description provided for @trendHint.
  ///
  /// In de, this message translates to:
  /// **'Trend: geschätztes 1RM im Schnitt aller Sätze, deine letzten bis zu 3 Trainings gegen bis zu 3 von vor 4 Wochen. Ohne Gewicht zählen Wiederholungen oder Sekunden.'**
  String get trendHint;

  /// No description provided for @trendNew.
  ///
  /// In de, this message translates to:
  /// **'neu'**
  String get trendNew;

  /// No description provided for @trendRising.
  ///
  /// In de, this message translates to:
  /// **'steigt'**
  String get trendRising;

  /// No description provided for @trendDeclining.
  ///
  /// In de, this message translates to:
  /// **'sinkt'**
  String get trendDeclining;

  /// No description provided for @trendSteady.
  ///
  /// In de, this message translates to:
  /// **'stabil'**
  String get trendSteady;

  /// No description provided for @trendStuck.
  ///
  /// In de, this message translates to:
  /// **'hängt fest'**
  String get trendStuck;

  /// No description provided for @mergeWith.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ zusammenführen mit'**
  String mergeWith(Object name);

  /// No description provided for @noOtherExercise.
  ///
  /// In de, this message translates to:
  /// **'Keine andere Übung mit Verlauf.'**
  String get noOtherExercise;

  /// No description provided for @mergeAsk.
  ///
  /// In de, this message translates to:
  /// **'Alle Trainings von „{name}“ heißen danach „{target}“, auch in den Workouts. Das lässt sich nicht rückgängig machen.'**
  String mergeAsk(Object name, Object target);

  /// No description provided for @mergeMenu.
  ///
  /// In de, this message translates to:
  /// **'Mit anderer Übung zusammenführen'**
  String get mergeMenu;

  /// No description provided for @skippedOn.
  ///
  /// In de, this message translates to:
  /// **'Keine Sätze geloggt am {dates}'**
  String skippedOn(Object dates);

  /// No description provided for @weight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht'**
  String get weight;

  /// No description provided for @bestE1rm.
  ///
  /// In de, this message translates to:
  /// **'Bestes 1RM {weight}'**
  String bestE1rm(Object weight);

  /// No description provided for @measureWeightHint.
  ///
  /// In de, this message translates to:
  /// **'Schwerster erledigter Satz ({unit}). ▲ = Rückschritt.'**
  String measureWeightHint(Object unit);

  /// No description provided for @measureE1rmHint.
  ///
  /// In de, this message translates to:
  /// **'Bester-Satz-Schätzung: das höchste geschätzte 1RM (kg × (1 + Wdh./30)) eines Satzes, aus Trainings mit allen Sätzen der Übung ({unit}). ▲ = Rückschritt.'**
  String measureE1rmHint(Object unit);

  /// No description provided for @measureVolumeHint.
  ///
  /// In de, this message translates to:
  /// **'Volumen: Gewicht × Wiederholungen ({unit}). ▲ = Rückschritt.'**
  String measureVolumeHint(Object unit);

  /// No description provided for @minutesPerTraining.
  ///
  /// In de, this message translates to:
  /// **'Minuten pro Training'**
  String get minutesPerTraining;

  /// No description provided for @cardioTotal.
  ///
  /// In de, this message translates to:
  /// **'Gesamt: {minutes} in {trainings}'**
  String cardioTotal(Object minutes, Object trainings);

  /// No description provided for @notifyAllDone.
  ///
  /// In de, this message translates to:
  /// **'Alle Sätze geschafft'**
  String get notifyAllDone;

  /// No description provided for @notifyFinishHint.
  ///
  /// In de, this message translates to:
  /// **'Training beenden nicht vergessen'**
  String get notifyFinishHint;

  /// No description provided for @notifySetTitle.
  ///
  /// In de, this message translates to:
  /// **'{name} · Satz {set}/{sets}'**
  String notifySetTitle(String name, int set, int sets);

  /// No description provided for @notifyRestPaused.
  ///
  /// In de, this message translates to:
  /// **'Pause angehalten ({time})'**
  String notifyRestPaused(String time);

  /// No description provided for @notifyRestOver.
  ///
  /// In de, this message translates to:
  /// **'Pause vorbei'**
  String get notifyRestOver;

  /// No description provided for @notifyRestSoon.
  ///
  /// In de, this message translates to:
  /// **'Noch 30 Sekunden Pause'**
  String get notifyRestSoon;

  /// No description provided for @notifyChannelTraining.
  ///
  /// In de, this message translates to:
  /// **'Laufendes Training'**
  String get notifyChannelTraining;

  /// No description provided for @notifyChannelRest.
  ///
  /// In de, this message translates to:
  /// **'Pause vorbei'**
  String get notifyChannelRest;

  /// No description provided for @notifyChannelReminders.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen'**
  String get notifyChannelReminders;

  /// No description provided for @notifyStreakTitle.
  ///
  /// In de, this message translates to:
  /// **'Serie von {weeks} in Gefahr'**
  String notifyStreakTitle(String weeks);

  /// No description provided for @notifyStreakLastDay.
  ///
  /// In de, this message translates to:
  /// **'Heute ist der letzte Tag für dein Wochenziel.'**
  String get notifyStreakLastDay;

  /// No description provided for @notifyStreakDays.
  ///
  /// In de, this message translates to:
  /// **'Noch {n} Trainings in {n} Tagen: ab heute jeden Tag eins.'**
  String notifyStreakDays(int n);

  /// No description provided for @notifyBreakTitle.
  ///
  /// In de, this message translates to:
  /// **'Seit {days} Tagen kein Training'**
  String notifyBreakTitle(int days);

  /// No description provided for @notifyBreakText.
  ///
  /// In de, this message translates to:
  /// **'Ein kurzes Training bringt dich wieder rein.'**
  String get notifyBreakText;

  /// No description provided for @notifyBreakNext.
  ///
  /// In de, this message translates to:
  /// **'Als Nächstes: {workout}'**
  String notifyBreakNext(String workout);

  /// No description provided for @settingsNotify.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get settingsNotify;

  /// No description provided for @settingsNotifyTraining.
  ///
  /// In de, this message translates to:
  /// **'Laufendes Training'**
  String get settingsNotifyTraining;

  /// No description provided for @settingsNotifyTrainingHint.
  ///
  /// In de, this message translates to:
  /// **'Nächster Satz und Pause als Benachrichtigung, Signal am Ende der Pause auch bei gesperrtem Handy'**
  String get settingsNotifyTrainingHint;

  /// No description provided for @settingsNotifyStreak.
  ///
  /// In de, this message translates to:
  /// **'Wochenziel in Gefahr'**
  String get settingsNotifyStreak;

  /// No description provided for @settingsNotifyStreakHint.
  ///
  /// In de, this message translates to:
  /// **'Erinnert am letzten Tag, an dem das Wochenziel noch zu schaffen ist'**
  String get settingsNotifyStreakHint;

  /// No description provided for @settingsNotifyBreak.
  ///
  /// In de, this message translates to:
  /// **'Lange Pause'**
  String get settingsNotifyBreak;

  /// No description provided for @settingsNotifyBreakHint.
  ///
  /// In de, this message translates to:
  /// **'Erinnert 7 und 14 Tage nach dem letzten Training'**
  String get settingsNotifyBreakHint;

  /// No description provided for @notifyChannelRestSilent.
  ///
  /// In de, this message translates to:
  /// **'Pause vorbei (ohne Ton)'**
  String get notifyChannelRestSilent;

  /// No description provided for @loadStep.
  ///
  /// In de, this message translates to:
  /// **'Kleinster Gewichtsschritt'**
  String get loadStep;

  /// No description provided for @loadsTitle.
  ///
  /// In de, this message translates to:
  /// **'Ungleichmäßige Stufen'**
  String get loadsTitle;

  /// No description provided for @loadsHint.
  ///
  /// In de, this message translates to:
  /// **'Für Geräte, deren Gewichte nicht gleichmäßig steigen, z. B. 5, 7, 12,5 kg'**
  String get loadsHint;

  /// No description provided for @loadsAsk.
  ///
  /// In de, this message translates to:
  /// **'Welche Gewichte hat das Gerät? Steigern und Senken gehen dann immer zur nächsten Stufe.'**
  String get loadsAsk;

  /// No description provided for @loadsExample.
  ///
  /// In de, this message translates to:
  /// **'5  7  12,5  20'**
  String get loadsExample;

  /// No description provided for @loadsError.
  ///
  /// In de, this message translates to:
  /// **'Mindestens zwei Gewichte, mit Leerzeichen getrennt'**
  String get loadsError;

  /// No description provided for @loadsRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get loadsRemove;

  /// No description provided for @loadsNext.
  ///
  /// In de, this message translates to:
  /// **'Geht zur nächsten Stufe des Geräts'**
  String get loadsNext;

  /// No description provided for @loadSourceList.
  ///
  /// In de, this message translates to:
  /// **'nächste Stufe des Geräts'**
  String get loadSourceList;

  /// No description provided for @loadStepHint.
  ///
  /// In de, this message translates to:
  /// **'Um wie viel kannst du das Gesamtgewicht dieser Übung mindestens verändern? Bei 1,25 kg pro Seite sind das 2,5 kg.'**
  String get loadStepHint;

  /// No description provided for @loadStepSuggested.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag: {step}'**
  String loadStepSuggested(String step);

  /// No description provided for @fixedStepUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Ausgegraute Schritte sind bei {step} pro Gewichtsstufe nicht verfügbar.'**
  String fixedStepUnavailable(String step);

  /// No description provided for @fixedStepChoose.
  ///
  /// In de, this message translates to:
  /// **'Wähle {step} oder ein ganzzahliges Vielfaches.'**
  String fixedStepChoose(String step);

  /// No description provided for @progBridgeTarget.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungsbrücke: Ziel {reps}, ursprünglich {base} Wdh.'**
  String progBridgeTarget(int reps, int base);

  /// No description provided for @progReserveNeeded.
  ///
  /// In de, this message translates to:
  /// **'Gewicht gehalten · Wiederholungsreserve fehlt'**
  String get progReserveNeeded;

  /// No description provided for @progBridgeRange.
  ///
  /// In de, this message translates to:
  /// **'Spanne verlängert: bis {top} Wdh., dann mehr Gewicht'**
  String progBridgeRange(Object top);

  /// No description provided for @progBridgeSeconds.
  ///
  /// In de, this message translates to:
  /// **'Zeitbrücke: Ziel {seconds} s, ursprünglich {base} s'**
  String progBridgeSeconds(int seconds, int base);

  /// No description provided for @progStepTooLarge.
  ///
  /// In de, this message translates to:
  /// **'Gewicht gehalten · nächste Stufe zu groß'**
  String get progStepTooLarge;

  /// No description provided for @autoRuleDone.
  ///
  /// In de, this message translates to:
  /// **'Sind alle Sätze geschafft, prüft Auto mit deiner Reserve im letzten Satz, ob die nächste Gewichtsstufe zum Grundziel passt. Bei null Reserve steigt das Gewicht nur, wenn die geschafften Wiederholungen allein dafür reichen und du eine mehr als nötig hast. Ohne Angabe bleibt alles gleich.'**
  String get autoRuleDone;

  /// No description provided for @autoRuleBridge.
  ///
  /// In de, this message translates to:
  /// **'Ist die nächste Gewichtsstufe zu groß, kann Auto eine Wiederholung pro Satz ergänzen. Hast du genau eine in Reserve, musst du in jedem Satz mit mehr Gewicht oder höherem Ziel als im letzten schon eine zusätzliche Wiederholung geschafft haben. Das Ziel steigt um höchstens drei Wiederholungen. Bei mehr Gewicht gilt wieder das Grundziel.'**
  String get autoRuleBridge;

  /// No description provided for @autoRuleTimed.
  ///
  /// In de, this message translates to:
  /// **'Bei erfülltem Zeitziel steigt das Gewicht um eine Stufe, wenn der Schritt höchstens 2,5 % beträgt.'**
  String get autoRuleTimed;

  /// No description provided for @autoRuleMiss.
  ///
  /// In de, this message translates to:
  /// **'Nach {n} verfehlten Trainings in Folge sinkt das Gewicht um ungefähr 10 %, soweit der Gewichtsschritt das erlaubt.'**
  String autoRuleMiss(Object n);

  /// No description provided for @settingsRestWarning.
  ///
  /// In de, this message translates to:
  /// **'Countdown'**
  String get settingsRestWarning;

  /// No description provided for @settingsRestWarningHint.
  ///
  /// In de, this message translates to:
  /// **'Doppelton bei 30 und 15 s, dann 3, 2, 1; im Vorlauf von Haltesätzen bei 10 s'**
  String get settingsRestWarningHint;

  /// No description provided for @progSetLighter.
  ///
  /// In de, this message translates to:
  /// **'Satzgewicht reduziert'**
  String get progSetLighter;

  /// No description provided for @progMoreAssistance.
  ///
  /// In de, this message translates to:
  /// **'Unterstützung erhöht'**
  String get progMoreAssistance;

  /// No description provided for @rirTimedLeft.
  ///
  /// In de, this message translates to:
  /// **'{n} Reserve'**
  String rirTimedLeft(Object n);

  /// No description provided for @recapNextInline.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal:'**
  String get recapNextInline;

  /// No description provided for @progDeloadNoChange.
  ///
  /// In de, this message translates to:
  /// **'{fails} Trainings in Folge Ziel nicht erreicht'**
  String progDeloadNoChange(Object fails);

  /// No description provided for @recapPulse.
  ///
  /// In de, this message translates to:
  /// **'Puls'**
  String get recapPulse;

  /// No description provided for @recapPulseSummary.
  ///
  /// In de, this message translates to:
  /// **'Ø {avg} · max {max} bpm'**
  String recapPulseSummary(int avg, int max);

  /// No description provided for @recapPulseRest.
  ///
  /// In de, this message translates to:
  /// **'Pause'**
  String get recapPulseRest;

  /// No description provided for @recapPulseAbove.
  ///
  /// In de, this message translates to:
  /// **'{minutes} min über {bpm} bpm'**
  String recapPulseAbove(int minutes, int bpm);

  /// No description provided for @recapPulseUnsure.
  ///
  /// In de, this message translates to:
  /// **'Grau: Plötzlicher Abfall, vermutlich ein Messfehler. Zählt nicht mit.'**
  String get recapPulseUnsure;

  /// No description provided for @recapPulseSensor.
  ///
  /// In de, this message translates to:
  /// **'Sensor: {sensors}'**
  String recapPulseSensor(String sensors);

  /// An estimated rest, rounded to half minutes
  ///
  /// In de, this message translates to:
  /// **'rund {n} Min'**
  String restAbout(String n);

  /// No description provided for @restSuggest.
  ///
  /// In de, this message translates to:
  /// **'Vor Satz {set} hast du nach {short} {shortMet} von {shortN} Mal das Ziel geschafft, nach {long} {longMet} von {longN} Mal. Ab jetzt {time}.'**
  String restSuggest(
    int set,
    String short,
    int shortMet,
    int shortN,
    String long,
    int longMet,
    int longN,
    String time,
  );

  /// No description provided for @restTrialPending.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Training: {time} Pause vor Satz {set} als Test'**
  String restTrialPending(String time, int set);

  /// No description provided for @restTrialCancel.
  ///
  /// In de, this message translates to:
  /// **'Nicht testen'**
  String get restTrialCancel;

  /// No description provided for @restAdopted.
  ///
  /// In de, this message translates to:
  /// **'{worked} Tests mit {time} vor Satz {set} geschafft. Ab jetzt gilt {time}.'**
  String restAdopted(int worked, String time, int set);

  /// No description provided for @restNeedsVariety.
  ///
  /// In de, this message translates to:
  /// **'Für Satz {set} fehlen noch Trainings mit unterschiedlich langen Pausen'**
  String restNeedsVariety(int set);

  /// No description provided for @restBeforeSetRemove.
  ///
  /// In de, this message translates to:
  /// **'Gelernte Pause entfernen'**
  String get restBeforeSetRemove;

  /// No description provided for @restSmart.
  ///
  /// In de, this message translates to:
  /// **'Intelligent'**
  String get restSmart;

  /// No description provided for @restFixed.
  ///
  /// In de, this message translates to:
  /// **'Fest'**
  String get restFixed;

  /// No description provided for @restSmartHelp.
  ///
  /// In de, this message translates to:
  /// **'So funktionieren intelligente Pausen'**
  String get restSmartHelp;

  /// No description provided for @restSmartHint.
  ///
  /// In de, this message translates to:
  /// **'Lernt aus deinen Satz-Tipps und stellt die Pausen von selbst ein. Der Rückblick sagt, was sich geändert hat.'**
  String get restSmartHint;

  /// No description provided for @restRuleStartTitle.
  ///
  /// In de, this message translates to:
  /// **'Startwerte'**
  String get restRuleStartTitle;

  /// No description provided for @restRuleStart.
  ///
  /// In de, this message translates to:
  /// **'Die Zeiten unten gelten, bis deine Trainings etwas anderes zeigen. Jede Pause vor einem Satz lernt für sich. Die Pause nach einem nicht geschafften Satz bleibt, wie eingestellt.'**
  String get restRuleStart;

  /// No description provided for @restRuleMeasureTitle.
  ///
  /// In de, this message translates to:
  /// **'Gemessen an deinen Tipps'**
  String get restRuleMeasureTitle;

  /// No description provided for @restRuleMeasure.
  ///
  /// In de, this message translates to:
  /// **'Pause = Zeit zwischen zwei Satz-Tipps minus geschätzte Satzdauer. Kein Extra-Tipp nötig. Unterbrechungen, andere Übungen dazwischen und ausgelassene Sätze zählen nicht.'**
  String get restRuleMeasure;

  /// No description provided for @restRuleShorterTitle.
  ///
  /// In de, this message translates to:
  /// **'Kürzer'**
  String get restRuleShorterTitle;

  /// No description provided for @restRuleShorter.
  ///
  /// In de, this message translates to:
  /// **'Schaffst du die ganze Übung fünfmal sicher, wird eine Pause eine Stufe kürzer. Klappt es damit zweimal in drei Trainings nicht, gilt wieder dein Startwert. Nie unter 2:00 bei schweren Sätzen (bis 5 Wdh.), sonst 1:00.'**
  String get restRuleShorter;

  /// No description provided for @restRuleLongerTitle.
  ///
  /// In de, this message translates to:
  /// **'Länger'**
  String get restRuleLongerTitle;

  /// No description provided for @restRuleLonger.
  ///
  /// In de, this message translates to:
  /// **'Scheitert ein Satz nach kurzen Pausen deutlich öfter als nach langen, so dass Zufall unwahrscheinlich ist, wird die Pause davor länger, höchstens 5:00.'**
  String get restRuleLonger;

  /// No description provided for @restRuleTestTitle.
  ///
  /// In de, this message translates to:
  /// **'Stellt sich selbst nach'**
  String get restRuleTestTitle;

  /// No description provided for @restRuleTest.
  ///
  /// In de, this message translates to:
  /// **'Jede Änderung gilt sofort, höchstens eine pro Training. Klappt ein Satz danach schlechter, korrigiert die App die Pause mit denselben Regeln wieder. Im Rückblick kannst du jede Änderung rückgängig machen.'**
  String get restRuleTest;

  /// No description provided for @restRuleStableTitle.
  ///
  /// In de, this message translates to:
  /// **'Neues Gewicht zuerst'**
  String get restRuleStableTitle;

  /// No description provided for @restRuleStable.
  ///
  /// In de, this message translates to:
  /// **'Steigt das Gewicht oder steht ein Deload an, gelten erst die bewährten Zeiten.'**
  String get restRuleStable;

  /// No description provided for @restPulse.
  ///
  /// In de, this message translates to:
  /// **'Herzfrequenz berücksichtigen'**
  String get restPulse;

  /// No description provided for @restPulseHint.
  ///
  /// In de, this message translates to:
  /// **'Zeigt nach der Pause einen Hinweis, wenn dein Puls noch bei 110 bpm oder höher liegt.'**
  String get restPulseHint;

  /// No description provided for @restSuggestShorter.
  ///
  /// In de, this message translates to:
  /// **'Vor Satz {set} hast du {n} Mal schon nach {rest} weitergemacht und die ganze Übung geschafft. Ab jetzt {time} statt {current}.'**
  String restSuggestShorter(
    int set,
    int n,
    String rest,
    String time,
    String current,
  );

  /// No description provided for @restSuggestBack.
  ///
  /// In de, this message translates to:
  /// **'Mit {current} vor Satz {set} hast du die Übung in {misses} von {n} Trainings nicht ganz geschafft. Ab jetzt wieder {time}.'**
  String restSuggestBack(
    int set,
    String current,
    int misses,
    int n,
    String time,
  );

  /// No description provided for @restSuggestTryShorter.
  ///
  /// In de, this message translates to:
  /// **'{n} Trainings in Folge alles geschafft, mit Reserve. Vor Satz {set} ab jetzt {time} statt {current}.'**
  String restSuggestTryShorter(int n, int set, String time, String current);

  /// No description provided for @restTrialOutcome.
  ///
  /// In de, this message translates to:
  /// **'Test vor Satz {set}: {rest} statt {usual} · {done} von {total} Wdh.'**
  String restTrialOutcome(
    int set,
    String rest,
    String usual,
    int done,
    int total,
  );

  /// No description provided for @restTrialWorked.
  ///
  /// In de, this message translates to:
  /// **'Gelungen: ganze Übung geschafft, so viele Wdh. wie sonst.'**
  String get restTrialWorked;

  /// No description provided for @restTrialWorkedAfter.
  ///
  /// In de, this message translates to:
  /// **'Gelungen: ganze Übung geschafft, so viele Wdh. wie sonst {context}.'**
  String restTrialWorkedAfter(String context);

  /// No description provided for @restTrialFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht gelungen.'**
  String get restTrialFailed;

  /// No description provided for @restTrialNoComparison.
  ///
  /// In de, this message translates to:
  /// **'Alles geschafft, aber noch kein Vergleich {context}. Zählt nicht für die Übernahme.'**
  String restTrialNoComparison(String context);

  /// No description provided for @restTrialUnclear.
  ///
  /// In de, this message translates to:
  /// **'Alles geschafft, aber die Vorbelastung ist unklar. Zählt nicht für die Übernahme.'**
  String get restTrialUnclear;

  /// No description provided for @restAfterSets.
  ///
  /// In de, this message translates to:
  /// **'nach {sets} Sätzen {name}'**
  String restAfterSets(int sets, String name);

  /// No description provided for @restNoPreload.
  ///
  /// In de, this message translates to:
  /// **'ohne Vorbelastung'**
  String get restNoPreload;

  /// No description provided for @restStageAfter.
  ///
  /// In de, this message translates to:
  /// **'In Trainings nach {name}:'**
  String restStageAfter(String name);

  /// No description provided for @restStageFresh.
  ///
  /// In de, this message translates to:
  /// **'In Trainings ohne Vorbelastung:'**
  String get restStageFresh;

  /// No description provided for @restNow.
  ///
  /// In de, this message translates to:
  /// **'Aktuell vor jedem Satz'**
  String get restNow;

  /// No description provided for @restNowHint.
  ///
  /// In de, this message translates to:
  /// **'✦ gelernt aus Tests. Tippen setzt auf den Startwert zurück.'**
  String get restNowHint;

  /// No description provided for @restStartValue.
  ///
  /// In de, this message translates to:
  /// **'Startwert'**
  String get restStartValue;

  /// No description provided for @restStartHint.
  ///
  /// In de, this message translates to:
  /// **'Gilt vor jedem Satz, bis Tests eine bessere Pause bestätigen.'**
  String get restStartHint;

  /// No description provided for @restNowNone.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts gelernt: vor jedem Satz gilt der Startwert.'**
  String get restNowNone;

  /// No description provided for @restTileStart.
  ///
  /// In de, this message translates to:
  /// **'Start'**
  String get restTileStart;

  /// No description provided for @restPulseInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'Herzfrequenz in der Pause'**
  String get restPulseInfoTitle;

  /// No description provided for @restPulseInfo.
  ///
  /// In de, this message translates to:
  /// **'Nur mit verbundenem Pulssensor.\n\nDer Countdown und die Töne oder Vibrationen folgen immer der eingestellten Pause. Liegt dein Puls danach noch bei mindestens 110 bpm, zeigt FerroLog „Puls noch hoch“. Der Hinweis verschwindet, sobald der Puls darunter fällt, das Signal fehlt oder die doppelte Pausenzeit erreicht ist. Du kannst jederzeit mit dem nächsten Satz beginnen.\n\nSmart wertet weiterhin die tatsächlich genommene Pause aus.'**
  String get restPulseInfo;

  /// No description provided for @restResetBody.
  ///
  /// In de, this message translates to:
  /// **'Vor Satz {set} gilt dann wieder der Startwert {start} statt {learned}.'**
  String restResetBody(int set, String learned, String start);

  /// No description provided for @measurePulse.
  ///
  /// In de, this message translates to:
  /// **'Max. Puls'**
  String get measurePulse;

  /// No description provided for @measurePulseHint.
  ///
  /// In de, this message translates to:
  /// **'Höchster Puls während der Sätze dieser Übung. Wege und Pausen dazwischen zählen nicht.'**
  String get measurePulseHint;

  /// No description provided for @pulseNone.
  ///
  /// In de, this message translates to:
  /// **'Kein Pulswert'**
  String get pulseNone;

  /// No description provided for @pulseNoneInPeriod.
  ///
  /// In de, this message translates to:
  /// **'Für diese Übung liegen im gewählten Zeitraum keine Pulswerte vor.'**
  String get pulseNoneInPeriod;

  /// No description provided for @pulseBpm.
  ///
  /// In de, this message translates to:
  /// **'{bpm} bpm'**
  String pulseBpm(int bpm);

  /// No description provided for @pulseBpmSpoken.
  ///
  /// In de, this message translates to:
  /// **'{bpm} Schläge pro Minute'**
  String pulseBpmSpoken(int bpm);

  /// No description provided for @pulseCoverage.
  ///
  /// In de, this message translates to:
  /// **'Puls für {covered} von {sets} Sätzen'**
  String pulseCoverage(int covered, int sets);

  /// No description provided for @pulseWorkKg.
  ///
  /// In de, this message translates to:
  /// **'{sets} mit {weight}'**
  String pulseWorkKg(String sets, String weight);

  /// No description provided for @pulseToday.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get pulseToday;

  /// No description provided for @pulseOn.
  ///
  /// In de, this message translates to:
  /// **'Am {date}'**
  String pulseOn(String date);

  /// No description provided for @pulseSame.
  ///
  /// In de, this message translates to:
  /// **'{when}: wieder {work}.'**
  String pulseSame(String when, String work);

  /// No description provided for @pulseSameDone.
  ///
  /// In de, this message translates to:
  /// **'{when}: wieder {work} geschafft.'**
  String pulseSameDone(String when, String work);

  /// No description provided for @pulseHeavier.
  ///
  /// In de, this message translates to:
  /// **'{when}: {work}, zuvor {refs}-mal mit {from}.'**
  String pulseHeavier(String when, String work, int refs, String from);

  /// No description provided for @pulseLower.
  ///
  /// In de, this message translates to:
  /// **'Dein Spitzenpuls lag bei {bpm} bpm, in {refs} vergleichbaren Trainings typischerweise bei {median} bpm.'**
  String pulseLower(int bpm, int refs, int median);

  /// No description provided for @pulseHigher.
  ///
  /// In de, this message translates to:
  /// **'Dein Spitzenpuls lag mit {bpm} bpm über deinen letzten {refs} vergleichbaren Trainings.'**
  String pulseHigher(int bpm, int refs);

  /// No description provided for @pulseSimilar.
  ///
  /// In de, this message translates to:
  /// **'Dein Spitzenpuls blieb mit {bpm} bpm im üblichen Bereich.'**
  String pulseSimilar(int bpm);

  /// No description provided for @cmpPulseMax.
  ///
  /// In de, this message translates to:
  /// **'max {bpm}'**
  String cmpPulseMax(int bpm);

  /// No description provided for @cmpPulseUsual.
  ///
  /// In de, this message translates to:
  /// **'wie üblich'**
  String get cmpPulseUsual;

  /// No description provided for @cmpPulseAbove.
  ///
  /// In de, this message translates to:
  /// **'{bpm} über üblich'**
  String cmpPulseAbove(int bpm);

  /// No description provided for @cmpPulseBelow.
  ///
  /// In de, this message translates to:
  /// **'{bpm} unter üblich'**
  String cmpPulseBelow(int bpm);

  /// No description provided for @cmpPulseHeavier.
  ///
  /// In de, this message translates to:
  /// **'mehr Last, Puls wie üblich'**
  String get cmpPulseHeavier;

  /// No description provided for @recapTrend.
  ///
  /// In de, this message translates to:
  /// **'{trend} {pct} in 4 Wo.'**
  String recapTrend(String trend, String pct);

  /// No description provided for @recapSetPulse.
  ///
  /// In de, this message translates to:
  /// **'Spitzenpuls {bpm}'**
  String recapSetPulse(int bpm);

  /// No description provided for @decisionTarget.
  ///
  /// In de, this message translates to:
  /// **'{sets} mit {weight}'**
  String decisionTarget(String sets, String weight);

  /// No description provided for @decisionBefore.
  ///
  /// In de, this message translates to:
  /// **'Vorher: {target}'**
  String decisionBefore(String target);

  /// No description provided for @decisionStep.
  ///
  /// In de, this message translates to:
  /// **'Schritt: {step} · {source}'**
  String decisionStep(String step, String source);

  /// No description provided for @loadSourceSet.
  ///
  /// In de, this message translates to:
  /// **'in der Übung festgelegt'**
  String get loadSourceSet;

  /// No description provided for @loadSourcePlates.
  ///
  /// In de, this message translates to:
  /// **'aus den Scheiben'**
  String get loadSourcePlates;

  /// No description provided for @loadSourceLearned.
  ///
  /// In de, this message translates to:
  /// **'aus den bisherigen Gewichten'**
  String get loadSourceLearned;

  /// No description provided for @loadSourceGuess.
  ///
  /// In de, this message translates to:
  /// **'Standard'**
  String get loadSourceGuess;

  /// No description provided for @pulseFalling.
  ///
  /// In de, this message translates to:
  /// **'fällt · −{bpm} in 30 s'**
  String pulseFalling(int bpm);

  /// No description provided for @pulseRising.
  ///
  /// In de, this message translates to:
  /// **'steigt · +{bpm} in 30 s'**
  String pulseRising(int bpm);

  /// No description provided for @pulseSteadyFor.
  ///
  /// In de, this message translates to:
  /// **'stabil seit {time}'**
  String pulseSteadyFor(String time);

  /// No description provided for @pulseSteady.
  ///
  /// In de, this message translates to:
  /// **'stabil'**
  String get pulseSteady;

  /// No description provided for @pulseLost.
  ///
  /// In de, this message translates to:
  /// **'vor {seconds} s · kein Signal'**
  String pulseLost(int seconds);

  /// No description provided for @pulseChartSet.
  ///
  /// In de, this message translates to:
  /// **'Satz'**
  String get pulseChartSet;

  /// No description provided for @pulseChartSetEnd.
  ///
  /// In de, this message translates to:
  /// **'Satzende'**
  String get pulseChartSetEnd;

  /// No description provided for @pulseChartRestEnd.
  ///
  /// In de, this message translates to:
  /// **'Pausenende'**
  String get pulseChartRestEnd;

  /// No description provided for @pulsePlateau.
  ///
  /// In de, this message translates to:
  /// **'Plateau · {time}'**
  String pulsePlateau(String time);

  /// No description provided for @setPulseTitle.
  ///
  /// In de, this message translates to:
  /// **'Pulsreaktion pro Satz'**
  String get setPulseTitle;

  /// No description provided for @setPulseCoverage.
  ///
  /// In de, this message translates to:
  /// **'{covered} von {total} {total, plural, one{Satz} other{Sätzen}} auswertbar'**
  String setPulseCoverage(int covered, int total);

  /// No description provided for @setPulseChartKey.
  ///
  /// In de, this message translates to:
  /// **'Gestrichelt: geschätzter Beginn · Nummer: geloggtes Satzende'**
  String get setPulseChartKey;

  /// No description provided for @setPulseChartDescription.
  ///
  /// In de, this message translates to:
  /// **'Pulskurve des Übungsblocks. {markers}'**
  String setPulseChartDescription(String markers);

  /// No description provided for @setPulseChartMarker.
  ///
  /// In de, this message translates to:
  /// **'Satz {set}: Beginn ca. {start}, Ende bei {end}.'**
  String setPulseChartMarker(int set, String start, String end);

  /// No description provided for @setPulseNoTimestamps.
  ///
  /// In de, this message translates to:
  /// **'Keine Satzzeitstempel vorhanden.'**
  String get setPulseNoTimestamps;

  /// No description provided for @setPulseNoCurve.
  ///
  /// In de, this message translates to:
  /// **'Kein Puls aufgezeichnet.'**
  String get setPulseNoCurve;

  /// No description provided for @setPulseValuesKey.
  ///
  /// In de, this message translates to:
  /// **'Ausgangspuls → geglättete Spitze (Änderung)'**
  String get setPulseValuesKey;

  /// No description provided for @setPulseSet.
  ///
  /// In de, this message translates to:
  /// **'Satz {set}'**
  String setPulseSet(int set);

  /// No description provided for @setPulseValues.
  ///
  /// In de, this message translates to:
  /// **'{start} → {peak} bpm'**
  String setPulseValues(String start, String peak);

  /// No description provided for @setPulseRecovery.
  ///
  /// In de, this message translates to:
  /// **'Erholung: {from} → {to} bpm bei ca. {pause} min Pause'**
  String setPulseRecovery(int from, int to, String pause);

  /// No description provided for @bestSetLabel.
  ///
  /// In de, this message translates to:
  /// **'Bester Satz {set}: {weight} × {reps}'**
  String bestSetLabel(int set, Object weight, int reps);

  /// No description provided for @progOverride.
  ///
  /// In de, this message translates to:
  /// **'Nur heute geändert, Plan bleibt'**
  String get progOverride;

  /// No description provided for @progPlanEdited.
  ///
  /// In de, this message translates to:
  /// **'Plan im Training geändert'**
  String get progPlanEdited;

  /// No description provided for @progMoreReps.
  ///
  /// In de, this message translates to:
  /// **'Ziel erreicht, Ziel pro Satz erhöht'**
  String get progMoreReps;

  /// No description provided for @progAddWeight.
  ///
  /// In de, this message translates to:
  /// **'oben angekommen: Zusatzgewicht probieren'**
  String get progAddWeight;

  /// No description provided for @nextHoldAddWeight.
  ///
  /// In de, this message translates to:
  /// **'oben angekommen, probiere Zusatzgewicht'**
  String get nextHoldAddWeight;

  /// No description provided for @autoRepsTitle.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungen automatisch steigern'**
  String get autoRepsTitle;

  /// No description provided for @autoSecondsTitle.
  ///
  /// In de, this message translates to:
  /// **'Zeit automatisch steigern'**
  String get autoSecondsTitle;

  /// No description provided for @autoRepsOff.
  ///
  /// In de, this message translates to:
  /// **'Aus: Das Ziel bleibt, wie du es einstellst.'**
  String get autoRepsOff;

  /// No description provided for @shareWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht mit anderen Workouts teilen'**
  String get shareWeight;

  /// No description provided for @shareWeightOn.
  ///
  /// In de, this message translates to:
  /// **'Gewicht und Fehlversuche gelten gemeinsam mit: {names}'**
  String shareWeightOn(String names);

  /// No description provided for @shareWeightOff.
  ///
  /// In de, this message translates to:
  /// **'Eigenes Gewicht. Auch in: {names}'**
  String shareWeightOff(String names);

  /// No description provided for @shareWeightAlone.
  ///
  /// In de, this message translates to:
  /// **'Noch mit keinem anderen geteilt. Schalte es auch dort ein: {names}'**
  String shareWeightAlone(String names);

  /// No description provided for @shareOfferTitle.
  ///
  /// In de, this message translates to:
  /// **'{name}: Gewicht gemeinsam steigern?'**
  String shareOfferTitle(String name);

  /// No description provided for @shareOfferText.
  ///
  /// In de, this message translates to:
  /// **'Gleich geplant in {names}. Geteilt steigt das Gewicht mit jedem Training, egal in welchem Workout. Es geht mit {weight} weiter, dem Stand vom letzten Training.'**
  String shareOfferText(String names, String weight);

  /// No description provided for @shareOfferYes.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get shareOfferYes;

  /// No description provided for @shareOfferNo.
  ///
  /// In de, this message translates to:
  /// **'Getrennt lassen'**
  String get shareOfferNo;

  /// No description provided for @autoRepsRange.
  ///
  /// In de, this message translates to:
  /// **'Die Spanne bleibt. Schaffst du überall das obere Ende, schlägt Auto Zusatzgewicht vor.'**
  String get autoRepsRange;

  /// No description provided for @autoRepsOn.
  ///
  /// In de, this message translates to:
  /// **'Alles geschafft und noch etwas in Reserve: eine Wiederholung mehr pro Satz, bis {top}. Danach schlägt Auto Zusatzgewicht vor.'**
  String autoRepsOn(int top);

  /// No description provided for @autoSecondsOn.
  ///
  /// In de, this message translates to:
  /// **'Alles geschafft: {add} s mehr pro Satz, bis {top} s. Danach schlägt Auto Zusatzgewicht vor.'**
  String autoSecondsOn(int add, int top);

  /// No description provided for @weightTodayOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur heute'**
  String get weightTodayOnly;

  /// No description provided for @weightUpdatePlan.
  ///
  /// In de, this message translates to:
  /// **'Plan dieses Workouts ändern'**
  String get weightUpdatePlan;

  /// No description provided for @weightPlanSummary.
  ///
  /// In de, this message translates to:
  /// **'Plan „{workout}“: {before} → {after}. Gilt ab dem Beenden, ohne Steigerung diesmal.'**
  String weightPlanSummary(Object workout, Object before, Object after);

  /// No description provided for @weightPlanUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Nur heute: getauschte, zusätzliche oder anders aufgebaute Übungen ändern den Plan nicht.'**
  String get weightPlanUnavailable;

  /// No description provided for @trainingsOnDays.
  ///
  /// In de, this message translates to:
  /// **'{trainings} an {days, plural, =1{1 Tag} other{{days} Tagen}}'**
  String trainingsOnDays(String trainings, int days);

  /// No description provided for @combineInHistory.
  ///
  /// In de, this message translates to:
  /// **'Im Verlauf zusammenfassen'**
  String get combineInHistory;

  /// No description provided for @combineTitle.
  ///
  /// In de, this message translates to:
  /// **'„{workout}“ zusammenfassen?'**
  String combineTitle(String workout);

  /// No description provided for @combineNote.
  ///
  /// In de, this message translates to:
  /// **'Nur eine Ansicht auf diesem Gerät: Die Trainings bleiben einzeln gespeichert, mit Puls, Plan und Fortschritt. Nicht im Export; nach einer Wiederherstellung ist die Zusammenfassung weg. Trennen geht jederzeit.'**
  String get combineNote;

  /// No description provided for @combineConfirm.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfassen'**
  String get combineConfirm;

  /// No description provided for @combinedHeader.
  ///
  /// In de, this message translates to:
  /// **'{n} Teile zusammengefasst'**
  String combinedHeader(int n);

  /// No description provided for @combinedOverlap.
  ///
  /// In de, this message translates to:
  /// **'Zeiten überlappen, ohne Summe'**
  String get combinedOverlap;

  /// No description provided for @ungroup.
  ///
  /// In de, this message translates to:
  /// **'Trennen'**
  String get ungroup;

  /// No description provided for @restoreFile.
  ///
  /// In de, this message translates to:
  /// **'Aus Datei wiederherstellen'**
  String get restoreFile;

  /// No description provided for @restoreFileHint.
  ///
  /// In de, this message translates to:
  /// **'Eine FerroLog-Sicherung (Export) ersetzt die Daten auf diesem Gerät'**
  String get restoreFileHint;

  /// No description provided for @restoreFileBusy.
  ///
  /// In de, this message translates to:
  /// **'Nicht während eines laufenden Trainings. Erst beenden oder verwerfen.'**
  String get restoreFileBusy;

  /// No description provided for @restoreTitle.
  ///
  /// In de, this message translates to:
  /// **'Sicherung wiederherstellen?'**
  String get restoreTitle;

  /// No description provided for @restoreInFile.
  ///
  /// In de, this message translates to:
  /// **'In der Datei: {trainings}, {workouts}'**
  String restoreInFile(String trainings, String workouts);

  /// No description provided for @restoreRange.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum: {first} – {last}'**
  String restoreRange(String first, String last);

  /// No description provided for @restoreNote.
  ///
  /// In de, this message translates to:
  /// **'Ersetzt Pläne, Trainings und Muskeln auf diesem Gerät. Eine Sicherung enthält keinen Rückgängig-Stand der Pläne: Wiederhergestellte Trainings können den Plan beim Löschen nicht zurückdrehen. Im Verlauf Zusammengefasstes wird getrennt.'**
  String get restoreNote;

  /// No description provided for @restoreSyncNote.
  ///
  /// In de, this message translates to:
  /// **'GitHub bleibt unverändert, bis du hier wählst, welche Seite gilt.'**
  String get restoreSyncNote;

  /// No description provided for @restoreBackupFirst.
  ///
  /// In de, this message translates to:
  /// **'Erst Sicherung teilen'**
  String get restoreBackupFirst;

  /// No description provided for @restoreReplace.
  ///
  /// In de, this message translates to:
  /// **'Ersetzen'**
  String get restoreReplace;

  /// No description provided for @restoreDone.
  ///
  /// In de, this message translates to:
  /// **'Sicherung wiederhergestellt'**
  String get restoreDone;

  /// No description provided for @restoreSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Speichern fehlgeschlagen, die bisherigen Daten sind unverändert: {error}'**
  String restoreSaveFailed(Object error);

  /// No description provided for @workoutsCount.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Workout} other{{n} Workouts}}'**
  String workoutsCount(int n);

  /// No description provided for @lastTime.
  ///
  /// In de, this message translates to:
  /// **'Letztes Mal · {summary}'**
  String lastTime(Object summary);

  /// No description provided for @lastSet.
  ///
  /// In de, this message translates to:
  /// **'Satz {n}: {result}'**
  String lastSet(int n, Object result);

  /// No description provided for @lastSetSkipped.
  ///
  /// In de, this message translates to:
  /// **'ausgelassen'**
  String get lastSetSkipped;

  /// No description provided for @withAssistance.
  ///
  /// In de, this message translates to:
  /// **'{weight} Unterstützung'**
  String withAssistance(Object weight);

  /// No description provided for @lastTimeSemantics.
  ///
  /// In de, this message translates to:
  /// **'Letztes Mal, kein Ziel: {summary}'**
  String lastTimeSemantics(Object summary);

  /// No description provided for @undoSetLogged.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} eingetragen'**
  String undoSetLogged(int n);

  /// No description provided for @undoSetChanged.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} geändert'**
  String undoSetChanged(int n);

  /// No description provided for @undoBackTo.
  ///
  /// In de, this message translates to:
  /// **'Zurück auf {reps}'**
  String undoBackTo(int reps);

  /// No description provided for @undoSetCleared.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} zurückgesetzt'**
  String undoSetCleared(int n);

  /// No description provided for @rirRecoverQuestion.
  ///
  /// In de, this message translates to:
  /// **'Wie viele Wiederholungen hättest du noch geschafft?'**
  String get rirRecoverQuestion;

  /// No description provided for @rirRecoverWhy.
  ///
  /// In de, this message translates to:
  /// **'Ohne Antwort hat die Automatik das Gewicht gehalten.'**
  String get rirRecoverWhy;

  /// No description provided for @rirLeaveOpen.
  ///
  /// In de, this message translates to:
  /// **'Offen lassen'**
  String get rirLeaveOpen;

  /// No description provided for @rirRecoverPreview.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal: {after} (bisher {before})'**
  String rirRecoverPreview(Object after, Object before);

  /// No description provided for @rirRecoverSame.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal bleibt es bei {target}.'**
  String rirRecoverSame(Object target);

  /// No description provided for @rirRecoverHistoryOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur der Verlauf ändert sich, der Plan bleibt: Er wurde seitdem geändert, oder dies ist nicht das letzte Training dieses Workouts.'**
  String get rirRecoverHistoryOnly;

  /// No description provided for @rirRecoverApply.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get rirRecoverApply;

  /// No description provided for @rirRecoverStale.
  ///
  /// In de, this message translates to:
  /// **'Das Training wurde inzwischen geändert. Bitte noch einmal wählen.'**
  String get rirRecoverStale;

  /// No description provided for @cue.
  ///
  /// In de, this message translates to:
  /// **'Hinweis'**
  String get cue;

  /// No description provided for @cueHint.
  ///
  /// In de, this message translates to:
  /// **'Kurz, nur für dieses Workout, z. B. Aufbau oder Technik'**
  String get cueHint;

  /// No description provided for @cueEdit.
  ///
  /// In de, this message translates to:
  /// **'Hinweis bearbeiten'**
  String get cueEdit;

  /// No description provided for @cueAdd.
  ///
  /// In de, this message translates to:
  /// **'Hinweis hinzufügen'**
  String get cueAdd;

  /// No description provided for @cueFor.
  ///
  /// In de, this message translates to:
  /// **'Gilt nur im Plan „{workout}“, ab sofort.'**
  String cueFor(Object workout);

  /// No description provided for @cueNoPlan.
  ///
  /// In de, this message translates to:
  /// **'Nur für Übungen aus dem Plan: getauschte oder hinzugefügte haben keinen Hinweis.'**
  String get cueNoPlan;

  /// No description provided for @upNext.
  ///
  /// In de, this message translates to:
  /// **'ALS NÄCHSTES'**
  String get upNext;

  /// No description provided for @semSetOpen.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} von {total}, Ziel {target}, offen'**
  String semSetOpen(int n, int total, Object target);

  /// No description provided for @semSetDone.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} von {total}, {done} von {target}, erledigt'**
  String semSetDone(int n, int total, Object done, Object target);

  /// No description provided for @semSetHeld.
  ///
  /// In de, this message translates to:
  /// **'Satz {n} von {total}, läuft: {seconds} s'**
  String semSetHeld(int n, int total, Object seconds);

  /// No description provided for @semWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht Satz {n}: {weight}'**
  String semWeight(int n, Object weight);

  /// No description provided for @semExpand.
  ///
  /// In de, this message translates to:
  /// **'Aufklappen'**
  String get semExpand;

  /// No description provided for @semCollapse.
  ///
  /// In de, this message translates to:
  /// **'Zuklappen'**
  String get semCollapse;

  /// No description provided for @nextLine.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal · {target}'**
  String nextLine(String target);

  /// No description provided for @nextHold.
  ///
  /// In de, this message translates to:
  /// **'Halten · {reason}'**
  String nextHold(String reason);

  /// No description provided for @nextIf.
  ///
  /// In de, this message translates to:
  /// **'{line}, wenn {condition}'**
  String nextIf(String line, String condition);

  /// No description provided for @nextIfAll.
  ///
  /// In de, this message translates to:
  /// **'alle Sätze {reps} schaffen'**
  String nextIfAll(int reps);

  /// No description provided for @nextIfTargets.
  ///
  /// In de, this message translates to:
  /// **'alle Sätze ihr Ziel schaffen'**
  String get nextIfTargets;

  /// No description provided for @nextWithReserve.
  ///
  /// In de, this message translates to:
  /// **'{goal}, mit {reserve}'**
  String nextWithReserve(String goal, String reserve);

  /// No description provided for @nextReserveOpen.
  ///
  /// In de, this message translates to:
  /// **'Reserve offen · {target} bei {reserve}, sonst halten'**
  String nextReserveOpen(String target, String reserve);

  /// No description provided for @nextTodayOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur heute · der Plan bleibt bei {target}'**
  String nextTodayOnly(String target);

  /// No description provided for @nextNotInPlan.
  ///
  /// In de, this message translates to:
  /// **'Nicht im Plan · der Plan bleibt unverändert'**
  String get nextNotInPlan;

  /// No description provided for @nextNotInPlanDetail.
  ///
  /// In de, this message translates to:
  /// **'Getauscht oder hinzugefügt: diese Übung verändert keinen Plan. Nächstes Mal steht wieder der Plan an.'**
  String get nextNotInPlanDetail;

  /// No description provided for @nextHoldStep.
  ///
  /// In de, this message translates to:
  /// **'die kleinste mögliche Steigerung ist {step}'**
  String nextHoldStep(String step);

  /// No description provided for @nextHoldAssistance.
  ///
  /// In de, this message translates to:
  /// **'weniger Unterstützung geht nicht'**
  String get nextHoldAssistance;

  /// No description provided for @nextHoldNoReserve.
  ///
  /// In de, this message translates to:
  /// **'beim letzten Satz keine Wdh. übrig'**
  String get nextHoldNoReserve;

  /// No description provided for @nextHoldOff.
  ///
  /// In de, this message translates to:
  /// **'Steigerung ist ausgeschaltet'**
  String get nextHoldOff;

  /// No description provided for @nextHoldRange.
  ///
  /// In de, this message translates to:
  /// **'erst mehr Wdh., bis {top}'**
  String nextHoldRange(int top);

  /// No description provided for @nextHoldMissCount.
  ///
  /// In de, this message translates to:
  /// **'Ziel verfehlt, {fails} von {of} bis zur Entlastung'**
  String nextHoldMissCount(int fails, int of);

  /// No description provided for @nextHoldMiss.
  ///
  /// In de, this message translates to:
  /// **'Ziel verfehlt'**
  String get nextHoldMiss;

  /// No description provided for @nextHoldBadDay.
  ///
  /// In de, this message translates to:
  /// **'schlechter Tag, zählt nicht als verfehlt'**
  String get nextHoldBadDay;

  /// No description provided for @nextHoldPain.
  ///
  /// In de, this message translates to:
  /// **'Schmerzen notiert, das Gewicht bleibt'**
  String get nextHoldPain;

  /// No description provided for @nextHoldLighter.
  ///
  /// In de, this message translates to:
  /// **'ein Satz war leichter als geplant'**
  String get nextHoldLighter;

  /// No description provided for @nextHoldFewer.
  ///
  /// In de, this message translates to:
  /// **'nicht alle Sätze gemacht'**
  String get nextHoldFewer;

  /// No description provided for @nextHoldReserve.
  ///
  /// In de, this message translates to:
  /// **'bis die Reserve beantwortet ist'**
  String get nextHoldReserve;

  /// No description provided for @nextHoldToday.
  ///
  /// In de, this message translates to:
  /// **'Gewicht nur für heute geändert'**
  String get nextHoldToday;

  /// No description provided for @nextHoldLimit.
  ///
  /// In de, this message translates to:
  /// **'kein nächster Schritt'**
  String get nextHoldLimit;

  /// No description provided for @nextSheetTitle.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal'**
  String get nextSheetTitle;

  /// No description provided for @nextDetailCurrent.
  ///
  /// In de, this message translates to:
  /// **'Ziel jetzt: {target}'**
  String nextDetailCurrent(String target);

  /// No description provided for @nextDetailAssumed.
  ///
  /// In de, this message translates to:
  /// **'Angenommen: alle offenen Sätze schaffen ihr Ziel.'**
  String get nextDetailAssumed;

  /// No description provided for @nextDetailAssumedTop.
  ///
  /// In de, this message translates to:
  /// **'Angenommen: alle offenen Sätze schaffen {top}.'**
  String nextDetailAssumedTop(int top);

  /// No description provided for @nextDetailInputs.
  ///
  /// In de, this message translates to:
  /// **'Grundlage: {inputs}'**
  String nextDetailInputs(String inputs);

  /// No description provided for @nextDetailReserveAssumed.
  ///
  /// In de, this message translates to:
  /// **'angenommen {reserve}'**
  String nextDetailReserveAssumed(String reserve);

  /// No description provided for @nextDetailReason.
  ///
  /// In de, this message translates to:
  /// **'Warum: {reason}'**
  String nextDetailReason(String reason);

  /// No description provided for @nextDetailIf.
  ///
  /// In de, this message translates to:
  /// **'Alle Sätze mit {reps}: {result}'**
  String nextDetailIf(String reps, String result);

  /// No description provided for @nextDetailTodayOnly.
  ///
  /// In de, this message translates to:
  /// **'Das Gewicht ist nur für heute geändert; der Plan bleibt unverändert.'**
  String get nextDetailTodayOnly;

  /// No description provided for @nextDetailNoPromise.
  ///
  /// In de, this message translates to:
  /// **'So würde sich der Plan bewegen – keine Vorhersage deiner Leistung.'**
  String get nextDetailNoPromise;

  /// No description provided for @nextEstimateAbove.
  ///
  /// In de, this message translates to:
  /// **'Geschätzte Last für {reps} Wdh.: {estimate} · {next} liegt darüber'**
  String nextEstimateAbove(int reps, String estimate, String next);

  /// No description provided for @nextEstimateFits.
  ///
  /// In de, this message translates to:
  /// **'Geschätzte Last für {reps} Wdh.: {estimate} · {next} passt'**
  String nextEstimateFits(int reps, String estimate, String next);

  /// No description provided for @nextExploreRir.
  ///
  /// In de, this message translates to:
  /// **'Reserve durchspielen (wird nicht gespeichert)'**
  String get nextExploreRir;

  /// No description provided for @nextStepRepeated.
  ///
  /// In de, this message translates to:
  /// **'Zweimal in Folge vom Schritt {step} gehalten ({dates}), nicht von der Kraft.'**
  String nextStepRepeated(String step, String dates);

  /// No description provided for @nextStepConflict.
  ///
  /// In de, this message translates to:
  /// **'Der eingestellte Schritt {step} passt nicht zu deinen Scheiben (nächste Stufe +{plates}).'**
  String nextStepConflict(String step, String plates);

  /// No description provided for @reviewEquipment.
  ///
  /// In de, this message translates to:
  /// **'Ausrüstung prüfen'**
  String get reviewEquipment;

  /// No description provided for @reviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Ausrüstung · {name}'**
  String reviewTitle(String name);

  /// No description provided for @reviewAlternative.
  ///
  /// In de, this message translates to:
  /// **'Aus deinen Scheiben: {step}'**
  String reviewAlternative(String step);

  /// No description provided for @reviewPreview.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal damit: {result}'**
  String reviewPreview(String result);

  /// No description provided for @reviewNoAlternative.
  ///
  /// In de, this message translates to:
  /// **'Deine gespeicherte Ausrüstung erlaubt keinen kleineren Schritt. Wenn das so ist, lass den Plan so – die Wiederholungen steigen weiter.'**
  String get reviewNoAlternative;

  /// No description provided for @reviewUse.
  ///
  /// In de, this message translates to:
  /// **'Schritt {step} nutzen'**
  String reviewUse(String step);

  /// No description provided for @reviewConfirm.
  ///
  /// In de, this message translates to:
  /// **'Den manuell gesetzten Schritt für {name} in allen Workouts entfernen? Das aktuelle Workout und die laufende Einheit nutzen dann {step}. Andere Workouts nutzen ihren eigenen Scheiben-Schritt oder die automatische Vorgabe.'**
  String reviewConfirm(String name, String step);

  /// No description provided for @reviewKeep.
  ///
  /// In de, this message translates to:
  /// **'Plan so lassen'**
  String get reviewKeep;

  /// No description provided for @reviewApplied.
  ///
  /// In de, this message translates to:
  /// **'Schritt {step} aus den Scheiben'**
  String reviewApplied(String step);

  /// No description provided for @plateauCauseStep.
  ///
  /// In de, this message translates to:
  /// **'{n} von 3 Mal gehalten, weil der nächste Schritt ({step}) größer war, als das Ergebnis trägt – kein Kraftverlust.'**
  String plateauCauseStep(int n, String step);

  /// No description provided for @plateauCauseStepUnknown.
  ///
  /// In de, this message translates to:
  /// **'{n} von 3 Mal gehalten, weil der nächste Schritt größer war, als das Ergebnis trägt. Kein Kraftverlust.'**
  String plateauCauseStepUnknown(int n);

  /// No description provided for @plateauCauseReserve.
  ///
  /// In de, this message translates to:
  /// **'Reserve in {n} der letzten 3 Trainings nicht beantwortet; der Automatik-Modus hält ohne sie.'**
  String plateauCauseReserve(int n);

  /// No description provided for @plateauCauseMissed.
  ///
  /// In de, this message translates to:
  /// **'Ziel in {n} der letzten 3 Trainings verfehlt.'**
  String plateauCauseMissed(int n);

  /// No description provided for @plateauCauseOff.
  ///
  /// In de, this message translates to:
  /// **'Die Steigerung ist für diese Übung ausgeschaltet.'**
  String get plateauCauseOff;

  /// No description provided for @plateauCauseUnclear.
  ///
  /// In de, this message translates to:
  /// **'Die aufgezeichneten Trainings zeigen keinen klaren Grund.'**
  String get plateauCauseUnclear;

  /// No description provided for @plateauAdviceStep.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Schritt und Scheiben in der Übung. Gibt dein Studio nichts Kleineres her, lass den Plan so.'**
  String get plateauAdviceStep;

  /// No description provided for @plateauAdviceReserve.
  ///
  /// In de, this message translates to:
  /// **'Beantworte nach dem letzten Satz, wie viele Wdh. noch gingen – der Automatik-Modus braucht das zum Steigern.'**
  String get plateauAdviceReserve;

  /// No description provided for @plateauAdviceOff.
  ///
  /// In de, this message translates to:
  /// **'Absichtlich? Dann blende das aus. Sonst schalte die Steigerung in der Übung ein.'**
  String get plateauAdviceOff;

  /// No description provided for @plateauTitleOff.
  ///
  /// In de, this message translates to:
  /// **'{name} bleibt bei {weight}'**
  String plateauTitleOff(String name, String weight);

  /// No description provided for @nextEvenIf.
  ///
  /// In de, this message translates to:
  /// **'{line}, auch wenn {condition}'**
  String nextEvenIf(String line, String condition);

  /// No description provided for @nextIncrementNoFit.
  ///
  /// In de, this message translates to:
  /// **'Steigerung {increment} passt nicht zum Schritt {step}.'**
  String nextIncrementNoFit(String increment, String step);

  /// No description provided for @rirLeftOne.
  ///
  /// In de, this message translates to:
  /// **'1 Wdh. Reserve'**
  String get rirLeftOne;

  /// No description provided for @nextShortAt.
  ///
  /// In de, this message translates to:
  /// **'{line} bei {sets}'**
  String nextShortAt(String line, String sets);

  /// No description provided for @nextReserveOpenShort.
  ///
  /// In de, this message translates to:
  /// **'Reserve offen · {target} bei {reserve}'**
  String nextReserveOpenShort(String target, String reserve);
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return L10nDe();
    case 'en':
      return L10nEn();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
