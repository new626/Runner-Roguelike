"""Selbsttest: blender -b --python-exit-code 1 --python tools/blender/test_mesh_pipeline.py"""

import math
import sys
import tempfile
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import mesh_pipeline

with tempfile.TemporaryDirectory() as folder:
    source, target = Path(folder, "in.glb"), Path(folder, "out.glb")
    # Kugel mit Innenwand, wie sie Hunyuan3D liefert: Kanten mit mehr als zwei Flächen.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32)
    mesh = bpy.context.object.data
    ring = [v.index for v in mesh.vertices if abs(v.co.z) < 1e-5]
    ring.sort(key=lambda i: math.atan2(mesh.vertices[i].co.y, mesh.vertices[i].co.x))
    faces = [list(p.vertices) for p in mesh.polygons] + [ring]
    walled = bpy.data.meshes.new("walled")
    walled.from_pydata([v.co for v in mesh.vertices], [], faces)
    bpy.context.object.data = walled
    bpy.ops.export_scene.gltf(filepath=str(source))

    args = mesh_pipeline.parse_args([str(source), "--tris", "1000", "--height", "1.8"])
    mesh_pipeline.process(source, target, args)

    bm = mesh_pipeline.import_joined(target)
    mesh_pipeline.bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    lo, hi = mesh_pipeline.bounds(bm.verts)
    assert mesh_pipeline.open_edges(bm) == 0, "Hülle ist nicht geschlossen"
    assert 900 <= len(bm.faces) <= 1000, f"{len(bm.faces)} Dreiecke"
    assert abs(lo.z) < 1e-4 and abs(hi.z - 1.8) < 1e-3, f"Höhe {lo.z} bis {hi.z}"
    assert bm.calc_volume(signed=True) > 0, "Normalen zeigen nach innen"
print("[test] OK")
