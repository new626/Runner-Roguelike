"""Baut assets/models/veyra/veyra.glb: Tobias' Heldin mit Skelett und Bewegungen.

  python tools/hero/build_veyra.py vrm-samples mesh2motion-app assets/models/veyra/veyra.glb

Braucht zusätzlich scipy. Netz und Farben liegen fertig in tools/hero/veyra/ (Herkunft: CLAUDE.md
dort). Skelettnamen und Bewegungen wie bei build_hero.py. Die Ruhepose ist die A-Pose der
Zeichnungen; Gelenke stehen unten in deren Bildpixeln.
"""
import sys
from pathlib import Path

import numpy as np
import scipy.sparse as sp
from PIL import Image
from scipy.sparse.linalg import splu

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
from build_hero import CLIPS, Hero, line, png, ramp, smooth  # noqa: E402
from glb import Reader  # noqa: E402
from retarget import between, inv, mul, rot, source_globals, unit  # noqa: E402

CLIPS.update({  # Sense und Karambits
    "scythe_idle": ("polearm-idle", 0, None, "loop"), "scythe_1": ("two-handed-horizontal-swing", 0, None, ""),
    "karambit_idle": ("fighting-idle", 0, None, "loop"), "karambit_combo": ("dual-wield-combo", 0, None, ""), "karambit_cross": ("dual-wield-cross-slash", 0, None, ""),
    "scythe_2": ("golf-drive", 1.0, 2.1, ""), "scythe_3": ("two-handed-overhead-slam", 0, None, ""),
})
PX, HEIGHT, FLOOR = 752.7, 1.72, 0.987  # Bildpixel je Netzeinheit, Größe in Metern, Boden im Netz
SCALE = HEIGHT / 1.978

# Gelenke: Abstand zur Mitte, Höhe von vorn, x in der Seitenansicht. Seiten: ihre linke Hand.
CENTER = {"Hips": (0, 632, 498), "Spine": (0, 575, 500), "Chest": (0, 492, 500), "UpperChest": (0, 400, 498), "Neck": (0, 226, 512), "Head": (0, 184, 508)}
SIDE = {"Shoulder": (22, 268, 512), "UpperArm": (82, 288, 520), "LowerArm": (197, 492, 525), "Hand": (303, 684, 515),
        "Thumb1": (293, 706, 506), "Thumb2": (274, 727, 503), "Thumb3": (264, 746, 503),
        "Index1": (292, 742, 512), "Index2": (291, 772, 512), "Index3": (290.5, 796, 512),
        "Middle1": (311, 745, 512), "Middle2": (317, 777, 512), "Middle3": (320, 802, 512),
        "Ring1": (328, 741, 512), "Ring2": (338, 770, 512), "Ring3": (343, 793, 512),
        "Little1": (343, 731, 512), "Little2": (353, 753, 512), "Little3": (359, 770, 512),
        "UpperLeg": (52, 655, 496), "LowerLeg": (87, 968, 492), "Foot": (103, 1412, 506), "ToeBase": (112, 1482, 440)}
TIPS = {"Thumb3": (252, 767, 503), "Index3": (290.5, 820, 512), "Middle3": (323, 827, 512), "Ring3": (349, 814, 512), "Little3": (365, 786, 512), "ToeBase": (114, 1490, 400)}
# Ungefährer Radius je Knochen in Bildpixeln: macht Abstände zwischen dünnen und dicken Teilen vergleichbar.
RADIUS = {"Hips": 100, "Spine": 78, "Chest": 82, "UpperChest": 88, "Shoulder": 42, "UpperArm": 36, "LowerArm": 27, "Hand": 26,
          "UpperLeg": 62, "LowerLeg": 45, "Foot": 42, "ToeBase": 36}


def world(p):
    """Bildpixel -> Meter im Spiel (Blick nach -Z)."""
    x, y, s = np.moveaxis(np.asarray(p, float), -1, 0)
    return np.stack([-x / PX, (10 + 0.989 * PX - y) / PX + FLOOR, (s - 512) / PX], -1) * SCALE


def game(V):
    return (np.asarray(V, float) * [-1, 1, -1] + [0, FLOOR, 0]) * SCALE


def pixel(P):
    return 10 + 0.989 * PX - (P[:, 1] / SCALE - FLOOR) * PX


