# Restzeit und Endzeit

Wie FerroLog schätzt, wie lange ein Training (noch) dauert. Stand 26.12.2026.

- Code: [lib/timing.dart](../lib/timing.dart) (`measured`, `Pace`, `sessionLeft`), Anzeige und Erklärung in [lib/session.dart](../lib/session.dart) (`explainTimeLeft`), Dauer der Workouts in [lib/main.dart](../lib/main.dart)
- Tests: [test/timing_test.dart](../test/timing_test.dart), [test/session_test.dart](../test/session_test.dart)

## Regeln

| # | Frage | Regel |
|---|---|---|
| Q1 | Was wird gemessen | Aus den Zeitstempeln der Sätze: der Anlauf (vom letzten Satz davor oder vom Trainingsbeginn bis zum ersten Satz, also mit Aufbau und Weg) und die Zeit von Satz zu Satz (Pause plus Satz). |
| Q2 | Welche Trainings | Die letzten 10 gemessenen Trainings je Übung, jeweils der Median. |
| Q3 | Ab wann das eigene Tempo gilt | Anlauf ab 3 Werten, Satz zu Satz ab 4 Werten. |
| Q4 | Davor | Aufbau (60 s mit Gewicht, 30 s ohne), Wiederholungen × typisches Tempo, eingestellte Pause. Ab 5 gemessenen Übungen mal dem eigenen Faktor gegenüber diesen Werten (0,7 bis 1,6). |
| Q5 | Unterbrechungen | Mehr als 15 Min zwischen zwei Sätzen und mehr als 25 Min Anlauf zählen nicht. |
| Q6 | Cardio | Zielminuten, bei Distanz mal dem Median pro km aus den letzten 10 Einheiten derselben Übung, plus 1 Min. Ohne eigene Werte ein typischer Wert je Sportart (`cardioPace`, sonst 6 Min pro km). Laufen und Radfahren mischen sich nicht. |
| Q7 | Während des Trainings | Offene Sätze jeder Übung; vom nächsten geht die Zeit seit dem letzten Satz ab. Endzeit = jetzt + Rest. |
| Q8 | Wo es steht | Startseite: geschätzte Dauer je Workout. Training: „noch ≈ …“ und „bis …“. Tippen darauf erklärt die Schätzung. Rückblick: gemessene Dauer und Satztakt je Übung. |
