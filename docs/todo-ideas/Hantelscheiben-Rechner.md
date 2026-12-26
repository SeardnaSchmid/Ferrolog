# Hantelscheiben-Rechner überarbeiten

Notiert am 26.12.2026. Status: umgesetzt am 26.12.2026.

## Problem

Im Training muss man im Kopf rechnen, ob das richtige Gewicht auf der Stange liegt: Gesamtgewicht minus Stange (meist Olympiastange, 20 kg), geteilt durch zwei, dann in Scheiben zerlegt.

## Stand vor dem Umbau

- Den Rechner gibt es ([lib/loading.dart](../../lib/loading.dart), `platesPerSide`), die Stange zieht er ab. Beispiel: 117,5 kg → „Pro Seite: 25 + 20 + 2,5 + 1,25“.
- Er steht nur im Gewichts-Sheet (`showWeightSheet` in [lib/session.dart](../../lib/session.dart)), also erst nach Tippen auf das Gewicht eines Satzes.
- Er fehlt, sobald die Übung einen eigenen Gewichtsschritt (`loadStep`) und keine gespeicherte Stange hat.
- Stange und Scheiben (`barbellSetups`) sind pro Übung speicherbar, aber nirgends einstellbar. Es gelten immer 20 kg und alle üblichen Scheiben.

## Umgesetzt

1. ✅ „Stange 20 kg · pro Seite 25 + 20 + 2,5 + 1,25“ steht direkt auf der Übungskarte über den Sätzen, für den nächsten offenen Satz. Bei unterschiedlichen Gewichten mit Satznummer.
2. ✅ Auch bei eigenem Gewichtsschritt (Karte und Gewichts-Sheet).
3. ✅ Tippen auf die Zeile öffnet „Stange und Scheiben“ ([lib/plates_sheet.dart](../../lib/plates_sheet.dart)): Stange 20 / 15 / 10 kg, vorhandene Scheiben an- und abwählen, mit Vorschau. Auch im Übungseditor.
4. Nicht gezeigt bei Cardio, Haltezeiten, Übungen ohne Langhantel, ohne Gewicht oder mit Unterstützung.
5. ✅ „Mit Scheiben“ oder „Gerät, Kabel oder Kurzhantel“ pro Übung (`Exercise.barbell`), im selben Blatt und im Übungseditor. Ohne Auswahl entscheidet der Name (`isBarbell`), daher bekam z. B. Schulterdrücken am Gerät Scheiben vorgeschlagen. Am Gerät: keine Scheiben, kein Schritt aus Scheiben; die Stufe steht unter „Kleinster Gewichtsschritt“.

## Entscheidungen

- Stange und Scheiben gelten pro Übung, in allen Workouts. Eine Einstellung für das ganze Studio gibt es nicht.
- Nur abgewählte Scheiben bestimmen den vorgeschlagenen Gewichtsschritt (`Store.loadStepOf`). Eine andere Stange allein ändert ihn nicht, ein selbst eingestellter Schritt bleibt immer.

## Ungleichmäßige Stufen (umgesetzt am 26.12.2026)

- Übungseditor → „Kleinster Gewichtsschritt“ → „Ungleichmäßige Stufen“: Gewichte des Geräts eintippen, z. B. 5 7 12,5 20 (`Exercise.loads`). Nicht bei Übungen mit Scheiben.
- Steigern, Senken, Rückkehr nach Pause sowie Plus und Minus gehen dann immer zur nächsten Stufe der Liste, je Satz einzeln. Der feste Schritt entfällt.
- Auto prüft die echte nächste Stufe. Bei der letzten bleibt das Gewicht, nach bis zu 3 zusätzlichen Wdh.
- Unterstützung zählt umgekehrt: nach der kleinsten Stufe kommt „ohne“.
