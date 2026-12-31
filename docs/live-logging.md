# 0.12 Live-Logging

> **Entfernt:** Paket 12C (fehlende Reserve im Rückblick nachtragen, `previewReplan`, `replanExercise`). Der Auto-Modus wartet nicht mehr auf die Reserve, siehe [auto-modus-volumen.md](auto-modus-volumen.md).

Stand der Umsetzung von [FerroLog-0.12-Live-Logging](todo-ideas/FerroLog-0.12-Live-Logging.md). Branch `release/0.12` (von `release/0.11`, baut auf dessen Override-Semantik und `liftedSets` auf), am Ende ein Merge.

## Phasen

| Paket | Inhalt | Stand |
|---|---|---|
| 12A | „Letztes Mal“ unter dem Übungsnamen, Tippen zeigt die Sätze | fertig |
| 12B | Rückgängig für den letzten Satz-Tipp | fertig |
| 12C | Fehlende Reserve im Rückblick nachtragen | fertig |
| 12D | Hinweis (`cue`) pro Übung und Workout | fertig |
| 12E | Erledigte Karten falten, „Als Nächstes“, Screenreader | fertig |

## Festlegungen

| # | Frage | Entscheidung |
|---|---|---|
| A1 | Welches Training? | Das letzte frühere mit mindestens einem Satz derselben Übung und Art (Kraft/Zeit/Cardio), das laufende per ID ausgeschlossen (`Store.exerciseHistories(excludeSession:)`, [lib/live_logging.dart](../lib/live_logging.dart) `lastResults`). Getauschte Übung: ihre eigene Historie; umbenannte: die Historie zieht mit. |
| A2 | Anzeige | Eine kursive Zeile mit Verlaufs-Symbol, klar getrennt von den Ziel-Kacheln: Last, Ergebnisse je Satz mit „–“ für ausgelassen, Reserve. Unterschiedliche Lasten als Spanne („75–80 kg“). Tippen: Datum und jeder Satz an seiner Position. Sekunden bei Haltezeit, „Unterstützung“ bei negativer Last. Ohne früheres Ergebnis keine Zeile. |
| A3 | Neuberechnung | Zwischengespeichert bis `Store.revision` (zählt Speicherungen von Plan und Verlauf) sich ändert; nie pro Tick, Pulswert oder Satz-Tipp. |
| B1 | Was rückgängig geht | Jeder Tipp auf einen Kraftsatz (eintragen, eine Wdh. weniger, leeren). Zeit- und Cardio-Sätze nicht (sie haben eigene Abbrechen-Wege). |
| B1a | Schritte (26.12.2026) | Tippen auf weniger Wdh. zählt zusammen als ein Schritt: 5 → 4 → 3 (oder bis leer) geht mit „Zurück auf 5“ auf 5, nicht auf 4. Danach bleibt die Leiste und nimmt mit „Rückgängig“ auch das Eintragen zurück. Ein anderer Satz beginnt neu. Vorher ging nur der letzte Tipp zurück, das half nach mehreren Tipps nicht. |
| B2 | Schnappschuss | `LogUndo`: Session-ID, Log (Identität), Satzindex, Wdh., `doneAt`, Reserve, Pausenlänge, Start, Pause, `pulseRest`; dazu die offene Reserve-Frage der Seite. |
| B3 | Wiederherstellen | Alte Uhr: `restStartedAt` wie vorher, also läuft die Pause weiter, wo sie war (12:00:00 + 90 s, Undo um 12:00:23 → 67 s). `beepLeft` auf jetzt, keine Signale doppelt. Pulsproben bleiben, andere Übungen unberührt. Gespeichert über `saveActive`, die Android-Benachrichtigung bekommt das alte Pausenende. |
| B4 | Fenster | 8 s, mit Screenreader/Schaltersteuerung (`accessibleNavigation`) 30 s. Leiste unten in der Seite (kein SnackBar: der überlebt die Seite und stört andere Meldungen). |
| B5 | Verfällt bei | jeder anderen Änderung (Gewicht, Reserve, Pause, Übung bearbeiten/tauschen/verschieben, Hinweis, Cardio, Zeitsatz), Verlassen der Seite, Beenden, Neustart (lebt nur auf der Seite). |
| C1 | Wann gefragt | Übung mit Ergebnis `reserveNeeded` (Entscheidung oder älteres `progression`), Reserve fehlt, `rirEligible` (gemeinsame Regel für Training, Bearbeiten, Rückblick: kein Cardio, keine Haltezeit, keine Unterstützung, alle Sätze erledigt). Nie geraten, kein Pflichtdialog. „Offen lassen“ blendet nur aus. |
| C2 | Vorschau | Auswahl 0–4+ wird nur vorgemerkt; Vorschau „Nächstes Mal: … (bisher …)“ aus einer Kopie (`Store.previewReplan`), erst „Übernehmen“ speichert. |
| C3 | Plan neu | Nur wenn neuestes Training des Workouts mit `planBefore` und der Plan dieser Übung noch genau ihrem `decision.after` entspricht (`planAsLeftBy(only:)`). Dann `Store.replanExercise`: in einer Kopie zurück und neu, übernommen wird **nur diese Übung** (Planeintrag, Entscheidung). Andere Übungen behalten Plan und aufgezeichnete Entscheidung, auch wenn eine Neuberechnung heute anders ausfiele; Overrides aus 0.11 bleiben. |
| C4 | Sonst | Nur Verlauf (`replaceSession(replan: false)`), mit Hinweis warum. |
| C5 | Doppelt/veraltet | `busy`-Sperre; vor dem Speichern Abgleich mit dem gespeicherten Training (JSON wie bei der Auswahl, Reserve noch leer), sonst „geändert, bitte neu wählen“. |
| D1 | Speicherort | `Exercise.cue` im Plan, je Workout; max. 240 Zeichen, getrimmt, leer = null. Nicht in `takeSettings`, also nie in andere Workouts kopiert. |
| D2 | Bearbeiten | Übungs-Editor (Workout) und im Training über das ⋮-Menü „Hinweis bearbeiten“ (gilt sofort und nur für diesen Plan). Getauschte/hinzugefügte Übungen: keiner. |
| D3 | KI-Import | Fehlt `cue`: bleibt der Hinweis dieser Übung in **diesem** Workout. `""` oder `null`: gelöscht. Anderer Typ: Fehler. Vorschau zeigt „Hinweis: alt → neu“. |
| D4 | Export | `workouts[].exercises[].cue`, in `format` und `capabilities` beschrieben; Einstellungen → Export nennt die Hinweise. Sicherung/Wiederherstellung über das normale JSON. |
| E1 | Hervorhebung | „JETZT“: offene Reserve-Frage, sonst zuletzt berührte Übung mit offenen Sätzen, sonst erste offene. „ALS NÄCHSTES“: nächste offene danach. |
| E2 | Falten | Erledigte Karte faltet, sobald die Reserve beantwortet ist oder eine andere Übung berührt wurde (das verwirft die Frage). Gefaltet: Name, Ergebnis, Haken, Auf-/Zuklappen-Knopf, ⋮-Menü. Von Hand Geöffnetes bleibt offen. |
| E3 | Zugänglichkeit | Satz-Kacheln mit Semantik („Satz 2 von 3, 5 von 5, erledigt“, „Gewicht Satz 2: 80 kg“); „Letztes Mal“ als Knopf; Undo-Leiste als Live-Region. Keine Long-Press-Aktionen. Gewichts-Sheet max. Bildschirmhöhe − 150, die Live-Leiste bleibt sichtbar. |
| E4 | Großer Text | Pulsleiste: Zeit skaliert herunter, Detail kürzt (vorher Überlauf bei Zeitsatz auf 320 px). Abzeichen und Undo-Leiste mit begrenzter Skalierung. |

