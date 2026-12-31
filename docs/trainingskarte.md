# Trainingskarte: drei Zustände

Ziel: Das Handy liegt beim Training auf dem Boden. Gewicht und Wdh. des nächsten Satzes müssen aus dem Augenwinkel lesbar sein.
Grundsatz: **oben schauen, unten tippen.** Code: `_exerciseCard` in [lib/session.dart](../lib/session.dart).

| Zustand | Zeigt | Wechsel |
|---|---|---|
| Wartet (`_waitingCard`) | Name, „70 kg · 5×5“, Dauer; angefangen: „1/2 Sätze“ | Tipp macht sie aktuell, sonst rückt sie nach |
| Aktuell (`_hero`, `_tiles`, `_fields`) | Pause, Dauer, „Satz 2 von 5“, große Zahlen, Kacheln, Hinweis, Felder „Pro Seite“, „Letztes Mal“, „Nächstes Mal“, Menü | letzter Satz erledigt |
| Fertig | Reserve-Frage anstelle der großen Zahlen, Kacheln, Menü; dann zugeklappt | Antwort oder andere Übung angetippt |

## Entscheidungen

- **Große Zahlen sind kein Knopf.** Sie zeigen immer den nächsten offenen Satz, auch wenn eine erledigte Kachel noch heruntergetippt wird. Kacheln bedienen sich wie vorher.
- **Kacheln bleiben beim letzten Satz stehen:** Die Frage nimmt genau den Platz der großen Zahlen, sonst träfe das Runtertippen daneben.
- **Farbe:** Zahlen weiß mit schwarzer Kontur im dunklen, ohne Kontur im hellen Design. Fertig und alles geschafft: grüner Hintergrund (`doneCard`). Verfehlte Sätze: normale Karte, oranger Haken.
- **Felder öffnen immer ein Blatt von unten**, nichts klappt in der Karte auf (der Hinweis zeigt weiter per Tipp seinen ganzen Text).
- **Haltezeit und Cardio** haben keine Reserve-Frage und klappen direkt zu. Cardio ohne Distanz bleibt offen, damit man sie eintragen kann.
- **Weggefallen:** „JETZT“, „ALS NÄCHSTES“, Schema bei der aktuellen Übung, Spannen-Fortschritt, erhöhtes Wdh.-Ziel, „statt X“, gebrauchte Zeit am Ende.
- Eine Übung mit laufender Haltezeit oder Stoppuhr bleibt offen, auch wenn eine andere aktuell ist.
- Weicht das Auto-Ziel vom Grundziel ab, steht das Grundziel im Blatt „Nächstes Mal“, siehe [auto-modus-volumen.md](auto-modus-volumen.md).

Tests: [test/session_card_test.dart](../test/session_card_test.dart), dazu `session_test`, `session_scroll_test`, `rir_test`, `plates_test`.
