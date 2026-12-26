# Statistik: Befunde und Annahmen

Prüfung vom 26.12.2026 (Stand `fa03f15`). Grundlage: Code, Tests und Simulationen. Alle Zahlen sind Beispiele, keine echten Trainingsdaten. Alle Befunde sind behoben. Wird bei jedem Schritt fortgeschrieben.

## Rechenfehler

| # | Befund | Beleg | Code | Stand |
|---|---|---|---|---|
| R1 | Mehr Wdh. können als Rückschritt gelten, wenn nur das Ziel gestiegen ist | Kniebeuge 100 kg: erst 5/5/5 (Ziel 5), dann 5/6/5 (Ziel 6) → Rückschritt | `setbacks`, [model.dart](../lib/model.dart) | behoben: Rückschritt nur bei weniger Wdh. als ein schon geschafftes Ziel bei diesem oder höherem Gewicht |
| R2 | Trend vergleicht Wdh. mit 1RM, sobald eine Körpergewichtsübung Zusatzgewicht bekommt | Klimmzüge 3×5 ohne → 3×5 mit +5 kg = −61 % | `progressOf`, `trendOf`, [model.dart](../lib/model.dart) | behoben: bei Wechsel ohne ↔ mit Zusatzgewicht zählt (Körpergewicht + Zusatz) × Wdh.; ohne erfasstes Körpergewicht kein Trend |
| R3 | Pro-Woche-Werte teilen durch die Zeit seit dem ersten Training **im Zeitraum**, nicht seit dem allerersten | 3 Trainings in 30 Tagen nach einer Trainingspause = 3,0 statt 0,7 pro Woche; Sätze pro Muskel ebenso | `weeksCoveredBy`, [model.dart](../lib/model.dart) | behoben: geteilt wird durch den ganzen Zeitraum, nur bei neuen Nutzern durch die Zeit seit dem allerersten Training |

## Fragliche Annahmen

| # | Annahme | Problem | Idee |
|---|---|---|---|
| A1 | Trend = zwei einzelne Trainings, Schwelle ±2 % | Bei 5 Wdh. macht eine Wdh. schon 2,9 % aus | ✅ Schnitt aus bis zu 3 Trainings der letzten 4 Wochen gegen bis zu 3 davor |
| A2 | 1RM = nur der beste Satz | 5/3/3 → 5/5/5 ergibt 0 %; 60 kg × 5/4/3 → 57,5 kg × 5/5/5 ergibt −4,2 % | ✅ im Trend zählt der Schnitt aller Sätze; Diagramm und „1RM“ zeigen weiter den besten Satz |
| A3 | Trends aller Übungen sind vergleichbar | Ohne 1RM (Halten, Körpergewicht, Unterstützung) zählt die Gesamtarbeit; ein vierter Satz = +33 % | ✅ pro Satz gerechnet; Unterstützung über das 1RM mit Körpergewicht. Reine Wdh. und Haltezeiten bleiben eigene Maße |
| A4 | Lange nicht trainierte Übung | Letztes Training vor 60 Tagen → „stabil 0 %“ | ✅ kein Trend ohne Training in den letzten 4 Wochen |
| A5 | Balance: Untergrenze 100 % ohne Toleranz | 19 gegen 20 Sätze in 4 Wochen → Seite mit 19 gilt als „zu wenig“ | ✅ zu wenig erst ab 10 % und mindestens 1 Satz pro Woche unter der Grenze (`balanceSlack`) |
| A6 | Volumen zum Vorzeitraum | Enthält der Vorzeitraum nur 2 statt 8 Trainings, steht dort rund +300 % | ✅ nur, wenn der Vorzeitraum ganz nach dem ersten Training liegt und mindestens halb so viele Trainingstage hat |
| A7 | Ø Dauer als Mittelwert | 60, 60, 60 und ein Teil-Eintrag mit 4 Min → 46 Min, Median 60 | ✅ Median, auch je Woche und Monat im Verlauf |
| A8 | Trainings zählen als Einträge | Ein Training in 3 Teil-Einträgen am selben Tag zählt dreimal | ✅ pro Woche, Wochenziel, Serie und Erinnerungen zählen Trainingstage (`trainingDays`) |
| A9 | Kraftverhältnis: erstes Training gegen das beste der letzten vier | Bei 3 % Streuung ca. 3 % Scheinzuwachs je Übung; hebt sich im Verhältnis teils auf | ✅ beide Seiten gleich: Schnitt der ersten gegen Schnitt der letzten bis zu 3 Trainings derselben Übung |

