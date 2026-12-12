# 0.11 Zuverlässigkeit

Stand der Umsetzung von [FerroLog-0.11-Reliability](todo-ideas/FerroLog-0.11-Reliability.md). Wird bei jedem Schritt fortgeschrieben. Branch `release/0.11`, am Ende ein Merge.

## Phasen

| Paket | Inhalt | Stand |
|---|---|---|
| 11A | PR-Checks [.github/workflows/checks.yml](../.github/workflows/checks.yml) | fertig |
| 11B | Rekorde, Volumen, e1RM aus tatsächlich gehobenen Sätzen | fertig |
| 11C | Loggen getrennt vom Planen | fertig |
| 11D | Trainings vs. Trainingstage, „Im Verlauf zusammenfassen“ | fertig |
| 11E | KI-Prompt-Schlüssel, lokale Wiederherstellung, Sync-Schutz | offen |

## Festlegungen

| # | Frage | Entscheidung |
|---|---|---|
| B1 | Was zählt als gehoben? | Satz mit Wdh. > 0 und endlichem Gewicht (`ExerciseLog.liftedSets`). Übersprungene Sätze zählen weder für Rekord, Volumen noch e1RM. |
| B2 | e1RM | Epley je Satz, bester Satz einer vollständigen Übung („Best-Satz-Schätzung“); Liste zeigt Satz, Gewicht, Wdh. Keine Schätzung bei Assistenz, Haltezeit, Cardio, 0 kg. Vor 0.11: schwerstes Plangewicht × Mittel der Wdh. |
| B3 | Rekord | Schwerster gehobener Satz (`topLoad`), auch aus teilweise erledigter Übung; Gleichstand ist kein Rekord. |
| C1 | Gewichts-Sheet | Erst Bereich (Dieser Satz / Offene / Alle), dann „Nur heute“ (Standard) oder „Plan dieses Workouts ändern“ mit Vorher/Nachher. |
| C2 | Nur heute | `weightOverride` am Log, übersteht Neustart; beim Beenden hält der Plan (Fehlversuche, Brücken unverändert), Grund „Gewicht nur heute geändert“ (`Progression.override`). |
| C3 | Plan ändern | Nur dieses Workout. Vorgemerkt in `planWeights`, erst beim Beenden geschrieben, dann ohne Steigerung (`Progression.planEdited`). Verwerfen verwirft es; Löschen stellt über `planBefore` zurück. |
| C4 | Wann kein Plan-Knopf | Getauschte oder hinzugefügte Übung, andere Satzzahl als im Plan, Cardio, Bearbeiten vergangener Trainings. |
| C5 | Übungs-Editor im Training | Geänderte Gewichte gehen wie C3 in `planWeights` (falls der Plan passt), sonst wie C2. Einstellungen (Schritte, Pausen) weiter direkt. |
| D1 | Zählen | Verlauf zeigt „N Trainings an M Tagen“; Tagesansicht nennt die Zahl der Einträge. Wochenziel bleibt in Trainings, jetzt mit Einheit („3 Trainings pro Woche“). |
| D2 | Zusammenfassen | Nur Ansicht: Liste von Session-IDs unter `history.groups` in den Prefs ([lib/history_groups.dart](../lib/history_groups.dart)), nie im Export, nach Wiederherstellung weg. Trainings bleiben unverändert (IDs, Puls, Entscheidungen, Snapshots). |
| D3 | Wann angeboten | ≥2 Einträge desselben Workouts am selben Tag, noch nicht gruppiert. Vorschau: Zeiten, Übungen, Summen je Übung, Gesamtdauer; Bestätigen; „Trennen“ jederzeit. |
| D4 | Dauer | Summe nur ohne Überlappung und mit Ende je Teil, sonst „Zeiten überlappen, ohne Summe“. |
| D5 | Auflösen | Gelöschte oder auf einen anderen Tag verschobene Teile fallen raus; unter 2 Teilen ist die Gruppe weg (beim Anzeigen bereinigt). |

## Tests

- 11.1, 11.2, kg/lb: [test/model_test.dart](../test/model_test.dart) Gruppe „0.11 sets actually lifted“
- 11.4 (Tage/Zusammenfassen): [test/history_test.dart](../test/history_test.dart)
- 11.3: [test/model_test.dart](../test/model_test.dart) Gruppe „0.11 logging apart from planning“, [test/session_test.dart](../test/session_test.dart) Gewichts-Sheet

## Release-Notiz

Die 1RM-Grafik heißt jetzt „Best-Satz-Schätzung“: Sie rechnet aus dem stärksten tatsächlich gehobenen Satz, nicht mehr aus dem Plangewicht. Alte Werte können dadurch leicht anders aussehen.
