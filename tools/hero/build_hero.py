"""Baut assets/models/hero/hero.glb aus einer CC0-Anime-Basis und CC0-Bewegungen.

  git clone --depth 1 https://github.com/madjin/vrm-samples
  git clone --depth 1 https://github.com/Mesh2Motion/mesh2motion-app
  python tools/hero/build_hero.py vrm-samples mesh2motion-app assets/models/hero/hero.glb

Braucht numpy und pillow. Einheiten in Metern, y oben, die Figur blickt nach -Z, rechts ist +X.
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from glb import Reader, Writer  # noqa: E402
from retarget import retarget, source_globals  # noqa: E402

CYAN, CRIMSON, HOT = (0.10, 0.85, 1.0), (0.80, 0.05, 0.16), (1.0, 0.25, 0.35)
INK, STEEL, WHITE_DARK, WHITE = (0.035, 0.04, 0.075), (0.17, 0.19, 0.28), (0.50, 0.55, 0.70), (0.95, 0.96, 1.0)

# Name im Spiel: (Clip, Start, Ende, Art). loop: Schleife; pin: Hüfte bleibt waagerecht stehen;
# air: Hüfte bleibt ganz stehen. Vorwärts- und Sprungbewegung macht im Spiel der CharacterBody.
CLIPS = {
    "idle": ("idle-sword", 0, None, "loop"), "run": ("run-anime", 0, None, "loop"), "sprint": ("sprint", 0, None, "loop"),
    "jog": ("jog", 0, None, "loop"), "walk": ("walk", 0, None, "loop"), "jump": ("ninjajump-start", 0, 0.45, ""),
    "air": ("ninjajump-idle", 0, None, "loop"), "land": ("ninjajump-land", 0, None, ""),
    "double_jump": ("backflip", 0.45, 1.6, "air"), "fall": ("freefall", 0, None, "loop"),
    "land_hero": ("land-three-point", 0.45, None, "pin"), "wall_run": ("wall-run", 0, None, "loop"),
    "dash": ("sword-dash-rm", 0.12, None, "pin"), "dodge_left": ("dodge-left", 0, None, ""),
    "dodge_right": ("dodge-right", 0, None, ""), "dodge_back": ("dodge-back", 0, None, ""),
    "roll": ("roll", 0, None, ""), "slide": ("slide", 0, None, "loop"), "slide_start": ("slide-start", 0, 0.45, ""),
    "attack_1": ("sword-regular-a", 0, None, ""), "attack_1_end": ("sword-regular-a-rec", 0, None, ""),
    "attack_2": ("sword-regular-b", 0, None, ""), "attack_2_end": ("sword-regular-b-rec", 0, None, ""),
    "attack_3": ("sword-regular-c", 0, None, ""), "combo": ("sword-regular-combo", 0, None, ""),
    "attack_air": ("sword-attack-air-vertical", 0, 1.4, ""), "parry": ("sword-block", 0, None, ""),
    "hit": ("hit-knockback", 0, None, ""), "death": ("death-a", 0, None, ""),
    "power_up": ("power-up", 0, None, ""), "victory": ("victory", 0, None, ""),
}
FACE_KEEP = {"Fcl_ALL_Angry": "angry", "Fcl_ALL_Joy": "joy", "Fcl_ALL_Surprised": "surprised", "Fcl_BRW_Angry": "brow_angry",
             "Fcl_EYE_Close": "blink", "Fcl_MTH_Angry": "mouth_angry", "Fcl_MTH_A": "mouth_open"}

SHORT = {"Brow": "brow", "Mouth": "mouth", "Iris": "iris", "Highlight": "highlight", "EyeWhite": "eyewhite",
         "Eyelash": "lash", "Eyeline": "eyeline", "Face_00_SKIN": "face", "Body": "skin", "Tops": "jacket",
         "Bottoms": "pants", "Shoes": "shoes", "HAIR": "hair"}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, a, b):
    return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * np.clip(t, 0, 1)[..., None]


def line(d, w):
    """Weiche Linie: 1 bei Abstand 0, 0 ab w."""
    return 1 - smooth(w * 0.6, w, np.abs(d))


def png(a):
    out = io.BytesIO()
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1")).save(out, "PNG", optimize=True)
    return out.getvalue()


def bake(size, tris, uv, pos):
    """Weltposition je Texel, damit sich Muster im Raum statt in der UV-Karte malen lassen."""
    w, h = size
    out = np.full((h, w, 3), np.nan)
    for t in tris:
        p = uv[t] % 1.0001 * [w, h] - 0.5
        x0, y0 = np.maximum(np.floor(p.min(0)).astype(int) - 2, 0)
        x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int) + 3, [w, h])
        d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if abs(d) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        a = ((p[1, 1] - p[2, 1]) * (X - p[2, 0]) + (p[2, 0] - p[1, 0]) * (Y - p[2, 1])) / d
        b = ((p[2, 1] - p[0, 1]) * (X - p[2, 0]) + (p[0, 0] - p[2, 0]) * (Y - p[2, 1])) / d
        c = 1 - a - b
        m = 2.0 / np.sqrt(abs(d))  # Rand mitnehmen, sonst blitzen Nähte
        inside = (a > -m) & (b > -m) & (c > -m)
        cell = out[y0:y1, x0:x1]
        core = (a >= 0) & (b >= 0) & (c >= 0)
        put = inside & (core | np.isnan(cell[..., 0]))
        cell[put] = (a[..., None] * pos[t[0]] + b[..., None] * pos[t[1]] + c[..., None] * pos[t[2]])[put]
    return np.nan_to_num(out, nan=-9.0)


# ---------- Kleidung malen: (Farbe, Alpha, Position) -> (Farbe, Leuchten) ----------

def emblem(x, y):
    """Leuchtzeichen auf dem Rücken: offener Ring mit Klinge."""
    r, a = np.hypot(x, y), np.arctan2(x, y)
    ring = line(r - 0.085, 0.006) * (np.abs(np.abs(a) - 2.2) > 0.22)
    blade = line(np.abs(x) + np.maximum(np.abs(y) - 0.02, 0) * 0.12 - 0.006, 0.006) * (np.abs(y) < 0.115)
    wing = line(np.abs(y + 0.01 - np.abs(x) * 0.8) - 0.004, 0.006) * (np.abs(x) < 0.055) * (np.abs(x) > 0.012)
    return np.maximum(np.maximum(ring, blade), wing)


def paint_top(c, p):
    lum = c.mean(-1)
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    t = np.clip((lum - 0.45) / 0.5, 0, 1) ** 1.4
    dark, light = ramp(t, INK, STEEL), ramp(t, WHITE_DARK, WHITE)
    sleeve = smooth(0.195, 0.20, x) * (1 - smooth(0.415, 0.42, x)) * (y > 1.2)
    yoke = (y > 1.335 + x * 0.35) * (z < 0.02) * (x < 0.195) * (x > 0.06)
    out = np.where(np.maximum(sleeve, yoke)[..., None] > 0.5, light, dark)
    hood = (y > 1.40) * (z > 0.045) * (x < 0.16)
    out = np.where(hood[..., None] > 0, ramp(t, (0.10, 0.01, 0.04), (0.50, 0.04, 0.12)), out)
    arm = y > 1.2
    g = np.maximum.reduce([line(x - 0.425, 0.005) * arm, line(x - 0.585, 0.005) * arm, line(x - 0.60, 0.003) * arm,
                           line(y - 0.905, 0.004) * (x < 0.3), line(p[..., 0], 0.0035) * (z < 0) * (y < 1.36),
                           line(y - 1.335 - x * 0.35, 0.004) * (z < 0.02) * (x < 0.195) * (x > 0.004)])
    g = np.maximum(g, emblem(p[..., 0], y - 1.20) * (z > 0.02) * (x < 0.13))
    return out, g[..., None] * CYAN


def paint_bottom(c, p):
    t = np.clip(c.mean(-1) / 0.20, 0, 1)
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    out = ramp(t, (0.02, 0.022, 0.04), (0.15, 0.165, 0.24))
    boot = y < 0.36 - 0.05 * smooth(-0.05, 0.06, z)
    out = np.where(boot[..., None], ramp(t, (0.30, 0.33, 0.46), (0.86, 0.88, 0.96)), out)
    shin = boot & (y > 0.13) & (z > 0.012)
    out = np.where(shin[..., None], ramp(t, INK, STEEL), out)
    strap = (np.abs(y - 0.72) < 0.018) | (np.abs(y - 0.65) < 0.010)
    out = np.where(strap[..., None], ramp(t, (0.28, 0.02, 0.06), (0.62, 0.05, 0.14)), out)
    g = np.maximum(line(y - (0.36 - 0.05 * smooth(-0.05, 0.06, z)), 0.006),
                   line(z - 0.0, 0.0045) * (x > 0.085) * (y > 0.40) * (y < 0.62))
    return out, g[..., None] * CYAN


def paint_shoe(c, p):
    t = np.clip(c.mean(-1) / 0.22, 0, 1)
    out = ramp(t, (0.30, 0.33, 0.46), (0.86, 0.88, 0.96))
    y, z = p[..., 1], p[..., 2]
    out = np.where(((y < 0.040) | (z < -0.150))[..., None], ramp(t, INK, STEEL), out)
    return out, (line(y - 0.046, 0.006) * (y > 0.03))[..., None] * CYAN


def paint_body(c, p):
    x, y = np.abs(p[..., 0]), p[..., 1]
    glove = (x > 0.56) & (x < 0.70)
    hidden = (y < 1.36) | ((x > 0.17) & (x < 0.56))
    t = np.clip((c.mean(-1) - 0.5) * 2.2, 0, 1)
    return np.where((glove | hidden)[..., None], ramp(t, INK, STEEL), c), (line(x - 0.70, 0.003) * (y > 1.2))[..., None] * CYAN


def paint_hair(c, _):
    lum = c.mean(-1)
    lo, hi = np.percentile(lum, [3, 99.5])
    v = np.linspace(0, 1, c.shape[0])[:, None]
    base = ramp(np.clip((lum - lo) / (hi - lo), 0, 1) ** 0.6, (0.56, 0.62, 0.82), (1.0, 1.0, 1.0))
    return base * (1 - smooth(0.62, 1.0, v)[..., None] * (1 - np.array([0.42, 0.86, 1.0]))), None


def paint_iris(c, _):
    lum = c.max(-1)
    return ramp(np.clip(lum * 1.15, 0, 1) ** 0.8, (0.01, 0.03, 0.10), (0.25, 1.0, 1.0)), None


# ---------- Neue Teile ----------

def tube(centers, rx, ry, us, vs, sides=12, closed=False, caps=True):
    """Schlauch mit ovalem Querschnitt. us/vs: Achsen des Querschnitts je Ring."""
    n, a = len(centers), np.linspace(0, 2 * np.pi, sides + 1)
    ca, sa = np.cos(a), np.sin(a)
    rx, ry = np.broadcast_to(rx, n)[:, None, None], np.broadcast_to(ry, n)[:, None, None]
    P = centers[:, None] + us[:, None] * ca[None, :, None] * rx + vs[:, None] * sa[None, :, None] * ry
    N = us[:, None] * ca[None, :, None] * ry + vs[:, None] * sa[None, :, None] * rx
    N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)
    u = np.abs(ca)[None].repeat(n, 0) * np.sign(ca) * 0.5 + 0.5
    UV = np.stack([u, np.linspace(0, 1, n)[:, None].repeat(sides + 1, 1)], -1)
    i, k = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij")
    q = (i * (sides + 1) + k).ravel()
    F = np.concatenate([np.stack([q, q + 1, q + sides + 1], 1), np.stack([q + 1, q + sides + 2, q + sides + 1], 1)])
    if caps and not closed:
        for r in (0, n - 1):
            b = r * (sides + 1)
            f = np.array([[b, b + s, b + s + 1] for s in range(1, sides - 1)])
            F = np.concatenate([F, f])
    P, N = P.reshape(-1, 3), N.reshape(-1, 3)
    face_n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    flip = (face_n * N[F].sum(1)).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return P, N, UV.reshape(-1, 2), F


def path(points, n):
    points = np.asarray(points, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
    out = np.stack([np.interp(np.linspace(0, s[-1], n), s, points[:, k]) for k in range(3)], 1)
    for _ in range(3):
        out[1:-1] = (out[:-2] + 2 * out[1:-1] + out[2:]) / 4
    return out


def cloth(kind, h=512, w=128):
    v, u = np.meshgrid(np.linspace(0, 1, h), np.linspace(-1, 1, w), indexing="ij")
    fold = 0.5 + 0.5 * np.sin(u * 7 + np.sin(v * 9) * 1.6) * np.cos(u * 3 - v * 5)
    edge = 1 - np.abs(u)
    if kind == "scarf":
        c = ramp(fold, (0.42, 0.015, 0.08), CRIMSON)
        g = np.maximum(line(v - 0.955, 0.010), line(v - 0.925, 0.005))[..., None] * HOT
    elif kind == "coat":
        c = ramp(fold, INK, (0.12, 0.135, 0.21))
        g = np.maximum(line(edge - 0.10, 0.045), line(v - 0.965, 0.010) * (edge > 0.1))[..., None] * CYAN
    elif kind == "blade":  # u=+1 ist die Schneide
        c = ramp(np.where(u > 0.1, 1.0, 0.25), (0.10, 0.12, 0.20), (0.75, 0.92, 1.0))
        g = smooth(0.35, 0.9, u)[..., None] * CYAN
    elif kind == "grip":
        wrap = (np.sin(v * 70 + u * 3) * np.sin(v * 70 - u * 3)) > -0.15
        c = np.where(wrap[..., None], CRIMSON, INK)
        g = np.zeros_like(c)
    else:  # Metall
        c = ramp(fold * 0.6 + 0.2, INK, STEEL)
        g = np.maximum(line(v - 0.12, 0.012), line(v - 0.9, 0.012))[..., None] * CYAN
    return c, g


class Hero:
    cloth = staticmethod(cloth)

    def __init__(self, vrm):
        self.src = Reader(vrm)
        j = self.src.j
        self.w = Writer()
        self.nodes = self.w.j["nodes"]
        self.nodes += [{k: v for k, v in n.items() if k in ("name", "translation", "rotation", "children")} for n in j["nodes"]]
        self.idx = {n["name"]: i for i, n in enumerate(self.nodes)}
        self.pos = {}
        for i, n in enumerate(self.nodes):
            p, k = np.zeros(3), i
            while k is not None:
                p, k = p + self.nodes[k].get("translation", [0, 0, 0]), self.src.parent.get(k)
            self.pos[n["name"]] = p
        self.parents = {self.nodes[c]["name"]: self.nodes[p]["name"] for c, p in self.src.parent.items()}
        self.joints = [self.nodes[i]["name"] for i in j["skins"][0]["joints"]]
        assert all(s["joints"] == j["skins"][0]["joints"] for s in j["skins"])
        self.skin_meshes = []

    def bone(self, name, parent, pos):
        self.nodes.append({"name": name, "translation": (np.asarray(pos) - self.pos[parent]).tolist()})
        i = len(self.nodes) - 1
        self.nodes[self.idx[parent]].setdefault("children", []).append(i)
        self.idx[name], self.pos[name], self.parents[name] = i, np.asarray(pos, float), parent
        self.joints.append(name)

    def material(self, name, color=None, glow=None, alpha="OPAQUE", factor=(1, 1, 1, 1), normal=None, double=False):
        m = {"name": name, "doubleSided": double, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.9,
             "baseColorFactor": list(factor)}}
        if color is not None:
            m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": self.w.image(png(color), f"{name}_farbe")}
        if glow is not None:
            m["emissiveTexture"], m["emissiveFactor"] = {"index": self.w.image(png(glow), f"{name}_leuchten")}, [1, 1, 1]
        if normal is not None:
            m["normalTexture"] = {"index": self.w.image(normal, f"{name}_normal")}
        if alpha != "OPAQUE":
            m["alphaMode"] = alpha
        self.w.j["materials"].append(m)
        return len(self.w.j["materials"]) - 1

    def prim(self, mat, P, N, UV, F, outline, J=None, W=None, targets=()):
        w = self.w
        P, N, UV = (np.asarray(a, "f4") for a in (P, N, UV))
        a = {"POSITION": w.acc(P, 34962, True), "NORMAL": w.acc(N, 34962), "TEXCOORD_0": w.acc(UV, 34962)}
        col = np.ones((len(P), 4), "f4")
        col[:, 0] = outline
        a["COLOR_0"] = w.acc(col, 34962)
        if J is not None:
            a["JOINTS_0"], a["WEIGHTS_0"] = w.acc(np.asarray(J, "u2"), 34962), w.acc(np.asarray(W, "f4"), 34962)
        d = {"attributes": a, "indices": w.acc(np.asarray(F, "u4").ravel(), 34963), "material": mat}
        if targets:
            d["targets"] = [{"POSITION": w.acc(t.astype("f4"), 34962, True), "NORMAL": w.acc(n.astype("f4"), 34962)} for t, n in targets]
        return d

    def mesh(self, name, prims, parent=None, extras=None, weights=None):
        m = {"name": name, "primitives": prims}
        if extras:
            m["extras"], m["weights"] = {"targetNames": extras}, [0] * len(extras)
        self.w.j["meshes"].append(m)
        self.nodes.append({"name": name, "mesh": len(self.w.j["meshes"]) - 1})
        i = len(self.nodes) - 1
        if parent:
            self.nodes[self.idx[parent]].setdefault("children", []).append(i)
        else:
            self.nodes[i]["skin"] = 0
            self.skin_meshes.append(i)

    # ----- vorhandene Figur -----
    def parts(self, m):
        """Teile eines Meshs, je Material zusammengefasst: (Material, P, N, UV, J, W, F, Formen)."""
        s, j = self.src, self.src.j
        groups = {}
        for p in m["primitives"]:
            groups.setdefault(p["material"], []).append(p)
        for mi, ps in groups.items():
            mat = j["materials"][mi]
            if "EyeExtra" in mat["name"]:
                continue
            cols, faces, base = {k: [] for k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")}, [], 0
            morphs = {}
            for p in ps:
                f = s.acc(p["indices"]).ravel().astype(int)
                used, inv = np.unique(f, return_inverse=True)
                for k in cols:
                    cols[k].append(s.acc(p["attributes"][k])[used])
                faces.append(inv.reshape(-1, 3) + base)
                base += len(used)
                for ti, t in enumerate(p.get("targets", [])):
                    full = p["extras"]["targetNames"][ti]
                    key = next((v for k, v in FACE_KEEP.items() if full.endswith(k)), None)
                    if key:
                        morphs.setdefault(key, []).append((s.acc(t["POSITION"])[used], s.acc(t["NORMAL"])[used]))
            P, N, UV, J, W = (np.concatenate(cols[k]) for k in cols)
            tg = {n: tuple(np.concatenate([x[k] for x in v]) for k in (0, 1)) for n, v in morphs.items()}
            yield mat, P.astype(float), N, UV, J, W, np.concatenate(faces), tg

    def texture(self, mat):
        j = self.src.j
        t = j["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
        return Image.open(io.BytesIO(self.src.view(j["images"][t]["bufferView"]))).convert("RGBA")

    def face_outline(self, UV):
        """Linienstärke je Punkt aus der Maske, die VRoid fürs Gesicht mitliefert."""
        img = next(i for i in self.src.j["images"] if i["name"].endswith("Face_00_out"))
        mask = np.asarray(Image.open(io.BytesIO(self.src.view(img["bufferView"]))).convert("L"), float) / 255
        ij = np.clip((UV * [mask.shape[1], mask.shape[0]]).astype(int), 0, mask.shape[0] - 1)
        return mask[ij[:, 1], ij[:, 0]] * 0.6

    def base(self):
        paint = {"Tops": paint_top, "Bottoms": paint_bottom, "Shoes": paint_shoe, "Body": paint_body, "HAIR": paint_hair, "EyeIris": paint_iris}
        for m in self.src.j["meshes"]:
            prims, names = [], None
            for mat, P, N, UV, J, W, F, morphs in self.parts(m):
                name = mat["name"]
                if "Bottoms" in name:
                    P = self.taper_legs(P)
                if "Body" in name:  # Beine unter der engeren Hose mitziehen
                    P = np.where(P[:, 1:2] < 0.62, self.shrink(self.taper_legs(P), P * [0, 1, 0] + np.sign(P) * [0.056, 0, 0] + [0, 0, 0.015],
                                                               np.full(len(P), 0.80)), P)
                if "Shoes" in name:
                    P = self.bulk_shoes(P)
                if "Tops" in name:
                    P = self.taper_sleeves(P)
                img = self.texture(mat)
                a = np.asarray(img, float) / 255
                fn, glow = next((v for k, v in paint.items() if k in name), None), None
                rgb = a[..., :3]
                if fn:
                    need = fn not in (paint_hair, paint_iris)
                    rgb, glow = fn(rgb, bake(img.size, F, UV, P) if need else None)
                factor = mat["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1])
                if any(k in name for k in ("Brow", "Eyelash", "Eyeline")):
                    factor = [0.05, 0.05, 0.09, 1]
                face_part = any(k in name for k in ("Eye", "Brow", "Mouth"))
                outline = 0.0 if face_part else 0.45 if "HAIR" in name else 1.0
                if "Face_00_SKIN" in name:
                    outline = self.face_outline(UV)
                short = next(v for k, v in SHORT.items() if k in name)
                rgba = np.dstack([rgb, a[..., 3]]) if mat.get("alphaMode", "OPAQUE") != "OPAQUE" else rgb
                mm = self.material(short, rgba, glow, mat.get("alphaMode", "OPAQUE"), factor, double=short in ("jacket", "hair", "pants"))
                names = list(morphs) or names
                prims.append(self.prim(mm, P, N, UV, F, outline, J, W, morphs.values()))
            self.mesh(m["name"].split(".")[0], prims, extras=names)

    @staticmethod
    def shrink(p, c, k):
        return c + (p - c) * k[:, None]

    def taper_legs(self, P):
        side = np.sign(P[:, 0])
        t = np.clip((0.577 - P[:, 1]) / 0.456, 0, 1)
        c = np.stack([side * (0.062 - 0.012 * t), P[:, 1], 0.001 + 0.031 * t], 1)
        k = 1 - 0.30 * smooth(0.62, 0.34, P[:, 1]) + 0.22 * smooth(0.20, 0.09, P[:, 1])
        return self.shrink(P, c, k)

    def bulk_shoes(self, P):
        side = np.sign(P[:, 0])
        low = smooth(0.10, 0.03, P[:, 1])
        out = P.copy()
        out[:, 0] = side * 0.055 + (P[:, 0] - side * 0.050) * (1.18 + 0.12 * low)
        out[:, 2] = -0.045 + (P[:, 2] + 0.045) * 1.07
        out[:, 1] = P[:, 1] * 1.12 + 0.018 * smooth(0.012, 0.03, P[:, 1])
        return out

    def taper_sleeves(self, P):
        x = np.abs(P[:, 0])
        t = np.clip((x - 0.367) / 0.248, 0, 1)
        c = np.stack([P[:, 0], np.full(len(P), 1.394), -0.006 - 0.02 * t], 1)
        k = np.where(P[:, 1] > 1.15, 1 - 0.38 * smooth(0.39, 0.45, x), 1)
        return self.shrink(P, c, k)

    # ----- Schal, Mantelschöße, Katana -----
    def chain(self, name, parent, pts):
        for i, p in enumerate(pts):
            self.bone(f"{name}_{i}", parent if i == 0 else f"{name}_{i - 1}", p)

    def strip(self, mat, pts, width, across, thick, bones, bone_pts, n=28, sides=14):
        c = path(pts, n)
        d = np.gradient(c, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        us = across - (across * d).sum(1, keepdims=True) * d
        us /= np.linalg.norm(us, axis=1, keepdims=True)
        P, N, UV, F = tube(c, width(np.linspace(0, 1, n)) / 2, thick, us, np.cross(d, us), sides)
        t = np.clip(UV[:, 1], 0, 1) * (len(bone_pts) - 1)
        i = np.minimum(t.astype(int), len(bone_pts) - 2)
        ids = np.array([self.joints.index(b) for b in bones])
        J = np.zeros((len(P), 4), int)
        W = np.zeros((len(P), 4))
        J[:, 0], J[:, 1] = ids[i], ids[np.minimum(i + 1, len(ids) - 1)]
        f = smooth(0, 1, t - i)
        W[:, 0], W[:, 1] = 1 - f, f
        return self.prim(mat, P, N, UV, F, 1.0, J, W)

    def outfit(self):
        scarf = self.material("scarf", *cloth("scarf"))
        coat = self.material("coat", *cloth("coat"))
        prims = []
        a = np.linspace(0, 2 * np.pi, 49)
        for k, (r, h, tilt, thick) in enumerate(((0.098, 1.462, 0.022, 0.030), (0.108, 1.440, -0.012, 0.027))):
            c = np.stack([np.sin(a) * r * 1.04, h + tilt * np.cos(a) + 0.006 * np.sin(a * 3 + k), 0.004 + np.cos(a) * r * (1 + 0.08 * np.cos(a))], 1)
            rad = np.stack([np.sin(a), np.zeros_like(a), np.cos(a)], 1)
            up = np.tile([0.0, 1.0, 0.0], (len(a), 1))
            fold = 1 + 0.10 * np.sin(a * 5 + k * 2)
            P, N, UV, F = tube(c, thick * fold * 1.25, thick * 0.8, up, rad, 14, True)
            UV[:, 1] = UV[:, 1] * 0.8
            J = np.zeros((len(P), 4), int)
            J[:, 0], J[:, 1] = self.joints.index("J_Bip_C_UpperChest"), self.joints.index("J_Bip_C_Neck")
            W = np.tile([0.45, 0.55, 0.0, 0.0], (len(P), 1))
            prims.append(self.prim(scarf, P, N, UV, F, 1.0, J, W))
        for S, s, length in (("L", -1, 1.0), ("R", 1, 0.86)):
            pts = np.array([[s * 0.035, 1.455, 0.10], [s * 0.05, 1.45, 0.165], [s * 0.065, 1.33, 0.215], [s * 0.08, 1.33 - 0.62 * length, 0.26]])
            bp = path(pts, 9)
            self.chain(f"Scarf_{S}", "J_Bip_C_UpperChest", bp[:-1])
            across = np.tile([1.0, 0.12 * s, -0.25 * s], (28, 1))
            prims.append(self.strip(scarf, pts, lambda t: 0.055 + 0.085 * smooth(0, 0.45, t), across, 0.008, [f"Scarf_{S}_{i}" for i in range(8)], bp))
        for name, deg, w0, w1, low in (("Coat_BL", 24, .125, .20, .40), ("Coat_BR", -24, .125, .20, .40), ("Coat_SL", 78, .115, .18, .50), ("Coat_SR", -78, .115, .18, .50)):
            q = np.radians(deg)
            out = np.array([-np.sin(q), 0, np.cos(q)])
            tan = np.array([np.cos(q), 0, np.sin(q)])
            pts = [out * [0.150, 0, 0.118] + [0, 0.965, 0], out * [0.172, 0, 0.142] + [0, 0.86, 0], out * [0.235, 0, 0.21] + [0, low, 0]]
            bp = path(pts, 6)
            self.chain(name, "J_Bip_C_Hips", bp[:-1])
            prims.append(self.strip(coat, pts, lambda t: w0 + (w1 - w0) * t, np.tile(tan, (28, 1)), 0.007, [f"{name}_{i}" for i in range(5)], bp))
        self.mesh("Outfit", prims)

    def katana(self):
        blade, grip = self.material("blade", *self.cloth("blade")), self.material("grip", *self.cloth("grip"))
        metal = self.material("metal", *self.cloth("metal"))
        n = 24
        x, y = np.tile([1.0, 0, 0], (n, 1)), np.tile([0, 1.0, 0], (n, 1))
        origin = np.array([0.070, -0.030, 0.0])
        t = np.linspace(0, 1, n)
        z = -0.075 - 0.80 * t
        c = np.stack([-0.055 * t ** 2, 0 * t, z], 1) + origin
        tip = np.where(t > 0.93, np.sqrt(np.clip((1 - t) / 0.07, 0.0, 1)), 1)
        c[:, 0] += -0.012 * (1 - tip)
        prims = [self.prim(blade, *tube(c, 0.0165 * tip + 0.0004, 0.0035 * tip + 0.0003, x, y, 8), 0.5)]
        c = np.stack([0 * t, 0 * t, np.linspace(0.155, -0.065, n)], 1) + origin
        prims.append(self.prim(grip, *tube(c, 0.0145, 0.0115, x, y, 10), 0.6))
        for z0, z1, r in ((-0.066, -0.078, 0.034), (0.150, 0.170, 0.0165)):
            c = np.stack([np.zeros(2), np.zeros(2), [z0, z1]], 1) + origin
            prims.append(self.prim(metal, *tube(c, r, r * 0.85, x[:2], y[:2], 12), 0.6))
        self.mesh("Katana", prims, "J_Bip_R_Hand")
        a, b = np.array([-0.175, 1.00, -0.16]), np.array([-0.235, 0.80, 0.56])
        c = a + (b - a) * t[:, None] + np.array([0, -0.035, 0]) * (4 * t * (1 - t))[:, None] - self.pos["J_Bip_C_Hips"]
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, [1.0, 0, 0])
        u /= np.linalg.norm(u)
        self.mesh("Saya", [self.prim(metal, *tube(c, 0.024, 0.016, np.tile(u, (n, 1)), np.tile(np.cross(d, u), (n, 1)), 10), 0.7)], "J_Bip_C_Hips")

    # ----- Bewegungen -----
    def animations(self, folder):
        rest = source_globals(Reader(folder / "rest-pose.glb"))
        w = self.w
        _, hold, _ = retarget(Reader(folder / "idle-sword.glb"), rest, self.parents, self.pos)
        fingers = [b for b in hold if b.startswith("J_Bip_R_") and b[8:-1] in ("Thumb", "Index", "Middle", "Ring", "Little")]
        for name, (clip, start, end, mode) in CLIPS.items():
            t, rots, hips = retarget(Reader(folder / f"{clip}.glb"), rest, self.parents, self.pos, start=start, end=end, inplace=mode == "loop")
            home = self.pos["J_Bip_C_Hips"]
            if mode in ("pin", "air"):
                hips[:, [0, 2]] = home[[0, 2]]
            if mode == "air":
                hips[:, 1] = home[1]
            if clip.startswith("slide"):  # Hosenboden auf den Boden statt hinein
                hips[:, 1] = np.maximum(hips[:, 1], 0.12)
            clips = [(name, rots, hips)]
            if name == "wall_run":  # der Clip hat die Wand rechts, das Spiegelbild links
                swap = {b: b.replace("_L_", "_#_").replace("_R_", "_L_").replace("_#_", "_R_") for b in rots}
                clips.append(("wall_run_left", {b: rots[swap[b]] * [1, -1, -1, 1] for b in rots}, hips * [-1, 1, 1]))
            for name, rots, hips in clips:
                self.clip(name + ("-loop" if mode == "loop" else ""), t, rots, hips, hold, fingers)

    def clip(self, name, t, rots, hips, hold, fingers):
        w = self.w
        for b in fingers:  # das Katana bleibt in jedem Clip in der Hand
            rots[b] = np.repeat(hold[b][:1], len(t), 0)
        ti = w.acc(t.astype("f4"), minmax=True)
        sam, cha = [], []

        def add(bone, kind, v):
            if np.ptp(v, axis=0).max() < 1e-5:
                sam.append({"input": w.acc(t[:1].astype("f4"), minmax=True), "output": w.acc(v[:1].astype("f4"))})
            else:
                sam.append({"input": ti, "output": w.acc(v.astype("f4"))})
            cha.append({"sampler": len(sam) - 1, "target": {"node": self.idx[bone], "path": kind}})

        for b, v in rots.items():
            add(b, "rotation", v)
        add("J_Bip_C_Hips", "translation", hips - self.pos[self.parents["J_Bip_C_Hips"]])
        w.j["animations"].append({"name": name, "samplers": sam, "channels": cha})

    def save(self, out):
        ibm = np.tile(np.eye(4, dtype="f4"), (len(self.joints), 1, 1))
        ibm[:, 3, :3] = [-self.pos[b] for b in self.joints]
        roots = [i for i in range(len(self.nodes)) if not any(i in n.get("children", []) for n in self.nodes)]
        self.w.j["skins"] = [{"inverseBindMatrices": self.w.acc(ibm.reshape(-1, 16)), "joints": [self.idx[b] for b in self.joints]}]
        self.w.j["scenes"] = [{"nodes": roots}]
        self.w.save(out)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    hero = Hero(Path(sys.argv[1]) / "vroid/beta/HairSample_Male.vrm")
    hero.base()
    hero.outfit()
    hero.katana()
    hero.animations(Path(sys.argv[2]) / "static/assets/human/animations")
    hero.save(sys.argv[3])
    print(f"{sys.argv[3]}: {len(hero.joints)} Knochen, {len(hero.w.j['animations'])} Bewegungen, {Path(sys.argv[3]).stat().st_size / 1e6:.1f} MB")