## Kleine Stichproben

Vorher: simuliert ohne echten Effekt, je 200.000 Durchläufe, ein einzelner Vergleich. Jetzt: 20.000 Durchläufe, bei S1 nach jedem Training neu geprüft.

| # | Regel | Fehlalarme vorher | Stand |
|---|---|---|---|
| S1 | Längere Satzpause ([rest_learning.dart](../lib/rest_learning.dart)), je 3 Trainings, wird automatisch übernommen | 9 % / 17 % / 30 % bei 80 / 70 / 50 % Erfolgsquote | ✅ Unterschied darf höchstens zu 10 % Zufall sein (Fisher-Test, `chanceOfGap`): 0–2 % nach 6, 3–7 % nach 12 Trainings. Preis: ein echter Effekt (40 → 90 %) fällt nach 12 Trainings in 58 statt 95 % der Fälle auf |
| S2 | Kürzere Satzpause nach 3 von 3 geschafften Trainings | wahre Fehlquote könnte noch bis 63 % betragen (95-%-Obergrenze) | ✅ 5 statt 3 Trainings seit dem letzten Fehlversuch (Obergrenze 45 %), auch für den Versuch ohne Vorbild (vorher 4). Dazu Rücknahme auf den Startwert nach 2 Fehlversuchen in 3 Trainings (`RestChange.back`) |
| S3 | Puls höher/niedriger ([pulse_compare.dart](../lib/pulse_compare.dart)), Streuung 5 bpm | 33 % bei 3 Vergleichen, 24 % bei 5 | ✅ Abstand mindestens das Doppelte der eigenen Streuung (`pulseClearBpm`, Startwert 8 bpm), bis zu 8 statt 5 Vergleiche. Etwa 5 % an gewöhnlichen Tagen; bei 3 Vergleichen braucht es rund 15 bpm |

## Progression

- **P1 Leichte Übungen mit Wdh.-Bereich stecken fest:** Beispiel 8 kg, 10–12 Wdh., Schritt 2 kg. Selbst 12 Wdh. mit RIR 4 tragen rechnerisch 9,2 kg, nötig sind 10. ✅ behoben: Die Spanne wächst um bis zu 3 Wdh., danach darf die nächste Stufe eine Wdh. unter der Untergrenze beginnen.
- **P2 Unterstützte Übungen ignorieren RIR:** ✅ behoben: RIR 0 hält die Unterstützung, ohne Angabe geht es weiter eine Stufe.

### Auto-Algorithmus (26.12.2026, mit Tests nachgestellt; alle behoben)

| # | Art | Befund | Beispiel |
|---|---|---|---|
| P3 | ✅ behoben | Ein im Training ergänzter Satz gilt als „Gewicht nur für heute“ und hält den Plan (`stageEditorWeights`). Laut [uebungen-im-training.md](uebungen-im-training.md) Q2 soll normal gesteigert werden | 3×5 geplant, 4. Satz mit gleichem Gewicht, RIR 3 → keine Steigerung |
| P4 | ✅ behoben | Zusätzliche Sätze steuern den Plan mit (`decide`), sobald P3 behoben ist | 3×100 kg + 1×110 kg → Plan 112,5 kg für alle Sätze; leichter Zusatzsatz mit RIR 4 zählt für die schweren |
| P5 | ✅ behoben | Schritt aus Scheiben ist nur 2 × kleinste Scheibe, ohne Blick auf das aktuelle Gewicht (`loadStepOf`) | 72,5 kg mit 20/10/5 → 82,5 kg, nicht ladbar; mit 25/20/15/10 Schritt 20 statt 10 kg |
| P6 | ✅ behoben | Gelernter Schritt: ein einzelnes krummes Gewicht im Verlauf zählt für immer; Unterstützung zählt gar nicht | 60 / 62,5 / einmal 61 → 0,5 kg; Unterstützung −30/−25/−20 → 2,5 statt 5 kg |
| P7 | ✅ behoben | Deload und Rückkehr runden immer auf ganze Schritte nach unten ab statt zum nächsten (`deloadTo`) | „etwa 10 %“ bei 52,5 kg und Schritt 5 = −19 % |
| P8 | ✅ behoben | RIR 0 oder keine Angabe hält immer, auch wenn die Wdh. allein die nächste Stufe tragen | 40 kg, 8–12: 12/12/12 bei RIR 0 trägt 44,2 kg für 8 Wdh., bleibt aber bei 40 |
| P9 | ✅ behoben | Nach 8 Wochen Pause nur ein leichteres Training, danach sofort volles Gewicht, auch wenn das leichte misslang | 80 kg (5/4/3) → 3 Tage später 100 kg |
| P10 | ✅ behoben | Wird das Gewicht während einer Brücke von Hand erhöht, bleibt das erhöhte Wdh.-Ziel | Ziel bleibt bei 7 statt 5 Wdh., obwohl die Stufe schon genommen ist |
| P11 | ✅ behoben | Bereich mit gleicher Unter- und Obergrenze sperrt die Wiederholungsbrücke | Bereich 5–5 |

