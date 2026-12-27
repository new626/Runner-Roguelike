"""Baut assets/models/rogue/rogue.glb: Tobias' Kapuzenfigur auf einer CC0-Anime-Basis.

  python tools/hero/build_rogue.py vrm-samples mesh2motion-app assets/models/rogue/rogue.glb

Quellen, Bewegungen und Knochennamen wie bei build_hero.py. Einheiten in Metern, die Figur blickt
nach -Z, ihre rechte Seite ist +X. Vorlage: drei Ansichten (vorn, Seite, hinten) aus Tobias' Spiel
und das Modell dazu aus dem Asset Studio, nur als Formvorlage (Chibi, ohne Skelett).
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import rogue_paint as paint  # noqa: E402
from build_hero import SHORT, Hero, bake, smooth  # noqa: E402
from shapes import box, buckle, clip, frame_at, jag, join, loop, orient, place, rod, sheet, shell, spline, strap, two_sided, unit  # noqa: E402

TAU = 2 * np.pi
MASK_TOP = 1.461


def mask_edge(P):
    """Oberkante der Maske: über der Nase höher, zu den Ohren hin leicht steigend."""
    return MASK_TOP + 0.006 * smooth(0.03, 0.0, np.abs(P[:, 0])) + 0.012 * smooth(0.04, 0.10, np.abs(P[:, 0]))


def around(cx=0.0, cz=0.0):
    """Winkel um eine senkrechte Achse, Naht hinten. Bei cx > 0 je Bein um dessen eigene Mitte."""
    return lambda P: np.arctan2((np.abs(P[:, 0]) if cx else P[:, 0]) - cx, -(P[:, 2] - cz)) / TAU + 0.5


def around_arm(P):
    return np.arctan2(P[:, 1] - 1.297, -P[:, 2]) / TAU + 0.5


def torso(P):
    return np.minimum(0.165 - np.abs(P[:, 0]), P[:, 1] - 0.7)


def legs(P):
    return 0.9 - P[:, 1]


def arms(P):
    return P[:, 1] - 1.2


class Rogue(Hero):
    cloth = staticmethod(paint.weapon)

    def __init__(self, vrm):
        super().__init__(vrm)
        self.mats = {}
        self.pieces = {}

    def mat(self, name):
        if name not in self.mats:
            c, g = paint.CLOTH[name]()
            self.mats[name] = self.material(name, c, g, double=name.startswith("cape"))
        return self.mats[name]

    # ----- Körper, Gesicht, Haare -----
    def base(self):
        for m in self.src.j["meshes"]:
            prims, names = [], None
            for mat, P, N, UV, J, W, F, morphs in self.parts(m):
                name = next(v for k, v in SHORT.items() if k in mat["name"])
                if name in ("jacket", "shoes", "mouth"):
                    continue
                img = self.texture(mat)
                a = np.asarray(img, float) / 255
                rgb, alpha = a[..., :3], mat.get("alphaMode", "OPAQUE")
                factor, outline = mat["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1]), 0.0
                if name == "skin":
                    self.body = (P, N, UV, J, W, F)
                    pos = bake(img.size, F, UV, P)
                    suit = paint.suit(pos)
                    rgb, outline = paint.skin(rgb, pos), 1.0
                    P, N, UV, J, W, F = clip(self.body, P[:, 1] - 0.30)
                elif name == "face":
                    rgb = rgb * paint.SKIN
                    outline = self.face_outline(UV)
                    # Unter der Maske nur einen schmalen Rand stehen lassen, sonst sticht der Kiefer durch.
                    self.face = (P, N, UV, J, W, F)
                    low = (P[F][..., 1] < mask_edge(P)[F] - 0.012).all(1) & (P[F][..., 2] < 0.0).all(1)
                    F = F[~low]
                elif name == "hair":
                    F = self.fringe(P, J, F)
                    rgb, outline = paint.hair(rgb), 0.7
                elif name == "iris":
                    rgb = paint.iris(rgb)
                elif name in ("brow", "lash", "eyeline"):
                    if name == "brow":  # kräftige, tiefere Brauen wie in der Vorlage
                        P[:, 1] = 1.524 + (P[:, 1] - 1.518) * 2.0
                        P[:, 2] -= 0.007
                    factor = [0.07, 0.03, 0.03, 1]
                rgba = np.dstack([rgb, a[..., 3]]) if alpha != "OPAQUE" else rgb
                if name == "hair" and "hair" in self.mats:
                    continue  # zweites Haarmaterial: nur die Katzenohren
                self.mats[name] = self.material("fringe" if name == "hair" else name, rgba, None, alpha, factor, double=name == "hair")
                names = list(morphs) or names
                prims.append(self.prim(self.mats[name], P, N, UV, F, outline, J, W, morphs.values()))
            if prims:
                self.mesh(m["name"].split(".")[0], prims, extras=names)
        self.mats["suit"] = self.material("suit", suit)

    @staticmethod
    def fringe(P, J, F):
        """Nur Pony und Schläfensträhnen: Zöpfe, Ohren und Hinterkopf säßen in der Kapuze."""
        _, w = np.unique(P.round(5), axis=0, return_inverse=True)
        lab = np.arange(w.max() + 1)
        tri = w.ravel()[F]
        while True:
            low = lab[tri].min(1)
            new = lab.copy()
            for k in range(3):
                np.minimum.at(new, tri[:, k], low)
            if (new == lab).all():
                break
            lab = new
        keep = np.zeros(len(F), bool)
        group = lab[tri[:, 0]]
        for g in np.unique(group):
            q = P[F[group == g]].reshape(-1, 3)
            keep[group == g] = q[:, 2].min() < -0.025 and q[:, 1].min() > 1.425 and np.abs(q[:, 0]).max() < 0.118 and q[:, 1].max() < 1.655
        return F[keep]

    # ----- Hilfen -----
    def near(self, P):
        """Gewichte vom nächsten Körperpunkt, damit Kleidung dem Körper folgt."""
        B = self.body[0]
        i = np.concatenate([((B[None] - q[:, None]) ** 2).sum(-1).argmin(1) for q in np.array_split(P, len(P) // 400 + 1)])
        return self.body[3][i], self.body[4][i]

    def fixed(self, n, *weights):
        """Gleiche Gewichte für alle Punkte: (Knochen, Gewicht), das Gewicht darf je Punkt verschieden sein."""
        J, W = np.zeros((n, 4), int), np.zeros((n, 4))
        for k, (bone, w) in enumerate(weights):
            J[:, k], W[:, k] = self.joints.index(bone), w
        return J, W

    def add(self, mat, part, weights=None, outline=1.0):
        """part: (P, N, UV, F) mit weights=(J, W), oder (P, N, UV, J, W, F)."""
        if len(part) == 6:
            P, N, UV, J, W, F = part
        else:
            P, N, UV, F = part
            J, W = weights if weights is not None else self.near(P)
        self.pieces.setdefault(mat, []).append((P, N, UV, J, W, np.broadcast_to(outline, len(P)), F))

    def outfit(self):
        """Ein Teil je Material: weniger Zeichenaufrufe im Spiel."""
        prims = []
        for mat, parts in self.pieces.items():
            P, N, UV, J, W, outline, F = join(*parts)
            prims.append(self.prim(self.mat(mat), P, N, UV, F, outline, J, W))
        self.mesh("Outfit", prims)

    def on_body(self, x, y, front=True, lift=0.0):
        """Punkt, Normale und Gewichte der Körperoberfläche vorn bei (x, y)."""
        P, N = self.body[0], self.body[1]
        d = (P[:, 0] - x) ** 2 + (P[:, 1] - y) ** 2 + (10.0 * (N[:, 2] > -0.2) if front else 0)
        i = np.argsort(d)[:4]
        n = N[i].mean(0) / np.linalg.norm(N[i].mean(0))
        return np.array([x, y, P[i, 2].mean()]) + n * lift, n, (self.body[3][i[0]], self.body[4][i[0]])

    def buckle(self, x, y, w, h, lift, up=(0, 1, 0)):
        p, n, (j, wt) = self.on_body(x, y, lift=lift)
        part = place(buckle(w, h), frame_at(n, up), p)
        k = len(part[0])
        self.add("brass", part, (np.tile(j, (k, 1)), np.tile(wt, (k, 1))), 0.7)

    # ----- Anzug und Gurte -----
    def suit(self):
        neck = lambda P: np.where(P[:, 2] < 0, 1.235 + np.abs(P[:, 0]) * 0.75, 1.32) - P[:, 1]  # noqa: E731
        self.add("suit", shell(self.body, 0.005, torso, neck, lambda P: 0.128 - np.abs(P[:, 0]) - 0.35 * np.maximum(P[:, 1] - 1.24, 0), lambda P: P[:, 1] - 0.93))
        self.add("suit", shell(self.body, 0.010, lambda P: P[:, 1] - 0.765 - 0.02 * np.sin(np.abs(P[:, 0]) * 30), lambda P: 0.98 - P[:, 1]))
        self.add("suit", shell(self.body, 0.004, lambda P: 0.70 - P[:, 1], lambda P: P[:, 1] - 0.30))
        fingers = lambda P: np.minimum(0.625 - np.abs(P[:, 0]), P[:, 2] + 0.078)  # noqa: E731
        self.add("suit", shell(self.body, 0.0028, arms, lambda P: np.abs(P[:, 0]) - 0.49, fingers))

        body, leg = around(), around(0.062, 0.01)
        self.add("strap", strap(self.body, 0.016, lambda P: P[:, 1] - 1.012, 0.021, body, torso))
        self.add("strap", strap(self.body, 0.010, lambda P: P[:, 1] - 1.085, 0.010, body, torso))
        self.add("strap", strap(self.body, 0.021, lambda P: P[:, 1] - (0.915 + 0.38 * P[:, 0]), 0.019, body, torso))
        tilt = np.array([0.72, 0.69])
        self.add("strap", strap(self.body, 0.013, lambda P: (P[:, :2] - [0.0, 1.165]) @ tilt, 0.015, body, torso,
                                lambda P: 0.125 - np.abs(P[:, 0]), lambda P: P[:, 1] - 1.0))
        self.add("strap", strap(self.body, 0.011, lambda P: P[:, 1] - 0.695, 0.017, leg, legs))
        self.add("strap", strap(self.body, 0.007, lambda P: np.abs(P[:, 0]) - 0.232, 0.011, around_arm, arms))
        self.add("strap", strap(self.body, 0.009, lambda P: np.abs(P[:, 0]) - 0.500, 0.013, around_arm, arms))
        self.buckle(0.0, 1.012, 0.052, 0.050, 0.020)
        self.buckle(0.0, 1.085, 0.030, 0.026, 0.014)
        self.buckle(-0.005, 1.170, 0.030, 0.036, 0.018, (0.72, 0.69, 0))
        for s in (-1, 1):
            self.buckle(s * 0.066, 0.695, 0.040, 0.042, 0.015)
        # Bandagen: Lagen, die wie Dachziegel übereinander liegen
        x = np.linspace(0.335, 0.487, 40)
        lap = (np.linspace(0, 6, 40) % 1) * 0.004
        a = np.linspace(0, TAU, 21)
        r = np.interp(x, [0.33, 0.40, 0.49], [0.036, 0.036, 0.028]) + lap
        z = np.interp(x, [0.33, 0.42, 0.49], [0.004, 0.0, -0.007])
        for s in (-1, 1):
            P = np.stack([s * (x[:, None] + 0.006 * np.sin(a)), 1.298 + np.cos(a) * r[:, None] * 0.93, z[:, None] + np.sin(a) * r[:, None]], -1)
            self.add("bandage", sheet(P, True, np.array([s * 0.41, 1.298, 0.0])))

    # ----- Stiefel -----
    def boots(self):
        a = np.linspace(0, TAU, 33)
        front = np.maximum(-np.cos(a), 0) ** 6
        for S, s in (("L", -1), ("R", 1)):
            shin, foot, toe = (f"J_Bip_{S}_{b}" for b in ("LowerLeg", "Foot", "ToeBase"))

            def tube(y, grow, extra=0.0, s=s):
                y = np.asarray(y, float)
                keys = [0.10, 0.20, 0.30, 0.40, 0.47]
                cx, rx = np.interp(y, keys, [.048, .050, .0545, .0585, .060]), np.interp(y, keys, [.036, .031, .034, .043, .043])
                cz, rz = np.interp(y, keys, [.022, .031, .039, .042, .037]), np.interp(y, keys, [.046, .038, .040, .052, .055])
                g = np.asarray(grow)
                return np.stack([s * cx[:, None] + np.sin(a) * (rx + g)[:, None], np.broadcast_to((y + 0 * g)[:, None], (len(y), len(a))) + extra * front,
                                 cz[:, None] + np.cos(a) * (rz + g)[:, None]], -1)

            def leg(P, foot=foot, shin=shin):
                f = smooth(0.19, 0.11, P[:, 1])
                return self.fixed(len(P), (shin, 1 - f), (foot, f))

            axis = np.array([s * 0.055, 0.3, 0.035])
            shaft = sheet(tube(np.linspace(0.11, 0.43, 14), np.full(14, 0.010)), True, axis)
            self.add("leather", shaft, leg(shaft[0]))
            for y, h in ((0.335, 0.017), (0.235, 0.017)):  # Riemen am Schaft
                band = sheet(tube([y - h, y - h, y + h, y + h], [0.009, 0.019, 0.021, 0.009]), True, axis)
                self.add("strap", self.wrap_uv(band), leg(band[0]))
            # Stulpe unter dem Knie, vorn spitz nach unten
            y = np.array([0.47, 0.475, 0.472, 0.44, 0.40, 0.398, 0.41])
            P = tube(y, [0.006, 0.012, 0.018, 0.022, 0.030, 0.026, 0.012])
            P[2:, :, 1] -= front * np.array([0, 0.012, 0.042, 0.042, 0.03])[:, None]
            P[2:6, :, 2] -= front * np.array([0.0, 0.006, 0.010, 0.008])[:, None]
            cuff = sheet(P, True, axis)
            self.add("cuff", cuff, leg(cuff[0]))
            for q in (-0.75, 0.75):
                p = np.array([s * 0.059 + np.sin(np.pi + q) * 0.069, 0.432, 0.04 + np.cos(np.pi + q) * 0.077])
                stud = place(box((0.015, 0.015, 0.012), 1.0), frame_at([np.sin(np.pi + q), 0, np.cos(np.pi + q)]), p)
                self.add("brass", stud, leg(stud[0]), 0.6)

            def ring(y, back, tip, wide, s=s):
                """Waagerechter Schnitt durch den Schuh: Ferse bei z=back, Spitze bei z=tip."""
                c, half = (back + tip) / 2, (back - tip) / 2
                q = np.stack([np.sin(a), np.cos(a)], -1)
                q = np.sign(q) * np.abs(q) ** 0.72
                ball = 1 + 0.10 * np.maximum(-q[:, 1], 0)  # vorn breiter als an der Ferse
                return np.stack([s * 0.052 + q[:, 0] * wide * ball, np.full(len(a), y), c + q[:, 1] * half], -1)

            def step(P, toe=toe, foot=foot):
                f = smooth(-0.075, -0.105, P[:, 2]) * smooth(0.12, 0.08, P[:, 1])
                return self.fixed(len(P), (foot, 1 - f), (toe, f))

            sole = sheet(np.stack([ring(*r) for r in ((0.0, .05, -.09, .01), (0.0, .090, -.152, .053), (.004, .094, -.158, .057), (.028, .094, -.158, .057), (.032, .088, -.150, .052), (.032, .05, -.09, .01))]), True, np.array([s * .05, .016, -.03]))
            self.add("sole", sole, step(sole[0]))
            upper = sheet(np.stack([ring(*r) for r in ((.028, .088, -.148, .052), (.045, .090, -.151, .054), (.072, .088, -.148, .054), (.092, .085, -.134, .051), (.106, .082, -.100, .047),
                                                       (.116, .080, -.062, .045), (.130, .077, -.040, .043), (.150, .076, -.026, .042))]), True, np.array([s * .05, .07, -.02]))
            self.add("leather", upper, step(upper[0]))
            # Riemen über dem Spann
            t = np.linspace(-1.35, 1.35, 19)
            P = np.stack([np.stack([s * 0.052 + np.sin(t) * 0.062, 0.050 + np.cos(t) * (0.066 + k[1]), np.full(19, k[0]) + 0.012 * np.cos(t) * -1], -1)
                          for k in ((-0.040, 0.004), (-0.044, 0.018), (-0.074, 0.006), (-0.078, -0.010))])
            band = sheet(P, False, np.array([s * 0.052, 0.04, -0.055]))
            self.add("strap", self.wrap_uv(band), step(band[0]))

    @staticmethod
    def wrap_uv(part):
        """Gurt-Textur auf eine Fläche, deren Reihen quer zum Gurt liegen."""
        P, N, UV, F = part
        return P, N, np.stack([UV[:, 0] * 0.52, np.where(UV[:, 1] < 0.5, 0.0, 1.0)], 1), F

    # ----- Kapuze, Maske, Haarsträhnen -----
    def head(self):
        x, y, z = self.face[0].T
        nose = 0.0045 + 0.006 * np.exp(-(x / 0.012) ** 2) * smooth(1.40, 1.44, y)
        mask = self.mask_shell(nose)
        self.add("mask", mask, outline=np.where((np.abs(mask[0][:, 0]) < 0.022) & (np.abs(mask[0][:, 1] - 1.42) < 0.014), 0.0, 1.0))
        neck = shell(self.body, 0.006, lambda P: 0.075 - np.abs(P[:, 0]), lambda P: P[:, 1] - 1.325, lambda P: 1.43 - P[:, 1])
        self.add("mask", neck)

        a = np.linspace(0, TAU, 49)
        ca, sa = np.cos(a), np.sin(a)
        #        t    x     y      z      breit  hoch  tief  Neigung
        keys = [(0.00, .000, 1.530, -.040, .126, .144, .150, -33), (0.05, .000, 1.530, -.032, .138, .154, .160, -30),
                (0.20, .000, 1.530, -.005, .152, .162, .168, -16), (0.38, .000, 1.530, .050, .160, .160, .165, 0),
                (0.54, .004, 1.532, .105, .148, .143, .150, 12), (0.66, .010, 1.550, .150, .115, .112, .125, 28),
                (0.76, .022, 1.580, .185, .075, .076, .085, 48), (0.85, .038, 1.585, .222, .046, .046, .046, 80),
                (0.93, .055, 1.545, .252, .026, .026, .026, 115), (1.00, .068, 1.490, .262, .002, .002, .002, 130)]
        keys = np.array(keys)
        t = np.linspace(0, 1, 46)
        k = spline(t, keys[:, 0], keys[:, 1:], 3)

        def rings(k, scale=1.0, dz=0.0):
            q = np.radians(k[:, 6])[:, None]
            up = np.where(ca > 0, ca * k[:, 4:5] * (1 + 0.06 * np.maximum(ca, 0) ** 8), ca * k[:, 5:6]) * scale
            # Oben schmal, auf Höhe der Wangen am breitesten, wie im Modell aus dem Asset Studio
            taper = 1 + 0.10 * np.exp(-((ca + 0.45) / 0.35) ** 2) - 0.10 * np.maximum(ca, 0)
            side = np.sign(sa) * np.abs(sa) ** 0.85 * k[:, 3:4] * scale * taper
            fold = 1 + 0.018 * np.sin(a * 6 + 1) * smooth(0.1, 0.5, t[:len(k)])[:, None]
            return np.stack([k[:, 0:1] + side * fold, k[:, 1:2] + up * np.cos(q) * fold, k[:, 2:3] + up * np.sin(q) + dz], -1)

        outer = rings(k)
        lining = rings(k[:26], 0.925, 0.004)[::-1]
        lining[0] = lining[0].mean(0)
        middle = k[:, None, :3]
        out = sheet(outer, True, middle)
        roll = np.stack([lining[-1], (lining[-1] + outer[0]) / 2 + [0, 0, -0.006], outer[0]])
        rim = sheet(roll, True, k[0, :3] + [0, 0, 0.05])
        inn = sheet(lining, True, k[:26, None, :3][::-1])
        inn = orient(inn[0], -inn[1], inn[2], inn[3])
        for name, part in (("hood", out), ("hood_rim", rim), ("lining", inn)):
            low = smooth(1.44, 1.37, part[0][:, 1])
            self.add(name, part, self.fixed(len(part[0]), ("J_Bip_C_Head", 1 - 0.6 * low), ("J_Bip_C_Neck", 0.3 * low), ("J_Bip_C_UpperChest", 0.3 * low)), 0.0 if name == "lining" else 1.0)

        # Lange Strähnen neben dem Gesicht, fallen vor den Schal
        for s in (-1, 1):
            for x0, x1, z1, y1, w in ((.092, .106, -.082, 1.340, .017), (.100, .112, -.052, 1.395, .015), (.084, .092, -.092, 1.435, .012)):
                q = np.linspace(0, 1, 16)
                c = spline(q, [0, .35, .7, 1], [[s * x0 * .8, 1.62, -.035], [s * (x0 + .008), 1.55, -.055], [s * x1, (1.53 + y1) / 2 - .01, z1 + .004], [s * (x1 - .008), y1, z1]], 2)
                width = w * np.minimum(1, (1 - q) * 2.2) ** 0.8 * smooth(-0.05, 0.3, q) + 0.0004
                b = np.linspace(0, TAU, 11)
                P = c[:, None] + np.stack([np.cos(b) * width[:, None] * 0.75, 0 * b * width[:, None], np.sin(b) * width[:, None] * 0.55 + np.cos(b) * width[:, None] * 0.5 * s], -1)
                lock = sheet(P, True, c[:, None])
                self.add("lock", lock, self.fixed(len(lock[0]), ("J_Bip_C_Head", 1.0)), 0.8)

    def mask_shell(self, nose):
        P, N, UV, J, W, F = self.face
        P, (x, y, _) = P.copy(), P.T
        lips = (np.abs(x) < 0.017) & (np.abs(y - 1.4211) < 0.0008)  # Mundspalt schließen
        P[lips, 0], P[lips, 1] = x[lips].round(3), 1.4211
        P[lips, 2] = np.interp(np.abs(P[lips, 0]), [0, 0.008, 0.015], [-0.0890, -0.0882, -0.0870])
        N = N.copy()
        N[lips] = unit(np.stack([P[lips, 0] * 12, 0 * x[lips] - 0.1, 0 * x[lips] - 1], 1))
        # Straffer Stoff statt nachgeformter Lippen: Punkte rund um den Mund glätten
        _, weld = np.unique(P.round(4), axis=0, return_inverse=True)
        weld = weld.ravel()
        soft = smooth(1.0, 0.5, np.hypot(P[:, 0] / 0.045, (P[:, 1] - 1.420) / 0.026))[:, None]
        a, b = np.concatenate([F, F[:, ::-1]]).ravel(), np.concatenate([np.roll(F, 1, 1), np.roll(F, 1, 1)[:, ::-1]]).ravel()
        for field in (P, N):
            for _ in range(60):
                total, count = np.zeros((weld.max() + 1, 3)), np.zeros(weld.max() + 1)
                np.add.at(total, weld[a], field[b])
                np.add.at(count, weld[a], 1)
                field += ((total / np.maximum(count, 1)[:, None])[weld] - field) * soft * 0.6
        N = unit(N)
        keep = np.minimum(mask_edge(P) - P[:, 1], 0.012 - P[:, 2])
        return shell(clip((P + N * nose[:, None], N, UV, J, W, F), keep), 0.0008)

    # ----- Schal, Schulterkragen, Umhang -----
    def cape(self):
        a = np.linspace(0, TAU, 61)
        for k, (rx, rz, h, tilt, thick) in enumerate(((.112, .104, 1.372, .010, .024), (.142, .122, 1.338, -.006, .025))):
            b = np.linspace(0, TAU, 15)
            fold = thick * (1 + 0.13 * np.sin(a * 4 + k * 2) + 0.06 * np.sin(a * 9))
            c = np.stack([np.sin(a) * rx, h + tilt * np.cos(a) + 0.005 * np.sin(a * 3 + k), 0.012 + np.cos(a) * rz], 1)
            rad = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
            ridge = 1 + 0.12 * np.sin(b * 5 + 1)
            P = c[:, None] + (np.cos(b) * ridge)[None, :, None] * rad[:, None] * fold[:, None, None] * 0.95 + (np.sin(b) * ridge)[None, :, None] * np.array([0, 1.0, 0]) * fold[:, None, None]
            wrap = sheet(P, True, c[:, None])
            self.add("scarf", wrap, self.fixed(len(wrap[0]), ("J_Bip_C_UpperChest", 0.6 + 0.2 * k), ("J_Bip_C_Neck", 0.4 - 0.2 * k)))
        big = place(buckle(0.052, 0.052, 0.0050), frame_at([0.42, 0.12, -0.9], (0.12, 1, 0)), np.array([0.062, 1.338, -0.130]))
        self.add("brass", big, self.fixed(len(big[0]), ("J_Bip_C_UpperChest", 1.0)), 0.8)

        # Kragen: Zackenrand über Schultern und Brust, liegt in Ruhe waagerecht auf den Armen
        a = np.linspace(0, TAU, 145)
        t = np.linspace(0, 1, 12)[:, None]
        side, tooth = np.abs(np.sin(a)), jag(np.linspace(0, 1, 145), 19, 5, 0.3)
        tooth[-1] = tooth[0]
        reach = 0.62 + 0.38 * tooth
        s = t * reach
        rx, rz = .125 + .125 * s, np.where(np.cos(a) > 0, .115 + .035 * s, .105 + .030 * s)
        drop = np.where(np.cos(a) > 0, 0.150, 0.105) * (1 - side ** 3) + 0.006
        P = np.stack([np.sin(a) * rx, 1.352 - drop * s ** 1.3 - 0.004 * np.sin(a * 11) * s, 0.012 + np.cos(a) * rz], -1)
        out, inn = two_sided(P, 0.005, np.array([0, 1.15, 0.0]))
        for name, part in (("collar", out), ("cape_in", inn)):
            self.add(name, part)

        # Umhang: zwei Lagen auf denselben Knochenketten
        def surface(u, v, lift):
            """u quer (-1 bis 1), v Fallhöhe in Metern."""
            f = v / 0.95
            q = np.radians(86) * u
            wave = 0.016 * np.sin(q * 9 + 0.6) * smooth(0.05, 0.6, f)
            rx, rz = .160 + .270 * f ** 0.8 + wave + lift, .085 + .165 * f ** 0.9 + wave + lift
            return np.stack([np.sin(q) * rx, 1.325 - v, 0.010 + np.cos(q) * rz], -1)

        chains, bones = np.linspace(-0.84, 0.84, 5), 7
        for i, u in enumerate(chains):
            self.chain(f"Cape_{i}", "J_Bip_C_UpperChest", surface(np.full(bones, u), np.linspace(0.03, 0.90, bones), 0))
        ids = np.array([[self.joints.index(f"Cape_{i}_{k}") for k in range(bones)] for i in range(5)])

        def hang(u, v):
            ci, bi = np.clip((u + 0.84) / 0.42, 0, 3.999), np.clip((v - 0.03) / 0.145, 0, bones - 1.001)
            c0, b0 = ci.astype(int), bi.astype(int)
            cf, bf = smooth(0, 1, ci - c0), bi - b0
            J = np.stack([ids[c0, b0], ids[c0 + 1, b0], ids[c0, b0 + 1], ids[c0 + 1, b0 + 1]], 1)
            return J, np.stack([(1 - cf) * (1 - bf), cf * (1 - bf), (1 - cf) * bf, cf * bf], 1)

        m = 181
        u = np.linspace(-1, 1, m)
        for name, teeth, seed, low, lift, base in (("cape", 13, 11, 0.45, 0.0, lambda x: .80 + .15 * np.abs(x / .7) ** 2 * (np.abs(x) < .7) + .05 * np.exp(-(x / .10) ** 2) + (.15 - .55 * smooth(.7, 1.02, np.abs(x))) * (np.abs(x) >= .7)),
                                                   ("cape_top", 13, 23, 0.40, 0.016, lambda x: .50 + .07 * np.abs(x) - .30 * smooth(.6, 1.02, np.abs(x)))):
            t = np.linspace(0, 1, 61)[:, None]
            length = base(u) - 0.25 * (1 - jag((u + 1) / 2, teeth, seed, low))
            v = t * length
            uu = np.broadcast_to(u, v.shape)
            out, inn = two_sided(surface(uu, v, lift), 0.006, np.array([0, 0.9, -0.15]))
            w = hang(uu.ravel(), v.ravel())
            self.add(name, out, w)
            self.add("cape_in", inn, w)

    # ----- Tasche und Phiolen an der rechten Hüfte -----
    def gear(self):
        def hip(part, k=0.55):
            return self.fixed(len(part[0]), ("J_Bip_C_Hips", 1 - k), ("J_Bip_R_UpperLeg", k))

        axes = frame_at([0.80, 0.05, -0.60])
        at = np.array([0.166, 0.895, -0.072])
        for mat, size, bevel, off in (("leather_brown", (.092, .105, .046), .35, (0, 0, 0)), ("leather_brown", (.100, .055, .056), .35, (0, .030, .003)),
                                      ("strap_plain", (.020, .050, .062), .4, (0, .010, .004)), ("brass", (.017, .017, .012), 1.0, (0, .000, .036))):
            part = place(box(size, bevel), axes, at + np.asarray(off) @ axes)
            self.add(mat, part, hip(part), 0.8)
        # Ring am Gürtel, daran zwei Phiolen an einer kleinen Kette mit eigenem Schwung
        top = np.array([0.083, 0.965, -0.142])
        self.chain("Charm", "J_Bip_C_Hips", [top, top - [0, 0.045, 0], top - [0, 0.12, 0]])
        q = np.linspace(0, TAU, 20, endpoint=False)
        ring = loop(np.stack([top[0] + np.sin(q) * .017, top[1] - .020 + np.cos(q) * .021, top[2] + 0 * q], -1), 0.0036)
        self.add("brass", ring, self.fixed(len(ring[0]), ("Charm_0", 1.0)), 0.6)
        for dx, dy in ((-0.014, 0.0), (0.014, -0.006)):
            p = top + [dx, dy - 0.045, 0]
            for mat, y0, y1, r in (("brass", 0.004, -0.014, .0105), ("brass", -0.012, -0.022, .0128), ("vial", -0.020, -0.082, .0110), ("brass", -0.078, -0.088, .0120)):
                part = rod(p + [0, y0, 0], p + [0, y1, 0], r, 12)
                self.add(mat, part, self.fixed(len(part[0]), ("Charm_1", 1.0)), 0.7)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    rogue = Rogue(Path(sys.argv[1]) / "vroid/beta/HairSample_Female.vrm")
    rogue.base()
    rogue.suit()
    rogue.boots()
    rogue.head()
    rogue.cape()
    rogue.gear()
    rogue.outfit()
    rogue.katana()
    rogue.animations(Path(sys.argv[2]) / "static/assets/human/animations")
    Path(sys.argv[3]).parent.mkdir(parents=True, exist_ok=True)
    rogue.save(sys.argv[3])
    print(f"{sys.argv[3]}: {len(rogue.joints)} Knochen, {len(rogue.w.j['animations'])} Bewegungen, {Path(sys.argv[3]).stat().st_size / 1e6:.1f} MB")
