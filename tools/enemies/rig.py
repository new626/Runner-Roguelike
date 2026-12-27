"""Körper, Skelett und Bewegungen aus der CC0-Bibliothek laden und auf neue Proportionen bringen."""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hero"))
from glb import Reader  # noqa: E402
from retarget import BONES, inv, mul, retarget, source_globals  # noqa: E402

FINGER = ("Thumb", "Index", "Middle", "Ring", "Little")
_UAL = {"DEF-hips": "C_Hips", "DEF-spine.001": "C_Spine", "DEF-spine.002": "C_Chest", "DEF-spine.003": "C_UpperChest",
        "DEF-neck": "C_Neck", "DEF-head": "C_Head"}
for _s in "LR":
    for _a, _b in (("shoulder", "Shoulder"), ("upper_arm", "UpperArm"), ("forearm", "LowerArm"), ("hand", "Hand"),
                   ("thigh", "UpperLeg"), ("shin", "LowerLeg"), ("foot", "Foot"), ("toe", "ToeBase")):
        _UAL[f"DEF-{_a}.{_s}"] = f"{_s}_{_b}"
    for _b in FINGER:
        _a = {"Thumb": "thumb", "Little": "f_pinky"}.get(_b, "f_" + _b.lower())
        for _k in (1, 2, 3):
            _UAL[f"DEF-{_a}.0{_k}.{_s}"] = f"{_s}_{_b}{_k}"
RENAME = {k: "J_Bip_" + v for k, v in _UAL.items()}


