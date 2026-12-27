"""Bausteine für Rüstungsteile: Platten, Körper, Röhren, Stoffbahnen. Jedes Teil trägt seine Knochengewichte."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

V = Vector


class Kit:
    """Sammelt Teile und verbindet sie am Ende zu einem Mesh mit Gewichten."""

    def __init__(self, palette):
        self.objects = []
        self.mats = {}
        for name, color in palette.items():
            mat = bpy.data.materials.new(name)
            mat.use_nodes = True
            r, g, b = (int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))
            lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)]
            mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin, 1)
            self.mats[name] = mat

    def add(self, verts, faces, mat, weights, solid=0.0, bevel=0.0, face_mats=None, shade=(0.7, 1.0), segments=2):
        """weights: Knochenname, oder Funktion (Index) -> {Knochen: Gewicht}. shade: Helligkeit unten/oben, landet in UV.y."""
        mesh = bpy.data.meshes.new("part")
        mesh.from_pydata([tuple(v) for v in verts], [], faces)
        names = [mat] + sorted({m for m in (face_mats or []) if m != mat})
        for n in names:
            mesh.materials.append(self.mats[n])
        if face_mats:
            for poly, m in zip(mesh.polygons, face_mats):
                poly.material_index = names.index(m)
        obj = bpy.data.objects.new("part", mesh)
        bpy.context.collection.objects.link(obj)
        for i in range(len(verts)):
            w = {weights: 1.0} if isinstance(weights, str) else weights(i)
            for bone, value in w.items():
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                group.add([i], value, "REPLACE")
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        if solid:
            m = obj.modifiers.new("solid", "SOLIDIFY")
            m.thickness, m.offset = solid, 0
        if bevel:
            m = obj.modifiers.new("bevel", "BEVEL")
            m.width, m.segments, m.limit_method, m.angle_limit = bevel, segments, "ANGLE", math.radians(38)
        for p in mesh.polygons:
            p.use_smooth = True
        m = obj.modifiers.new("normals", "WEIGHTED_NORMAL")
        m.keep_sharp = False
        self._apply(obj)
        self._shade(obj, shade)
        self.objects.append(obj)
        return obj

    @staticmethod
    def _apply(obj):
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        obj.modifiers.clear()
        obj.data = mesh

    @staticmethod
    def _shade(obj, shade):
        mesh = obj.data
        zs = [v.co.z for v in mesh.vertices]
        lo, span = min(zs), max(max(zs) - min(zs), 1e-4)
        uv = (mesh.uv_layers.active or mesh.uv_layers.new(name="UV")).data
        for loop in mesh.loops:
            co = mesh.vertices[loop.vertex_index].co
            z = (co.z - lo) / span
            uv[loop.index].uv = ((co.x + co.y) * 2.0, shade[0] + (shade[1] - shade[0]) * z)  # x nur für Pinselstruktur

    # --- Formen ---------------------------------------------------------

    def shell(self, a, b, up, rn, rs, ang, mat, bone, flare=((0, 1), (1, 1)), tip=0.0, solid=0.012, trim=None,
              trim_r=0.006, center=0.0, nu=14, nv=6, bevel=0.003, shade=(0.7, 1.0), ridge=0.0):
        """Gebogene Platte um die Achse a-b. ang: halber Öffnungswinkel in Grad, tip: Spitze am Ende b,
        ridge: Grat in der Mitte."""
        a, b, up = V(a), V(b), V(up)
        d = b - a
        length = d.length
        d.normalize()
        n = (up - d * up.dot(d)).normalized()
        s = d.cross(n)
        ang, center = math.radians(ang), math.radians(center)
        grid = []
        for j in range(nv + 1):
            for i in range(nu + 1):
                k = i / nu * 2 - 1
                t = center + ang * k
                v = j / nv
                f = _lerp(flare, v)
                bump = 1 + ridge * max(0, 1 - abs(k) * 2.5)
                along = v * (length + tip * (1 - abs(k) ** 1.3))
                grid.append(a + d * along + (n * math.cos(t) * rn + s * math.sin(t) * rs) * f * bump)
        w = nu + 1
        faces = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nv) for i in range(nu)]
        self.add(grid, faces, mat, bone, solid, bevel, shade=shade)
        if trim:
            closed = ang > math.pi - 1e-3
            edge = [nv * w + i for i in range(w)]
            if closed:
                self.tube([grid[i] for i in edge], trim_r, trim, bone, closed=False, n=6)
            else:
                border = ([i for i in range(w)] + [j * w + nu for j in range(1, nv + 1)]
                          + edge[-2::-1] + [j * w for j in range(nv - 1, 0, -1)])
                self.tube([grid[i] for i in border], trim_r, trim, bone, closed=True, n=6)

    def loft(self, sections, mat, weights, n=28, power=2.3, cap=True, bevel=0.0, solid=0.0, shade=(0.7, 1.0), sub=1,
             axis="z"):
        """sections: (Höhe, cx, cy, rx, ry). power > 2 macht den Querschnitt eckiger. weights wie in add, oder
        Funktion (Höhe) -> dict über weights=('h', f)."""
        rows = _smooth(sections, sub) if sub > 1 else sections
        verts, heights = [], []
        for h, cx, cy, rx, ry in rows:
            for i in range(n):
                t = 2 * math.pi * i / n
                c, s = math.cos(t), math.sin(t)
                x = cx + rx * math.copysign(abs(c) ** (2 / power), c)
                y = cy + ry * math.copysign(abs(s) ** (2 / power), s)
                verts.append(V((x, y, h)) if axis == "z" else V((x, h, y)))
                heights.append(h)
        faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i)
                 for j in range(len(rows) - 1) for i in range(n)]
        if cap:
            faces += [tuple(range(n)), tuple((len(rows) - 1) * n + i for i in range(n))]
        wf = weights
        if isinstance(weights, tuple):
            wf = lambda i: weights[1](heights[i])
        self.add(verts, faces, mat, wf, solid, bevel, shade=shade)

    def tube(self, pts, radius, mat, weights, n=8, closed=False, flat=1.0, up=(0, 0, 1), shade=(0.8, 1.0)):
        """Röhre entlang von Punkten. radius: Zahl oder Liste; flat < 1 drückt sie platt."""
        pts = [V(p) for p in pts]
        count = len(pts)
        radii = radius if isinstance(radius, (list, tuple)) else [radius] * count
        verts = []
        last = None
        for k, p in enumerate(pts):
            nxt = pts[(k + 1) % count] if closed else pts[min(k + 1, count - 1)]
            prv = pts[k - 1] if closed else pts[max(k - 1, 0)]
            d = (nxt - prv).normalized()
            ref = last or V(up)
            side = d.cross(ref)
            if side.length < 1e-3:
                side = d.cross(V((1, 0, 0.1)))
            side.normalize()
            top = side.cross(d)
            last = top
            for i in range(n):
                t = 2 * math.pi * i / n
                verts.append(p + side * math.cos(t) * radii[k] + top * math.sin(t) * radii[k] * flat)
        rings = count if closed else count - 1
        faces = [(k * n + i, k * n + (i + 1) % n, ((k + 1) % count) * n + (i + 1) % n, ((k + 1) % count) * n + i)
                 for k in range(rings) for i in range(n)]
        if not closed:
            faces += [tuple(range(n)), tuple((count - 1) * n + i for i in range(n))]
        wf = weights
        if callable(weights):
            wf = lambda i: weights((i // n) / (count - 1))
        self.add(verts, faces, mat, wf, shade=shade)

    def plate(self, outline, thick, matrix, mat, bone, bevel=0.003, shade=(0.7, 1.0)):
        """Flache Platte aus einem 2D-Umriss in der XZ-Ebene von matrix."""
        n = len(outline)
        m = matrix if isinstance(matrix, Matrix) else Matrix(matrix)
        verts = [m @ V((x, s * thick / 2, z)) for s in (-1, 1) for x, z in outline]
        faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        self.add(verts, faces, mat, bone, 0, bevel, shade=shade)

    def cloth(self, pts, widths, side, mat, bones, trim=None, solid=0.006, bend=0.0, cols=10, sub=4, root=None,
              shade=(0.55, 1.0), notch=0.0, rag=0.0):
        """Stoffbahn entlang der Kette pts; jedes Kettenglied hat einen Knochen. trim färbt den Rand, rag zerfetzt
        den Saum um bis zu diese Länge."""
        pts = [V(p) for p in pts]
        side = V(side).normalized()
        rows = (len(pts) - 1) * sub
        verts, params = [], []
        for r in range(rows + 1):
            s = r / sub
            k = min(int(s), len(pts) - 2)
            p = pts[k].lerp(pts[k + 1], s - k)
            width = _lerp([(i / (len(widths) - 1), w) for i, w in enumerate(widths)], r / rows)
            d = (pts[k + 1] - pts[k]).normalized()
            normal = side.cross(d).normalized()
            for c in range(cols + 1):
                x = c / cols * 2 - 1
                fold = math.sin(x * math.pi * 2.0) * 0.008 * r / rows
                tear = (0.55 + 0.45 * math.sin(c * 12.9)) if c % 2 else 0.12 * math.sin(c * 7.3)
                drop = d * (notch * abs(x) - rag * tear) * (r / rows) ** 3
                verts.append(p + side * x * width / 2 + normal * (bend * x * x + fold) + drop)
                params.append(s)
        w = cols + 1
        faces, fm = [], []
        for r in range(rows):
            for c in range(cols):
                faces.append((r * w + c, r * w + c + 1, (r + 1) * w + c + 1, (r + 1) * w + c))
                fm.append(trim if trim and (c in (0, cols - 1) or r == rows - 1) else mat)

        def weight(i):
            s = params[i]
            k = min(int(s), len(bones) - 1)
            f = s - k
            prev = bones[k - 1] if k else (root or bones[0])
            blend = max(0.0, 0.5 - f)  # weicher Übergang am Gelenk
            return {bones[k]: 1.0} if prev == bones[k] or blend == 0 else {bones[k]: 1 - blend, prev: blend}

        self.add(verts, faces, mat, weight, solid, 0, face_mats=fm, shade=shade)

    def grid(self, fn, us, vs, mat, bone, solid=0.006, shade=(0.7, 1.0)):
        """Fläche aus fn(u, v) -> Punkt, z. B. für Masken."""
        verts = [fn(u, v) for v in vs for u in us]
        w = len(us)
        faces = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i)
                 for j in range(len(vs) - 1) for i in range(w - 1)]
        self.add(verts, faces, mat, bone, solid, shade=shade)

    def broken(self, fn, lo, hi, mat, bone, solid=0.012, trim=None, trim_r=0.005, nu=40, nv=6, closed=False,
               shade=(0.6, 1.0), inner=None):
        """Platte mit Bruchkanten: fn(u, v) -> Punkt, u von -1 bis 1. lo und hi sind Kanten als [(u, v), ...];
        ihre Ecken bleiben scharf. inner: Material einer zweiten Schale, die von innen leuchtet."""
        us = sorted({round(-1 + 2 * i / nu, 5) for i in range(nu + 1)} | {round(u, 5) for u, _ in lo + hi})
        verts = [fn(u, _lerp(lo, u) + (_lerp(hi, u) - _lerp(lo, u)) * j / nv) for j in range(nv + 1) for u in us]
        w = len(us)
        faces = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nv) for i in range(w - 1)]
        self.add(verts, faces, mat, bone, solid, 0.002, shade=shade)
        if inner:
            axis = sum(verts, V()) / len(verts)
            self.add([p + (V((axis.x, axis.y, p.z)) - p) * 0.09 for p in verts], faces, inner, bone, 0.002)
        if trim:
            for j in (0, nv):
                self.tube(verts[j * w:(j + 1) * w - closed], trim_r, trim, bone, closed=closed, n=6)
            if not closed:
                for i in (0, w - 1):
                    self.tube([verts[j * w + i] for j in range(nv + 1)], trim_r, trim, bone, n=6)

    def crack(self, fn, path, mat, bone, r=0.006):
        """Leuchtender Riss auf der Fläche fn, läuft an beiden Enden spitz aus."""
        pts = []
        for (u0, v0), (u1, v1) in zip(path, path[1:]):
            pts += [fn(u0 + (u1 - u0) * k / 3, v0 + (v1 - v0) * k / 3, 0.007) for k in range(3)]
        pts.append(fn(*path[-1], 0.007))
        n = len(pts) - 1
        self.tube(pts, [r * (0.15 + 0.85 * math.sin(math.pi * min(max(i / n, 0.03), 0.97))) for i in range(n + 1)], mat, bone, n=6)

    def patch(self, fn, outline, mat, bone, rise=0.004, solid=0.005):
        """Umriss in (u, v) auf der Fläche fn auflegen (Augen, Zeichen)."""
        pts = [fn(u, v) for u, v in outline]
        mid = sum(pts, V()) / len(pts)
        normal = V()
        for p, q in zip(pts, pts[1:] + pts[:1]):
            normal += (p - mid).cross(q - mid)
        normal.normalize()
        if normal.y < 0:  # Masken blicken nach +Y
            normal = -normal
        n = len(pts)
        verts = [p + normal * rise for p in pts] + [mid + normal * (rise + 0.002)]
        self.add(verts, [(i, (i + 1) % n, n) for i in range(n)], mat, bone, solid)

    def join(self, name):
        with bpy.context.temp_override(active_object=self.objects[0], selected_editable_objects=self.objects,
                                       selected_objects=self.objects):
            bpy.ops.object.join()
        self.objects[0].name = name
        return self.objects[0]


def _lerp(stops, v):
    for (v0, a), (v1, b) in zip(stops, stops[1:]):
        if v <= v1:
            return a + (b - a) * (v - v0) / max(v1 - v0, 1e-6)
    return stops[-1][1]


def _smooth(rows, sub):
    """Catmull-Rom zwischen den Querschnitten."""
    out = []
    for k in range(len(rows) - 1):
        p0, p1, p2, p3 = rows[max(k - 1, 0)], rows[k], rows[k + 1], rows[min(k + 2, len(rows) - 1)]
        for s in range(sub):
            t = s / sub
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                    + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(tuple(rows[-1]))
    return out


def around(a, b, up, rn, rs, ang, center=0.0, flare=((0, 1), (1, 1)), ridge=0.0):
    """Wie Kit.shell, aber als Funktion (u, v, Abstand) -> Punkt für broken und crack."""
    a, b, up = V(a), V(b), V(up)
    d = b - a
    n = (up - d * up.dot(d) / d.length_squared).normalized()
    s = d.normalized().cross(n)

    def fn(u, v, out=0.0):
        t = math.radians(center + ang * u)
        f = _lerp(flare, v) * (1 + ridge * max(0, 1 - abs(u) * 2.5))
        return a + d * v + (n * math.cos(t) * rn + s * math.sin(t) * rs) * f + (n * math.cos(t) + s * math.sin(t)) * out
    return fn


def curve(points, count=16):
    """Weiche Kurve durch Punkte."""
    sub = max(1, count // (len(points) - 1))
    return [V(p) for p in _smooth([tuple(p) for p in points], sub)]
