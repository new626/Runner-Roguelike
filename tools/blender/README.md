# Mesh-Pipeline

Importiert Meshes (.glb .gltf .obj .fbx .stl .ply), räumt sie auf, reduziert sie, unwrappt sie neu und exportiert .glb. Ab Blender 4.0.

```
blender -b --python tools/blender/mesh_pipeline.py -- figur.glb -o assets/models --height 1.8
```

Statt einer Datei geht auch ein Ordner. `--tris` setzt die Obergrenze für Dreiecke (Standard 15000), alle Optionen zeigt `-- --help`.

Alte Texturen und Materialien fallen weg, weil sie nicht zu den neuen UVs passen. Texturiert wird danach.
