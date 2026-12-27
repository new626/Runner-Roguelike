# Heldenfigur bauen

- `build_hero.py` erzeugt `assets/models/hero/hero.glb` aus zwei CC0-Quellen; Aufruf steht oben im Skript, Quellen in `assets/models/hero/QUELLEN.md`. Die `.glb` nie von Hand ändern.
- `build_rogue.py` erzeugt die Spielfigur `assets/models/rogue/rogue.glb` (Kapuzenfigur) auf derselben Grundlage. Farben: `rogue_paint.py`, Formen für Kleidung: `shapes.py`.
- `hero.glb`: Farben und Muster: `paint_*`, gemalt nach Position am Körper statt in der UV-Karte. Neue Teile: `outfit()`, `katana()`.
- Neue Bewegung: Zeile in `CLIPS`, Auswahl siehe `static/assets/human/animations` in Mesh2Motion. Danach in Godot neu importieren.
- `retarget.py`: `BONES` ordnet Quell- und Zielknochen zu.
