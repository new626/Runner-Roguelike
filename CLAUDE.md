# Runner-Roguelike

3D-Action-Roguelite für PC, Verfolgerkamera, Fokus Nahkampf. Godot 4.8 mit GDScript (Arbeitsannahme).

## Ordner-Map

Lies nur den Ordner zu deinem Thema. Seine `CLAUDE.md` lädt von selbst, sobald du dort eine Datei öffnest; bevor du die erste Datei in einem Ordner anlegst, lies sie selbst.

| Thema | Ordner |
|---|---|
| Laufen, Sprung, Wallrun, Dash, State Machine | `player/` |
| Verfolgerkamera, 180°-Drehung | `camera/` |
| Hitboxen, Kombos, Parry, Lock-on, Hit-Stop | `combat/` |
| Gegner und Bosse | `enemies/` |
| Räume, Generator, Übergänge, Arenen, Testlevel | `levels/` |
| Run-Ablauf, Meta-Fortschritt, Speichern | `meta/` |
| HUD und Menüs | `ui/` |
| Toon, Outline, Weltbiegung | `shaders/` |
| Modelle, Animationen, Texturen, Audio | `assets/` |
| Blender-Skripte | `tools/blender/` |
| Heldenfigur bauen (Outfit, Bewegungen) | `tools/hero/` |
| Bau-Skript für Gegner und Bosse | `tools/enemies/` |
| Automatische Tests | `tests/` |
| Offene Entscheidungen | `docs/offen.md` |

## Regeln

- Skript, Szene und Resource eines Themas liegen zusammen in seinem Ordner. Neuer Ordner heißt neue Zeile in der Map.
- Erst mit Grep suchen, dann nur die passende Stelle lesen. Ein Skript hat eine Aufgabe und bleibt unter etwa 300 Zeilen.
- Nicht lesen: `.godot/`, `*.import`, `*.uid`, `*.glb` und große `.tscn` am Stück.
- Tests: `godot --headless --fixed-fps 60 --path . --script tests/run_tests.gd 2>&1 | tail -n 40`. Auch Ausgaben von Blender und Exporten so kürzen.
- Burg-Durchlauf: `tests/run_burg_test.gd`, Kerker mit 90°-Schächten: `tests/run_kerker_test.gd`, Dachstrecke: `tests/run_daecher_test.gd` (Zusätze `oben`, `schwung`, `hart`), gleicher Aufruf. `-- schwung` am Ende prüft die Burg mit vollem Tempo.
- `*.import` und `*.uid` werden committet, `.godot/` und `build/` nicht.
- Regeln zu einem Thema gehören in die `CLAUDE.md` seines Ordners, höchstens 30 Zeilen. Kein Verlauf, keine Aufgabenlisten, nichts, was der Code schon zeigt.
- Diese Datei bleibt unter 60 Zeilen und bindet nichts mit `@` ein, weil sie in jeder Sitzung geladen wird.