def normals(V, F, soften=0):
    """Weiche Normalen über Nähte hinweg; soften beruhigt die Schattenkante auf dem welligen Netz."""
    _, i = np.unique(np.round(V, 6), axis=0, return_inverse=True)
    i = i.ravel()
    f, n = i[F], np.zeros((i.max() + 1, 3))
    c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], c)
    unit0 = lambda v: v / (np.linalg.norm(v, axis=1, keepdims=True) + 1e-20)
    n = unit0(n)
    if soften:
        e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
        a = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(n),) * 2).tocsr()
        a = ((a + a.T) > 0).astype(float) + sp.eye(len(n))
        for _ in range(soften):
            n = unit0(a @ n)
    return n[i]


def weapon(kind, h=512, w=128):
    """Vorläufige Klinge in den Farben der Figur: dunkler Stahl, burgunder Griff, Bronze, wenig Cyan."""
    v, u = np.meshgrid(np.linspace(0, 1, h), np.linspace(-1, 1, w), indexing="ij")
    if kind == "blade":  # u=+1 ist die Schneide
        return ramp(np.where(u > 0.1, 1.0, 0.25), (0.16, 0.16, 0.20), (0.74, 0.78, 0.82)), smooth(0.6, 0.95, u)[..., None] * (0.05, 0.45, 0.55)
    if kind == "grip":
        wrap = (np.sin(v * 70 + u * 3) * np.sin(v * 70 - u * 3)) > -0.15
        return np.where(wrap[..., None], (0.36, 0.13, 0.19), (0.10, 0.07, 0.08)), None
    bands = np.maximum(line(v - 0.12, 0.025), line(v - 0.9, 0.025))[..., None]
    return ramp(0.5 + 0.4 * np.sin(u * 3), (0.15, 0.10, 0.10), (0.30, 0.21, 0.19)) * (1 - bands) + np.array([0.70, 0.49, 0.30]) * bands, None


