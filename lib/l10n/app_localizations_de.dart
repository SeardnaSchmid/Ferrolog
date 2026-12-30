// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class L10nDe extends L10n {
  L10nDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'FerroLog';

  @override
  String get cancel => 'Abbrechen';

  @override
  String trainingsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Trainings',
      one: '1 Training',
    );
    return '$_temp0';
  }

  @override
  String syncNoFileYet(Object path) {
    return 'Auf GitHub liegt noch keine $path.';
  }

  @override
  String get syncRestored => 'Von GitHub wiederhergestellt';

  @override
  String syncOverwriteMore(Object theirs, Object ours) {
    return 'Auf GitHub liegen mehr Trainings ($theirs) als hier ($ours). Wirklich überschreiben? Der alte Stand bleibt nur in der Git-Historie des Repos.';
  }

  @override
  String get settingsTraining => 'Training';

  @override
  String get settingsSound => 'Ton';

  @override
  String get settingsSoundHint =>
      'Countdown und langer Ton, wenn die Pause bei 0 ankommt';

  @override
  String get settingsVibrate => 'Vibration';

  @override
  String get settingsVibrateHint => 'Bei jedem Ton mitvibrieren, auch ohne Ton';

  @override
  String get settingsAutoFinish => 'Automatisch beenden';

  @override
  String get settingsAutoFinishHint =>
      'Nach 30 Min ohne Aktivität endet das Training beim letzten Satz';

  @override
  String get settingsKeepScreenOn => 'Bildschirm anlassen';

  @override
  String get settingsKeepScreenOnHint =>
      'Während des Trainings geht das Display nicht aus';

  @override
  String get settingsShowWhenLocked => 'Über dem Sperrbildschirm zeigen';

  @override
  String get settingsShowWhenLockedHint =>
      'Während des Trainings ohne Entsperren auf die Pause schauen';

  @override
  String get settingsAskRir => 'Reserve abfragen';

  @override
  String get settingsAskRirHint =>
      'Nach dem letzten Satz einer Übung: Wie viele Wiederholungen gingen noch? Hilft bei Plateaus. Übungen im Auto-Modus fragen immer';

  @override
  String get settingsLeadIn => 'Vorlauf bei Zeitübungen';

  @override
  String get settingsLeadInHint =>
      'Zeit zum Aufnehmen der Gewichte, bevor die Sekunden zählen';

  @override
  String get settingsHome => 'Startseite';

  @override
  String get settingsTasks => 'Hinweise zum Training';

  @override
  String get settingsTasksHint =>
      'Wenn die Statistik etwas findet: Übungen ohne geloggte Sätze, Balance, Plateau, Wochenziel';

  @override
  String get settingsInsights => 'Erfolge';

  @override
  String get settingsInsightsHint =>
      'Rekorde, Fortschritt und Meilensteine des letzten Trainings';

  @override
  String get settingsStreak => 'Serie';

  @override
  String get settingsStreakHint =>
      'Trainings pro Woche, damit die Woche für deine Serie zählt';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String settingsLanguageSystem(Object name) {
    return 'System ($name)';
  }

  @override
  String get settingsUnit => 'Einheit';

  @override
  String settingsUnitAuto(Object unit) {
    return 'Automatisch ($unit)';
  }

  @override
  String get settingsUnitHint =>
      'Gespeichert wird immer in kg, Umrechnung nur für die Anzeige.';

  @override
  String get settingsData => 'Daten';

  @override
  String get settingsExport => 'An KI senden / exportieren';

  @override
  String get settingsExportHint =>
      'Alle Daten als JSON, auch die Hinweise zu Übungen; der Analyse-Prompt kommt in die Zwischenablage';

  @override
  String get settingsExportDone =>
      'Prompt kopiert: im Chat einfügen, falls er fehlt';

  @override
  String get settingsRestore => 'Von GitHub wiederherstellen';

  @override
  String settingsRestoreHint(Object repo) {
    return 'Trainings und Pläne aus $repo holen, nach einer Neuinstallation oder vom anderen Gerät';
  }

  @override
  String get settingsRestoreNoSync => 'Erst unten GitHub-Sync einrichten';

  @override
  String get settingsPlanImport => 'Plan von KI übernehmen';

  @override
  String get settingsPlanImportHint =>
      'JSON-Block aus dem Chat einfügen, mit Vorschau vor dem Speichern';

  @override
  String get aboutTitle => 'Über FerroLog';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutVersionLoading => 'Wird geladen …';

  @override
  String get aboutVersionUnavailable => 'Nicht verfügbar';

  @override
  String aboutVersionBuild(String version, String build) {
    return '$version (Build $build)';
  }

  @override
  String get aboutVersionCopy => 'Version kopieren';

  @override
  String get aboutVersionCopied => 'Version kopiert';

  @override
  String get aboutVersionCopyFailed => 'Version konnte nicht kopiert werden.';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get aboutSources => 'Daten- & Grafikquellen';

  @override
  String get aboutWger =>
      'wger-Mitwirkende · Übungsnamen und Muskelzuordnungen. Für FerroLog normalisiert und teilweise neu zugeordnet. CC BY-SA 3.0/4.0 oder CC0, je nach Eintrag.';

  @override
  String get aboutFreeExercises =>
      'Übungsnamen und Muskelzuordnungen · Unlicense (gemeinfrei)';

  @override
  String get aboutBodyShapes =>
      'Körperkarte, an FerroLogs Muskeln angepasst · © 2022 ELABBASSI Hicham · MIT';

  @override
  String get aboutSourceOpenFailed => 'Quelle konnte nicht geöffnet werden.';

  @override
  String get syncTitle => 'GitHub-Sync';

  @override
  String get syncIntro =>
      'FerroLog speichert deine Trainingsdaten als ferrolog.json in einem privaten GitHub-Repo. Dort kann deine KI sie lesen. FerroLog bekommt nur Zugriff auf diese eine Datei in dem Repo, das du freigibst.';

  @override
  String get syncEnterCode =>
      'Gib diesen Code auf GitHub ein (ist schon kopiert):';

  @override
  String get syncThenBack => 'Danach einfach zurück in die App wechseln.';

  @override
  String get syncLogin => 'Mit GitHub anmelden';

  @override
  String get syncConnected => 'Mit GitHub verbunden';

  @override
  String get syncLogout => 'Abmelden';

  @override
  String get syncStepRepo => 'Daten-Repo anlegen';

  @override
  String get syncStepRepoHint =>
      'Privates Repo „ferrolog-data“ auf GitHub erstellen';

  @override
  String get syncRepoDescription => 'FerroLog+Trainingsdaten';

  @override
  String get syncStepAccess => 'FerroLog Zugriff geben';

  @override
  String get syncStepAccessHint =>
      '„Only select repositories“ → ferrolog-data wählen';

  @override
  String get syncFindsRepo =>
      'Danach zurück in die App wechseln, FerroLog findet das Repo dann selbst.';

  @override
  String sync404(Object slug) {
    return 'Zeigt GitHub beim Installieren eine 404? Dann Schritt 2 am PC öffnen: github.com/apps/$slug/installations/new';
  }

  @override
  String get syncRepo => 'Repo';

  @override
  String get syncPickRepo => 'Repo auswählen';

  @override
  String get syncAnotherRepo => 'Weiteres Repo freigeben';

  @override
  String get syncNow => 'Jetzt synchronisieren';

  @override
  String get syncResolve => 'Konflikt lösen';

  @override
  String syncLastOn(Object count, Object date) {
    return '$count, letztes am $date';
  }

  @override
  String get syncDialogTitle => 'Daten auf GitHub';

  @override
  String syncDialogUnreadable(Object problem) {
    return 'Auf GitHub: nicht lesbar. $problem';
  }

  @override
  String syncDialogRemote(Object count) {
    return 'Auf GitHub: $count';
  }

  @override
  String syncDialogLocal(Object count) {
    return 'Auf diesem Gerät: $count';
  }

  @override
  String get syncDialogRestoreAll =>
      'Wiederherstellen holt Trainings und Pläne von GitHub.';

  @override
  String get syncDialogRestoreKeep =>
      'Wiederherstellen holt Trainings und Pläne von GitHub und behält die Trainings, die nur hier sind.';

  @override
  String syncDialogPlansHere(String names) {
    return 'Hier neuer trainiert, dieser Plan bleibt: $names';
  }

  @override
  String syncDialogPlansThere(String names) {
    return 'Plan kommt von GitHub: $names';
  }

  @override
  String get syncOverwrite => 'GitHub überschreiben';

  @override
  String get languageName => 'Deutsch';

  @override
  String get dateFormat => 'dd.MM.yyyy';

  @override
  String minutes(Object n) {
    return '$n Min';
  }

  @override
  String get navWorkouts => 'Workouts';

  @override
  String get navStats => 'Statistik';

  @override
  String get navHistory => 'Verlauf';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get noWorkoutsYet => 'Noch keine Workouts. Leg eins an.';

  @override
  String get workoutRunning => ' läuft · ';

  @override
  String get resume => 'Fortsetzen';

  @override
  String elapsedMinutes(Object n) {
    return '$n Min.';
  }

  @override
  String elapsedHours(Object time) {
    return '$time Std.';
  }

  @override
  String get restPaused => ' · Pause angehalten';

  @override
  String restLeft(Object time) {
    return ' · Pause $time';
  }

  @override
  String get workout => 'Workout';

  @override
  String get trainingRunning => 'Training läuft';

  @override
  String runningSince(Object name) {
    return '$name · seit ';
  }

  @override
  String get discardTraining => 'Training verwerfen';

  @override
  String get discardTrainingAsk =>
      'Training verwerfen? Nichts wird gespeichert.';

  @override
  String get resumeTraining => 'Fortsetzen';

  @override
  String comebackLighter(Object pct) {
    return 'Nach der Pause $pct % leichter zum Einstieg';
  }

  @override
  String get setMuscles =>
      'Muskeln festlegen, sonst fehlt sie in der Statistik';

  @override
  String lastDone(Object when) {
    return 'zuletzt $when';
  }

  @override
  String get edit => 'Bearbeiten';

  @override
  String get start => 'Starten';

  @override
  String get running => 'LÄUFT';

  @override
  String setsDone(Object done, Object total) {
    return '$done/$total Sätze';
  }

  @override
  String weeksCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Wochen',
      one: '1 Woche',
    );
    return '$_temp0';
  }

  @override
  String streakTooltip(Object weeks, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal Trainings',
      one: '1 Training',
    );
    return '$weeks in Folge mindestens $_temp0 pro Woche';
  }

  @override
  String get today => 'heute';

  @override
  String get yesterday => 'gestern';

  @override
  String daysAgo(Object n) {
    return 'vor $n Tagen';
  }

  @override
  String get noTrainingsYet => 'Noch keine Trainings geloggt.';

  @override
  String streakGoal(int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal Trainings',
      one: '1 Training',
    );
    return 'Ziel: $_temp0 pro Woche';
  }

  @override
  String streakWeeks(Object weeks, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal Trainings',
      one: '1 Training',
    );
    return '$weeks in Folge · $_temp0 pro Woche';
  }

  @override
  String streakWeekDone(Object done, Object goal) {
    return 'Diese Woche geschafft ($done/$goal Trainings). Weiter so!';
  }

  @override
  String streakWeekOpen(Object done, Object goal, Object left) {
    return 'Diese Woche $done/$goal Trainings · noch $left';
  }

  @override
  String streakWeekOpenKeep(Object done, Object goal, Object left) {
    return 'Diese Woche $done/$goal Trainings · noch $left, um die Serie zu halten';
  }

  @override
  String get todayButton => 'Heute';

  @override
  String get previousMonth => 'Voriger Monat';

  @override
  String get nextMonth => 'Nächster Monat';

  @override
  String trainingsInMonth(Object count, Object month) {
    return '$count im $month';
  }

  @override
  String get delete => 'Löschen';

  @override
  String deleteTrainingAsk(Object date) {
    return 'Training vom $date löschen?';
  }

  @override
  String get deleteTrainingMovesPlan =>
      ' Die Plan-Gewichte gehen auf den Stand davor zurück.';

  @override
  String get yes => 'Ja';

  @override
  String get secondsUnit => 's';

  @override
  String get progUp => 'Ziel erreicht';

  @override
  String get progUp2 => 'viel Reserve, doppelter Schritt';

  @override
  String get progHalf => '2× am Limit, halber Schritt';

  @override
  String get progLimit => 'Gewicht gehalten';

  @override
  String get progBridge => 'erst mehr Wiederholungen';

  @override
  String get progRange => 'erst alle Wiederholungen';

  @override
  String get progMiss => 'Ziel nicht in allen Sätzen erreicht';

  @override
  String get progReset => '2× nicht geschafft, Wiederholungen zurück';

  @override
  String get progBadDay => 'schlechter Tag, zählt nicht';

  @override
  String get progPain =>
      'Schmerzen: Gewicht bleibt. Kommt es wieder, lass die Übung prüfen.';

  @override
  String progDeload(Object fails) {
    return 'Nach $fails Trainings ohne Zielerreichung reduziert';
  }

  @override
  String get progLighter => 'Heute leichter als geplant';

  @override
  String get progFewer => 'weniger Sätze';

  @override
  String get tagSleptBadly => 'Schlecht geschlafen';

  @override
  String get tagWellRested => 'Gut erholt';

  @override
  String get tagSore => 'Muskelkater';

  @override
  String get tagPain => 'Schmerzen';

  @override
  String get tagSick => 'Krank';

  @override
  String get tagStress => 'Stress';

  @override
  String get tagUnmotivated => 'Unmotiviert';

  @override
  String get tagEnergetic => 'Voller Energie';

  @override
  String get tagAteLittle => 'Wenig gegessen';

  @override
  String get tagAlcohol => 'Alkohol';

  @override
  String get tagCaffeine => 'Koffein';

  @override
  String get tagLittleTime => 'Wenig Zeit';

  @override
  String get tagGymBusy => 'Studio voll';

  @override
  String get tagTravelling => 'Unterwegs';

  @override
  String get tagTechnique => 'Technik-Fokus';

  @override
  String get fileNotFerrolog =>
      'Das ist keine FerroLog-Datei (app \"ferrolog\" fehlt).';

  @override
  String get fileNoVersion => 'Die Datei hat keine gültige Version.';

  @override
  String fileTooNew(Object version, Object known) {
    return 'Die Datei hat Version $version, diese App kennt nur bis $known. Bitte die App aktualisieren.';
  }

  @override
  String get fileNoData => 'Workouts oder Trainings fehlen in der Datei.';

  @override
  String fileBroken(Object error) {
    return 'Die Datei ist beschädigt: $error';
  }

  @override
  String get rirLimit => 'am Limit';

  @override
  String rirLeft(Object n) {
    return '$n Wdh. Reserve';
  }

  @override
  String platesNotLoadable(String bar) {
    return 'Stange $bar · mit deinen Scheiben nicht ladbar';
  }

  @override
  String platesBarOnly(String bar) {
    return 'Nur die Stange ($bar)';
  }

  @override
  String platesPerSide(String bar, String plates) {
    return 'Stange $bar · pro Seite $plates';
  }

  @override
  String get platesTitle => 'Stange und Scheiben';

  @override
  String get platesWith => 'Mit Scheiben';

  @override
  String get platesWithout => 'Gerät, Kabel oder Kurzhantel';

  @override
  String get platesNone => 'Keine · Gerät, Kabel oder Kurzhantel';

  @override
  String platesNoneHint(String setting) {
    return 'Das Training zeigt dann keine Scheiben an. Die Stufen des Geräts, z. B. 5 kg, trägst du beim Bearbeiten der Übung unter „$setting“ ein, auch ungleichmäßige.';
  }

  @override
  String get platesBar => 'Stange';

  @override
  String get platesAvailable => 'Vorhandene Scheiben';

  @override
  String get platesUsual => 'alle üblichen Scheiben';

  @override
  String platesSummary(String bar, String plates) {
    return 'Stange $bar · $plates';
  }

  @override
  String get platesStepHint =>
      'Wählst du Scheiben ab, führt der vorgeschlagene Gewichtsschritt zum nächsten Gewicht, das mit den übrigen geht. Ein selbst eingestellter Schritt bleibt.';

  @override
  String get platesAllWorkouts => 'Gilt für diese Übung in allen Workouts.';

  @override
  String aboutMinutes(Object n) {
    return '≈ $n Min';
  }

  @override
  String everySet(Object taken, Object time) {
    return '$taken · alle $time Min ein Satz';
  }

  @override
  String get syncConflict => 'Konflikt: Daten auf GitHub sind neuer oder fremd';

  @override
  String syncLoginFailed(Object code) {
    return 'GitHub-Login fehlgeschlagen (HTTP $code)';
  }

  @override
  String get syncNoClientId =>
      'githubClientId in lib/sync.dart ist nicht gesetzt (siehe README).';

  @override
  String get syncCodeExpired => 'Code abgelaufen, bitte neu anmelden.';

  @override
  String get syncDenied => 'Anmeldung abgelehnt.';

  @override
  String syncLoginError(Object error) {
    return 'GitHub-Login: $error';
  }

  @override
  String syncDone(Object time) {
    return 'Synchronisiert $time';
  }

  @override
  String syncError(Object time, Object error) {
    return 'Fehler $time: $error';
  }

  @override
  String get syncExpired => 'Anmeldung abgelaufen, bitte neu anmelden';

  @override
  String get syncNoWrite =>
      'Keine Schreibrechte – hat FerroLog Zugriff auf das Repo?';

  @override
  String get syncNotFound =>
      'Repo nicht gefunden – hat FerroLog Zugriff darauf?';

  @override
  String get recapRecord => 'Neuer Rekord! 🏆';

  @override
  String get recapAllDone => 'Alles geschafft! 💪';

  @override
  String recapBackoff(Object pct) {
    return 'nach der Pause −$pct %';
  }

  @override
  String get recapVolume => 'Volumen';

  @override
  String get recapHeaviest => 'Schwerster';

  @override
  String get recapDuration => 'Dauer';

  @override
  String get recapTitle => 'Zusammenfassung';

  @override
  String get editTraining => 'Training bearbeiten';

  @override
  String get recapNextWeight => '  Gewicht fürs nächste Mal';

  @override
  String get recapHowWasIt => 'Wie war’s?';

  @override
  String get moodBad => 'Schlecht';

  @override
  String get moodOkay => 'Okay';

  @override
  String get moodGood => 'Gut';

  @override
  String bodyWeight(Object unit) {
    return 'Körpergewicht ($unit)';
  }

  @override
  String bodyWeightStale(Object days) {
    return 'Zuletzt vor $days Tagen eingetragen. Einmal im Monat hält die Statistik aktuell.';
  }

  @override
  String get optional => 'Optional';

  @override
  String get bodyWeightSame => 'Wie zuletzt? ± übernimmt den Wert.';

  @override
  String get recapAddNote => 'Notiz: Schlaf, Alkohol, Stress …';

  @override
  String get recapCircumstances => 'Umstände';

  @override
  String get recapNoteHint => 'Sonst noch was? (optional)';

  @override
  String get done => 'Fertig';

  @override
  String get editDayHelp => 'Tag des Trainings';

  @override
  String get next => 'Weiter';

  @override
  String get editStartHelp => 'Beginn';

  @override
  String get ok => 'OK';

  @override
  String get discardChanges => 'Änderungen verwerfen?';

  @override
  String editStartAt(Object date, Object time) {
    return '$date · Beginn $time';
  }

  @override
  String cardioGoal(Object goal) {
    return 'Cardio · Ziel $goal';
  }

  @override
  String insteadOf(Object name) {
    return 'statt $name';
  }

  @override
  String get notDone => 'Nicht gemacht';

  @override
  String get rirQuestionShort => 'Gingen noch';

  @override
  String get save => 'Speichern';

  @override
  String get editReplans => 'Die Plan-Gewichte werden neu berechnet.';

  @override
  String get editHistoryOnly =>
      'Ältere Trainings ändern nur Verlauf und Statistik, nicht den Plan.';

  @override
  String get less => 'Weniger';

  @override
  String get more => 'Mehr';

  @override
  String setOfGoal(Object n, Object total, Object goal) {
    return 'Satz $n von $total · Ziel $goal';
  }

  @override
  String get cardWeekGoal => 'WOCHENZIEL';

  @override
  String get cardSkipped => 'KEINE SÄTZE GELOGGT · LETZTE 4 WOCHEN';

  @override
  String get cardBalance => 'BALANCE · LETZTE 28 TAGE';

  @override
  String get cardPlateau => 'PLATEAU';

  @override
  String get cardAllGood => 'Alles im Lot';

  @override
  String get cardSeeStats => ' · Statistik ansehen';

  @override
  String get cardTitle => 'Dein Training';

  @override
  String get cardFromStats => 'aus deiner Statistik';

  @override
  String get cardWhyWhat => 'Warum und was tun →';

  @override
  String get cardWhy => 'WARUM';

  @override
  String get cardAdvice => 'EMPFEHLUNG';

  @override
  String fixMoveUp(Object workout) {
    return 'In $workout vorziehen';
  }

  @override
  String fixDropSet(Object exercise) {
    return '1 Satz weniger $exercise';
  }

  @override
  String get fixInEditor => 'Im Editor anpassen';

  @override
  String get later => 'Später';

  @override
  String get sourceBalance => 'Balance in der Statistik ansehen';

  @override
  String get sourceWeeks => 'Wochen in der Statistik ansehen';

  @override
  String sourceExercise(Object exercise) {
    return '$exercise in der Statistik ansehen';
  }

  @override
  String get sourceHistory => 'Im Verlauf ansehen';

  @override
  String fixMovedUp(Object exercise, Object workout) {
    return '$exercise in $workout vorgezogen';
  }

  @override
  String setsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Sätze',
      one: '1 Satz',
    );
    return '$_temp0';
  }

  @override
  String fixDroppedSet(Object exercise, Object workout, Object sets) {
    return '$exercise in $workout: jetzt $sets';
  }

  @override
  String get undo => 'Rückgängig';

  @override
  String get finishTrainingFirst => 'Erst das laufende Training beenden';

  @override
  String get planTaken => 'Plan übernommen';

  @override
  String fileUnreadable(Object error) {
    return 'Die Datei ließ sich nicht lesen: $error';
  }

  @override
  String get planPasteHint =>
      'Füg den JSON-Codeblock aus dem Chat ein oder öffne ihn als Datei. Vor dem Speichern siehst du jede Änderung.';

  @override
  String get openFile => 'Datei öffnen (.json, .txt)';

  @override
  String get check => 'Prüfen';

  @override
  String get changeNew => 'Neu';

  @override
  String get changeRemoved => 'Fällt weg';

  @override
  String get changeChanged => 'Geändert';

  @override
  String get changeSame => 'Unverändert';

  @override
  String get planFromAi => 'Plan von KI';

  @override
  String get planStale => 'Seit dem Export hast du trainiert';

  @override
  String planStaleHint(Object date) {
    return 'Der Plan beruht auf dem Stand vom $date. Die Gewichte können veraltet sein.';
  }

  @override
  String get planEmpty => 'Der Plan ändert nichts an deinen Workouts.';

  @override
  String planUnchanged(Object names) {
    return 'Unverändert: $names';
  }

  @override
  String get planKeepsTrainings =>
      'Deine Trainings bleiben, wie sie sind. Nach dem Übernehmen kannst du es einmal rückgängig machen.';

  @override
  String get takeOver => 'Übernehmen';

  @override
  String movedTo(Object n) {
    return 'Jetzt an Platz $n';
  }

  @override
  String get front => 'Vorne';

  @override
  String get back => 'Hinten';

  @override
  String get muscleChest => 'Brust';

  @override
  String get muscleShoulders => 'Schultern';

  @override
  String get muscleTriceps => 'Trizeps';

  @override
  String get muscleBiceps => 'Bizeps';

  @override
  String get muscleForearms => 'Unterarme';

  @override
  String get muscleLats => 'Latissimus';

  @override
  String get muscleMiddleBack => 'Mittlerer Rücken';

  @override
  String get muscleLowerBack => 'Unterer Rücken';

  @override
  String get muscleTraps => 'Trapez';

  @override
  String get muscleNeck => 'Nacken';

  @override
  String get muscleAbdominals => 'Bauch';

  @override
  String get muscleQuadriceps => 'Quadrizeps';

  @override
  String get muscleHamstrings => 'Beinbeuger';

  @override
  String get muscleGlutes => 'Gesäß';

  @override
  String get muscleCalves => 'Waden';

  @override
  String get muscleAdductors => 'Adduktoren';

  @override
  String get muscleAbductors => 'Abduktoren';

  @override
  String get groupChest => 'Brust';

  @override
  String get groupUpperBack => 'Oberer Rücken';

  @override
  String get groupShoulders => 'Schultern';

  @override
  String get groupLats => 'Latissimus';

  @override
  String get groupFrontDelts => 'Vordere Schulter';

  @override
  String get groupRearDelts => 'Hintere Schulter';

  @override
  String get groupQuads => 'Quadrizeps';

  @override
  String get groupHamstrings => 'Hintere Oberschenkel';

  @override
  String get groupInternalRot => 'Innenrotation';

  @override
  String get groupExternalRot => 'Außenrotation';

  @override
  String get groupAbs => 'Bauch';

  @override
  String get groupLowerBack => 'Unterer Rücken';

  @override
  String get objChest => 'die Brust';

  @override
  String get objUpperBack => 'den oberen Rücken';

  @override
  String get objShoulders => 'die Schultern';

  @override
  String get objLats => 'den Latissimus';

  @override
  String get objFrontDelts => 'die vordere Schulter';

  @override
  String get objRearDelts => 'die hintere Schulter';

  @override
  String get objQuads => 'den Quadrizeps';

  @override
  String get objHamstrings => 'die hinteren Oberschenkel';

  @override
  String get objInternalRot => 'die Innenrotation';

  @override
  String get objExternalRot => 'die Außenrotation';

  @override
  String get objAbs => 'den Bauch';

  @override
  String get objLowerBack => 'den unteren Rücken';

  @override
  String get sidePush => 'Drücken';

  @override
  String get sideRow => 'Rudern';

  @override
  String get sideOverhead => 'Über Kopf drücken';

  @override
  String get sidePullUps => 'Klimmzüge, Latzug';

  @override
  String get sideFrontDelts => 'Vordere Schulter';

  @override
  String get sideRearDelts => 'hintere Schulter';

  @override
  String get sideQuads => 'Quadrizeps';

  @override
  String get sideHamstrings => 'hintere Oberschenkel';

  @override
  String get sideInternalRot => 'Innenrotation';

  @override
  String get sideExternalRot => 'Außenrotation';

  @override
  String get sideAbs => 'Bauch';

  @override
  String get sideLowerBack => 'unterer Rücken';

  @override
  String get notePressHalf => 'Drückübungen zählen halb';

  @override
  String get ratioRowBench => 'Rudern : Bankdrücken';

  @override
  String get ratioHingeSquat => 'Kreuzheben : Kniebeuge';

  @override
  String weekDaysLeft(Object n) {
    return 'noch $n Tage';
  }

  @override
  String get weekTomorrowLast => 'morgen ist der letzte Tag';

  @override
  String get weekTodayLast => 'heute ist der letzte Tag';

  @override
  String weekTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Noch $n Trainings diese Woche',
      one: 'Noch 1 Training diese Woche',
    );
    return '$_temp0';
  }

  @override
  String weekEvidence(Object done, Object goal, Object when) {
    return '$done von $goal geschafft, $when';
  }

  @override
  String weekWhy(Object goal) {
    return 'Dein Wochenziel sind $goal Trainings.';
  }

  @override
  String get weekAdviceDays =>
      'Mit einem Training in den nächsten Tagen bleibt die Serie.';

  @override
  String get weekAdviceTomorrow =>
      'Mit einem Training morgen bleibt die Serie.';

  @override
  String get weekAdviceToday => 'Mit einem Training heute bleibt die Serie.';

  @override
  String get skippedEndAlways => ', jedes Mal als letzte Übung';

  @override
  String get skippedEndMostly => ', meist als letzte Übung';

  @override
  String skippedTitle(Object name, Object n) {
    return '$name: $n× keine Sätze geloggt';
  }

  @override
  String skippedEvidence(Object end) {
    return 'In 4 Wochen$end';
  }

  @override
  String skippedWhy(Object n, Object of, Object end) {
    return 'In $n von $of berücksichtigten Trainings sind keine Sätze gespeichert$end.';
  }

  @override
  String skippedAdviceMove(Object name) {
    return 'Prüfe zuerst den Verlauf. Wenn die Übung tatsächlich zu kurz kommt, kannst du $name vor die Zusatzübungen ziehen.';
  }

  @override
  String skippedAdvice(Object name) {
    return 'Prüfe im Verlauf, ob für $name Sätze fehlen oder die Übung nicht dran war.';
  }

  @override
  String get remedyRearDelts => 'Face Pulls oder Reverse Flys';

  @override
  String get remedyAbs => 'Plank oder Ab Wheel';

  @override
  String get remedyNoteExternal =>
      ' Face Pulls decken beides ab: Außenrotation und hintere Schulter. Am Ende eines Oberkörper-Trainings einplanen.';

  @override
  String get remedyNoteRearDelts =>
      ' Face Pulls decken beides ab: hintere Schulter und Außenrotation.';

  @override
  String balanceAdviceEarlier(Object side) {
    return 'Geplant ist es ausgeglichen, aber Sätze fallen weg. $side früher im Training einplanen.';
  }

  @override
  String balanceAdviceDrop(Object exercise, Object workout) {
    return 'Ein Satz weniger $exercise in $workout gleicht aus, ohne mehr Arbeit.';
  }

  @override
  String balanceAdviceKeep(Object exercise) {
    return 'Grundübungen bleiben wie geplant, $exercise nicht auslassen und weiter steigern.';
  }

  @override
  String balanceAdviceNothing(Object group) {
    return 'Nichts im Plan trainiert $group direkt.';
  }

  @override
  String balanceAdviceSuggest(Object group, Object suggest, Object note) {
    return 'Nichts im Plan trainiert $group direkt, zum Beispiel $suggest.$note';
  }

  @override
  String balanceEvidence(
    Object ratio,
    Object a,
    Object aValue,
    Object b,
    Object bValue,
  ) {
    return '$ratio · $a $aValue : $b $bValue Sätze/Woche';
  }

  @override
  String balanceWhy(Object a, Object b, Object range, Object note) {
    return '$a gegen $b, Richtwert $range. Gezählt werden die gemachten Sätze der letzten 28 Tage$note.';
  }

  @override
  String balanceTitle(Object group) {
    return '$group kommt zu kurz';
  }

  @override
  String guideFrom(Object pct) {
    return 'ab $pct %';
  }

  @override
  String plateauDeloadAfter(Object n, Object fails) {
    return 'Automatischer Deload nach $n Fehlschlägen in Folge (bisher $fails).';
  }

  @override
  String get plateauDeloadOff => 'Automatischer Deload ist aus.';

  @override
  String plateauTitle(Object name, Object weight) {
    return '$name steht bei $weight';
  }

  @override
  String plateauEvidence(Object n) {
    return '$n Trainings ohne Steigerung';
  }

  @override
  String get plateauLighter =>
      'Zuletzt einen Satz leichter gemacht, das hält das Gewicht.';

  @override
  String plateauReserve(Object n) {
    return 'Zuletzt gingen noch $n Wiederholungen.';
  }

  @override
  String get plateauReserveMany => '4 oder mehr';

  @override
  String get plateauLimit =>
      'Die letzten 2 Trainings am Limit, keine Wiederholung mehr übrig.';

  @override
  String get plateauAdviceTechnique =>
      'Das Gewicht ist nicht die Grenze: Technik, Konzentration und genug Pause prüfen und die Sätze ausreizen. Ein Deload ist nicht nötig.';

  @override
  String get plateauAdviceDeload =>
      'Zweimal am Limit: ein Deload um etwa 10 % hilft, danach wieder aufbauen.';

  @override
  String get plateauAdviceHold =>
      'Gewicht halten, auf saubere Technik und genug Pause achten. Klappt es in 2 Trainings nicht, kann ein Deload helfen.';

  @override
  String recordTitle(Object name, Object weight) {
    return 'Rekord: $name $weight';
  }

  @override
  String get recordEvidence => 'Schwerer als je zuvor';

  @override
  String gainTitle(Object name, Object from, Object to) {
    return 'Fortschritt: $name $from → $to';
  }

  @override
  String since(Object date) {
    return 'Seit $date';
  }

  @override
  String milestoneTitle(Object n) {
    return '$n. Training geschafft';
  }

  @override
  String monthTitle(Object n) {
    return 'Rekordmonat: $n Trainings';
  }

  @override
  String get monthEvidence => 'So viele wie noch nie';

  @override
  String get programFullBodyStrength => 'Full Body Kraft';

  @override
  String get programFullBodyNote =>
      'Jedes Training gleich, 1–3× pro Woche, 48–72 h Erholung dazwischen. 8–12 Wochen dabei bleiben.';

  @override
  String get programStrongLiftsNote => 'A und B abwechselnd, 3× pro Woche.';

  @override
  String get programPpl => 'Push/Pull/Beine';

  @override
  String get dayLegs => 'Beine';

  @override
  String get programUpperLower => 'Ober/Unter';

  @override
  String get dayUpper => 'Oberkörper';

  @override
  String get dayLower => 'Unterkörper';

  @override
  String get programFullBody => 'Ganzkörper';

  @override
  String get replaceExercisesAsk =>
      'Deine Änderungen an der Übungsliste ersetzen?';

  @override
  String get newWorkout => 'Neues Workout';

  @override
  String get editWorkout => 'Workout bearbeiten';

  @override
  String get deleteWorkout => 'Workout löschen';

  @override
  String deleteWorkoutAsk(Object name) {
    return '„$name“ löschen? Der Verlauf bleibt erhalten.';
  }

  @override
  String get name => 'Name';

  @override
  String example(Object value) {
    return 'z. B. $value';
  }

  @override
  String get workoutA => 'Workout A';

  @override
  String fixedSteps(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Übungen steigern in festen Schritten',
      one: '1 Übung steigert in festen Schritten',
    );
    return '$_temp0';
  }

  @override
  String get allAuto => 'Alle automatisch';

  @override
  String get exercise => 'Übung';

  @override
  String cardioLine(Object goal) {
    return 'Cardio · $goal';
  }

  @override
  String get auto => 'automatisch';

  @override
  String onSuccess(Object weight) {
    return '+$weight bei Erfolg';
  }

  @override
  String get removeExercise => 'Übung entfernen';

  @override
  String get template => 'Vorlage';

  @override
  String get custom => 'Custom';

  @override
  String get customHint => 'Leg deine Übungen unten mit „+ Übung“ an.';

  @override
  String transferAsk(Object from, Object to) {
    return 'Verlauf von „$from“ auf „$to“ übertragen?';
  }

  @override
  String transferHint(Object to, Object from) {
    return 'Übertragen: Statistik, Rekorde und Trainings laufen unter „$to“ weiter, auch in anderen Workouts. Neue Übung: „$to“ beginnt ohne Verlauf, „$from“ bleibt im Verlauf, wie es war.';
  }

  @override
  String get newExercise => 'Neue Übung';

  @override
  String get transfer => 'Übertragen';

  @override
  String get set => 'Satz';

  @override
  String setOf(Object n, Object total) {
    return 'Satz $n von $total';
  }

  @override
  String get seconds => 'Sekunden';

  @override
  String get secondsAtLeast => 'Sekunden mindestens';

  @override
  String get reps => 'Wiederholungen';

  @override
  String get repsAtLeast => 'Wdh. mindestens';

  @override
  String weightIn(Object unit) {
    return 'Gewicht ($unit)';
  }

  @override
  String get assistHint =>
      'Unter 0: Unterstützung, z. B. am Klimmzug-Gerät. Steigern heißt weniger Hilfe, Richtung 0.';

  @override
  String get thisSet => 'Dieser Satz';

  @override
  String get allSets => 'Alle Sätze';

  @override
  String get deleteSet => 'Satz löschen';

  @override
  String get close => 'Schließen';

  @override
  String get muscles => 'Muskeln';

  @override
  String get unknownExercise =>
      'Unbekannte Übung: Ohne Muskeln fehlt sie in Balance und Muskelkarte. Bitte antippen, was sie trainiert.';

  @override
  String get musclesHint =>
      'Antippen: Hauptmuskel ✓ → hilft mit ½ → aus. Für die Statistik.';

  @override
  String get addExercise => 'Übung hinzufügen';

  @override
  String get editExercise => 'Übung bearbeiten';

  @override
  String get add => 'Hinzufügen';

  @override
  String get searchExercise => 'Übung suchen oder eigene eingeben';

  @override
  String get duplicateExercise =>
      'Steht schon in diesem Workout. Für mehr Sätze oder andere Gewichte pro Satz die vorhandene bearbeiten.';

  @override
  String get noMatch => 'Kein Treffer – eigener Name wird übernommen';

  @override
  String defaultsFrom(Object name) {
    return 'Standardwerte für $name übernommen';
  }

  @override
  String get strength => 'Kraft';

  @override
  String get cardio => 'Cardio';

  @override
  String get durationGoal => 'Dauer';

  @override
  String get distance => 'Distanz';

  @override
  String goalIn(Object unit) {
    return 'Ziel ($unit)';
  }

  @override
  String get goalMinutes => 'Ziel (Min)';

  @override
  String get withWeight => 'Mit Gewicht';

  @override
  String get withoutWeight => 'Ohne Gewicht';

  @override
  String get time => 'Zeit';

  @override
  String get sets => 'Sätze';

  @override
  String get tapSetToChange => 'Satz antippen zum Ändern';

  @override
  String get thisTrainingTap =>
      'Sätze nur heute, Gewicht auch im Plan · antippen';

  @override
  String get nextTrainingTap => 'Nächstes Training · antippen zum Ändern';

  @override
  String get timeRange => 'Zeit-Spanne';

  @override
  String get repRange => 'Wiederholungs-Spanne';

  @override
  String get rangeOffTime => 'Aus · feste Zeit';

  @override
  String get rangeOffReps => 'Aus · feste Wiederholungen';

  @override
  String rangeOnSeconds(Object sets, Object top) {
    return '$sets · Gewicht steigt erst, wenn alle Sätze $top s schaffen';
  }

  @override
  String rangeOnReps(Object sets, Object top) {
    return '$sets · Gewicht steigt erst, wenn alle Sätze $top Wdh. schaffen';
  }

  @override
  String get upToSeconds => 'Bis Sekunden';

  @override
  String get upToReps => 'Bis Wiederholungen';

  @override
  String get rest => 'Pause';

  @override
  String get minSecOrSec => 'min:s oder s';

  @override
  String get afterMissedSet => 'Nach nicht geschafftem Satz';

  @override
  String get sameAsAbove => 'Wie oben';

  @override
  String get adjustWeight => 'Gewicht und Steigerung';

  @override
  String get autoRangeTitle => 'Wiederholungs- oder Zeitspanne';

  @override
  String get autoWeightTitle => 'Gewicht steigern';

  @override
  String get autoBridgeTitle => 'Mehr Wiederholungen bei gleichem Gewicht';

  @override
  String get autoDeloadTitle => 'Gewicht senken';

  @override
  String get autoHelp => 'So funktioniert Auto';

  @override
  String get autoHintReps => 'Auto nutzt deine Wiederholungsreserve.';

  @override
  String get autoHintTimed => 'Auto steigert das Gewicht in kleinen Schritten.';

  @override
  String get automatic => 'Automatisch';

  @override
  String get fixed => 'Fest';

  @override
  String get increaseOnSuccess => 'Steigerung bei Erfolg';

  @override
  String increaseOn(Object weight) {
    return '+$weight, wenn alle Sätze geschafft';
  }

  @override
  String get offWeightStays => 'Aus · Gewicht bleibt gleich';

  @override
  String get decreaseOnMiss => 'Senkung bei Misserfolg';

  @override
  String decreaseOn(Object weight, Object n) {
    return '−$weight nach $n× nicht geschafft';
  }

  @override
  String get decreaseAfter => 'Senken nach Fehlversuchen in Folge';

  @override
  String summaryCardio(Object name, Object goal) {
    return '$name: Ziel $goal. Im Training startest du die Stoppuhr mit einem Tipp.';
  }

  @override
  String planNoWeight(Object sets) {
    return '$sets ohne Gewicht';
  }

  @override
  String planWithWeight(Object sets, Object weight) {
    return '$sets mit $weight';
  }

  @override
  String summaryTraining(Object name, Object plan) {
    return '$name: $plan. Nur für dieses Training, der Plan bleibt, wie er ist.';
  }

  @override
  String summaryPlain(Object name, Object plan) {
    return '$name: $plan.';
  }

  @override
  String summaryAuto(Object name, Object plan) {
    return '$name: $plan. Gewicht passt sich automatisch an.';
  }

  @override
  String summaryUp(Object weight) {
    return 'Bei Erfolg +$weight.';
  }

  @override
  String summaryDown(Object n, Object weight) {
    return 'Nach $n× Misserfolg −$weight.';
  }

  @override
  String get summaryFixed => 'Gewicht wird nicht automatisch angepasst.';

  @override
  String get autoRuleRange =>
      'Auto prüft eine Steigerung erst, wenn alle Sätze das obere Ziel der Spanne erreichen. Ist die nächste Stufe dann noch zu groß, verlängert Auto eine Wiederholungsspanne um bis zu drei Wiederholungen. Danach steigt das Gewicht auch, wenn du damit voraussichtlich eine Wiederholung unter der Spanne anfängst.';

  @override
  String get own => 'Eigene';

  @override
  String leftAbout(Object about) {
    return 'noch $about';
  }

  @override
  String doneAround(Object time) {
    return 'fertig gegen $time';
  }

  @override
  String get timeLeftTitle => 'Restzeit';

  @override
  String get timeLeftHint =>
      'Geschätzt aus deinem eigenen Tempo: Für jede Übung zählen Aufbau und Zeit von Satz zu Satz aus deinen letzten bis zu 10 Trainings, jeweils der mittlere Wert.\n\nIst eine Übung noch neu, rechnet die App mit deiner eingestellten Pause und typischem Tempo, angepasst daran, wie schnell du sonst trainierst.\n\nLange Unterbrechungen zählen nicht.';

  @override
  String untilTime(Object time) {
    return 'bis $time';
  }

  @override
  String get alreadyInTraining => 'Schon im Training';

  @override
  String get kindStays => 'Nach dem ersten Satz bleibt die Art, wie sie ist';

  @override
  String get moveUp => 'Nach oben';

  @override
  String get moveDown => 'Nach unten';

  @override
  String get remove => 'Entfernen';

  @override
  String get noSetsDiscard => 'Keine Sätze geloggt. Training verwerfen?';

  @override
  String get notAllSetsFinish => 'Nicht alle Sätze erledigt. Trotzdem beenden?';

  @override
  String get discard => 'Verwerfen';

  @override
  String get finish => 'Beenden';

  @override
  String get stripPickUp => 'AUFNEHMEN';

  @override
  String get stripHold => 'HALTEN';

  @override
  String holdGoal(Object goal) {
    return 'Ziel $goal s';
  }

  @override
  String get stop => 'Stopp';

  @override
  String get pause => 'Anhalten';

  @override
  String get resumeRest => 'Weiter';

  @override
  String get restart => 'Neu starten';

  @override
  String restOf(Object time) {
    return 'von $time';
  }

  @override
  String restGoal(Object time) {
    return 'Ziel $time';
  }

  @override
  String get stripPaused => 'ANGEHALTEN';

  @override
  String get stripRest => 'PAUSE';

  @override
  String get stripWaitingForPulse => 'Puls noch hoch';

  @override
  String simulatedPulse(int bpm) {
    return '$bpm bpm (sim.)';
  }

  @override
  String get pulseSensor => 'Pulssensor verbinden';

  @override
  String get pulseDisconnect => 'Pulssensor trennen';

  @override
  String get pulseSearching => 'Suche nach Pulssensoren …';

  @override
  String get pulseChooseSensor => 'Wähle deinen Pulssensor aus.';

  @override
  String get pulseNoDevices =>
      'Kein Sensor gefunden. Aktiviere die Pulsübertragung am Sensor.';

  @override
  String get pulseScanFailed =>
      'Bluetooth-Suche fehlgeschlagen. Prüfe Bluetooth und die App-Berechtigungen.';

  @override
  String get pulseConnectFailed => 'Verbindung zum Pulssensor fehlgeschlagen.';

  @override
  String get pulseNoSignal => 'Puls: kein Signal';

  @override
  String get pulseUnnamed => 'Unbenannter Sensor';

  @override
  String get pulseLastUsed => 'Zuletzt verbunden';

  @override
  String get pulseUnsure => 'unsicher · Sitz prüfen';

  @override
  String livePulse(int bpm) {
    return '$bpm bpm';
  }

  @override
  String get stripSoon => 'GLEICH WEITER';

  @override
  String get stripGo => 'LOS';

  @override
  String get stripLate => 'ÜBERZOGEN';

  @override
  String get rirQuestion => 'Wie viele gingen noch?';

  @override
  String restLine(Object time) {
    return 'Pause $time';
  }

  @override
  String get now => 'JETZT';

  @override
  String get startStopwatch => ' Start';

  @override
  String get enterDistance => 'Distanz eintragen';

  @override
  String rangeGoalDone(String goal) {
    return '$goal geschafft';
  }

  @override
  String rangeDone(Object goal) {
    return '$goal geschafft · nächstes Mal schwerer';
  }

  @override
  String rangeIncreaseAt(Object goal) {
    return 'Steigerung bei $goal';
  }

  @override
  String rangeAllTop(Object goal) {
    return 'Steigerung bei $goal · bisher alle oben';
  }

  @override
  String rangeMissingReps(Object goal, Object n) {
    return 'Steigerung bei $goal · noch $n Wdh.';
  }

  @override
  String rangeMissingSeconds(Object goal, Object n) {
    return 'Steigerung bei $goal · noch $n s';
  }

  @override
  String weightBetween(Object min, Object max) {
    return 'Gewicht zwischen $min und $max';
  }

  @override
  String get applyTo => 'Übernehmen für';

  @override
  String get openSets => 'Offene Sätze';

  @override
  String get minutesUnit => 'Min';

  @override
  String get distanceOptional => 'Distanz (optional)';

  @override
  String hintsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Hinweise',
      one: '1 Hinweis',
    );
    return '$_temp0';
  }

  @override
  String pairsBalanced(Object ok, Object total) {
    return '  · $ok von $total ausgewogen';
  }

  @override
  String get allPairsBalanced => 'Alle Muskelpaare ausgewogen';

  @override
  String get balanceScaleHint =>
      'Im markierten Bereich ist das Paar ausgewogen. Zu kurz kommt eine Seite erst, wenn ihr mindestens 10 % und ein Satz pro Woche fehlen. Tippe auf ein Paar für Verlauf und Details.';

  @override
  String get balanceHistory => 'Balanceverlauf';

  @override
  String balanceHistoryGuide(Object range) {
    return 'Zielbereich · $range';
  }

  @override
  String balanceHistoryHint(Object days) {
    return 'Jeder Wochenpunkt umfasst die letzten $days Tage. Tippe auf einen Punkt für das Verhältnis.';
  }

  @override
  String get balanceHistoryNoSets => 'Keine Sätze in diesem Zeitraum';

  @override
  String balanceImbalance(Object group) {
    return 'Ungleichgewicht · $group kommt zu kurz';
  }

  @override
  String get strengthTrend => 'Kraft im Verlauf';

  @override
  String get trendUp => '↗ steigt';

  @override
  String get trendDown => '↘ sinkt';

  @override
  String get trendFlat => '→ stabil';

  @override
  String get strengthTrendHint =>
      'Verhältnis aus dem geschätzten 1RM über 90 Tage, am Anfang und am Ende jeweils der Schnitt aus bis zu 3 Trainings. Zeigt deine Entwicklung, keinen Vergleich mit Literaturwerten.';

  @override
  String balanceDetail(
    Object a,
    Object aSets,
    Object b,
    Object bSets,
    Object note,
    Object group,
    Object ratio,
    Object range,
  ) {
    return '$a $aSets · $b $bSets Sätze pro Woche$note. $group bei $ratio, Richtwert $range.';
  }

  @override
  String get balanced => '✓ Ausgewogen';

  @override
  String get balanceInfoTitle => 'Balance: was dahintersteckt';

  @override
  String get infoProven => 'Was belegt ist';

  @override
  String get infoProven1 =>
      'Mehr Sätze pro Muskel und Woche bringen mehr Muskelwachstum, abgestuft nach unter 5, 5–9 und 10+ Sätzen [1].';

  @override
  String get infoProven2 =>
      'Hilfsmuskeln anteilig zu zählen bildet das Volumen genauer ab: 5 Sätze Curls und 5 Sätze Rudern ergeben 7,5 Bizeps-Sätze [2].';

  @override
  String get infoUncertain => 'Was unsicher ist';

  @override
  String get infoUncertain1 =>
      'Ob Ungleichgewichte zwischen Drücken und Ziehen das Verletzungsrisiko erhöhen, ist nicht untersucht.';

  @override
  String get infoUncertain2 =>
      'Für das Verhältnis Beinbeuger zu Quadrizeps gibt es nur sehr begrenzte Evidenz als Risikofaktor [3].';

  @override
  String get infoUncertain3 =>
      'Deshalb zeigt FerroLog Hinweise, keine Warnungen.';

  @override
  String get infoGuides => 'Woher die Richtwerte kommen';

  @override
  String get infoGuides1 =>
      'Drücken : Ziehen 1:1 bis 1:1,5 ist eine Trainerempfehlung, kein Studienwert. Regeln wie 2:1 oder 3:1 sind Faustregeln [4].';

  @override
  String get infoGuides2 =>
      'Beinbeuger ab 60 % lehnt sich an Labormessungen an (H:Q > 0,6) [5]. Die stammen aus der Isokinetik und lassen sich nicht direkt auf Kniebeuge und Kreuzheben übertragen.';

  @override
  String get infoGuides3 =>
      'Freizeitsportler drücken in Tests 1,5- bis 2,7-mal so viel, wie sie ziehen [6].';

  @override
  String get infoGuides4 =>
      'Bei der Schulter liegt die Außenrotation in Kraftmessungen bei 86–99 % der Innenrotation [7]. Für Sätze gibt es keinen Studienwert, der Richtwert ist bewusst niedrig angesetzt.';

  @override
  String get infoGuides5 =>
      'Bei Bauch und unterem Rücken widersprechen sich die Studien, welche Seite bei Rückenschmerzen schwächer ist [8, 9]. Der Richtwert ist deshalb breit und symmetrisch.';

  @override
  String get infoGuideRanges =>
      'FerroLog verwendet einstellbare Zielbereiche für das Verhältnis der abgeschlossenen Sätze.';

  @override
  String get infoMath => 'Wie FerroLog rechnet';

  @override
  String get infoMath1 =>
      'Jede Übung zählt voll für ihre Hauptgruppe und halb für Hilfsmuskeln.';

  @override
  String get infoMath2 =>
      'Sätze pro Woche, gemittelt über die letzten 28 Tage, je Paar als Verhältnis.';

  @override
  String get infoMath3 =>
      'Kraftverhältnisse (geschätztes 1RM) nur als Verlauf, nicht gegen Literaturwerte.';

  @override
  String get infoMath4 => 'Alle Richtwerte kannst du anpassen.';

  @override
  String get infoScale => 'So liest du die Waage';

  @override
  String get infoScale1 =>
      'Im markierten Band liegt das Paar im Richtwert. Außerhalb zeigt der Punkt zur Seite mit mehr Sätzen relativ zum Richtwert.';

  @override
  String get infoScale2 =>
      'Der Richtwert stammt aus der Trainingspraxis und ist keine medizinische Grenze. Hilfsmuskeln zählen halb.';

  @override
  String get adjustGuides => 'Richtwerte anpassen';

  @override
  String get sources => 'QUELLEN';

  @override
  String get guides => 'Richtwerte';

  @override
  String get guidesHint =>
      'Seite rechts im Verhältnis zur Seite links, in Prozent der Sätze.';

  @override
  String get resetDefaults => 'Auf Standard zurücksetzen';

  @override
  String get sourceShoulderNorms =>
      'Handdynamometer-Normwerte, Schulterrotation';

  @override
  String get sourceTrunk => 'Rumpf-Ausdauer Flexion/Extension (MMU)';

  @override
  String get piNoJson =>
      'Kein JSON gefunden. Kopier den ganzen Codeblock aus dem Chat.';

  @override
  String piBrokenJson(Object error) {
    return 'Das JSON ist unvollständig oder fehlerhaft: $error';
  }

  @override
  String get piIsExport =>
      'Das ist ein Export mit allen Daten, kein Plan. Nimm den JSON-Block aus der Antwort der KI.';

  @override
  String get piNotPlan =>
      'Das ist kein FerroLog-Plan (app \"ferrolog\", kind \"plan\" fehlt).';

  @override
  String piVersion(Object v) {
    return 'Version $v kennt diese App nicht.';
  }

  @override
  String get piNoWorkouts => 'Der Plan enthält keine Workouts.';

  @override
  String piWorkoutNotObject(Object n) {
    return 'Workout $n ist kein Objekt.';
  }

  @override
  String piWorkoutTwice(Object id) {
    return 'Workout $id steht zweimal im Plan.';
  }

  @override
  String piDeleteMissing(Object name) {
    return 'Das Workout zum Löschen ($name) gibt es nicht.';
  }

  @override
  String piWorkoutNoName(Object n) {
    return 'Workout $n hat keinen Namen.';
  }

  @override
  String piNoExercises(Object name) {
    return '„$name“ hat keine Übungen.';
  }

  @override
  String piExerciseWhere(Object name, Object n) {
    return '„$name“, Übung $n';
  }

  @override
  String piExerciseTwice(Object name, Object exercise) {
    return '„$name“ hat „$exercise“ zweimal. Mehr Sätze oder setWeights statt einer zweiten Übung.';
  }

  @override
  String piNotObject(Object where) {
    return '$where ist kein Objekt.';
  }

  @override
  String piNoName(Object where) {
    return '$where hat keinen Namen.';
  }

  @override
  String piQuoted(Object name) {
    return '„$name“';
  }

  @override
  String piNotInt(Object label, Object key) {
    return '$label: \"$key\" fehlt oder ist keine ganze Zahl.';
  }

  @override
  String piNoWeight(Object label) {
    return '$label: \"weight\" fehlt.';
  }

  @override
  String piBadType(Object label, Object type) {
    return '$label: Art \"$type\" gibt es nicht.';
  }

  @override
  String piBadSets(Object label) {
    return '$label: Sätze oder Wiederholungen ungültig.';
  }

  @override
  String piSetWeights(Object label, Object n) {
    return '$label: setWeights passt nicht zu $n Sätzen.';
  }

  @override
  String piSetReps(Object label, Object n) {
    return '$label: setReps passt nicht zu $n Sätzen.';
  }

  @override
  String piMaxReps(Object label) {
    return '$label: maxReps muss über reps liegen.';
  }

  @override
  String piMinWeight(Object label, Object min) {
    return '$label: Gewicht unter $min kg.';
  }

  @override
  String piBadMuscle(Object label, Object muscle) {
    return '$label: Muskel \"$muscle\" gibt es nicht.';
  }

  @override
  String get aspectName => 'Name';

  @override
  String get aspectKind => 'Art';

  @override
  String get aspectWeight => 'Gewicht';

  @override
  String get aspectIncrease => 'Steigerung';

  @override
  String get aspectDeload => 'Entlastung';

  @override
  String get off => 'aus';

  @override
  String deloadAfter(Object weight, Object n) {
    return '−$weight nach $n Fehlversuchen';
  }

  @override
  String restAfterMiss(Object s) {
    return 'nach Fehlversuch $s s';
  }

  @override
  String get timedKind => 'auf Zeit';

  @override
  String get noWeightShort => 'ohne Gewicht';

  @override
  String get days30 => '30 Tage';

  @override
  String get days90 => '90 Tage';

  @override
  String get year1 => '1 Jahr';

  @override
  String get allTime => 'Gesamt';

  @override
  String get statsEmpty => 'Statistiken gibt’s nach dem ersten Training.';

  @override
  String get noTrainingInPeriod => 'Kein Training in diesem Zeitraum.';

  @override
  String get noCompleteExerciseInPeriod =>
      'In diesem Zeitraum wurden bei dieser Übung nie alle Sätze erfasst.';

  @override
  String get background => 'Hintergrund';

  @override
  String get strengthProgress => 'Kraftentwicklung';

  @override
  String get chartWeightHint =>
      'Arbeitsgewicht aus Trainings, in denen alle Sätze der Übung erfasst wurden. ▲ = Rückschritt.';

  @override
  String get chartE1rmHint =>
      'Veränderung der Bester-Satz-Schätzung (1RM) seit dem ersten Training im Zeitraum mit allen Sätzen der Übung. ▲ = Rückschritt.';

  @override
  String get exercises => 'Übungen';

  @override
  String get statusLast4Weeks => 'Status: letzte 4 Wochen';

  @override
  String exercisesCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Übungen',
      one: '1 Übung',
    );
    return '$_temp0';
  }

  @override
  String stuckCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hängen fest',
      one: '1 hängt fest',
    );
    return '$_temp0';
  }

  @override
  String get perWeek => 'Pro Woche';

  @override
  String goalWeeksHit(Object goal, Object hit, Object weeks) {
    return 'Ziel $goal · $hit von $weeks Wochen';
  }

  @override
  String get avgDuration => 'Übliche Dauer';

  @override
  String volumeVsBefore(Object delta) {
    return '$delta % zum Zeitraum davor';
  }

  @override
  String get withRecord => 'Mit Rekord';

  @override
  String xOfY(Object x, Object y) {
    return '$x von $y';
  }

  @override
  String get noNewBest => 'kein neues Höchstgewicht';

  @override
  String get week => 'Woche';

  @override
  String get month => 'Monat';

  @override
  String get trainingsPerWeek => 'Trainingstage pro Woche';

  @override
  String lineGoalWeek(Object goal) {
    return 'Linie: Ziel $goal× pro Woche';
  }

  @override
  String lineGoalMonth(Object goal) {
    return 'Schnitt je Monat · Linie: Ziel $goal× pro Woche';
  }

  @override
  String minutesPerTrainingAvg(Object per) {
    return 'Minuten pro Training, Median je $per · Linie: Median im Zeitraum';
  }

  @override
  String tonnesPer(Object per) {
    return 'Tonnen je $per';
  }

  @override
  String kLbPer(Object per) {
    return 'Tausend lb je $per';
  }

  @override
  String get records => 'Rekorde';

  @override
  String recordsPer(Object per) {
    return 'Neue Höchstgewichte je $per, über alle Übungen';
  }

  @override
  String balanceDaysLabel(Object n) {
    return '$n Tage';
  }

  @override
  String get setsPerMuscle => 'Sätze je Muskel';

  @override
  String get perWeekLower => 'pro Woche';

  @override
  String notTrained(Object names) {
    return 'Nicht trainiert: $names';
  }

  @override
  String musclesUnder10(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Muskeln unter 10 Sätzen',
      one: '1 Muskel unter 10 Sätzen',
    );
    return '$_temp0';
  }

  @override
  String get tapMuscle => 'Tippe auf einen Muskel für seine Übungen';

  @override
  String get under5 => 'unter 5';

  @override
  String get over20 => 'über 20';

  @override
  String musclesBelowReference(Object names) {
    return 'Unter 10 Sätzen pro Woche · $names';
  }

  @override
  String get muscleBarsHint =>
      'Grün markiert den Orientierungsbereich für Muskelaufbau · 10–20 Sätze pro Woche.';

  @override
  String get muscleVolumeInfoTitle => 'Warum 10–20 Sätze?';

  @override
  String get muscleVolumeInfoEvidence =>
      'Die Forschung zeigt im Durchschnitt mehr Muskelwachstum mit mehr wöchentlichen Sätzen. Mit steigendem Volumen wird der Zusatznutzen kleiner. Auch weniger Sätze können reichen: In einer Studie mit trainierten Männern nahm die Bizepsdicke bereits mit neun Sätzen pro Woche zu.';

  @override
  String get muscleVolumeInfoRange =>
      '10–20 Sätze pro Muskel und Woche sind eine grobe Orientierung. Eine Übersichtsarbeit fand 12–20 Sätze für junge, trainierte Männer plausibel, mit Unterschieden je nach Muskelgruppe. Welches Volumen zu dir passt, hängt auch von Trainingsstand, Anstrengung und Erholung ab.';

  @override
  String get muscleGoal => 'Persönliches Wochenziel';

  @override
  String get muscleGoalInput => 'Sätze pro Woche';

  @override
  String get muscleGoalHelp => 'Leer lassen, um das Ziel zu entfernen.';

  @override
  String get muscleGoalInvalid => 'Gib eine ganze Zahl größer als null ein.';

  @override
  String muscleGoalValue(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Sätze',
      one: '1 Satz',
    );
    return 'Wochenziel · $_temp0';
  }

  @override
  String get muscleAvgPerWeek => 'Ø pro Woche';

  @override
  String muscleGoalProgress(String done, int goal) {
    return 'Diese Woche: $done/$goal Sätze';
  }

  @override
  String get muscleGoalReached => '✓ Wochenziel erreicht';

  @override
  String get musclesNote =>
      'Kraftprogramme wie 5×5 lassen bewusst Muskeln aus. Hilfsmuskeln zählen halb.';

  @override
  String setsPerWeek(Object n) {
    return 'Ø $n Sätze pro Woche im gewählten Zeitraum';
  }

  @override
  String get noExerciseForMuscle =>
      'Keine Übung im Zeitraum trainiert diesen Muskel.';

  @override
  String setsN(Object n) {
    return '$n Sätze';
  }

  @override
  String get cardioPerWeek => 'Cardio pro Woche';

  @override
  String get minutesTitle => 'Minuten';

  @override
  String avgMinPerWeek(Object n) {
    return 'Ø $n Min pro Woche';
  }

  @override
  String lineCardioTotal(Object n, Object cardio) {
    return '$n · $cardio gesamt';
  }

  @override
  String lineSets(Object n, Object sets) {
    return '$n · $sets';
  }

  @override
  String lineSetsUpTo(Object n, Object sets, Object weight) {
    return '$n · $sets · bis $weight';
  }

  @override
  String lineSetsLast(Object n, Object sets, Object weight) {
    return '$n · $sets · zuletzt $weight';
  }

  @override
  String lineVolume(Object n, Object volume) {
    return '$n · Gesamt $volume';
  }

  @override
  String get trendHint =>
      'Trend: geschätztes 1RM im Schnitt aller Sätze, deine letzten bis zu 3 Trainings gegen bis zu 3 von vor 4 Wochen. Ohne Gewicht zählen Wiederholungen oder Sekunden.';

  @override
  String get trendNew => 'neu';

  @override
  String get trendRising => 'steigt';

  @override
  String get trendDeclining => 'sinkt';

  @override
  String get trendSteady => 'stabil';

  @override
  String get trendStuck => 'hängt fest';

  @override
  String mergeWith(Object name) {
    return '„$name“ zusammenführen mit';
  }

  @override
  String get noOtherExercise => 'Keine andere Übung mit Verlauf.';

  @override
  String mergeAsk(Object name, Object target) {
    return 'Alle Trainings von „$name“ heißen danach „$target“, auch in den Workouts. Das lässt sich nicht rückgängig machen.';
  }

  @override
  String get mergeMenu => 'Mit anderer Übung zusammenführen';

  @override
  String skippedOn(Object dates) {
    return 'Keine Sätze geloggt am $dates';
  }

  @override
  String get weight => 'Gewicht';

  @override
  String bestE1rm(Object weight) {
    return 'Bestes 1RM $weight';
  }

  @override
  String measureWeightHint(Object unit) {
    return 'Schwerster erledigter Satz ($unit). ▲ = Rückschritt.';
  }

  @override
  String measureE1rmHint(Object unit) {
    return 'Bester-Satz-Schätzung: das höchste geschätzte 1RM (kg × (1 + Wdh./30)) eines Satzes, aus Trainings mit allen Sätzen der Übung ($unit). ▲ = Rückschritt.';
  }

  @override
  String measureVolumeHint(Object unit) {
    return 'Volumen: Gewicht × Wiederholungen ($unit). ▲ = Rückschritt.';
  }

  @override
  String get minutesPerTraining => 'Minuten pro Training';

  @override
  String cardioTotal(Object minutes, Object trainings) {
    return 'Gesamt: $minutes in $trainings';
  }

  @override
  String get notifyAllDone => 'Alle Sätze geschafft';

  @override
  String get notifyFinishHint => 'Training beenden nicht vergessen';

  @override
  String notifySetTitle(String name, int set, int sets) {
    return '$name · Satz $set/$sets';
  }

  @override
  String notifyRestPaused(String time) {
    return 'Pause angehalten ($time)';
  }

  @override
  String get notifyRestOver => 'Pause vorbei';

  @override
  String get notifyRestSoon => 'Noch 30 Sekunden Pause';

  @override
  String get notifyChannelTraining => 'Laufendes Training';

  @override
  String get notifyChannelRest => 'Pause vorbei';

  @override
  String get notifyChannelReminders => 'Erinnerungen';

  @override
  String notifyStreakTitle(String weeks) {
    return 'Serie von $weeks in Gefahr';
  }

  @override
  String get notifyStreakLastDay =>
      'Heute ist der letzte Tag für dein Wochenziel.';

  @override
  String notifyStreakDays(int n) {
    return 'Noch $n Trainings in $n Tagen: ab heute jeden Tag eins.';
  }

  @override
  String notifyBreakTitle(int days) {
    return 'Seit $days Tagen kein Training';
  }

  @override
  String get notifyBreakText => 'Ein kurzes Training bringt dich wieder rein.';

  @override
  String notifyBreakNext(String workout) {
    return 'Als Nächstes: $workout';
  }

  @override
  String get settingsNotify => 'Benachrichtigungen';

  @override
  String get settingsNotifyTraining => 'Laufendes Training';

  @override
  String get settingsNotifyTrainingHint =>
      'Nächster Satz und Pause als Benachrichtigung, Signal am Ende der Pause auch bei gesperrtem Handy';

  @override
  String get settingsNotifyStreak => 'Wochenziel in Gefahr';

  @override
  String get settingsNotifyStreakHint =>
      'Erinnert am letzten Tag, an dem das Wochenziel noch zu schaffen ist';

  @override
  String get settingsNotifyBreak => 'Lange Pause';

  @override
  String get settingsNotifyBreakHint =>
      'Erinnert 7 und 14 Tage nach dem letzten Training';

  @override
  String get notifyChannelRestSilent => 'Pause vorbei (ohne Ton)';

  @override
  String get loadStep => 'Kleinster Gewichtsschritt';

  @override
  String get loadsTitle => 'Ungleichmäßige Stufen';

  @override
  String get loadsHint =>
      'Für Geräte, deren Gewichte nicht gleichmäßig steigen, z. B. 5, 7, 12,5 kg';

  @override
  String get loadsAsk =>
      'Welche Gewichte hat das Gerät? Steigern und Senken gehen dann immer zur nächsten Stufe.';

  @override
  String get loadsExample => '5  7  12,5  20';

  @override
  String get loadsError => 'Mindestens zwei Gewichte, mit Leerzeichen getrennt';

  @override
  String get loadsRemove => 'Entfernen';

  @override
  String get loadsNext => 'Geht zur nächsten Stufe des Geräts';

  @override
  String get loadSourceList => 'nächste Stufe des Geräts';

  @override
  String get loadStepHint =>
      'Um wie viel kannst du das Gesamtgewicht dieser Übung mindestens verändern? Bei 1,25 kg pro Seite sind das 2,5 kg.';

  @override
  String loadStepSuggested(String step) {
    return 'Vorschlag: $step';
  }

  @override
  String fixedStepUnavailable(String step) {
    return 'Ausgegraute Schritte sind bei $step pro Gewichtsstufe nicht verfügbar.';
  }

  @override
  String fixedStepChoose(String step) {
    return 'Wähle $step oder ein ganzzahliges Vielfaches.';
  }

  @override
  String progBridgeTarget(int reps, int base) {
    return 'Wiederholungsbrücke: Ziel $reps, ursprünglich $base Wdh.';
  }

  @override
  String get progReserveNeeded =>
      'Gewicht gehalten · Wiederholungsreserve fehlt';

  @override
  String progBridgeRange(Object top) {
    return 'Spanne verlängert: bis $top Wdh., dann mehr Gewicht';
  }

  @override
  String progBridgeSeconds(int seconds, int base) {
    return 'Zeitbrücke: Ziel $seconds s, ursprünglich $base s';
  }

  @override
  String get progStepTooLarge => 'Gewicht gehalten · nächste Stufe zu groß';

  @override
  String get autoRuleDone =>
      'Sind alle Sätze geschafft, prüft Auto mit deiner Reserve im letzten Satz, ob die nächste Gewichtsstufe zum Grundziel passt. Bei null Reserve steigt das Gewicht nur, wenn die geschafften Wiederholungen allein dafür reichen und du eine mehr als nötig hast. Ohne Angabe bleibt alles gleich.';

  @override
  String get autoRuleBridge =>
      'Ist die nächste Gewichtsstufe zu groß, kann Auto eine Wiederholung pro Satz ergänzen. Hast du genau eine in Reserve, musst du in jedem Satz mit mehr Gewicht oder höherem Ziel als im letzten schon eine zusätzliche Wiederholung geschafft haben. Das Ziel steigt um höchstens drei Wiederholungen. Bei mehr Gewicht gilt wieder das Grundziel.';

  @override
  String get autoRuleTimed =>
      'Bei erfülltem Zeitziel steigt das Gewicht um eine Stufe, wenn der Schritt höchstens 2,5 % beträgt.';

  @override
  String autoRuleMiss(Object n) {
    return 'Nach $n verfehlten Trainings in Folge sinkt das Gewicht um ungefähr 10 %, soweit der Gewichtsschritt das erlaubt.';
  }

  @override
  String get settingsRestWarning => 'Countdown';

  @override
  String get settingsRestWarningHint =>
      'Doppelton bei 30 und 15 s, dann 3, 2, 1; im Vorlauf von Haltesätzen bei 10 s';

  @override
  String get progSetLighter => 'Satzgewicht reduziert';

  @override
  String get progMoreAssistance => 'Unterstützung erhöht';

  @override
  String rirTimedLeft(Object n) {
    return '$n Reserve';
  }

  @override
  String get recapNextInline => 'Nächstes Mal:';

  @override
  String progDeloadNoChange(Object fails) {
    return '$fails Trainings in Folge Ziel nicht erreicht';
  }

  @override
  String get recapPulse => 'Puls';

  @override
  String recapPulseSummary(int avg, int max) {
    return 'Ø $avg · max $max bpm';
  }

  @override
  String get recapPulseRest => 'Pause';

  @override
  String recapPulseAbove(int minutes, int bpm) {
    return '$minutes min über $bpm bpm';
  }

  @override
  String get recapPulseUnsure =>
      'Grau: Plötzlicher Abfall, vermutlich ein Messfehler. Zählt nicht mit.';

  @override
  String recapPulseSensor(String sensors) {
    return 'Sensor: $sensors';
  }

  @override
  String restAbout(String n) {
    return 'rund $n Min';
  }

  @override
  String restSuggest(
    int set,
    String short,
    int shortMet,
    int shortN,
    String long,
    int longMet,
    int longN,
    String time,
  ) {
    return 'Vor Satz $set hast du nach $short $shortMet von $shortN Mal das Ziel geschafft, nach $long $longMet von $longN Mal. Ab jetzt $time.';
  }

  @override
  String restTrialPending(String time, int set) {
    return 'Nächstes Training: $time Pause vor Satz $set als Test';
  }

  @override
  String get restTrialCancel => 'Nicht testen';

  @override
  String restAdopted(int worked, String time, int set) {
    return '$worked Tests mit $time vor Satz $set geschafft. Ab jetzt gilt $time.';
  }

  @override
  String restNeedsVariety(int set) {
    return 'Für Satz $set fehlen noch Trainings mit unterschiedlich langen Pausen';
  }

  @override
  String get restBeforeSetRemove => 'Gelernte Pause entfernen';

  @override
  String get restSmart => 'Intelligent';

  @override
  String get restFixed => 'Fest';

  @override
  String get restSmartHelp => 'So funktionieren intelligente Pausen';

  @override
  String get restSmartHint =>
      'Lernt aus deinen Satz-Tipps und stellt die Pausen von selbst ein. Der Rückblick sagt, was sich geändert hat.';

  @override
  String get restRuleStartTitle => 'Startwerte';

  @override
  String get restRuleStart =>
      'Die Zeiten unten gelten, bis deine Trainings etwas anderes zeigen. Jede Pause vor einem Satz lernt für sich. Die Pause nach einem nicht geschafften Satz bleibt, wie eingestellt.';

  @override
  String get restRuleMeasureTitle => 'Gemessen an deinen Tipps';

  @override
  String get restRuleMeasure =>
      'Pause = Zeit zwischen zwei Satz-Tipps minus geschätzte Satzdauer. Kein Extra-Tipp nötig. Unterbrechungen, andere Übungen dazwischen und ausgelassene Sätze zählen nicht.';

  @override
  String get restRuleShorterTitle => 'Kürzer';

  @override
  String get restRuleShorter =>
      'Schaffst du die ganze Übung fünfmal sicher, wird eine Pause eine Stufe kürzer. Klappt es damit zweimal in drei Trainings nicht, gilt wieder dein Startwert. Nie unter 2:00 bei schweren Sätzen (bis 5 Wdh.), sonst 1:00.';

  @override
  String get restRuleLongerTitle => 'Länger';

  @override
  String get restRuleLonger =>
      'Scheitert ein Satz nach kurzen Pausen deutlich öfter als nach langen, so dass Zufall unwahrscheinlich ist, wird die Pause davor länger, höchstens 5:00.';

  @override
  String get restRuleTestTitle => 'Stellt sich selbst nach';

  @override
  String get restRuleTest =>
      'Jede Änderung gilt sofort, höchstens eine pro Training. Klappt ein Satz danach schlechter, korrigiert die App die Pause mit denselben Regeln wieder. Im Rückblick kannst du jede Änderung rückgängig machen.';

  @override
  String get restRuleStableTitle => 'Neues Gewicht zuerst';

  @override
  String get restRuleStable =>
      'Steigt das Gewicht oder steht ein Deload an, gelten erst die bewährten Zeiten.';

  @override
  String get restPulse => 'Herzfrequenz berücksichtigen';

  @override
  String get restPulseHint =>
      'Zeigt nach der Pause einen Hinweis, wenn dein Puls noch bei 110 bpm oder höher liegt.';

  @override
  String restSuggestShorter(
    int set,
    int n,
    String rest,
    String time,
    String current,
  ) {
    return 'Vor Satz $set hast du $n Mal schon nach $rest weitergemacht und die ganze Übung geschafft. Ab jetzt $time statt $current.';
  }

  @override
  String restSuggestBack(
    int set,
    String current,
    int misses,
    int n,
    String time,
  ) {
    return 'Mit $current vor Satz $set hast du die Übung in $misses von $n Trainings nicht ganz geschafft. Ab jetzt wieder $time.';
  }

  @override
  String restSuggestTryShorter(int n, int set, String time, String current) {
    return '$n Trainings in Folge alles geschafft, mit Reserve. Vor Satz $set ab jetzt $time statt $current.';
  }

  @override
  String restTrialOutcome(
    int set,
    String rest,
    String usual,
    int done,
    int total,
  ) {
    return 'Test vor Satz $set: $rest statt $usual · $done von $total Wdh.';
  }

  @override
  String get restTrialWorked =>
      'Gelungen: ganze Übung geschafft, so viele Wdh. wie sonst.';

  @override
  String restTrialWorkedAfter(String context) {
    return 'Gelungen: ganze Übung geschafft, so viele Wdh. wie sonst $context.';
  }

  @override
  String get restTrialFailed => 'Nicht gelungen.';

  @override
  String restTrialNoComparison(String context) {
    return 'Alles geschafft, aber noch kein Vergleich $context. Zählt nicht für die Übernahme.';
  }

  @override
  String get restTrialUnclear =>
      'Alles geschafft, aber die Vorbelastung ist unklar. Zählt nicht für die Übernahme.';

  @override
  String restAfterSets(int sets, String name) {
    return 'nach $sets Sätzen $name';
  }

  @override
  String get restNoPreload => 'ohne Vorbelastung';

  @override
  String restStageAfter(String name) {
    return 'In Trainings nach $name:';
  }

  @override
  String get restStageFresh => 'In Trainings ohne Vorbelastung:';

  @override
  String get restNow => 'Aktuell vor jedem Satz';

  @override
  String get restNowHint =>
      '✦ gelernt aus Tests. Tippen setzt auf den Startwert zurück.';

  @override
  String get restStartValue => 'Startwert';

  @override
  String get restStartHint =>
      'Gilt vor jedem Satz, bis Tests eine bessere Pause bestätigen.';

  @override
  String get restNowNone =>
      'Noch nichts gelernt: vor jedem Satz gilt der Startwert.';

  @override
  String get restTileStart => 'Start';

  @override
  String get restPulseInfoTitle => 'Herzfrequenz in der Pause';

  @override
  String get restPulseInfo =>
      'Nur mit verbundenem Pulssensor.\n\nDer Countdown und die Töne oder Vibrationen folgen immer der eingestellten Pause. Liegt dein Puls danach noch bei mindestens 110 bpm, zeigt FerroLog „Puls noch hoch“. Der Hinweis verschwindet, sobald der Puls darunter fällt, das Signal fehlt oder die doppelte Pausenzeit erreicht ist. Du kannst jederzeit mit dem nächsten Satz beginnen.\n\nSmart wertet weiterhin die tatsächlich genommene Pause aus.';

  @override
  String restResetBody(int set, String learned, String start) {
    return 'Vor Satz $set gilt dann wieder der Startwert $start statt $learned.';
  }

  @override
  String get measurePulse => 'Max. Puls';

  @override
  String get measurePulseHint =>
      'Höchster Puls während der Sätze dieser Übung. Wege und Pausen dazwischen zählen nicht.';

  @override
  String get pulseNone => 'Kein Pulswert';

  @override
  String get pulseNoneInPeriod =>
      'Für diese Übung liegen im gewählten Zeitraum keine Pulswerte vor.';

  @override
  String pulseBpm(int bpm) {
    return '$bpm bpm';
  }

  @override
  String pulseBpmSpoken(int bpm) {
    return '$bpm Schläge pro Minute';
  }

  @override
  String pulseCoverage(int covered, int sets) {
    return 'Puls für $covered von $sets Sätzen';
  }

  @override
  String pulseWorkKg(String sets, String weight) {
    return '$sets mit $weight';
  }

  @override
  String get pulseToday => 'Heute';

  @override
  String pulseOn(String date) {
    return 'Am $date';
  }

  @override
  String pulseSame(String when, String work) {
    return '$when: wieder $work.';
  }

  @override
  String pulseSameDone(String when, String work) {
    return '$when: wieder $work geschafft.';
  }

  @override
  String pulseHeavier(String when, String work, int refs, String from) {
    return '$when: $work, zuvor $refs-mal mit $from.';
  }

  @override
  String pulseLower(int bpm, int refs, int median) {
    return 'Dein Spitzenpuls lag bei $bpm bpm, in $refs vergleichbaren Trainings typischerweise bei $median bpm.';
  }

  @override
  String pulseHigher(int bpm, int refs) {
    return 'Dein Spitzenpuls lag mit $bpm bpm über deinen letzten $refs vergleichbaren Trainings.';
  }

  @override
  String pulseSimilar(int bpm) {
    return 'Dein Spitzenpuls blieb mit $bpm bpm im üblichen Bereich.';
  }

  @override
  String cmpPulseMax(int bpm) {
    return 'max $bpm';
  }

  @override
  String get cmpPulseUsual => 'wie üblich';

  @override
  String cmpPulseAbove(int bpm) {
    return '$bpm über üblich';
  }

  @override
  String cmpPulseBelow(int bpm) {
    return '$bpm unter üblich';
  }

  @override
  String get cmpPulseHeavier => 'mehr Last, Puls wie üblich';

  @override
  String recapTrend(String trend, String pct) {
    return '$trend $pct in 4 Wo.';
  }

  @override
  String recapSetPulse(int bpm) {
    return 'Spitzenpuls $bpm';
  }

  @override
  String decisionTarget(String sets, String weight) {
    return '$sets mit $weight';
  }

  @override
  String decisionBefore(String target) {
    return 'Vorher: $target';
  }

  @override
  String decisionStep(String step, String source) {
    return 'Schritt: $step · $source';
  }

  @override
  String get loadSourceSet => 'in der Übung festgelegt';

  @override
  String get loadSourcePlates => 'aus den Scheiben';

  @override
  String get loadSourceLearned => 'aus den bisherigen Gewichten';

  @override
  String get loadSourceGuess => 'Standard';

  @override
  String pulseFalling(int bpm) {
    return 'fällt · −$bpm in 30 s';
  }

  @override
  String pulseRising(int bpm) {
    return 'steigt · +$bpm in 30 s';
  }

  @override
  String pulseSteadyFor(String time) {
    return 'stabil seit $time';
  }

  @override
  String get pulseSteady => 'stabil';

  @override
  String pulseLost(int seconds) {
    return 'vor $seconds s · kein Signal';
  }

  @override
  String get pulseChartSet => 'Satz';

  @override
  String get pulseChartSetEnd => 'Satzende';

  @override
  String get pulseChartRestEnd => 'Pausenende';

  @override
  String pulsePlateau(String time) {
    return 'Plateau · $time';
  }

  @override
  String get setPulseTitle => 'Pulsreaktion pro Satz';

  @override
  String setPulseCoverage(int covered, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Sätzen',
      one: 'Satz',
    );
    return '$covered von $total $_temp0 auswertbar';
  }

  @override
  String get setPulseChartKey =>
      'Gestrichelt: geschätzter Beginn · Nummer: geloggtes Satzende';

  @override
  String setPulseChartDescription(String markers) {
    return 'Pulskurve des Übungsblocks. $markers';
  }

  @override
  String setPulseChartMarker(int set, String start, String end) {
    return 'Satz $set: Beginn ca. $start, Ende bei $end.';
  }

  @override
  String get setPulseNoTimestamps => 'Keine Satzzeitstempel vorhanden.';

  @override
  String get setPulseNoCurve => 'Kein Puls aufgezeichnet.';

  @override
  String get setPulseValuesKey => 'Ausgangspuls → geglättete Spitze (Änderung)';

  @override
  String setPulseSet(int set) {
    return 'Satz $set';
  }

  @override
  String setPulseValues(String start, String peak) {
    return '$start → $peak bpm';
  }

  @override
  String setPulseRecovery(int from, int to, String pause) {
    return 'Erholung: $from → $to bpm bei ca. $pause min Pause';
  }

  @override
  String bestSetLabel(int set, Object weight, int reps) {
    return 'Bester Satz $set: $weight × $reps';
  }

  @override
  String get progOverride => 'Nur heute geändert, Plan bleibt';

  @override
  String get progPlanEdited => 'Plan im Training geändert';

  @override
  String get progMoreReps => 'Ziel erreicht, Ziel pro Satz erhöht';

  @override
  String get progAddWeight => 'oben angekommen: Zusatzgewicht probieren';

  @override
  String get nextHoldAddWeight => 'oben angekommen, probiere Zusatzgewicht';

  @override
  String get autoRepsTitle => 'Wiederholungen automatisch steigern';

  @override
  String get autoSecondsTitle => 'Zeit automatisch steigern';

  @override
  String get autoRepsOff => 'Aus: Das Ziel bleibt, wie du es einstellst.';

  @override
  String get shareWeight => 'Gewicht mit anderen Workouts teilen';

  @override
  String shareWeightOn(String names) {
    return 'Gewicht und Fehlversuche gelten gemeinsam mit: $names';
  }

  @override
  String shareWeightOff(String names) {
    return 'Eigenes Gewicht. Auch in: $names';
  }

  @override
  String shareWeightAlone(String names) {
    return 'Noch mit keinem anderen geteilt. Schalte es auch dort ein: $names';
  }

  @override
  String shareOfferTitle(String name) {
    return '$name: Gewicht gemeinsam steigern?';
  }

  @override
  String shareOfferText(String names, String weight) {
    return 'Gleich geplant in $names. Geteilt steigt das Gewicht mit jedem Training, egal in welchem Workout. Es geht mit $weight weiter, dem Stand vom letzten Training.';
  }

  @override
  String get shareOfferYes => 'Teilen';

  @override
  String get shareOfferNo => 'Getrennt lassen';

  @override
  String get autoRepsRange =>
      'Die Spanne bleibt. Schaffst du überall das obere Ende, schlägt Auto Zusatzgewicht vor.';

  @override
  String autoRepsOn(int top) {
    return 'Alles geschafft und noch etwas in Reserve: eine Wiederholung mehr pro Satz, bis $top. Danach schlägt Auto Zusatzgewicht vor.';
  }

  @override
  String autoSecondsOn(int add, int top) {
    return 'Alles geschafft: $add s mehr pro Satz, bis $top s. Danach schlägt Auto Zusatzgewicht vor.';
  }

  @override
  String get weightTodayOnly => 'Nur heute';

  @override
  String get weightUpdatePlan => 'Plan dieses Workouts ändern';

  @override
  String weightPlanSummary(Object workout, Object before, Object after) {
    return 'Plan „$workout“: $before → $after. Gilt ab dem Beenden, ohne Steigerung diesmal.';
  }

  @override
  String get weightPlanUnavailable =>
      'Nur heute: getauschte, zusätzliche oder anders aufgebaute Übungen ändern den Plan nicht.';

  @override
  String trainingsOnDays(String trainings, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tagen',
      one: '1 Tag',
    );
    return '$trainings an $_temp0';
  }

  @override
  String get combineInHistory => 'Im Verlauf zusammenfassen';

  @override
  String combineTitle(String workout) {
    return '„$workout“ zusammenfassen?';
  }

  @override
  String get combineNote =>
      'Nur eine Ansicht auf diesem Gerät: Die Trainings bleiben einzeln gespeichert, mit Puls, Plan und Fortschritt. Nicht im Export; nach einer Wiederherstellung ist die Zusammenfassung weg. Trennen geht jederzeit.';

  @override
  String get combineConfirm => 'Zusammenfassen';

  @override
  String combinedHeader(int n) {
    return '$n Teile zusammengefasst';
  }

  @override
  String get combinedOverlap => 'Zeiten überlappen, ohne Summe';

  @override
  String get ungroup => 'Trennen';

  @override
  String get restoreFile => 'Aus Datei wiederherstellen';

  @override
  String get restoreFileHint =>
      'Eine FerroLog-Sicherung (Export) ersetzt die Daten auf diesem Gerät';

  @override
  String get restoreFileBusy =>
      'Nicht während eines laufenden Trainings. Erst beenden oder verwerfen.';

  @override
  String get restoreTitle => 'Sicherung wiederherstellen?';

  @override
  String restoreInFile(String trainings, String workouts) {
    return 'In der Datei: $trainings, $workouts';
  }

  @override
  String restoreRange(String first, String last) {
    return 'Zeitraum: $first – $last';
  }

  @override
  String get restoreNote =>
      'Ersetzt Pläne, Trainings und Muskeln auf diesem Gerät. Eine Sicherung enthält keinen Rückgängig-Stand der Pläne: Wiederhergestellte Trainings können den Plan beim Löschen nicht zurückdrehen. Im Verlauf Zusammengefasstes wird getrennt.';

  @override
  String get restoreSyncNote =>
      'GitHub bleibt unverändert, bis du hier wählst, welche Seite gilt.';

  @override
  String get restoreBackupFirst => 'Erst Sicherung teilen';

  @override
  String get restoreReplace => 'Ersetzen';

  @override
  String get restoreDone => 'Sicherung wiederhergestellt';

  @override
  String restoreSaveFailed(Object error) {
    return 'Speichern fehlgeschlagen, die bisherigen Daten sind unverändert: $error';
  }

  @override
  String workoutsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Workouts',
      one: '1 Workout',
    );
    return '$_temp0';
  }

  @override
  String lastTime(Object summary) {
    return 'Letztes Mal · $summary';
  }

  @override
  String lastSet(int n, Object result) {
    return 'Satz $n: $result';
  }

  @override
  String get lastSetSkipped => 'ausgelassen';

  @override
  String withAssistance(Object weight) {
    return '$weight Unterstützung';
  }

  @override
  String lastTimeSemantics(Object summary) {
    return 'Letztes Mal, kein Ziel: $summary';
  }

  @override
  String undoSetLogged(int n) {
    return 'Satz $n eingetragen';
  }

  @override
  String undoSetChanged(int n) {
    return 'Satz $n geändert';
  }

  @override
  String undoBackTo(int reps) {
    return 'Zurück auf $reps';
  }

  @override
  String undoSetCleared(int n) {
    return 'Satz $n zurückgesetzt';
  }

  @override
  String get rirRecoverQuestion =>
      'Wie viele Wiederholungen hättest du noch geschafft?';

  @override
  String get rirRecoverWhy =>
      'Ohne Antwort hat die Automatik das Gewicht gehalten.';

  @override
  String get rirLeaveOpen => 'Offen lassen';

  @override
  String rirRecoverPreview(Object after, Object before) {
    return 'Nächstes Mal: $after (bisher $before)';
  }

  @override
  String rirRecoverSame(Object target) {
    return 'Nächstes Mal bleibt es bei $target.';
  }

  @override
  String get rirRecoverHistoryOnly =>
      'Nur der Verlauf ändert sich, der Plan bleibt: Er wurde seitdem geändert, oder dies ist nicht das letzte Training dieses Workouts.';

  @override
  String get rirRecoverApply => 'Übernehmen';

  @override
  String get rirRecoverStale =>
      'Das Training wurde inzwischen geändert. Bitte noch einmal wählen.';

  @override
  String get cue => 'Hinweis';

  @override
  String get cueHint =>
      'Kurz, nur für dieses Workout, z. B. Aufbau oder Technik';

  @override
  String get cueEdit => 'Hinweis bearbeiten';

  @override
  String get cueAdd => 'Hinweis hinzufügen';

  @override
  String cueFor(Object workout) {
    return 'Gilt nur im Plan „$workout“, ab sofort.';
  }

  @override
  String get cueNoPlan =>
      'Nur für Übungen aus dem Plan: getauschte oder hinzugefügte haben keinen Hinweis.';

  @override
  String get upNext => 'ALS NÄCHSTES';

  @override
  String semSetOpen(int n, int total, Object target) {
    return 'Satz $n von $total, Ziel $target, offen';
  }

  @override
  String semSetDone(int n, int total, Object done, Object target) {
    return 'Satz $n von $total, $done von $target, erledigt';
  }

  @override
  String semSetHeld(int n, int total, Object seconds) {
    return 'Satz $n von $total, läuft: $seconds s';
  }

  @override
  String semWeight(int n, Object weight) {
    return 'Gewicht Satz $n: $weight';
  }

  @override
  String get semExpand => 'Aufklappen';

  @override
  String get semCollapse => 'Zuklappen';

  @override
  String nextLine(String target) {
    return 'Nächstes Mal · $target';
  }

  @override
  String nextHold(String reason) {
    return 'Halten · $reason';
  }

  @override
  String nextIf(String line, String condition) {
    return '$line, wenn $condition';
  }

  @override
  String nextIfAll(int reps) {
    return 'alle Sätze $reps schaffen';
  }

  @override
  String get nextIfTargets => 'alle Sätze ihr Ziel schaffen';

  @override
  String nextWithReserve(String goal, String reserve) {
    return '$goal, mit $reserve';
  }

  @override
  String nextReserveOpen(String target, String reserve) {
    return 'Reserve offen · $target bei $reserve, sonst halten';
  }

  @override
  String nextTodayOnly(String target) {
    return 'Nur heute · der Plan bleibt bei $target';
  }

  @override
  String get nextNotInPlan => 'Nicht im Plan · der Plan bleibt unverändert';

  @override
  String get nextNotInPlanDetail =>
      'Getauscht oder hinzugefügt: diese Übung verändert keinen Plan. Nächstes Mal steht wieder der Plan an.';

  @override
  String nextHoldStep(String step) {
    return 'die kleinste mögliche Steigerung ist $step';
  }

  @override
  String get nextHoldAssistance => 'weniger Unterstützung geht nicht';

  @override
  String get nextHoldNoReserve => 'beim letzten Satz keine Wdh. übrig';

  @override
  String get nextHoldOff => 'Steigerung ist ausgeschaltet';

  @override
  String nextHoldRange(int top) {
    return 'erst mehr Wdh., bis $top';
  }

  @override
  String nextHoldMissCount(int fails, int of) {
    return 'Ziel verfehlt, $fails von $of bis zur Entlastung';
  }

  @override
  String get nextHoldMiss => 'Ziel verfehlt';

  @override
  String get nextHoldBadDay => 'schlechter Tag, zählt nicht als verfehlt';

  @override
  String get nextHoldPain => 'Schmerzen notiert, das Gewicht bleibt';

  @override
  String get nextHoldLighter => 'ein Satz war leichter als geplant';

  @override
  String get nextHoldFewer => 'nicht alle Sätze gemacht';

  @override
  String get nextHoldReserve => 'bis die Reserve beantwortet ist';

  @override
  String get nextHoldToday => 'Gewicht nur für heute geändert';

  @override
  String get nextHoldLimit => 'kein nächster Schritt';

  @override
  String get nextSheetTitle => 'Nächstes Mal';

  @override
  String nextDetailCurrent(String target) {
    return 'Ziel jetzt: $target';
  }

  @override
  String get nextDetailAssumed =>
      'Angenommen: alle offenen Sätze schaffen ihr Ziel.';

  @override
  String nextDetailAssumedTop(int top) {
    return 'Angenommen: alle offenen Sätze schaffen $top.';
  }

  @override
  String nextDetailInputs(String inputs) {
    return 'Grundlage: $inputs';
  }

  @override
  String nextDetailReserveAssumed(String reserve) {
    return 'angenommen $reserve';
  }

  @override
  String nextDetailReason(String reason) {
    return 'Warum: $reason';
  }

  @override
  String nextDetailIf(String reps, String result) {
    return 'Alle Sätze mit $reps: $result';
  }

  @override
  String get nextDetailTodayOnly =>
      'Das Gewicht ist nur für heute geändert; der Plan bleibt unverändert.';

  @override
  String get nextDetailNoPromise =>
      'So würde sich der Plan bewegen – keine Vorhersage deiner Leistung.';

  @override
  String nextEstimateAbove(int reps, String estimate, String next) {
    return 'Geschätzte Last für $reps Wdh.: $estimate · $next liegt darüber';
  }

  @override
  String nextEstimateFits(int reps, String estimate, String next) {
    return 'Geschätzte Last für $reps Wdh.: $estimate · $next passt';
  }

  @override
  String get nextExploreRir => 'Reserve durchspielen (wird nicht gespeichert)';

  @override
  String nextStepRepeated(String step, String dates) {
    return 'Zweimal in Folge vom Schritt $step gehalten ($dates), nicht von der Kraft.';
  }

  @override
  String nextStepConflict(String step, String plates) {
    return 'Der eingestellte Schritt $step passt nicht zu deinen Scheiben (nächste Stufe +$plates).';
  }

  @override
  String get reviewEquipment => 'Ausrüstung prüfen';

  @override
  String reviewTitle(String name) {
    return 'Ausrüstung · $name';
  }

  @override
  String reviewAlternative(String step) {
    return 'Aus deinen Scheiben: $step';
  }

  @override
  String reviewPreview(String result) {
    return 'Nächstes Mal damit: $result';
  }

  @override
  String get reviewNoAlternative =>
      'Deine gespeicherte Ausrüstung erlaubt keinen kleineren Schritt. Wenn das so ist, lass den Plan so – die Wiederholungen steigen weiter.';

  @override
  String reviewUse(String step) {
    return 'Schritt $step nutzen';
  }

  @override
  String reviewConfirm(String name, String step) {
    return 'Den manuell gesetzten Schritt für $name in allen Workouts entfernen? Das aktuelle Workout und die laufende Einheit nutzen dann $step. Andere Workouts nutzen ihren eigenen Scheiben-Schritt oder die automatische Vorgabe.';
  }

  @override
  String get reviewKeep => 'Plan so lassen';

  @override
  String reviewApplied(String step) {
    return 'Schritt $step aus den Scheiben';
  }

  @override
  String plateauCauseStep(int n, String step) {
    return '$n von 3 Mal gehalten, weil der nächste Schritt ($step) größer war, als das Ergebnis trägt – kein Kraftverlust.';
  }

  @override
  String plateauCauseStepUnknown(int n) {
    return '$n von 3 Mal gehalten, weil der nächste Schritt größer war, als das Ergebnis trägt. Kein Kraftverlust.';
  }

  @override
  String plateauCauseReserve(int n) {
    return 'Reserve in $n der letzten 3 Trainings nicht beantwortet; der Automatik-Modus hält ohne sie.';
  }

  @override
  String plateauCauseMissed(int n) {
    return 'Ziel in $n der letzten 3 Trainings verfehlt.';
  }

  @override
  String get plateauCauseOff =>
      'Die Steigerung ist für diese Übung ausgeschaltet.';

  @override
  String get plateauCauseUnclear =>
      'Die aufgezeichneten Trainings zeigen keinen klaren Grund.';

  @override
  String get plateauAdviceStep =>
      'Prüfe Schritt und Scheiben in der Übung. Gibt dein Studio nichts Kleineres her, lass den Plan so.';

  @override
  String get plateauAdviceReserve =>
      'Beantworte nach dem letzten Satz, wie viele Wdh. noch gingen – der Automatik-Modus braucht das zum Steigern.';

  @override
  String get plateauAdviceOff =>
      'Absichtlich? Dann blende das aus. Sonst schalte die Steigerung in der Übung ein.';

  @override
  String plateauTitleOff(String name, String weight) {
    return '$name bleibt bei $weight';
  }

  @override
  String nextEvenIf(String line, String condition) {
    return '$line, auch wenn $condition';
  }

  @override
  String nextIncrementNoFit(String increment, String step) {
    return 'Steigerung $increment passt nicht zum Schritt $step.';
  }

  @override
  String get rirLeftOne => '1 Wdh. Reserve';

  @override
  String nextShortAt(String line, String sets) {
    return '$line bei $sets';
  }

  @override
  String nextReserveOpenShort(String target, String reserve) {
    return 'Reserve offen · $target bei $reserve';
  }
}
