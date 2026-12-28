# HUD und Menüs

- Das Spiel heißt vorerst „Noxaris: Beyond the Veil“. `title.tscn` ist die Startszene, `main.gd` hängt `pause_menu.tscn` in jedes spielbare Level.
- Look: dunkler Stein mit cyanfarbenen Rissen nach Tobias' Bildern in `art/`, Schrift Cinzel. Alles Gemeinsame steht in `menu_theme.tres`, neue Punkte sind `RuneButton`, neue Fenster ein `RuneFrame`.
- Das Logo ist fast schwarz und braucht hellen Nebel oder Mond dahinter.
- Den ausgewählten Punkt markieren Runensterne und Schein, keine Steinleiste (Tobias).
- Steinrahmen nur in Menüs, nicht beim Laufen, damit nichts ablenkt.
- Jedes Menü geht mit Maus, Tastatur und Gamepad: beim Öffnen einen Punkt fokussieren, `ui_cancel` führt zurück.
- Neue Einstellung: Wert in `meta/game_settings.gd`, Zeile in `settings_menu.tscn`.
- `application/config/custom_user_dir_name` in `project.godot` zeigt auf den alten Projektnamen. Nicht ändern, sonst ist der Spielstand weg.
