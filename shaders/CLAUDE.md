# Shader

- Anime-Look: Toon-Shading, Outline als Inverted Hull, Rim Light, Bloom.
- Weltbiegung im Vertex-Shader nur außerhalb von Arenen, oder dort stark reduziert.
- `toon.gdshaderinc` ist der gemeinsame Look, `outline.gdshader` hängt als `next_pass` daran (Vertexfarbe Rot = Linienstärke). Figuren setzen beides wie `assets/models/hero/hero.gd`.
- `stone.gdshader` für alles Gemauerte (mit `painted` die gemalten Texturen aus `assets/textures/burg/`), `ink_lines.gdshader` zieht die Konturen der Umgebung als Bildschirm-Quad an der Kamera.
