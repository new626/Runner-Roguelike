# Level

- Räume sind Szenen mit Ein- und Ausgängen. Der Generator setzt sie zufällig zusammen; derselbe Seed ergibt denselben Run.
- Ein Übergang ist ein Fall nach unten. Er löst die 180°-Drehung in `camera/` aus.
- Welt: im Runenturm, gotische Dark Fantasy mit wenig Neon, keine moderne Stadt. Burg, Kerker, Untergrund, später auch Sumpf und Wüste.
- Leuchtfarben: Grün hilft (Absprungkanten, Wallrun-Wände), Rot tut weh, Magenta ist Verderbnis, Gold ist selten. Cyan gehört nur der Heldin.
- Wallrun-Wände sind heller als der übrige Stein, damit sich die Figur abhebt.
- `burg/burg_parts.gd` ist der Baukasten für Burgteile, `burg/burg.tscn` das spielbare Level. `main.tscn` bleibt die Greybox-Teststrecke.
- `kammer/kammer.tscn` ist die Startszene: Veyras Runenkammer im Turm, der einzige Ort mit Cyan in der Umgebung. Das Tor führt in die Burg; Tod, Neustart und Ziel dort führen über `home_scene` (`main.gd`) und `next_scene` (`goal.gd`) zurück. Ein Sturz führt nur zum Checkpoint.
- `Interactable` ist jede Stelle zum Benutzen (E), mit Schwebetext.
