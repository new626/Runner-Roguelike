# Shader

- Anime-Look: Toon-Shading, Outline als Inverted Hull, Rim Light, Bloom.
- Weltbiegung: jeder Shader für Dinge, die weiter als `bend_start` weg zu sehen sind, ruft `bend_vertex` aus `world_bend.gdshaderinc` auf. In der Nähe bleibt alles flach, auch Arenen.
- `toon.gdshaderinc` ist der gemeinsame Look, `outline.gdshader` hängt als `next_pass` daran (Vertexfarbe Rot = Linienstärke). Figuren setzen beides wie `assets/models/hero/hero.gd`.
- `stone.gdshader` für alles Gemauerte (mit `painted` die gemalten Texturen aus `assets/textures/burg/`), `ink_lines.gdshader` zieht die Konturen der Umgebung als Bildschirm-Quad an der Kamera.
- `mist.gdshader` ist Bodennebel und Nebelfall, Netze dafür baut `levels/burg/burg_mist.gd` (`ground`, `fall_line`, `fall_ring`, `sea`). Er liegt nie vor Absprungkanten oder Wallrun-Wänden.
- `moon_rays.gdshader` rechnet Mondstrahlen aus dem Tiefenbild. `moon_dir` muss zu `castle_sky.gdshader` passen.
- Fackeln (`BurgParts.torch`) werfen nur in der Nähe Schatten, sonst wird es zu teuer.
