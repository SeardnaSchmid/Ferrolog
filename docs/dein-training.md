# Dein Training: Statistik meldet sich

Stand der Umsetzung der Startseiten-Karte „Dein Training“. Wird bei jedem Schritt fortgeschrieben.

- Entwurf (Canvas): https://claude.ai/artifact/KjrBveaiuAr7qzegrXcHhY
- Code: [lib/findings.dart](../lib/findings.dart) (Befunde, ohne UI), [lib/training_card.dart](../lib/training_card.dart) (Karte, Sheet, Knöpfe), Sprünge in [lib/stats.dart](../lib/stats.dart)
- Tests: [test/findings_test.dart](../test/findings_test.dart), [test/home_test.dart](../test/home_test.dart)

## Kundenproblem

Man trainiert, schaut aber nicht in die Statistik. Die Statistik soll sich melden, wenn sie etwas findet,
eine Empfehlung geben und zeigen, woher sie es weiß.

## Festlegungen (Grill-Runden, 2026-11-08)

| # | Frage | Entscheidung |
|---|---|---|
| Q1 | Was wird zusammengelegt? | Eine Karte „Dein Training“ ersetzt Motivations-Karussell und Aufgaben. |
| Q2 | Pflege (Körpergewicht, Muskeln) | Raus von der Startseite: Körpergewicht in der Zusammenfassung nach dem Training, Muskeln im Übungs-Editor. |
| Q3 | Knöpfe, die den Plan ändern | Nur im Detail-Sheet, mit Rückgängig. |
| Q4 | Während ein Training läuft | Karte weg. |
| Q5 | Wie oft melden | Höchstens ein Ratschlag gleichzeitig, danach 1 Woche Pause; „Später“ = 2 Wochen; nach Planänderung 4 Wochen still. |
| Q6 | Katalog | Handlungsbedarf: Wochenziel knapp, Ausgelassen, Balance, Plateau. Positiv: Rekord, Fortschritt, Meilenstein, Rekordmonat. Gestrichen: today, tonnage, next, close, streak, fresh, journey, bodyWeight-Verhältnis, pause. |
| Q7 | Reihenfolge | Oben immer Handlungsbedarf (falls vorhanden), darunter max. 2 Zeilen, bevorzugt Positives. |
| Q8 | Positive Befunde | Gelten bis zum nächsten Training. |
| Q9 | Nichts gefunden | Eine Zeile „Alles im Lot · Statistik ansehen“. |
| Q10 | Tippen | Handlungsbedarf öffnet das Sheet, Positives springt direkt in die Statistik. |
| Q11 | Knöpfe je Typ | Balance: −1 Satz. Ausgelassen: Vorziehen, nur wenn sie in genau einem Workout mindestens 2× fehlte und dort hinter Zusatzübungen steht. Hauptübungen rücken hinter die Hauptübungen davor, Zusatzübungen hinter alle. Plateau: kein Knopf (Erklärung, Deload-Status, Link in den Editor). Wochenziel: kein Knopf. |
| Q12 | Linkziele | Balance → Balance-Karte mit Paar. Plateau, Rekord, Fortschritt, Ausgelassen → Übungsdetail mit markierten Trainings. Wochenziel → Wochengrafik. Meilenstein, Rekordmonat → Verlauf. |
| Q13 | Ausgelassen ab wann | Mindestens 2× in 4 Wochen keine Sätze geloggt, neutral so formuliert ([Issue 16](https://github.com/SeardnaSchmid/Ferrolog/issues/16)). Nicht gezählt: Einträge ganz ohne Kraftsätze; und wenn ein anderer Eintrag desselben Workouts am selben Tag die Übung hat, kurze Einträge (weniger als die Hälfte der Übungen) und solche, die keine geloggte Übung mit ihm teilen (ein Training auf zwei Einträge verteilt). |
| Q14 | Ausgelassen + Balance | Getrennte Befunde, „keine Sätze geloggt“ geht vor. Das Sheet behauptet keine Folge für die Balance und verlinkt den Verlauf der Übung. |
| Q15 | Rangfolge Handlungsbedarf | Wochenziel > Ausgelassen > Balance > Plateau; innerhalb eines Typs der stärkste Ausschlag. |
| Q16 | Wochenpause gilt für | Ausgelassen, Balance, Plateau gemeinsam; Wochenziel und Positives ausgenommen. |
| Q17 | Einstellungen | Zwei Schalter: „Hinweise zum Training“ (`home.tasks`) und „Erfolge“ (`home.insights`). |
| Q18 | Export | `derived.findings` ersetzt `tasks` und `facts`: `type`, `kind`, `title`, `evidence`, `advice`, `source`. |
| — | Höhe | Max. ca. 240 dp, „Starten“ des nächsten Workouts ohne Scrollen sichtbar (Pixel 6). |

Spätere Präzisierungen beim Bauen:

- Ein Plateau braucht einen verfehlten oder leichter gemachten Satz; ohne eingeschaltete Steigerung kein Plateau. Gezählt werden nur Wiederholungen mit vollem Gewicht.
- Balance-Beleg: Prozent zuerst, dann die Muskelgruppen („60 % · Schultern 7,5 : Latissimus 4,5 Sätze/Woche“); die Übungsnamen stehen im „Warum“.
- Die Balance im Befund rechnet über dieselben 30 Tage und Wochen wie die Statistik, damit die Zahlen dort übereinstimmen. „Ausgelassen“ bleibt bei 4 Wochen.

## Phasen

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Befunde als Modell (`findings.dart`) mit Tests | ✅ `238f43c` |
| 2 | Startseite: Karte, Detail-Sheet, Knöpfe mit Rückgängig, Einstellungen; alte Karten, `tasks.dart` und `homeFacts` entfernt | ✅ `f17b4a7` |
| 3 | Sprünge in die Statistik: Balance-Karte und Wochengrafik scrollen ins Bild und werden hervorgehoben, Übungsdetail markiert Trainings und nennt ausgelassene | ✅ `4559014` |
| 4 | Pflege an ihren Ort: Körpergewicht in der Zusammenfassung hervorheben, eigene Übungen ohne Muskeln im Editor und in der Workout-Liste markieren | ✅ `e96ce06` |
| 5 | Export: `derived.findings` statt `tasks`/`facts`, `about` und Tests anpassen | ✅ `b0062bb` |
| 6 | Demo-Daten mit jedem Befundtyp, Durchklicken im `web-demo`, Commits; Push und Handy nur auf Zuruf | ✅ `42787aa` |

### Phase 3 im Detail

- `statsFocus` in `stats.dart`: Ziel für den nächsten Aufruf des Statistik-Tabs, wird einmal verbraucht.
- Statistik-Tab: Zeitraum 30 Tage (ohne die gespeicherte Wahl zu ändern), scrollt seitenweise, bis die Karte gebaut ist, dann `ensureVisible`; Karte 4 s umrandet, Balance-Paar getönt.
- `ExerciseStats(name, marked: …)`: markierte Trainings getönt; Trainings ohne Satz der Übung als „Keine Sätze geloggt am …“ oben; Zeitraum weit genug für alle markierten.
- Verlauf (Meilenstein, Rekordmonat): öffnet nur den Tab, ohne Markierung.
- Gefunden beim Testen: Die Statistik-Liste baut Karten außerhalb des Bildschirms nicht; ohne das schrittweise Scrollen sprang der Link ins Leere.

### Phase 4 im Detail

- Zusammenfassung nach dem Training ([recap.dart](../lib/recap.dart)): Liegt das letzte eingetragene Körpergewicht mehr als 30 Tage zurück, steht unter dem Feld orange „Zuletzt vor N Tagen eingetragen. Einmal im Monat hält die Statistik aktuell.“ Wer nie ein Körpergewicht einträgt, wird nicht gefragt (wie vorher).
- Workout-Karte ([main.dart](../lib/main.dart), `WorkoutCard`): Unter eigenen Übungen ohne bekannte Muskeln (kein Cardio) steht „Muskeln festlegen, sonst fehlt sie in der Statistik“; antippen öffnet den Übungs-Editor (`editExerciseIn`, auch vom Plateau-Sheet genutzt).
- Übungs-Editor ([edit.dart](../lib/edit.dart), Muskel-Karte): oben der Hinweis, dass eine unbekannte Übung ohne Muskeln in Balance und Muskelkarte fehlt.
- Tests: [test/home_test.dart](../test/home_test.dart) „care where it belongs“. Im Browser nicht sichtbar, weil die Demo weder eine unbekannte Übung noch ein altes Körpergewicht hat (kommt mit Phase 6).

### Phase 5 im Detail

- `derived.findings` ([derived.dart](../lib/derived.dart)) ersetzt `tasks` und `facts`: je Befund `type`, `kind`, `title`, `evidence`, `why`, `advice`, `fix` (`action`, `exercise`, `workout`) und `source` (`view`, `pair`, `exercise`, `dates`). Enthalten ist, was die Startseite gerade zeigen würde, mit den Schaltern aus den Einstellungen.
- `title` und `evidence` stehen in der Einheit, die der Nutzer gewählt hat; das ist die einzige Stelle im Export, die nicht kg ist. So beschrieben in `derivedFormat`.
- Test: [test/derived_test.dart](../test/derived_test.dart) prüft den Rekord-Befund samt Quelle und dass `tasks`/`facts` weg sind.

### Phase 6 im Detail

- Demo ([tool/demo_server.py](../tool/demo_server.py)): Klimmzüge in den letzten 4 Wochen 2× komplett ausgelassen (Top-Befund, Folge für die Balance im Sheet), kein Körpergewicht in den letzten 40 Tagen, eigene Übung „Atemübung“ ohne Muskeln in StrongLifts A. Beschrieben in [CLAUDE.md](../CLAUDE.md).
- Im `web-demo` geprüft: Karte mit „Klimmzüge 2× ausgelassen“, Rekord und Fortschritt darunter; Sheet mit Warum, Folge und Link; Sprung zur Balance-Karte mit hervorgehobenem Paar; Übungsdetail mit markiertem Training; Hinweis unter der Atemübung; Körpergewicht-Hinweis in der Zusammenfassung („vor 52 Tagen“).
- Beim Prüfen geändert: Die Folge im Sheet heißt jetzt „Folge für die Balance: 40 % · Schultern 7,8 : Latissimus 3,1 Sätze/Woche.“ statt „Deshalb: …, …“.
- Nicht im Browser sichtbar, nur per Test: Plateau, Wochenziel, „−1 Satz“, „Vorziehen“ (die Demo zeigt nur einen Ratschlag gleichzeitig; die Klimmzüge stehen in B schon vor den Zusatzübungen, daher kein Knopf).

## Offene Punkte

- Workout-Übersicht zeigt bei Übungen mit Range nur die Untergrenze („8 8 8“ statt „8–12“).
- Für die letzten 3 s des Vorlaufs bei Zeitübungen gibt es keinen eigenen Piepton, nur das Signal bei „Los“.
