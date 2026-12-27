"""Baut Gegner und Boss als .glb (Blender als Python-Modul oder blender -b --python).

python build_enemies.py <AnimationLibrary_Godot_Standard.gltf> <mesh2motion-app> <Zielordner> [archer|knight|ronin|shogun|skeleton ...]
"""
import sys
from pathlib import Path

import bpy  # noqa: F401  (macht mathutils verfügbar)
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rig as rigs  # noqa: E402
from archer import ARCHER, ARCHER_CLIPS, archer  # noqa: E402
from common import B, CHEST, HEAD  # noqa: E402
from knight import KNIGHT, KNIGHT_CLIPS, knight  # noqa: E402
from parts import Kit  # noqa: E402
from ronin import RONIN, RONIN_CLIPS, ronin  # noqa: E402
from shogun import SHOGUN, SHOGUN_CLIPS, shogun  # noqa: E402
from skeleton import SKELETON, SKELETON_CLIPS, skeleton  # noqa: E402

FIGURES = {
    "ronin": (ronin, RONIN, RONIN_CLIPS, {"legs": 1.10, "arms": 1.04, "trunk": 0.96, "limb": 0.96}, 1.0,
              {HEAD: ((1, 0, 0), -4)}, "R"),
    "shogun": (shogun, SHOGUN, SHOGUN_CLIPS, {"legs": 1.02, "arms": 1.12, "shoulders": 1.45, "torso": 1.12, "limb": 1.45, "trunk": 1.35, "hands": 1.35}, 1.6,
               {B("L", "UpperArm"): ((0, 0, 1), -14), B("R", "UpperArm"): ((0, 0, 1), 14), CHEST: ((1, 0, 0), -6)}, "R"),
    "knight": (knight, KNIGHT, KNIGHT_CLIPS, {"legs": 1.10, "arms": 1.06, "shoulders": 1.18, "hands": 1.12}, 1.08,
               {B("L", "UpperArm"): ((0, 0, 1), -8), B("R", "UpperArm"): ((0, 0, 1), 6), CHEST: ((1, 0, 0), -4)}, "R"),
    "skeleton": (skeleton, SKELETON, SKELETON_CLIPS, {"legs": 1.06, "arms": 1.08}, 1.0, {}, "R"),
    "archer": (archer, ARCHER, ARCHER_CLIPS, {"legs": 1.10, "arms": 1.10}, 1.0, {}, "LR"),
}


def build(name, library, clips, out):
    make, palette, actions, shape, scale, posture, grip = FIGURES[name]
    rig, body = rigs.load(library)
    joints = rigs.reshape(rig, body, **shape)
    kit = Kit(palette)
    gone = [B("C", b) for b in ("Head", "Spine", "Chest", "Hips")] + [B(s, b) for s in "LR" for b in ("Foot", "ToeBase")]
    body.data.materials[0], body.data.materials[1] = kit.mats["suit"], kit.mats["joint"]
    while body.data.uv_layers:
        body.data.uv_layers.remove(body.data.uv_layers[0])
    if name == "knight":  # unter der Rüstung steckt kein Körper, nur die Panzerhandschuhe bleiben
        gone += [b.name for b in rig.data.bones if not any(f in b.name for f in ("Hand", *rigs.FINGER))]
    if name in ("skeleton", "archer"):
        gone = [b.name for b in rig.data.bones]
    rigs.drop_body(body, gone)
    make(kit, rig, body, joints)
    if body.data.vertices:
        kit._shade(body, (0.7, 1.0))
    kit.objects.insert(0, body)
    mesh = kit.join(name.capitalize())
    grow = Matrix.Scale(scale, 4)
    mesh.data.transform(grow)
    rig.data.transform(grow)
    mesh.modifiers.clear()
    mesh.modifiers.new("Armature", "ARMATURE").object = rig
    mesh.parent = rig
    rigs.animate(rig, {n: p * scale for n, p in joints.items()}, clips, actions, posture, grip)
    path = Path(out) / name / f"{name}.glb"
    path.parent.mkdir(parents=True, exist_ok=True)
    rigs.export(str(path), [rig, mesh])
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print(f"{path}: {tris} Dreiecke, {len(rig.data.bones)} Knochen, {len(actions)} Bewegungen, {path.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if len(args) < 3:
        sys.exit(__doc__)
    for figure in args[3:] or FIGURES:
        build(figure, args[0], Path(args[1]) / "static/assets/human/animations", args[2])
