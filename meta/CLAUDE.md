# Run und Meta-Fortschritt

- Permadeath: Der Run endet mit dem Tod, nur der Meta-Fortschritt bleibt.
- Der Meta-Fortschritt wird als JSON-Datei gespeichert.
- `progress.gd` hält Runensplitter, Runen und Startwaffe. Neue Rune heißt neuer Eintrag in `RUNES` und ihre Wirkung in `Player.apply_progress()` oder `main.gd`. Tests setzen `Progress.path` auf eine eigene Datei.
- `account.gd` (Autoload `Konto`) meldet mit dem Runenturm-Konto an und gleicht den Fortschritt als Spiel `noxaris` ab. Der Server ist `server/konto.py` im Repo Runenturm2, Änderungen dort treffen alle Spiele von Tobias.
- Neuer Wert im Fortschritt: in `to_data()`, `apply()` und `merge()` eintragen. Beim Zusammenführen zweier Geräte darf nichts verloren gehen.
- Konto-Tests nur gegen einen lokalen `konto.py`, nie gegen runenturm.de (Anleitung in `tests/run_account_test.gd`).
- `ca-bundle.crt` ist die Zertifikatsliste aus Godot. Ohne sie nimmt Godot unter Windows nur, was Windows schon geladen hat, und Let's Encrypt fehlt dort oft.
