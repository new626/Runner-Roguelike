# Gegner bauen

- `python build_enemies.py <AnimationLibrary_Godot_Standard.gltf> <mesh2motion-app> ../../assets/models [Figur]`, braucht `pip install bpy==5.3.1`. Quellen stehen in `assets/models/<Figur>/QUELLEN.md`.
- `parts.py` macht Formen, `rig.py` Proportionen und Bewegungen (nutzt `tools/hero/glb.py` und `retarget.py`), `common.py` Beine, Maskenform und Schwert. Jede Figur hat ihre eigene Datei (`ronin.py`, `shogun.py`).
- Im Skript blickt die Figur nach +Y, ihre linke Seite liegt bei -X. Sie steht in T-Pose.
- Knochen heißen wie beim Helden (`J_Bip_…`). Ketten `Sash`, `Coat`, `Mane` schwingen in `enemies/enemy_model.gd`, `Blade_1` ist die Klinge.
- Leuchtfarbe der Gegner ist Pink oder Orange, Cyan gehört dem Helden.
