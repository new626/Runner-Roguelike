# Shader

- Anime-Look: Toon-Shading, Outline als Inverted Hull, Rim Light, Bloom.
- Weltbiegung: jeder Shader für Dinge, die weiter als `bend_start` weg zu sehen sind, ruft `bend_vertex` aus `world_bend.gdshaderinc` auf. In der Nähe bleibt alles flach, auch Arenen.
- `toon.gdshaderinc` ist der gemeinsame Look, `outline.gdshader` hängt als `next_pass` daran (Vertexfarbe Rot = Linienstärke). Figuren setzen beides wie `assets/models/hero/hero.gd`.
- `stone.gdshader` für alles Gemauerte (mit `painted` die gemalten Texturen aus `assets/textures/burg/`), `ink_lines.gdshader` zieht die Konturen der Umgebung als Bildschirm-Quad an der Kamera.
