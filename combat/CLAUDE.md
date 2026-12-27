# Kampf

- Fokus Nahkampf. Kombos haben drei bis vier Angriffe und sind durch Ausweichen oder Sprung abbrechbar.
- Schläge am Boden tragen die Figur nie über eine Kante (`attack_state.gd`).
- Hitbox: Kegel in Laufrichtung (`Area3D`), aktiviert über Animation-Keyframes.
- Parry mit Konter.
- Weicher Lock-on richtet die Figur bei Gegnern nur leicht aus.
- Treffer: Hit-Stop 50 bis 80 ms, Rückstoß, Screen Shake.
- Fähigkeiten sind Resource-Dateien. Zauber (Runen) sind optional.
- Timing (Hitbox an/aus, Kombo-Fenster `chain_open`) steht in den Animationen in `player/player.tscn`, Schaden und Wucht in `attacks/*.tres`.
