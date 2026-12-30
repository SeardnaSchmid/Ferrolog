# Gewicht über mehrere Workouts teilen

Bei StrongLifts und Starting Strength steht die Kniebeuge in A und B, das Gewicht soll aber mit jedem Training steigen. Vorher führte jedes Workout sein eigenes Gewicht: Es stieg nur halb so schnell, und Fehlversuche zählten getrennt.

- Code: [lib/model.dart](../lib/model.dart) (`Exercise.shared`, `sameScheme`, `takeLoad`; im `Store`: `sharersOf`, `saveWorkout`, `alignShared`, `shareOffer`, `shareWeight`), Schalter in [lib/edit.dart](../lib/edit.dart), Frage auf der Startseite in [lib/main.dart](../lib/main.dart) (`ShareOfferCard`), Vorlagen in [lib/templates.dart](../lib/templates.dart) (`sharedLifts`)
- Tests: [test/shared_weight_test.dart](../test/shared_weight_test.dart)

| # | Frage | Entscheidung |
|---|---|---|
| Q1 | Automatisch am Schema erkennen | Nein, Schalter pro Übung und Workout („Gewicht mit anderen Workouts teilen“). 5×5 schwer und 5×5 leicht sähen gleich aus. |
| Q2 | Was wird geteilt | Gewicht und Fehlversuche. Bei gleichem Schema auch Ziel und Gedächtnis des Auto-Modus (Brücke), sonst endet eine Brücke mit dem Gewicht, für das sie galt. Sätze, Wdh. und Pausen bleiben je Workout. |
| Q3 | Ein- und ausschalten | Ein gilt für alle Workouts mit der Übung, Aus nur für dieses. Beim Einschalten zählt der Stand des letzten Trainings. |
| Q4 | Vorlagen | StrongLifts und Starting Strength starten geteilt. |
| Q5 | Bestehende Pläne | Eine Karte auf der Startseite fragt je Übung einmal, wenn sie in mehreren Workouts gleich geplant ist. „Getrennt lassen“ merkt sich das Gerät (`share.declined`). |
| Q6 | Bearbeiten und Löschen | Nur das neueste Training der Übung bewegt den Plan, und zwar in allen beteiligten Workouts. Beim Beenden verliert das ältere Training des anderen Workouts dafür seinen Stand vorher (`planBefore`), auch den der gelernten Pausen dieser Übung. |
| Q7 | Zusammenführen, Umbenennen, KI-Plan | Danach gilt wieder ein Stand: der des letzten Trainings, bei einem KI-Plan das geänderte Gewicht. |
| Q8 | Export | `shareWeight` an der Übung. |
