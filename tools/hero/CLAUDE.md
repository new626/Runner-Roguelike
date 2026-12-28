# Heldenfigur bauen

- `build_hero.py` erzeugt `assets/models/hero/hero.glb` aus zwei CC0-Quellen; Aufruf steht oben im Skript, Quellen in `assets/models/hero/QUELLEN.md`. Die `.glb` nie von Hand ändern.
- `build_veyra.py` erzeugt die Spielfigur `assets/models/veyra/veyra.glb` aus dem fertigen Netz in `veyra/` (`figur.npz`, `farbe.jpg`, `haar.png`): Skelett, Gewichte, Bewegungen. Netz und Farben selbst kommen aus Tobias' Zeichnungen; Vorlagen und Skripte dafür liegen in den Projektdateien unter `stil/veyra/v2/`.
- `build_rogue.py` erzeugt `assets/models/rogue/rogue.glb` (Kapuzenfigur) auf derselben Grundlage. Farben: `rogue_paint.py`, Formen für Kleidung: `shapes.py`.
- `hero.glb`: Farben und Muster: `paint_*`, gemalt nach Position am Körper statt in der UV-Karte. Neue Teile: `outfit()`, `katana()`.
- Neue Bewegung: Zeile in `CLIPS`, Auswahl siehe `static/assets/human/animations` in Mesh2Motion. Danach in Godot neu importieren.
- `retarget.py`: `BONES` ordnet Quell- und Zielknochen zu.
- `build_weapons.py` erzeugt Katana, Sense und Karambit (`assets/models/<waffe>/`) aus Tobias' Zeichnung `waffen/entwurf.png`: Umriss wird Netz, Zeichnung wird Farbe. Neue Waffen liegen wie dort in der rechten Hand: Ursprung ist die Faust, Spitze nach -Z, Schneide nach +X. Zweihändige Bewegungen kommen in `CLIPS` von `build_veyra.py`.