def load(path):
    """Körper laden, Knochen wie beim Helden benennen, Blick nach +Y (im Spiel -Z). Linke Seite liegt bei -X."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(path), bone_heuristic="TEMPERANCE")
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH")
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    rig.animation_data_clear()
    for b in rig.data.bones:
        b.name = RENAME.get(b.name, b.name)
    turn = Matrix.Rotation(math.pi, 4, "Z")
    rig.data.transform(turn)
    body.data.transform(turn)
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()
        pb.rotation_mode = "QUATERNION"
    return rig, body


def _finger(n):
    return any(f in n for f in FINGER)


def reshape(rig, body, legs=1.0, arms=1.0, shoulders=1.0, torso=1.0, limb=1.0, trunk=1.0, hands=1.0):
    """Längen (legs, arms, shoulders, torso) und Dicken (limb, trunk) ändern. Gibt die neuen Gelenkpunkte zurück."""
    old = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in rig.data.bones}
    parent = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
    new = {}

    def factor(n):  # Faktor des Abstands Eltern-Gelenk -> dieses Gelenk
        if n.endswith(("LowerLeg", "Foot")):
            return legs
        if n.endswith(("LowerArm", "Hand")):
            return arms
        if n.endswith("UpperArm"):
            return shoulders
        if _finger(n):
            return hands
        if n.endswith(("Spine", "Chest", "Neck", "Shoulder")):
            return torso
        return 1.0

    lift = (old["J_Bip_L_UpperLeg"][0].z - old["J_Bip_L_Foot"][0].z) * (legs - 1)
    for b in rig.data.bones:
        n, p = b.name, parent[b.name]
        if p is None:
            new[n] = old[n][0].copy()
        else:
            new[n] = new[p] + (old[n][0] - old[p][0]) * factor(n)
            if n == "J_Bip_C_Hips":
                new[n].z += lift

    def tail(n):
        kids = [c for c in parent if parent[c] == n]
        length = (old[n][1] - old[n][0])
        if len(kids) == 1 or n.endswith("Hand"):
            return new[n] + length * (factor(kids[0]) if len(kids) == 1 else hands)
        return new[n] + length

    # Haut mitziehen
    maps = {}
    for n in old:
        axis = (old[n][1] - old[n][0]).normalized()
        long = (tail(n) - new[n]).length / max((old[n][1] - old[n][0]).length, 1e-6)
        thick = hands if _finger(n) or n.endswith("Hand") else trunk if n.endswith(("Spine", "Chest", "Hips")) else limb
        if n.endswith(("Foot", "ToeBase", "Head")):
            thick = 1.0
        maps[n] = (axis, long, thick)
    groups = {g.index: g.name for g in body.vertex_groups}
    for v in body.data.vertices:
        out, total = Vector(), 0
        for g in v.groups:
            n = groups[g.group]
            if n not in maps or g.weight == 0:
                continue
            axis, long, thick = maps[n]
            rel = v.co - old[n][0]
            a = axis * rel.dot(axis)
            out += (new[n] + a * long + (rel - a) * thick) * g.weight
            total += g.weight
        if total:
            v.co = out / total

    tails = {n: tail(n) for n in old}
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        eb.use_connect = False
    for eb in rig.data.edit_bones:
        z = eb.z_axis.copy()
        eb.head, eb.tail = new[eb.name], tails[eb.name]
        eb.align_roll(z)
    bpy.ops.object.mode_set(mode="OBJECT")
    return {n: new[n].copy() for n in new}


def add_chain(rig, name, points, parent):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    names, last = [], rig.data.edit_bones[parent]
    for i in range(len(points) - 1):
        eb = rig.data.edit_bones.new(f"{name}_{i + 1}")
        eb.head, eb.tail = points[i], points[i + 1]
        eb.parent = last
        last = eb
        names.append(eb.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    return names


def animate(rig, joints, folder, clips, posture=None, grip=None):
    """clips: {Name: (Datei, Start, Ende, "loop"|"pin"|"", Tempo)}. posture: {Knochen: (Achse, Grad)} im Figurenraum
    (glTF: x rechts, y oben, -z vorn). grip: Knochen, deren Finger in jedem Clip geschlossen bleiben."""
    folder = Path(folder)
    pos = {n: np.array([p.x, p.z, -p.y]) for n, p in joints.items()}
    parents = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
    rest = source_globals(Reader(folder / "rest-pose.glb"))
    held = [b for b in BONES for s in (grip or ()) if b.startswith(f"J_Bip_{s}_") and _finger(b)]
    fist = retarget(Reader(folder / "idle-sword.glb"), rest, parents, pos)[1]
    if "L" in (grip or ()):  # die Quelle hält nur rechts ein Schwert: Griff spiegeln
        for b in held:
            if "_L_" in b:
                fist[b] = fist[b.replace("_L_", "_R_")] * [1, -1, -1, 1]
    rig.animation_data_create()
    for name, (clip, start, end, mode, speed) in clips.items():
        t, rots, hips = retarget(Reader(folder / f"{clip}.glb"), rest, parents, pos, start=start, end=end,
                                 inplace=mode == "loop")
        if mode == "pin":
            hips[:, [0, 2]] = pos["J_Bip_C_Hips"][[0, 2]]
        frames = np.asarray(t) * 30 / speed
        action = bpy.data.actions.new(name + ("-loop" if mode == "loop" else ""))
        slot = action.slots.new(id_type="OBJECT", name="Rig")
        bag = action.layers.new("Layer").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
        for b, q in rots.items():
            if b in held:
                q = np.repeat(fist[b][:1], len(t), 0)
            if posture and b in posture:
                axis, deg = posture[b]
                h = math.radians(deg) / 2
                q = mul(np.append(np.array(axis) * math.sin(h), math.cos(h)), q)
            r = rig.data.bones[b].matrix_local.to_quaternion()
            r = np.array([r.x, r.y, r.z, r.w])
            q = np.stack([q[:, 0], -q[:, 2], q[:, 1], q[:, 3]], 1)  # glTF -> Blender
            q = mul(mul(inv(r), q), r)
            _keys(bag, b, "rotation_quaternion", frames, q[:, [3, 0, 1, 2]])
        d = hips - pos["J_Bip_C_Hips"]
        m = np.array(rig.data.bones["J_Bip_C_Hips"].matrix_local.to_3x3())
        _keys(bag, "J_Bip_C_Hips", "location", frames, np.stack([d[:, 0], -d[:, 2], d[:, 1]], 1) @ m)
        track = rig.animation_data.nla_tracks.new()
        track.name = action.name
        strip = track.strips.new(action.name, 0, action)
        strip.action_slot = slot
        track.mute = True


def _keys(bag, bone, prop, frames, values):
    for i in range(values.shape[1]):
        fc = bag.fcurves.new(f'pose.bones["{bone}"].{prop}', index=i)
        fc.keyframe_points.add(len(frames))
        fc.keyframe_points.foreach_set("co", np.stack([frames, values[:, i]], 1).ravel())
        fc.keyframe_points.foreach_set("interpolation", [1] * len(frames))  # linear
        fc.update()


def drop_body(body, bones):
    """Hautpunkte entfernen, die überwiegend an diesen Knochen hängen (werden von Rüstung ersetzt)."""
    import bmesh
    idx = {body.vertex_groups[b].index for b in bones}
    bm = bmesh.new()
    bm.from_mesh(body.data)
    layer = bm.verts.layers.deform.active
    kill = [v for v in bm.verts if sum(w for g, w in v[layer].items() if g in idx) > 0.6]
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(body.data)
    bm.free()


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animation_mode="NLA_TRACKS",
                              export_vertex_color="ACTIVE", export_optimize_animation_size=True, export_yup=True)
