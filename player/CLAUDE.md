# Figur

- `CharacterBody3D` mit State Machine: Laufen, Sprung, Doppelsprung, Wallrun, Dash, Kampf.
- Kein Auto-Run. Der Spieler steuert Tempo und Richtung frei, auch seitlich; keine festen Spuren.
- Eingaben sind kamerarelativ (`camera/`).
- Sprünge haben Coyote-Time und Jump-Buffer.
- Der Dash macht kurz unverwundbar.
- Figur austauschen: Inhalt von `Visual/Model` in `player.tscn` ersetzen, Füße auf y = 0, Blick nach -Z. Animationen hängen an `player.state.name`, `velocity` und den Signalen `jumped`, `landed`; danach `motion_strength` in `Visual` senken.
- Bewegungswerte stehen in `movement_stats.tres`.
