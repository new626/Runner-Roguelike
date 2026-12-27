"""Baut assets/models/scythe/scythe.glb: die Sense der Heldin, eigene Skriptarbeit ohne fremde Quellen.

  python tools/hero/build_scythe.py assets/models/scythe/scythe.glb

Liegt wie das Katana in der rechten Hand (Knochen J_Bip_R_Hand, Drehung aus der Sensen-Szene):
Ursprung ist die Hand, der Kopf zeigt nach -Z, das Blatt nach +X.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from build_hero import Hero, tube  # noqa: E402
from build_veyra import weapon  # noqa: E402
from glb import Writer  # noqa: E402

GRIP = np.array([0.070, -0.030, 0.0])  # wie beim Katana: Mitte der geschlossenen Faust
HEAD, BUTT = -1.12, 0.52
X, Y, Z = np.eye(3)


class Scythe(Hero):
    def __init__(self):
        self.w = Writer()
        self.nodes = self.w.j["nodes"]
        self.skin_meshes = []

    def rod(self, mat, points, r, outline=0.6, sides=10):
        """Runder Stab entlang der Punkte in der Blattebene, r ist der Radius je Punkt."""
        c = np.asarray(points, float)
        d = np.gradient(c, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        up = np.tile(Y, (len(c), 1))
        return self.prim(mat, *tube(c + GRIP, r, r, np.cross(up, d), up, sides), outline)

    def crescent(self, mat, start, angle, bend, length, width, thick, n=40):
        """Sichel: läuft von start in Richtung angle, krümmt sich um bend; die Schneide liegt innen."""
        t = np.linspace(0, 1, n)
        a = angle + bend * t ** 1.2
        d = np.cos(a)[:, None] * X + np.sin(a)[:, None] * Z
        c = start + np.vstack([np.zeros(3), np.cumsum((d[1:] + d[:-1]) / 2, 0)]) * length / (n - 1)
        inner = np.cross(d, Y) * -np.sign(bend)
        w = width * (0.55 + 0.45 * np.sin(np.pi * np.clip(t * 1.5 + 0.12, 0, 1))) * np.sqrt(np.clip(1 - t, 0, 1)) + 0.0006
        return self.prim(mat, *tube(c + GRIP, w, thick * np.sqrt(1 - t) + 0.0006, inner, np.tile(Y, (n, 1)), 8), 0.5)


def build(out):
    s = Scythe()
    blade, grip, metal = (s.material(kind, *weapon(kind)) for kind in ("blade", "grip", "metal"))
    glow = s.material("rune", np.full((4, 4, 3), (0.05, 0.30, 0.36)), np.full((4, 4, 3), (0.05, 0.60, 0.75)))
    t = np.linspace(0, 1, 30)
    shaft = np.stack([0.045 * np.sin(np.pi * 2 * t) * t, 0 * t, BUTT + (HEAD - BUTT) * t], 1)
    at = lambda z: np.array([np.interp(z, shaft[::-1, 2], shaft[::-1, 0]), 0, z])
    wrap = [at(z) for z in np.linspace(0.16, -0.42, 14)]
    prims = [s.rod(metal, shaft, np.full(30, 0.0135)), s.rod(grip, wrap, np.full(14, 0.0165))]
    for z, r in ((0.17, 0.021), (-0.43, 0.021), (-0.90, 0.022), (-1.02, 0.026)):
        prims.append(s.rod(metal, [at(z + 0.012), at(z - 0.012)], np.full(2, r)))
    prims.append(s.rod(metal, [at(BUTT - 0.01), [0, 0, BUTT + 0.05], [0, 0, BUTT + 0.13]], np.array([0.022, 0.018, 0.001])))
    head = at(HEAD)
    prims.append(s.rod(metal, [head + 0.10 * Z, head + 0.02 * Z, head - 0.05 * Z, head - 0.16 * Z], np.array([0.018, 0.034, 0.028, 0.001])))
    prims.append(s.crescent(blade, head - 0.04 * X, -0.32, 1.35, 1.02, 0.078, 0.009))
    prims.append(s.crescent(blade, head + 0.02 * X, np.pi + 0.35, -0.8, 0.26, 0.034, 0.008))
    rune = np.stack([head + 0.04 * Y, head - 0.04 * Y]) + GRIP
    prims.append(s.prim(glow, *tube(rune, 0.016, 0.016, np.tile(X, (2, 1)), np.tile(Z, (2, 1)), 8), 0.3))
    s.mesh("Scythe", prims)
    del s.nodes[0]["skin"]
    s.w.j["scenes"] = [{"nodes": [0]}]
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    s.w.save(out)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    build(sys.argv[1])