class Veyra(Hero):
    cloth = staticmethod(weapon)

    def __init__(self, vrm):
        super().__init__(vrm)
        keep = [n["name"] for n in self.nodes if n["name"].startswith("J_Bip") and n["name"][6:] in CENTER | {}
                or n["name"].startswith("J_Bip") and n["name"][8:] in {**CENTER, **SIDE}]
        parents = {b: self.parents[b] if self.parents[b] in keep else "Root" for b in keep}
        self.nodes.clear()
        self.nodes.append({"name": "Root"})
        self.idx, self.pos, self.parents, self.joints = {"Root": 0}, {"Root": np.zeros(3)}, {}, []
        while len(self.joints) < len(keep):
            for b in keep:
                if b not in self.idx and parents[b] in self.idx:
                    side, name = b[6], b[8:]
                    p = np.array(CENTER[name] if side == "C" else SIDE[name], float)
                    self.bone(b, parents[b], world(p * [-1 if side == "R" else 1, 1, 1]))
        self.d = np.load(HERE / "veyra/figur.npz")

    def move(self, bone, p):
        """Knochen vor dem Speichern versetzen, Kinder bleiben stehen."""
        self.pos[bone] = p
        for b, q in self.parents.items():
            self.nodes[self.idx[b]]["translation"] = (self.pos[b] - self.pos[q]).tolist()

    # ----- Unterarm: in der Zeichnung ist die Hand nach innen gedreht, die Bewegungen erwarten sie flach -----
    def untwist(self, P, rest):
        src = {k: rot([0.0, 1.0, 0.0, 0.0], v[1][0]) for k, v in rest.items()}
        self.tips = {f"J_Bip_{S}_{n}": world(np.array(p) * [-1 if S == "R" else 1, 1, 1]) for S in "LR" for n, p in TIPS.items()}
        P = P.copy()
        for S, s in (("L", "l"), ("R", "r")):
            J = lambda n: self.pos[f"J_Bip_{S}_{n}"]
            elbow, wrist = J("LowerArm"), J("Hand")
            axis, length = unit(wrist - elbow), np.linalg.norm(wrist - elbow)
            back = inv(between(axis, src[f"hand_{s}"] - src[f"lowerarm_{s}"]))
            flat = lambda v: unit(v - axis * (v @ axis))
            goal, now = flat(rot(back, src[f"pinky_01_{s}"] - src[f"index_01_{s}"])), flat(J("Little1") - J("Index1"))
            angle = np.arctan2(np.cross(now, goal) @ axis, now @ goal)
            print(f"Unterarm {S}: {np.degrees(angle):.0f} Grad zurückgedreht")

            def turn(Q):
                t = smooth(0.0, 1.0, ((Q - elbow) @ axis) / length)
                q = np.concatenate([axis * np.sin(angle * t / 2)[..., None], np.cos(angle * t / 2)[..., None]], -1)
                return elbow + rot(q, Q - elbow)

            arm = (np.sign(P[:, 0]) == np.sign(elbow[0])) & (np.abs(P[:, 0]) > np.interp(pixel(P), [480, 540, 600, 700, 900], np.array([130, 150, 180, 200, 215]) / PX * SCALE)) & (pixel(P) > 470) & (pixel(P) < 900)
            P[arm] = turn(P[arm])
            for b in self.joints:
                if b[6] == S and b[8:-1] in ("Thumb", "Index", "Middle", "Ring", "Little"):
                    self.move(b, turn(self.pos[b][None])[0])
                    if b in self.tips:
                        self.tips[b] = turn(self.tips[b][None])[0]
        return P

    # ----- Gewichte: Wärme breitet sich von jedem Knochen über die Oberfläche aus (Baran und Popović) -----
    def heat(self, V, F):
        n, bones = len(V), []
        for b in self.joints:
            name = b[8:]
            if name in ("Head", "Neck"):
                continue
            kids = [k for k in self.joints if self.parents[k] == b and (k[6] == b[6]) and not (name == "Hand" and k[8:] != "Middle1")]
            a, z = self.pos[b], self.tips[b] if b in self.tips else self.pos[kids[0]]
            if name == "UpperChest":
                z = a + (self.pos["J_Bip_C_Neck"] - a) * 0.9
            bones.append((b, a, z, RADIUS.get(name, 9) / PX * SCALE))
        D = []
        for b, a, z, r in bones:
            t = np.clip(((V - a) @ (z - a)) / ((z - a) @ (z - a)), 0, 1)
            D.append(np.linalg.norm(V - a - t[:, None] * (z - a), axis=1) / r)
        D = np.array(D)
        near = D.argmin(0)
        e, cot = [], []
        for k in range(3):
            i, j, o = F[:, k], F[:, (k + 1) % 3], F[:, (k + 2) % 3]
            u, w = V[i] - V[o], V[j] - V[o]
            c = (u * w).sum(1) / (np.linalg.norm(np.cross(u, w), axis=1) + 1e-12)
            e.append(np.stack([i, j], 1))
            cot.append(np.clip(c, 0.02, 20) / 2)
        e, cot = np.concatenate(e), np.concatenate(cot)
        a = sp.coo_matrix((cot, (e[:, 0], e[:, 1])), (n, n)).tocsr()
        a = a + a.T
        area = np.zeros(n)
        c = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 6
        for k in range(3):
            np.add.at(area, F[:, k], c)
        rad = np.array([r for *_, r in bones])[near]
        h = area * 1.0 / np.maximum(D.min(0) * rad, 0.35 * rad) ** 2
        lu = splu((sp.diags(np.asarray(a.sum(1)).ravel() + h + 1e-12) - a).tocsc())
        W = np.stack([lu.solve(h * (near == k)) for k in range(len(bones))], 1)
        # Wirbelsäule nach Höhe verteilen, sonst knickt die Rune auf dem Rücken
        torso, y = ["J_Bip_C_" + b for b in ("Hips", "Spine", "Chest", "UpperChest")], pixel(V)
        cols = [[b for b, *_ in bones].index(b) for b in torso]
        above = [np.ones(n)] + [smooth(CENTER[b[8:]][1] + 45, CENTER[b[8:]][1] - 45, y) for b in torso[1:]] + [np.zeros(n)]
        total = W[:, cols].sum(1)
        for k, c in enumerate(cols):
            W[:, c] = total * (above[k] - above[k + 1])
        order = np.argsort(-W, 1)[:, :4]
        W4 = np.take_along_axis(W, order, 1)
        W4 = np.where(W4 < 0.02, 0, W4)
        ids = np.array([self.joints.index(b) for b, *_ in bones])
        return ids[order], W4 / W4.sum(1, keepdims=True)

    def rigid(self, n, *parts):
        J, W = np.zeros((n, 4), int), np.zeros((n, 4))
        for k, (bone, w) in enumerate(parts):
            J[:, k], W[:, k] = self.joints.index(bone), w
        return J, W

    def textured(self, name, tex, glow=None):
        m = {"name": name, "doubleSided": False, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.9, "baseColorTexture": {"index": tex}}}
        if glow is not None:
            m["emissiveTexture"], m["emissiveFactor"] = {"index": glow}, [1, 1, 1]
        self.w.j["materials"].append(m)
        return len(self.w.j["materials"]) - 1

    # ----- Figur -----
    def figure(self, rest):
        d = self.d
        P, F, UV, vm = game(d["V"]), d["F"].astype(int), d["UV"], d["vm"].astype(int)
        nb, face_end, eye_end, _ = d["grenzen"]
        P = self.untwist(P, rest)
        body = np.zeros((nb, 3))
        known = vm < nb
        body[vm[known]] = P[known]
        J, W = self.heat(body, d["BF"].astype(int))
        raw = (HERE / "veyra/farbe.jpg").read_bytes()
        tex = self.w.image(raw, "veyra_farbe")
        self.w.j["images"][-1]["mimeType"] = "image/jpeg"
        c = np.asarray(Image.open(HERE / "veyra/farbe.jpg").resize((2048, 2048), Image.BOX), float) / 255
        rune = smooth(0.12, 0.35, c[..., 2] - c[..., 0]) * smooth(0.35, 0.6, c[..., 1])
        glow = self.w.image(png(c * rune[..., None]), "veyra_leuchten")
        first = vm[F[:, 0]]

        def piece(sel, soften=0):
            used, f = np.unique(F[sel], return_inverse=True)
            f = f.reshape(-1, 3)
            return used, P[used], normals(P[used], f, soften), UV[used], f

        u, p, n, uv, f = piece(first < nb, 6)
        prims = [self.prim(self.textured("body", tex, glow), p, n, uv, f, 1.0, J[vm[u]], W[vm[u]])]
        u, p, n, uv, f = piece(first >= eye_end)
        y = pixel(p)
        head, chest = smooth(208, 186, y), smooth(212, 236, y)
        j, w = self.rigid(len(p), ("J_Bip_C_Head", head), ("J_Bip_C_Neck", 1 - head - chest), ("J_Bip_C_UpperChest", chest))
        prims.append(self.prim(self.textured("neck", tex), p, n, uv, f, 0.75, j, w))
        self.mesh("Body", prims)

        prims, names = [], [str(x) for x in d["formen"]]
        for name, sel, line_ in (("face", (first >= nb) & (first < face_end), 0.75), ("eyewhite", (first >= face_end) & (first < eye_end), 0.0)):
            u, p, n, uv, f = piece(sel)
            morphs = []
            for m in d["form"]:
                delta = m[vm[u] - nb] * [-1, 1, -1] * SCALE
                morphs.append((delta, normals(p + delta, f) - n))
            j, w = self.rigid(len(p), ("J_Bip_C_Head", 1.0))
            prims.append(self.prim(self.textured(name, tex), p, n, uv, f, line_, j, w, morphs))
        p, f = game(d["mundV"]), d["mundF"].astype(int)
        morphs = [(m * [-1, 1, -1] * SCALE, np.zeros_like(p)) for m in d["mund"]]
        j, w = self.rigid(len(p), ("J_Bip_C_Head", 1.0))
        prims.append(self.prim(self.material("mouth", np.full((4, 4, 3), (0.24, 0.09, 0.09))), p, normals(p, f), p[:, :2] * 0, f, 0.0, j, w, morphs))
        self.mesh("Face", prims, extras=names)

    def hair(self, groups=12):
        """Strähnen mit ähnlicher Spitze teilen sich eine kleine Knochenkette."""
        d = self.d
        paths = game(d["bahn"].reshape(-1, 3)).reshape(d["bahn"].shape)
        tips = paths[:, -1]
        centers = tips[[0]]
        while len(centers) < groups:  # weitester Punkt zuerst, danach gemittelt
            centers = np.r_[centers, tips[[np.linalg.norm(tips[:, None] - centers, axis=2).min(1).argmax()]]]
        for _ in range(10):
            g = np.linalg.norm(tips[:, None] - centers, axis=2).argmin(1)
            centers = np.array([tips[g == k].mean(0) if (g == k).any() else centers[k] for k in range(groups)])
        n = paths.shape[1] - 1
        for k in range(groups):
            q = paths[g == k].mean(0)
            self.chain(f"HairJoint{k}", "J_Bip_C_Head", [q[int(n * .45)], q[int(n * .72)], q[n]])
        P, F, L = game(d["hV"]), d["hF"].astype(int), d["hL"].astype(int)
        t = d["hUV"][:, 1]
        J, W = np.zeros((len(P), 4), int), np.zeros((len(P), 4))
        J[:, 0] = self.joints.index("J_Bip_C_Head")
        for i in (0, 1):
            J[:, i + 1] = [self.joints.index(f"HairJoint{k}_{i}") for k in g[L]]
        a, b = smooth(.35, .62, t), smooth(.62, .9, t)
        W[:, 0], W[:, 1], W[:, 2] = 1 - a, a * (1 - b), a * b
        mat = self.material("white_hair", np.asarray(Image.open(HERE / "veyra/haar.png").convert("RGB"), float) / 255)
        self.mesh("Hair", [self.prim(mat, P, normals(P, F), d["hUV"], F, 0.8, J, W)])

    def katana(self):
        super().katana()
        a = self.pos["J_Bip_R_Hand"] - self.pos["J_Bip_R_LowerArm"]  # das Katana ist für die waagerechte Hand gebaut
        next(n for n in self.nodes if n["name"] == "Katana")["rotation"] = between(np.array([1.0, 0, 0]), a).tolist()

    def clip(self, name, t, rots, hips, hold, fingers):
        """Hebt Bewegungen an, deren Sohlen sonst im Boden steckten: ihre Beine sind länger als die der Quelle."""
        if name.startswith("scythe_idle"):  # die Quelle atmet kaum sichtbar
            grow = lambda v: v.mean(0) + (v - v.mean(0)) * 4
            rots, hips = {b: unit(grow(q)) for b, q in rots.items()}, grow(hips)
        low = np.zeros(len(t))
        for S in "LR":
            q, p, at = rots["J_Bip_C_Hips"], hips, "J_Bip_C_Hips"
            for b in ("UpperLeg", "LowerLeg", "Foot"):
                b = f"J_Bip_{S}_{b}"
                p, q, at = p + rot(q, self.pos[b] - self.pos[at]), mul(q, rots[b]), b
            foot, toe = self.pos[at], self.pos[f"J_Bip_{S}_ToeBase"]
            for sole in ([foot[0], 0.0, foot[2] + 0.05], [toe[0], 0.0, toe[2]]):
                low = np.minimum(low, (p + rot(q, np.array(sole) - foot))[:, 1])
        lift = np.minimum(-low, 0.15)
        if "loop" in name:
            lift[:] = lift.max()  # gleichmäßig, damit das Wippen bleibt
        for _ in range(3):
            lift = np.maximum(lift, np.convolve(np.pad(lift, 1, "edge"), [.25, .5, .25], "valid"))
        super().clip(name, t, rots, hips + lift[:, None] * [0, 1, 0], hold, fingers)

    def bell(self):
        d = self.d
        parts = [(game(d[f"g{i}V"]), d[f"g{i}F"].astype(int), d[f"g{i}c"]) for i in range(4)]
        top, bottom = parts[0][0].mean(0), parts[3][0].mean(0)
        self.chain("Charm", "J_Bip_C_Head", [top, parts[1][0].mean(0), bottom])
        mats = {}
        prims = []
        for i, (p, f, c) in enumerate(parts):
            key = tuple(c)
            if key not in mats:
                mats[key] = self.material(f"brass{len(mats)}", np.full((4, 4, 3), key))
            j, w = self.rigid(len(p), ("Charm_0" if i < 2 else "Charm_1", 1.0))
            prims.append(self.prim(mats[key], p, normals(p, f), p[:, :2] * 0, f, 0.5, j, w))
        self.mesh("Bell", prims)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    clips = Path(sys.argv[2]) / "static/assets/human/animations"
    hero = Veyra(Path(sys.argv[1]) / "vroid/beta/HairSample_Male.vrm")
    hero.figure(source_globals(Reader(clips / "rest-pose.glb")))
    hero.hair()
    hero.bell()
    hero.katana()
    hero.animations(clips)
    Path(sys.argv[3]).parent.mkdir(parents=True, exist_ok=True)
    hero.save(sys.argv[3])
    print(f"{sys.argv[3]}: {len(hero.joints)} Knochen, {len(hero.w.j['animations'])} Bewegungen, {Path(sys.argv[3]).stat().st_size / 1e6:.1f} MB")