## Tests

| ID | Test |
|---|---|
| 12.1 | [test/session_test.dart](../test/session_test.dart) „12.1“ (Lücke, 75 × 4 an Position 3, Ziele unverändert, Haltezeit, Unterstützung) und „the previous result shows on the card…“ (einmal gebaut, nicht pro Tick) |
| 12.2 | [test/session_test.dart](../test/session_test.dart) „12.2“ (Modell mit fester Uhr: 67 s) und „12.2 on the page“ (kein zweites 30-s-Signal, Puls, andere Übung) |
| 12.3 | [test/session_test.dart](../test/session_test.dart) „12.3“ (Zeit bleibt, eine Rücknahme, andere Änderung beendet das Angebot) |
| 12.4 | [test/recap_progression_test.dart](../test/recap_progression_test.dart) „12.4“ (Abbrechen = 80, zwei schnelle Taps = 82,5 genau einmal) und „only that exercise is redone“ |
| 12.5 | [test/recap_progression_test.dart](../test/recap_progression_test.dart) „12.5“, „a plan changed by hand since“; [test/edit_session_model_test.dart](../test/edit_session_model_test.dart) „0.12“ |
| 12.6 | [test/plan_import_test.dart](../test/plan_import_test.dart) Gruppe „0.12 cues“; [test/session_scroll_test.dart](../test/session_scroll_test.dart) „a cue on the card…“ |
| 12.7 | [test/session_scroll_test.dart](../test/session_scroll_test.dart) „12.7“ (2× Text, 320 px, Deutsch, simulierter Puls, Farmer’s Walk, Unterstützung; kein Überlauf, keine Reserve-Frage, Scrollen lässt die Pause laufen) |

Manuell im Demo (8091, 412 px): Karte mit Hinweis, „Letztes Mal“ auf/zu, Undo-Leiste und Rücknahme, Falten nach Reserve, Rückblick 11. Dez.: Kreuzheben rumänisch 2 Wdh. → 72,5 kg, Bankdrücken bleibt „gehalten“.

Nicht geprüft: Gerät (Android-Benachrichtigung nach Undo, echte Screenreader, Haptik).

## Rückweg

Recap-Nachtrag fehlerhaft: den `_RirRecovery`-Block in [lib/recap.dart](../lib/recap.dart) ausblenden, das Bearbeiten-Formular bleibt. Hinweise bleiben auf der Platte (unbekanntes Feld wird von älteren Versionen ignoriert und beim nächsten Speichern verworfen).

## Release-Notiz

Im Training steht unter jeder Übung, was du letztes Mal geschafft hast; ein versehentlich getippter Satz lässt sich sofort zurücknehmen, ohne die Pause neu zu starten. Fehlt die Reserve, kannst du sie im Rückblick nachtragen. Jede Übung kann pro Workout einen kurzen Hinweis haben.