## Geprüft und in Ordnung

- Epley `kg × (1 + Wdh. / 30)`; bei hohen Wdh. ungenauer.
- Auto-Steigerung aus Wdh. + RIR. Die RIR des letzten Satzes auch für frühere, gleich schwere Sätze zu nehmen, ist eher vorsichtig.
- Hilfsmuskeln zählen halb (Konvention). Rekorde nur aus wirklich gehobenen Sätzen.
- Pulszuordnung zu den Sätzen funktioniert auch mit einem Messwert alle 5 s.

## Reihenfolge

Alle Befunde sind behoben (26.12.2026), jeweils mit Tests. Zuletzt umgesetzt, jedes Paket ein eigener Commit:

| Paket | Befund | Lösung |
|---|---|---|
| 1 Kennzahlen | A7 | Ø Dauer als Median |
| | A8 | Pro Woche zählen Trainingstage, mehrere Einträge am selben Tag einmal |
| | A6 | Volumenvergleich nur, wenn der Vorzeitraum ganz nach dem ersten Training liegt und mindestens halb so viele Trainingstage hat |
| | A5 | Balance-Hinweis erst ab 10 % und mindestens 1 Satz pro Woche unter der Grenze |
| 2 Kraftverhältnis | A9 | Anfang und Ende gleich messen: Schnitt aus je bis zu 3 Trainings, wie beim Trend |
| 3 Auto, kleine Regeln | P2 | Unterstützte Übungen: RIR 0 hält |
| | P10 | Gewicht von Hand erhöht: Brücke endet, Ziel zurück aufs Grundziel |
| | P11 | Bereich 5–5 gilt als festes Ziel |
| 4 Auto, neue Regeln | P8 | Bei RIR 0 steigern, wenn die geschafften Wdh. allein die nächste Stufe tragen, mit einer Wdh. Puffer |
| | P1 | Oben im Bereich und Schritt zu groß: bis zu 3 Wdh. über den Bereich hinaus, dann steigern, sobald die Stufe höchstens eine Wdh. unter der Untergrenze beginnt |
| | P9 | Nach 8 Wochen zwei leichtere Trainings (−20 %, −10 %); misslingt eines, wird es wiederholt; nach 3 Fehlversuchen wird sein Gewicht zum Plan |
| 5 Geräte | – | Ungleichmäßige Stufen: Liste der Gewichte pro Übung (`Exercise.loads`), siehe [Hantelscheiben-Rechner.md](todo-ideas/Hantelscheiben-Rechner.md) |

Alte und neue Entscheidungen wurden vor dem Commit an einem echten Verlauf verglichen (nur lokal) und simuliert (je 400 Läufe, 80 Trainings, Kraft +0,3 % pro Training, Tagesform ±6 %):

| Regel | Variante | Fehlversuche | Endgewicht |
|---|---|---|---|
| P8, 60 kg, 6–8 Wdh., Schritt 2,5 | vorher | 7 | 77,7 kg |
| | RIR 0 ohne Puffer | 21 | 79,2 kg |
| | ✅ RIR 0 mit 1 Wdh. Puffer | 7 | 77,7 kg |
| P1, 8 kg, 10–12 Wdh., Schritt 2 | vorher | 0 | 8 kg (steckt fest) |
| | Einstieg bis 2 Wdh. unter der Spanne | 12 | 10 kg |
| | ✅ Einstieg 1 Wdh. unter der Spanne | 9 | 10 kg |
| P1, 20 kg, 8–10 Wdh., Schritt 5 | vorher | 0 | 20 kg (steckt fest) |
| | Einstieg bis 2 Wdh. unter der Spanne | 14 | 25 kg |
| | ✅ Einstieg 1 Wdh. unter der Spanne | 8 | 25 kg |

Ohne Kraftzuwachs ändert sich nichts: Das Gewicht bleibt.
