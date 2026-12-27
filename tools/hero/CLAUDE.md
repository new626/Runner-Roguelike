# Heldenfigur bauen

- `build_hero.py` erzeugt `assets/models/hero/hero.glb` aus zwei CC0-Quellen; Aufruf steht oben im Skript, Quellen in `assets/models/hero/QUELLEN.md`. Die `.glb` nie von Hand ändern.
- Farben und Muster: `paint_*`, gemalt nach Position am Körper statt in der UV-Karte. Neue Teile: `outfit()`, `katana()`.
- Neue Bewegung: Zeile in `CLIPS`, Auswahl siehe `static/assets/human/animations` in Mesh2Motion. Danach in Godot neu importieren.
- `retarget.py`: `BONES` ordnet Quell- und Zielknochen zu.
