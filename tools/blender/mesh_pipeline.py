"""Mesh-Pipeline für den Runner: importieren, aufräumen, UV-unwrappen, als .glb exportieren.

Aufruf (alles nach "--" geht an dieses Skript):

    blender -b --python mesh_pipeline.py -- INPUT [INPUT ...] [Optionen]

INPUT ist eine Datei (.glb .gltf .obj .fbx .stl .ply) oder ein Ordner davon.
Läuft ab Blender 4.0. Alle Optionen: ... -- --help
"""

import argparse
import math
import sys
import traceback
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

IMPORTERS = {
    ".glb": lambda p: bpy.ops.import_scene.gltf(filepath=p),
    ".gltf": lambda p: bpy.ops.import_scene.gltf(filepath=p),
    ".fbx": lambda p: bpy.ops.import_scene.fbx(filepath=p),
    ".obj": lambda p: bpy.ops.wm.obj_import(filepath=p),
    ".ply": lambda p: bpy.ops.wm.ply_import(filepath=p),
    # Der neue STL-Importer kam erst mit Blender 4.2.
    ".stl": lambda p: (
        bpy.ops.wm.stl_import(filepath=p)
        if bpy.app.version >= (4, 2, 0)
        else bpy.ops.import_mesh.stl(filepath=p)
    ),
}


def parse_args(argv):
    parser = argparse.ArgumentParser(
        prog="blender -b --python mesh_pipeline.py --",
        description="Mesh importieren, aufräumen, UV-unwrappen und als .glb exportieren.",
    )
    parser.add_argument("inputs", nargs="+", type=Path, metavar="INPUT",
                        help="Mesh-Datei oder Ordner mit Mesh-Dateien")
    parser.add_argument("-o", "--out", type=Path, default=Path("export"),
                        help="Zielordner (Standard: ./export)")
    parser.add_argument("--tris", type=int, default=15000,
                        help="Obergrenze für Dreiecke, 0 = nicht reduzieren (Standard: 15000)")
    parser.add_argument("--height", type=float, default=0.0,
                        help="Zielhöhe in Metern, 0 = Größe behalten (Standard: 0)")
    parser.add_argument("--merge", type=float, default=0.00001,
                        help="Punkte verschmelzen, Abstand relativ zur Modellgröße (Standard: 0.00001)")
    parser.add_argument("--min-part", type=float, default=0.01,
                        help="Lose Teile unter diesem Anteil der Modellgröße entfernen, "
                             "0 = alle behalten (Standard: 0.01)")
    parser.add_argument("--remesh", type=int, default=300,
                        help="Unsaubere Meshes mit so vielen Voxeln entlang der längsten Seite "
                             "neu aufbauen, 0 = aus (Standard: 300)")
    parser.add_argument("--fill-holes", type=int, default=32,
                        help="Löcher mit höchstens so vielen Kanten schließen, 0 = aus (Standard: 32)")
    parser.add_argument("--uv-angle", type=float, default=66.0,
                        help="Winkelgrenze für UV-Inseln in Grad (Standard: 66)")
    parser.add_argument("--uv-margin", type=float, default=0.002,
                        help="Abstand zwischen UV-Inseln, Anteil der Textur (Standard: 0.002)")
    return parser.parse_args(argv)


def collect_files(inputs):
    files = []
    for path in inputs:
        if path.is_dir():
            files += sorted(p for p in path.iterdir() if p.suffix.lower() in IMPORTERS)
        else:
            files.append(path)
    return files


def import_joined(path):
    """Importiert die Datei und liefert die Geometrie aller Meshes als ein bmesh.

    Übernommen werden nur Punkte und Flächen in Weltkoordinaten. Alte UVs,
    Normalen und Materialien passen nach Reduktion und neuem Unwrap nicht mehr.
    """
    if path.suffix.lower() not in IMPORTERS:
        raise ValueError(f"Format {path.suffix!r} wird nicht unterstützt")
    if not path.is_file():
        raise FileNotFoundError("Datei nicht gefunden")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    IMPORTERS[path.suffix.lower()](str(path.resolve()))
    # Matrizen und ausgewertete Meshes sind erst nach dem Update aktuell.
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()

    verts, faces = [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        mesh = obj.evaluated_get(depsgraph).data
        matrix = obj.matrix_world
        offset = len(verts)
        verts += [matrix @ v.co for v in mesh.vertices]
        flip = matrix.determinant() < 0
        for poly in mesh.polygons:
            face = [offset + i for i in poly.vertices]
            faces.append(face[::-1] if flip else face)
    if not faces:
        raise ValueError("Datei enthält keine Flächen")

    mesh = bpy.data.meshes.new("import")
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    return bm


def bounds(verts):
    lo = Vector(min(v.co[i] for v in verts) for i in range(3))
    hi = Vector(max(v.co[i] for v in verts) for i in range(3))
    return lo, hi


def size_of(verts):
    lo, hi = bounds(verts)
    return (hi - lo).length


def loose_parts(bm):
    seen = set()
    for start in bm.verts:
        if start in seen:
            continue
        seen.add(start)
        part, stack = [], [start]
        while stack:
            vert = stack.pop()
            part.append(vert)
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                if other not in seen:
                    seen.add(other)
                    stack.append(other)
        yield part


def remove_debris(bm, dist):
    """Entartete Flächen sowie Kanten und Punkte ohne Fläche entfernen."""
    bmesh.ops.dissolve_degenerate(bm, dist=dist, edges=bm.edges[:])
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")


def clean(bm, args):
    size = size_of(bm.verts)
    if size == 0:
        raise ValueError("Mesh hat keine Ausdehnung")
    dist = size * args.merge

    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=dist)
    remove_debris(bm, dist * 0.1)

    if args.fill_holes:
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary],
                             sides=args.fill_holes)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def open_edges(bm):
    return sum(not e.is_manifold for e in bm.edges)


