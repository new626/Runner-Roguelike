# Level

- Räume sind Szenen mit Ein- und Ausgängen. Der Generator setzt sie zufällig zusammen; derselbe Seed ergibt denselben Run.
- Ein Übergang ist ein Fall nach unten. Er dreht die Laufrichtung um 180° oder um 90° nach links oder rechts (`LevelTransition.turn_degrees`).
- Welt: im Runenturm, gotische Dark Fantasy mit wenig Neon, keine moderne Stadt. Burg, Kerker, Untergrund, später auch Sumpf und Wüste.
- Leuchtfarben: Grün hilft (Absprungkanten, Wallrun-Wände), Rot tut weh, Magenta ist Verderbnis, Gold ist selten. Cyan gehört nur der Heldin.
- Wallrun-Wände sind heller als der übrige Stein, damit sich die Figur abhebt.
- `kerker/` probiert die 90°-Schächte aus: `kerker.gd` hängt Gänge aus `kerker_gang.gd` aneinander, jeder endet mit Schacht oder Ziel. Taste 2 startet ihn.
- `daecher/` ist die Parkour-Strecke über die Dächer, Taste 3 in der Burg. Jedes Stück (`DachStueck`) ist für sich spielbar und beginnt bei 0, die Türme dazwischen (`turm.gd`) sind Kerker-Schächte. `kerker.gd` hängt alles mit `exit_transform()` aneinander. Nach einem 180°-Schacht läuft das nächste Stück unter dem vorigen zurück, dort muss Platz sein.
- `burg/burg_parts.gd` ist der Baukasten für Burgteile, `burg/burg.tscn` das spielbare Level. `main.tscn` bleibt die Greybox-Teststrecke.
- `world_bend.gd` biegt die sichtbare Welt, die Kollision bleibt flach. Damit sich alles mitbiegt: Teile und Lichter aus `BurgParts` nehmen (`box`, `glow`, `light`), kein StandardMaterial3D. Ohne den Knoten `Weltbiegung` ist eine Szene flach.
- `kammer/kammer.tscn` ist der Anfang jedes Laufs (Spiel starten im Titelbild): Veyras Runenkammer im Turm, der einzige Ort mit Cyan in der Umgebung. Das Tor führt in die Burg; Tod, Neustart und Ziele dort führen über `home_scene` (`main.gd`) zurück. Ein Sturz führt nur zum Checkpoint.
- `Interactable` ist jede Stelle zum Benutzen (E), mit Schwebetext.
