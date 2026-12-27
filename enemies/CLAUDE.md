# Gegner und Bosse

- Werte eines Gegners stehen in einer Resource-Datei, nicht im Skript.
- Jeder Angriff wird sichtbar angekündigt.
- Bosse liegen in `enemies/bosses/`, ihre Arenen in `levels/`. Im Bosskampf läuft, springt und weicht der Spieler aus.
- Nahkämpfer: `melee_enemy.gd` steuert, `<name>/<name>.tres` (EnemyStats mit EnemyAttack) enthält Leben, Tempo und Angriffe, `<name>.tscn` verbindet beides mit dem Modell. Vorbild: `knight/`.
- Solange ein Gegner wach ist, liegt er in der Gruppe `fighting`; danach richtet sich die Kamera.
- Ausprobieren: `levels/ritter_arena.tscn` starten.
- Schwache Gegner für Gruppen: Vorbild `skeleton/`, ein bis zwei Treffer, `draws_camera = false`. Mit einem Kind `BoneCollapse` im Modell zerfallen sie beim Tod.
- `aim_lock` (EnemyStats): so lange vor dem Schlag steht die Richtung fest und der Fächer leuchtet auf. Unter 0,25 s kann man nicht mehr sinnvoll ausweichen.
- Fernkampf: `EnemyAttack.projectile`, Vorbild `archer/`. Pfeile liegen auf Ebene 4 "Geschosse" und fliegen nach einem Hieb der Figur zurück. Höchstens 24 m weit schießen, dahinter biegt sich das Bild.
