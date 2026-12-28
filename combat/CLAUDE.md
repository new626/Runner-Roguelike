# Kampf

- Fokus Nahkampf. Kombos haben drei bis vier Angriffe und sind durch Ausweichen oder Sprung abbrechbar.
- Schläge am Boden tragen die Figur nie über eine Kante (`attack_state.gd`).
- Hitbox: Kegel in Laufrichtung (`Area3D`), aktiviert über Animation-Keyframes.
- Parry mit Konter.
- Weicher Lock-on richtet die Figur bei Gegnern nur leicht aus.
- Treffer: Hit-Stop 50 bis 80 ms, Rückstoß, Screen Shake.
- Fähigkeiten sind Resource-Dateien. Zauber (Runen) sind optional.
- Waffe = eine `WeaponData`-Datei in `weapons/` (Modell, Haltung, Kombo, Klingenspur); getragene Waffen stehen in `player.tscn` unter `weapons`. Der Wechsel wartet im Schlag auf `chain_open`, die Kombo läuft mit der neuen Waffe weiter.
- Reihenfolge: Katana ausgewogen, Sense langsam mit weitem Bogen gegen mehrere; Karambits (`pair`, eins je Hand) sehr schnell und nah. Schaden pro Sekunde auf ein Ziel etwa gleich.
- Die Sense liegt außer beim Schlagen auf der Schulter (`shouldered`), Karambits im umgekehrten Griff: Klingen unten aus der Faust.
- Timing (Hitbox an/aus, Kombo-Fenster `chain_open`) steht in den Animationen in `player/player.tscn`, Schaden und Wucht in `attacks/*.tres`.
