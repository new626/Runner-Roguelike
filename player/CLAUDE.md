# Figur

- `CharacterBody3D` mit State Machine: Laufen, Sprung, Doppelsprung, Wallrun, Dash, Kampf.
- Kein Auto-Run. Der Spieler steuert Tempo und Richtung frei, auch seitlich; keine festen Spuren.
- Eingaben sind kamerarelativ (`camera/`).
- Sprünge haben Coyote-Time und Jump-Buffer.
- Der Dash macht kurz unverwundbar.
- Aussehen und Bewegungen: `player_visual.gd` wählt je Zustand einen Clip der Heldenfigur (`assets/models/veyra/`, Skript `hero.gd` aus `assets/models/hero/`). Neuer Schlag heißt neuer Eintrag in `ATTACKS`, abgestimmt auf das Trefferfenster.
- Bewegungswerte stehen in `movement_stats.tres`.
- Wallrun: dieselbe Wand zählt erst nach einer Landung oder einer anderen Wand wieder (`wall_normal`).
- Schwung (`momentum.gd`): Neue Moves rufen `momentum.gain()`, das Lauftempo kommt immer aus `player.run_speed()`. Strecken müssen mit und ohne vollen Schwung schaffbar sein.
- Rutschen: Kollision 0,9 m statt 1,8 m hoch (`is_low`). Aufgestanden wird erst, wenn `can_stand()` stimmt, auch nach einem Treffer. Durchgänge zum Rutschen haben 1,1 m Höhe.
- Treffer kommen über `take_hit()` (Zustand Hurt, danach kurz geschützt). Nach dem Tod geht es in die Startkammer, ohne `home_scene` an den letzten Checkpoint (`main.gd`); `respawned` weckt auch die Gegner neu.
