# 0.13 Erklärbare Progression

> **Geändert:** Im Auto-Modus gibt es keine geschätzte Last und kein „Reserve offen“ mehr; das Blatt zeigt geschafftes Volumen und nächstes Ziel (`autoMathLabels`). Die Ursache „Reserve fehlt“ bei Plateaus entfällt. Siehe [auto-modus-volumen.md](auto-modus-volumen.md).

Stand der Umsetzung von [FerroLog-0.13-Progression](todo-ideas/FerroLog-0.13-Progression.md). Branch `release/0.13` (von `release/0.12`, nutzt deren Override-Regeln, `rirEligible` und `previewReplan`), am Ende ein Merge.

## Phasen

| Paket | Inhalt | Stand |
|---|---|---|
| 13A | Eine Berechnung für Vorschau und Beenden (`decideExercise`, `Store.previewProgression`) | fertig |
| 13B | Zeile „Nächstes Mal“ auf der Übungskarte, Tippen zeigt Grundlage, Schritt, Grund | fertig |
| 13C | Hinweis bei wiederholt zu großem Schritt, „Ausrüstung prüfen“ mit Vorschau und Bestätigung | fertig (ohne Ausrüstungsprofile) |
| 13D | Plateau-Befund nennt die Ursache aus den Aufzeichnungen | fertig |

## Festlegungen

| # | Frage | Entscheidung |
|---|---|---|
| A1 | Gemeinsame Rechnung | `decideExercise(e, log, inputs)` in [lib/model.dart](../lib/model.dart): Plan bewusst geändert → einmal übernehmen; nur heute → halten; sonst `Exercise.decide`. `Store._progress` (Beenden, Neuberechnen) und jede Vorschau rufen genau sie. Eingaben (`progressionInputs`): schlechter Tag und Schmerzen aus den Tags, Schritt und Quelle aus `loadStepOf`. Die Auto-Schätzung liegt in `Exercise.supportedLoads`, `_auto` liest sie von dort. |
| A2 | Vorschau | `Store.previewProgression(session, log, {reps, rir, plan})`: Planeintrag per `planEntryOf`, dann Kopie des Eintrags (`Exercise.copy`, JSON: Gewichte, Ziele, Auto-Zustand, Maps) und des Logs (JSON). Gibt Plan, Kopie danach, Entscheidung und Szenario-Log zurück. Schreibt nichts: kein `fails`, keine Brücke, kein Pausentest, keine Einstellung, kein Speichern, kein Sync. |
| A3 | Szenarien | Offene Sätze: Rest am Ziel („wenn alle Sätze 5 schaffen“); Spanne: unten und oben getrennt, die Zeile nimmt oben, wenn das den Plan bewegt. Auto ohne Reserve: 1–4+ durchprobiert, die kleinste mit Steigerung wird genannt („mit 2 Wdh. Reserve“), nie still gesetzt. Fertig ohne Reserve: „Reserve offen · 82,5 kg bei 2 Wdh. Reserve, sonst halten“; im Blatt 0–4+ zum Durchspielen, nichts gespeichert. |
| A4 | Neuberechnung | Seite merkt pro Log einen Schlüssel (Revision, Sätze, Gewichte, Reserve, nur heute, Planänderung, Tags, Einheit, Sprache); nie pro Tick (`nextTargetLookups`). Gespeicherte Entscheidung bleibt Historie, nie aus dem Plan von heute neu gebaut. |
| B1 | Zeile | Unter „Letztes Mal“: „Nächstes Mal · 82,5 kg, wenn …“ bzw. „Halten · Grund, auch wenn …“. Nur was sich ändert (Gewicht oder Wdh.), Unterstützung als „10 kg Unterstützung“, Haltezeit in Sekunden. Cardio: keine Zeile. Getauscht/hinzugefügt: „Nicht im Plan · der Plan bleibt unverändert“. Nur heute: „Nur heute · der Plan bleibt bei …“. |
| B2 | Blatt | Ziel jetzt, Annahme, Grundlage (Sätze, Reserve, Tags), Schritt mit Quelle (gesetzt/Scheiben/gelernt/Standard), Grund, Auto-Schätzung („Geschätzte Last für 6 Wdh.: 44,44 kg · 45 kg liegt darüber“), fester Modus: „Steigerung 2,5 kg passt nicht zum Schritt 10 kg“, beide Spannen-Szenarien, „keine Vorhersage deiner Leistung“. |
| C1 | Auslöser | Die letzten zwei Entscheidungen der Übung beide `stepTooLarge`, gleiches Ziel davor, gleicher Schritt und Quelle, der Schritt heute noch derselbe, ältere höchstens 28 Tage her. Oder: Schritt von Hand passt nicht zu den gespeicherten Scheiben. Kennzeichen auf der Zeile, Text im Blatt. |
| C2 | Aktion | Eine: „Ausrüstung prüfen“ → Vorschau mit dem Scheiben-Schritt (Kopie, Sitzungsschritt entfernt), „Schritt 2,5 kg nutzen“ nur nach Bestätigung (alle Workouts, laufendes Training mit), oder „Plan so lassen“ (28 Tage Ruhe, `stepHint.kept` in den Einstellungen). Nur gespeicherte Scheiben, nie Ausrüstung, die nicht eingetragen ist. Vorrang bleibt: Übung, Training, Scheiben, gelernt, Standard. |
| C3 | Profile | Benannte Ausrüstungsprofile (Home/Gym) zurückgestellt. |
| D1 | Ursachen | `plateauCause` in [lib/findings.dart](../lib/findings.dart): ≥2 von 3 `stepTooLarge` → Schritt (kein Kraftverlust); ≥2 `reserveNeeded` → Reserve fehlt; Satz verfehlt/leichter → verfehlt (bisherige Texte); Steigerung aus und alles geschafft → bewusst aus (eigener Titel, Rang zuletzt). Sonst kein Befund. Keine Diagnose von Ermüdung. Ein Ratschlag, Ausblenden wie bisher. |

