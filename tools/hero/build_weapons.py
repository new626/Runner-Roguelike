"""Baut Katana, Sense und Karambit aus Tobias' Zeichnung: assets/models/<waffe>/<waffe>.glb

  python tools/hero/build_weapons.py assets/models

Braucht zusätzlich scipy und scikit-image. Der Umriss in tools/hero/waffen/entwurf.png wird zum Netz, seine
Breite zur Dicke, und die Zeichnung selbst liegt als Farbe auf beiden Seiten.
Lage in der Hand: Ursprung ist der Handknochen, die Faust liegt bei GRIP, die Spitze zeigt nach -Z,
die Schneide nach +X.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import Delaunay
from skimage.measure import approximate_polygon, find_contours

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
from build_hero import Hero  # noqa: E402
from build_veyra import normals  # noqa: E402
from glb import Writer  # noqa: E402

GRIP = np.array([0.070, -0.030, 0.0])
PAPER = np.array([114, 117, 124])


class Weapon(Hero):
    def __init__(self):
        self.w = Writer()
        self.nodes = self.w.j["nodes"]
        self.skin_meshes = []

    def save_as(self, name, prims, folder):
        self.mesh(name.capitalize(), prims)
        del self.nodes[0]["skin"]
        self.w.j["scenes"] = [{"nodes": [0]}]
        out = Path(folder) / name / f"{name}.glb"
        out.parent.mkdir(parents=True, exist_ok=True)
        self.w.save(out)
        print(out, sum(self.w.j["accessors"][p["indices"]]["count"] // 3 for p in prims), "Dreiecke")

    def cutout(self, name, rgb, mask, height, place, step=7):
        """Schneidet mask aus und gibt ihr beidseitig die Höhe height (in Bildpixeln).
        place(x, y, h) macht aus Bildpixeln Meter."""
        ys, xs = np.where(mask)
        y0, x0 = max(ys.min() - 4, 0), max(xs.min() - 4, 0)
        box = np.s_[y0:ys.max() + 5, x0:xs.max() + 5]
        mask, height, rgb = np.pad(mask[box], 1), np.pad(height[box], 1), np.pad(rgb[box], ((1, 1), (1, 1), (0, 0)), "edge")
        rim = []
        for c in find_contours(nd.gaussian_filter(mask.astype(float), 0.7), 0.5):
            c = approximate_polygon(c, 0.45)
            if len(c) < 5:
                continue
            for a, b in zip(c[:-1], c[1:]):
                n = max(1, int(np.ceil(np.linalg.norm(b - a) / step)))
                rim += [a + (b - a) * k / n for k in range(n)]
        rim = np.array(rim)
        deep = nd.distance_transform_edt(mask)
        gy, gx = np.mgrid[2:mask.shape[0]:step, 2:mask.shape[1]:step]
        inner = np.stack([gy.ravel(), gx.ravel()], 1)
        fine = np.stack(np.where((np.abs(deep - 3) < 0.5)), 1)[::4]  # Fase am Rand
        inner = np.concatenate([inner[deep[gy, gx].ravel() > 4.5], fine]).astype(float)
        p = np.concatenate([rim, inner])
        f = Delaunay(p).simplices
        mid = p[f].mean(1)
        area = np.abs(np.cross(np.c_[p[f[:, 1]] - p[f[:, 0]], np.zeros(len(f))], np.c_[p[f[:, 2]] - p[f[:, 0]], np.zeros(len(f))])[:, 2])
        f = f[(nd.map_coordinates(mask.astype(float), mid.T, order=1) > 0.5) & (area > 1e-3)]
        h = nd.map_coordinates(height, p.T, order=1)
        h[:len(rim)] = 0
        n = len(p)
        # Rückseite: eigene Punkte innen, der Rand ist gemeinsam.
        back = np.r_[np.arange(len(rim)), np.arange(n, n + len(inner))]
        x, y = np.r_[p[:, 1], inner[:, 1]] + x0 - 1, np.r_[p[:, 0], inner[:, 0]] + y0 - 1
        P = place(x, y, np.r_[h, -h[len(rim):]])
        side = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
        up = place(x, y, np.r_[h, -h[len(rim):]] + 1)[f[:, 0]] - P[f[:, 0]]
        f[(side * up).sum(1) < 0] = f[(side * up).sum(1) < 0][:, ::-1]
        F = np.concatenate([f, back[f][:, ::-1]])
        uv = np.stack([(np.r_[p[:, 1], inner[:, 1]] + 0.5) / mask.shape[1], (np.r_[p[:, 0], inner[:, 0]] + 0.5) / mask.shape[0]], 1)
        # Farbe über den Rand hinausziehen, sonst schimmert das Papier durch.
        near = nd.distance_transform_edt(~nd.binary_erosion(mask, iterations=2), return_distances=False, return_indices=True)
        color = rgb[near[0], near[1]]
        r, g, b = np.moveaxis(color, -1, 0)
        shine = np.clip((np.minimum(g, b) - r - 0.28) / 0.25, 0, 1)[..., None]
        return self.prim(self.material(name, color, color * shine), P, normals(P, F), uv, F, 0.3)


def star(shape, x, y, wide, high, bump):
    """Der vierzackige Stern steht aus der Fläche heraus."""
    gy, gx = np.mgrid[:shape[0], :shape[1]]
    return bump * np.clip(1.6 * (1 - np.sqrt(np.abs(gx - x) / wide) - np.sqrt(np.abs(gy - y) / high)), 0, 1)


def soft(height, mask, s=1.5):
    return nd.gaussian_filter(height, s) * mask


def main(folder):
    rgb = np.asarray(Image.open(HERE / "waffen/entwurf.png").convert("RGB"))
    paper = nd.binary_opening(np.abs(rgb.astype(int) - PAPER).max(2) < 9)
    lab, _ = nd.label(paper)
    size = np.bincount(lab.ravel())
    size[0] = 0
    solid = ~nd.binary_dilation(np.isin(lab, np.where(size > 5000)[0]))
    rgb = rgb / 255.0
    parts, _ = nd.label(solid)
    gy, gx = np.mgrid[:solid.shape[0], :solid.shape[1]]
    piece = lambda x, y: parts == parts[y, x]
    blade = lambda d, slope, top: np.minimum(d * slope, top)
    tube = lambda r, y: np.sqrt(np.clip(r ** 2 - (gy - y) ** 2, 0, None))
    at = lambda X, Y, Z: np.stack([X, Y, Z], 1) + GRIP

    # Katana: Achse bei y = 121. Das Stichblatt ist perspektivisch gezeichnet und wird eine eigene Scheibe.
    s, cut, gap = 0.00078, 392, 62  # Meter je Pixel; Lücke, die das Stichblatt in der Zeichnung füllt
    w = Weapon()
    m = piece(700, 130)
    d = nd.distance_transform_edt(m)
    hilt = m & (gx < cut)
    r = np.where(gx < 80, 36 * np.clip((gx - 18) / 40, 0, 1) ** 0.6, 27)
    guard_z = -0.070
    hold = lambda x, y, h: at((y - 121) * s * 0.62, h * s * 0.55, guard_z - (x - cut) * s * 0.92)
    prims = [w.cutout("katana_griff", rgb, hilt, soft(tube(r, 121), hilt), hold)]
    steel = m & ((gx > 478) | (gx > 440) & (np.abs(gy - 121) < 6 + (gx - 440) * 0.3))
    h = soft(blade(nd.distance_transform_edt(steel), 0.35, 4.5) + star(m.shape, 508, 121, 95, 66, 6), steel)
    prims.append(w.cutout("katana_klinge", rgb, steel, h, lambda x, y, h: at((y - 121) * s, h * s, guard_z - (x - cut - gap + 14) * s)))
    ring = rgb[24:218, 388:476].copy()  # Ellipse zum Kreis strecken
    disc = np.asarray(Image.fromarray((ring * 255).astype("u1")).resize((194, 194), Image.LANCZOS)) / 255.0
    qy, qx = np.mgrid[:194, :194] - 96.5
    q = np.hypot(qx, qy)
    left = disc[:, ::-1]
    disc = np.where((qx > 0)[..., None], left, disc)  # rechts verdeckt der Stern das Blatt
    holes = nd.binary_opening(np.abs(disc * 255 - PAPER).max(2) < 14) & (q > 34) & (q < 84)
    plate = (q < 95) & ~nd.binary_dilation(holes)
    disc[q < 30] = (0.10, 0.10, 0.13)
    lift = soft(np.where(q > 80, 6.0, 4.0), plate, 1)
    prims.append(w.cutout("katana_stichblatt", disc, plate, lift, lambda x, y, h: at((y - 96.5) * 0.00050, (x - 96.5) * 0.00046, guard_z - h * 0.0006), 5))
    w.save_as("katana", prims, folder)

    # Sense: Achse bei y = 752, der Schaft wird für die Faust schmaler.
    s = 0.0013
    w = Weapon()
    m = piece(700, 752)
    d = nd.distance_transform_edt(m)
    pole = (gx > 158) & (gx < 1185) & (np.abs(gy - 752) < 32)
    half = np.maximum(nd.gaussian_filter1d((pole & m).sum(0) / 2.0, 1), 1)[None]
    h = np.where(pole, np.sqrt(np.clip(half ** 2 - (gy - 752) ** 2, 0, None)), blade(d, 0.33, 9))
    h = np.where(gx <= 158, blade(d, 0.75, 22), h)
    feathers = (gx > 1185) & (gy > 560)
    h = np.where(feathers, blade(d, 0.6, 14), h)
    grey = nd.gaussian_filter(rgb.mean(2), 1.2)
    h = np.where(feathers & (d > 5), h + np.clip(grey - 0.2, -0.15, 0.3) * 14, h)
    h = np.where((gy > 790) & (gx < 1262), blade(d, 0.3, 3), h)  # Stofffetzen
    h = soft(h + star(m.shape, 1356, 675, 100, 140, 16), m)
    thin = lambda x: 0.60 + 0.40 * np.clip((x - 980) / 200, 0, 1) + 0.25 * np.clip((170 - x) / 60, 0, 1)
    prims = [w.cutout("sense", rgb, m, h, lambda x, y, h: at(-(y - 752) * s * np.where(np.abs(y - 752) < 60, thin(x), 1), h * s * thin(x), 0.56 - (x - 8) * s), 8)]
    w.save_as("scythe", prims, folder)

    # Karambit: Griffachse vom Ring zum Stern, Faust um die Wicklung. Umgekehrter Griff: Der Ring sitzt am
    # Zeigefinger, die Klinge kommt am kleinen Finger heraus (+Z) und zeigt am hängenden Arm nach unten.
    s = 0.00062
    w = Weapon()
    m = piece(330, 400)
    d = nd.distance_transform_edt(m)
    wrap = np.clip(1 - np.abs((gx - 320) / 95.0) ** 4, 0, 1)
    h = blade(d, 0.4, 7) + wrap * np.sqrt(np.clip(d, 0, 30)) * 2.6 * (d > 0)
    h = np.where(np.hypot(gx - 183, gy - 533) < 90, blade(d, 0.8, 9), h)
    h = soft(h + star(m.shape, 518, 374, 95, 85, 8), m)
    ax = np.array([400 - 215, 385 - 470.0])
    ax /= np.linalg.norm(ax)
    prims = [w.cutout("karambit", rgb, m, h, lambda x, y, h: at(
        (-(x - 320) * ax[1] + (y - 412) * ax[0]) * s, h * s, ((x - 320) * ax[0] + (y - 412) * ax[1]) * s), 6)]
    w.save_as("karambit", prims, folder)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