def remesh(obj, resolution):
    """Geschlossene Hülle neu aufbauen.

    Hunyuan3D liefert innere Wände, also Kanten mit drei und mehr Flächen.
    Decimate zerreißt solche Meshes und verfehlt die Zielzahl.
    """
    modifier = obj.modifiers.new("Remesh", "REMESH")
    modifier.mode = "VOXEL"
    modifier.voxel_size = max(obj.dimensions) / resolution
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def remove_small_parts(obj, min_part):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    limit = size_of(bm.verts) * min_part
    small = [part for part in loose_parts(bm) if size_of(part) < limit]
    bmesh.ops.delete(bm, geom=[v for part in small for v in part], context="VERTS")
    if not bm.faces:
        raise ValueError("Nach dem Aufräumen ist keine Fläche übrig")
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()
    return len(small)


def make_object(bm, name):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    # Nur das fertige Objekt soll in der Szene und damit im Export sein.
    for other in list(bpy.data.objects):
        if other != obj:
            bpy.data.objects.remove(other)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    return obj


def decimate(obj, target):
    count = len(obj.data.polygons)
    if not target or count <= target:
        return
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = target / count
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    remove_debris(bm, size_of(bm.verts) * 1e-6)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()


def place(obj, height):
    """Ursprung unten mittig, optional auf Zielhöhe skalieren (Blender: Z ist oben)."""
    lo, hi = bounds(obj.data.vertices)
    scale = 1.0
    if height:
        if hi.z - lo.z <= 0:
            raise ValueError("Mesh ist flach, --height ist nicht möglich")
        scale = height / (hi.z - lo.z)
    base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    obj.data.transform(Matrix.Scale(scale, 4) @ Matrix.Translation(-base))


def unwrap(obj, args):
    obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(args.uv_angle),
                             island_margin=args.uv_margin,
                             margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")


def finish(obj):
    # Weiche Normalen: harte Kanten würden die Inverted-Hull-Outline aufreißen.
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    material = bpy.data.materials.new(obj.name)
    if bpy.app.version < (5, 0, 0):
        material.use_nodes = True  # ab 5.0 immer aktiv
    shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 1.0
    obj.data.materials.append(material)


def process(path, target, args):
    bm = import_joined(path)
    before = sum(len(f.verts) - 2 for f in bm.faces)
    clean(bm, args)
    dirty = args.remesh and open_edges(bm) > 0
    obj = make_object(bm, path.stem)
    if dirty:
        remesh(obj, args.remesh)
    removed = remove_small_parts(obj, args.min_part)
    decimate(obj, args.tris)
    place(obj, args.height)
    unwrap(obj, args)
    finish(obj)

    target.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB",
                              export_yup=True, export_animations=False)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    unclean = open_edges(bm)
    bm.free()
    x, y, z = obj.dimensions
    print(f"[pipeline] OK {path.name} -> {target}: {before} -> {len(obj.data.polygons)} Dreiecke, "
          f"{removed} lose Teile entfernt, {'Hülle neu aufgebaut, ' if dirty else ''}"
          f"{unclean} offene/unsaubere Kanten, "
          f"{x:.2f} x {y:.2f} x {z:.2f} m (B x T x H)")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    args = parse_args(argv)
    files = collect_files(args.inputs)
    if not files:
        print("[pipeline] Keine Mesh-Dateien gefunden")
        return 1

    failed, written = 0, set()
    for path in files:
        target = args.out.resolve() / f"{path.stem}.glb"
        try:
            if target in written:
                raise ValueError(f"{target.name} wurde in diesem Lauf schon geschrieben")
            if target == path.resolve():
                raise ValueError("Export würde die Eingabedatei überschreiben, anderes --out wählen")
            process(path, target, args)
            written.add(target)
        except Exception as error:
            failed += 1
            traceback.print_exc()
            print(f"[pipeline] FEHLER {path.name}: {error}")
    print(f"[pipeline] Fertig: {len(files) - failed} von {len(files)} exportiert")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