## Tests

| ID | Test |
|---|---|
| 13.1 | [test/progression_preview_test.dart](../test/progression_preview_test.dart) „13.1“ |
| 13.2 | ebd. „13.2“ (44,44 kg, Halten, Begründung) |
| 13.3 | ebd. „13.3“ (46,67 kg, 45 kg) |
| 13.4 | ebd. „13.4“ (100 Vorschauen, Speicher/Einstellungen/Revision/Saves gleich, ein Deload beim Beenden) |
| 13.5 | ebd. „13.5“ (Schmerzen nach Vorschau → Halten) |
| 13.6 | ebd. „13.6“ (−15 → „10 kg Unterstützung“, kein Rekord) |
| 13.7 | ebd. „13.7“ (Einheit, Umbenennen, Scheiben: Entscheidung unverändert) |
| Parität | ebd. Gruppe „parity“: 23 Fälle (fest/auto, Spanne, Brücke, Reset, Deload, schlechter Tag, Schmerzen, leichter, weniger, nur heute, Plan geändert, Unterstützung, Haltezeit, ohne Gewicht) – Entscheidung und Plan aus Vorschau = Beenden, Snapshot vor/nach Vorschau gleich |
| 13B UI | [test/session_test.dart](../test/session_test.dart) „0.13“ (Zeile, Blatt, Reserve 0/4+ ohne Schreiben, nicht pro Tick) |
| 13C | progression_preview_test Gruppe „13C“ |
| 13D | [test/findings_test.dart](../test/findings_test.dart) Gruppe „0.13 plateau causes“ |

Manuell im Demo (8091, 412 px): Workout B, Schulterdrücken „Halten · die kleinste mögliche Steigerung ist 5 kg“ mit Kennzeichen, Blatt mit „Zweimal in Folge vom Schritt 5 kg gehalten“, Ausrüstung prüfen → 50 kg, Bestätigen → Zeile „Nächstes Mal · 50 kg“, Hinweis weg.

Nicht geprüft: Gerät, Screenreader.

## Rückweg

`nextTargetEnabled` bzw. `stepHintEnabled` in [lib/next_target.dart](../lib/next_target.dart) auf `false`: Zeile bzw. Hinweis aus, unabhängig voneinander. Beenden hängt an keinem von beiden. Keine neuen gespeicherten Felder außer `stepHint.kept` (Einstellungen, lokal; beim Umbenennen nicht mitgenommen).

## Release-Notiz

Unter jeder Übung steht jetzt, was beim Beenden mit dem Plan passieren würde – und warum. Tippen zeigt Grundlage, Schritt und Grund; ohne Reserve kannst du durchspielen, was eine Antwort bewirkt. Hält ein zu großer Gewichtsschritt eine Übung zweimal fest, schlägt FerroLog vor, die Ausrüstung zu prüfen. Plateau-Hinweise nennen die Ursache aus deinen Trainings.

## Nachtrag: Karte entschlackt

- Karte: „Nächstes Mal“ einzeilig in Kurzform („Nächstes Mal · 82,5 kg bei 3×5 · 2 Reserve“, Halten nur mit Grund), Pfeil statt Info-Symbol; der ganze Satz steht im Blatt und für Screenreader. „Steigerung bei 3×8“ entfällt vor dem ersten Satz (sagt die Zeile schon); danach zählt die Spanne live wie bisher.
- Reserve auch bei Unterstützung (`rirEligible` ohne Lastbedingung): live, im Bearbeiten und im Rückblick gefragt und gespeichert; die Progression liest sie dort nicht (Ziel erreicht → weniger Unterstützung). Die Frage steht bei schmalem Bildschirm oder großem Text über den Antworten (vorher Überlauf bei 320 px und 2× Text).
