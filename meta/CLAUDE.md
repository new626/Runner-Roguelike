# Run und Meta-Fortschritt

- Permadeath: Der Run endet mit dem Tod, nur der Meta-Fortschritt bleibt.
- Der Meta-Fortschritt wird als JSON-Datei gespeichert.
- `progress.gd` hält Runensplitter, Runen und Startwaffe. Neue Rune heißt neuer Eintrag in `RUNES` und ihre Wirkung in `Player.apply_progress()` oder `main.gd`. Tests setzen `Progress.path` auf eine eigene Datei.
