"""Boss: Neon-Oni im Rüstzeug."""
import math

from mathutils import Matrix, Vector as V

import rig as rigs
from common import ARMOR, B, CHEST, HEAD, HIPS, SIDES, blade, bump, greaves, legs, mask_surface, ring, steps
from parts import curve

SHOGUN = {**ARMOR, "mask": "#f0dfd2", "plate": "#5b1230", "cloth": "#221433", "gold": "#e0a040", "bone": "#efe4da", "mane": "#f1ecf7",
          "rope": "#c9a878", "glow": "#ff5a1f"}

# Name: (Clip, Start, Ende, Art, Tempo)
SHOGUN_CLIPS = {
    "idle": ("one-hand-weapon-idle", 0, None, "loop", 0.8), "walk": ("walk-large", 0, None, "loop", 0.85),
    "run": ("polearm-run", 0, None, "loop", 0.85), "slam": ("two-handed-overhead-slam", 0, None, "pin", 0.85),
    "sweep": ("two-handed-horizontal-swing", 0, None, "pin", 0.85), "combo": ("one-hand-slash-combo", 0, None, "", 0.8),
    "ground_pound": ("attack-ground-pound", 0, None, "pin", 0.9), "jump_attack": ("jump-attack", 0, None, "pin", 0.85),
    "roar": ("zombie-yell", 0, None, "", 0.8), "power_up": ("power-up", 0, None, "", 0.85),
    "hit": ("hit-chest", 0, None, "", 0.8), "stagger": ("tired-kneeling", 0, None, "loop", 0.9),
    "death": ("death-b", 0, None, "", 0.8),
}


def shogun(kit, rig, body, J):
    """Neon-Oni im schweren Rüstzeug: Hörnerhelm, Dämonenmaske, Mähne, Donnerring auf dem Rücken, Riesenschwert."""
    head, neck, chest, hips = J[HEAD], J[B("C", "Neck")], J[CHEST], J[HIPS]
    legs(kit, J, "cloth", 1.38, 1.45, hem=0.12)
    greaves(kit, J, "plate", "gold", 0.118, 0.156, tip=0.10)
    waist = J[B("C", "Spine")].z
    arm = J[B("R", "UpperArm")]
    torso = lambda h: {CHEST: 1.0} if h > chest.z else {B("C", "Chest"): 1.0}

    # Rumpf: Kegel mit geschnürten Reihen
    kit.loft([(hips.z - 0.12, 0, 0, 0.17, 0.15), (hips.z, 0, 0, 0.215, 0.175), (waist + 0.03, 0, 0, 0.19, 0.155)], "cloth", HIPS, sub=4)
    rows = [(waist + 0.02, 0.180, 0.145), (chest.z - 0.09, 0.195, 0.160), (chest.z, 0.222, 0.180), (chest.z + 0.08, 0.246, 0.196)]
    for (h0, rx0, ry0), (h1, rx1, ry1) in zip(rows, rows[1:]):
        kit.loft([(h0 - 0.012, 0, 0.006, rx0 + 0.016, ry0 + 0.016), (h1, 0, 0.006, rx1 + 0.002, ry1 + 0.002)], "plate", ("h", torso), power=2.5, n=40, bevel=0.004)
        kit.tube(ring(V((0, 0.006, h0 - 0.012)), rx0 + 0.016, ry0 + 0.016, 48), 0.006, "gold", B("C", "Chest") if h0 < chest.z else CHEST, closed=True, n=6)
    kit.loft([(chest.z + 0.075, 0, 0.004, 0.250, 0.200), (arm.z - 0.02, 0, 0, 0.250, 0.194), (arm.z + 0.045, 0, -0.012, 0.190, 0.150),
              (neck.z + 0.02, 0, -0.012, 0.105, 0.098)], "dark", CHEST, sub=4, power=2.4, n=36)
    for k in range(3):
        kit.shell((0, -0.005, neck.z - 0.055 + 0.030 * k), (0, -0.005, neck.z + 0.020 + 0.030 * k), (0, -1, 0), 0.165 - 0.018 * k, 0.175 - 0.018 * k, 150, "dark" if k % 2 else "plate", CHEST,
                  flare=((0, 1.0), (1, 1.10)), trim="gold", trim_r=0.0045, nu=30, nv=3)
    # Kern in der Brust
    core = V((0, 0.212, chest.z + 0.105))
    face_y = Matrix.Translation(core)
    circle = lambda r, n=28: [(math.cos(2 * math.pi * i / n) * r, math.sin(2 * math.pi * i / n) * r) for i in range(n)]
    kit.plate(circle(0.075), 0.030, face_y, "gold", CHEST, bevel=0.006)
    kit.plate(circle(0.058), 0.044, face_y, "suit", CHEST)
    kit.plate([(0, 0.050), (0.017, 0.012), (0.042, -0.026), (0, -0.010), (-0.042, -0.026), (-0.017, 0.012)], 0.056, face_y, "glow", CHEST)
    for sx in (-1, 1):
        kit.tube(curve([(sx * 0.07, 0.205, chest.z + 0.12), (sx * 0.15, 0.180, chest.z + 0.16), (sx * 0.20, 0.10, arm.z + 0.02)]), 0.008, "glow", CHEST)

    # Hüfte: gedrehtes Seil und Plattenrock
    for phase in (0, math.pi):
        pts = [p + V((math.cos(2 * math.pi * i / 72) * math.cos(i * 1.05 + phase) * 0.019, math.sin(2 * math.pi * i / 72) * math.cos(i * 1.05 + phase) * 0.019,
                      math.sin(i * 1.05 + phase) * 0.019)) for i, p in enumerate(ring(V((0, 0.004, waist + 0.025)), 0.222, 0.186, 72))]
        kit.tube(pts, 0.024, "rope", HIPS, closed=True, n=8)
    for deg in (-150, -105, -58, 58, 105, 150):
        t = math.radians(deg)  # 0 = vorn
        out = V((math.sin(t), math.cos(t), 0))
        side = "R" if deg > 0 else "L"
        w = {HIPS: 0.55, B(side, "UpperLeg"): 0.45} if abs(deg) < 120 else {HIPS: 1.0}
        for k in range(3):
            a = V((0, 0, waist - 0.005 - 0.085 * k)) + out * 0.012 * k
            kit.shell(a, a + V((0, 0, -0.105)) + out * 0.028, out, 0.200 + 0.022 * k, 0.200 + 0.022 * k, 23, "plate" if k != 1 else "dark", lambda i, w=w: w,
                      flare=((0, 1), (1, 1.05)), tip=0.03 if k == 2 else 0.0, trim="gold", trim_r=0.0055, nu=8, nv=3)

    for side, sx in SIDES:
        up, low = B(side, "UpperArm"), B(side, "LowerArm")
        a, e, h = J[up], J[low], J[B(side, "Hand")]
        d = (e - a).normalized()
        # Schulterplatten in fünf Stufen
        for k in range(5):
            s = a + d * (-0.075 + 0.072 * k)
            r = 0.168 + 0.007 * k
            kit.shell(s, s + d * 0.092, (-sx * 0.10, 0, 1), r, r * 0.98, 64, "plate" if k % 2 == 0 else "dark", up,
                      flare=((0, 0.84 if k == 0 else 0.98), (1, 1.07)), tip=0.02 if k < 4 else 0.055, trim="gold" if k < 4 else "glow", trim_r=0.0065, ridge=0.05)
        for k, y in enumerate((-0.055, 0.0, 0.055)):
            base = a + d * 0.02 + V((0, y, 0.150))
            size = 0.16 if k == 1 else 0.11
            pts = curve([base, base + V((sx * 0.02, y * 0.4, size * 0.55)), base + V((-sx * 0.03, y * 0.8, size * 1.15))], 8)
            kit.tube(pts, [0.024 * (1 - 0.95 * i / (len(pts) - 1)) for i in range(len(pts))], "bone", up, n=9)
        # Unterarm
        kit.shell(e + (h - e) * 0.02, e + (h - e) * 0.92, (0, -0.2, 1), 0.086, 0.086, 140, "plate", low, flare=((0, 1.22), (0.3, 1.1), (1, 0.84)), tip=0.03,
                  trim="gold", trim_r=0.0055, ridge=0.12, nv=9)
        for k in range(3):
            base = e + (h - e) * (0.16 + 0.24 * k) + V((0, -0.02, 0.088 - 0.006 * k))
            kit.tube([base, base + V((-sx * 0.012, -0.01, 0.045)), base + V((-sx * 0.045, -0.02, 0.085))], [0.017, 0.011, 0.001], "bone", low, n=8)
        kit.shell(h - d * 0.005, h + d * 0.085, (0, 0, 1), 0.046, 0.066, 70, "dark", B(side, "Hand"), tip=0.02, trim="gold", trim_r=0.004)

    # Kopf und Maske
    c = V((0, 0.004, head.z + 0.10))
    kit.loft([(head.z - 0.05, 0, 0, 0.085, 0.090), (head.z + 0.10, 0, 0, 0.108, 0.112), (head.z + 0.20, 0, -0.01, 0.09, 0.10)], "suit", HEAD, sub=3)

    def relief(u, v):
        a = abs(u)
        d = 0.036 * bump(u, v, 0, 0.50, 9, 0.10) + 0.010 * bump(a, v, 10, 0.47, 6, 0.05)          # Nase
        d += 0.028 * bump(a, v, 38, 0.46, 13, 0.08)                                             # Wangen
        d -= 0.020 * bump(a, v, 25, 0.635, 13, 0.065)                                           # Augenhöhlen
        d += 0.026 * bump(a, v, 20 , 0.76 + a * 0.0016, 17, 0.055)                              # Brauen
        d -= 0.026 * bump(u, v, 0, 0.255, 30, 0.070)                                            # Maul
        d += 0.012 * bump(u, v, 0, 0.36, 26, 0.035) + 0.022 * bump(u, v, 0, 0.09, 16, 0.08)     # Lippe, Kinn
        d += 0.004 * math.sin(v * 60) * bump(u, v, 0, 0.88, 22, 0.08)                           # Stirnfalten
        return d
    face = mask_surface(c, 0.112, 0.122, 0.245, relief)
    kit.grid(face, steps(-80, 80, 56), steps(0, 1, 48), "mask", HEAD, shade=(0.55, 1.0))
    for sx in (-1, 1):
        kit.patch(face, [(sx * 6, 0.56), (sx * 24, 0.555), (sx * 46, 0.65), (sx * 52, 0.745), (sx * 26, 0.725), (sx * 10, 0.665)], "suit", HEAD, rise=0.006)
        kit.patch(face, [(sx * 11, 0.59), (sx * 25, 0.592), (sx * 44, 0.70), (sx * 26, 0.685), (sx * 14, 0.64)], "glow", HEAD, rise=0.013)
        brow = curve([face(sx * 4, 0.665) + V((0, 0.014, 0)), face(sx * 22, 0.755) + V((0, 0.016, 0)), face(sx * 46, 0.80) + V((0, 0.012, 0)), face(sx * 60, 0.90) + V((sx * 0.012, 0.010, 0))], 12)
        kit.tube(brow, [0.013 * (1 - 0.8 * i / 12) for i in range(13)], "gold", HEAD, n=8)
        kit.patch(face, [(sx * 34, 0.55), (sx * 58, 0.62), (sx * 40, 0.50)], "plate", HEAD, rise=0.006)
        kit.patch(face, [(sx * 36, 0.45), (sx * 54, 0.44), (sx * 38, 0.40)], "plate", HEAD, rise=0.006)
        # Hauer von unten, Reißzähne von oben
        for u, v, grow, r in ((24, 0.20, 0.095, 0.014), (10, 0.325, -0.036, 0.008), (18, 0.325, -0.026, 0.006)):
            p = face(sx * u, v) + V((0, 0.004, 0))
            kit.tube(curve([p, p + V((sx * 0.012, 0.012, grow * 0.5)), p + V((sx * 0.010, 0.004, grow))], 8), [r * (1 - 0.9 * i / 8) for i in range(9)], "bone" if u != 24 else "gold", HEAD, n=8)
    mouth = [(u, 0.300 - 0.0004 * abs(u)) for u in range(-30, 31, 6)] + [(u, 0.205 + 0.0012 * abs(u)) for u in range(30, -31, -6)]
    kit.patch(face, mouth, "glow", HEAD, rise=0.002, solid=0.003)

    # Helm: Schale, Rippen, Stirnschirm, Nackenschutz, Hörner
    dome = [(head.z + 0.185, 0, -0.012, 0.150, 0.160), (head.z + 0.225, 0, -0.014, 0.146, 0.156), (head.z + 0.28, 0, -0.018, 0.118, 0.126),
            (head.z + 0.315, 0, -0.02, 0.070, 0.076), (head.z + 0.330, 0, -0.02, 0.012, 0.014)]
    kit.loft(dome, "plate", HEAD, sub=4, power=2.0, n=36)
    for deg in range(0, 360, 30):
        t = math.radians(deg)
        kit.tube(curve([(math.cos(t) * (rx + 0.002), cy + math.sin(t) * (ry + 0.002), h) for h, _, cy, rx, ry in dome], 12), 0.0045, "gold", HEAD, n=6)
    kit.shell((0, 0.0, head.z + 0.205), (0, 0.020, head.z + 0.165), (0, 1, 0), 0.158, 0.152, 74, "dark", HEAD, flare=((0, 0.96), (1, 1.22)), tip=0.012, trim="gold", nu=22)
    for k in range(4):
        z = head.z + 0.185 - 0.052 * k
        kit.shell((0, -0.012, z), (0, -0.022, z - 0.062), (0, -1, 0), 0.160 + 0.020 * k, 0.156 + 0.022 * k, 112, "plate" if k % 2 else "dark", HEAD,
                  flare=((0, 0.97), (1, 1.14)), trim="gold" if k < 3 else "glow", nu=30, trim_r=0.005, nv=3)
    for sx in (-1, 1):
        # Hauptgeweih: breite Sichel
        o = [(0.020, -0.010), (0.110, 0.005), (0.200, 0.070), (0.255, 0.180), (0.262, 0.300), (0.215, 0.430)]
        i = [(0.200, 0.300), (0.188, 0.200), (0.150, 0.125), (0.090, 0.075), (0.020, 0.060)]
        smooth = lambda q: [(p.x, p.y) for p in curve([(x, z, 0) for x, z in q], 24)]
        m = Matrix.Translation((0, 0.150, head.z + 0.235)) @ Matrix.Rotation(math.radians(-12), 4, "X")
        shape = [(sx * x, z) for x, z in smooth(o) + smooth(i)]
        kit.plate(shape, 0.018, m, "gold", HEAD, bevel=0.005, shade=(0.55, 1.0))
        edge = [m @ V((sx * x, 0, z)) for x, z in smooth(o)]
        kit.tube(edge, 0.006, "glow", HEAD, n=6)
        # Dämonenhörner seitlich
        pts = curve([(sx * 0.125, 0.045, head.z + 0.235), (sx * 0.205, 0.065, head.z + 0.255), (sx * 0.265, 0.080, head.z + 0.325), (sx * 0.262, 0.115, head.z + 0.425)], 18)
        kit.tube(pts, [0.036 * (1 - 0.96 * (k / (len(pts) - 1)) ** 1.2) for k in range(len(pts))], "bone", HEAD, n=12)
    kit.plate(circle(0.034, 20), 0.03, Matrix.Translation((0, 0.158, head.z + 0.255)), "glow", HEAD)

    # Mähne an drei Knochenketten
    seed = 7
    def rnd():
        nonlocal seed
        seed = (seed * 16807) % 2147483647
        return seed / 2147483647 * 2 - 1
    for n, x in (("Mane_L", -0.085), ("Mane_C", 0.0), ("Mane_R", 0.085)):
        pts = [V((x, -0.13, head.z + 0.17)), V((x * 1.5, -0.235, head.z + 0.06)), V((x * 1.8, -0.285, head.z - 0.13)), V((x * 1.9, -0.300, head.z - 0.33)), V((x * 1.9, -0.300, head.z - 0.53))]
        names = rigs.add_chain(rig, n, pts, HEAD)
        for s in range(13):
            ox, oy, cut = rnd() * 0.075, rnd() * 0.045, 0.72 + 0.28 * abs(rnd())
            strand = [p + V((ox * (0.45 + 0.5 * i), oy * (0.5 + 0.3 * i) , rnd() * 0.012)) for i, p in enumerate(pts)]
            line = curve(strand, 20)
            line = line[:max(8, int(len(line) * cut))]
            last = len(line) - 1
            radii = [0.042 * min(1, 0.55 + i / last) * (1 - (i / last) ** 2.4) + 0.001 for i in range(last + 1)]

            def weight(t, names=names, cut=cut):
                f = min(t * cut * 4, 3.999)
                k = int(f)
                b = max(0.0, 0.5 - (f - k))
                prev = names[k - 1] if k else HEAD
                return {names[k]: 1 - b, prev: b} if b else {names[k]: 1.0}
            kit.tube(line, radii, "mane", weight, n=8, flat=0.55, shade=(0.35, 1.0))

    # Donnerring hinter den Schultern, eigener Knochen zum Drehen
    mid = V((0, -0.33, arm.z + 0.10))
    halo = rigs.add_chain(rig, "Halo", [mid, mid + V((0, -0.1, 0))], CHEST)[0]
    R = 0.50
    for k in range(8):
        t0 = 2 * math.pi * k / 8
        arc = [mid + V((math.sin(t0 + a) * R, 0, math.cos(t0 + a) * R)) for a in steps(0.17, 2 * math.pi / 8 - 0.17, 8)]
        kit.tube(arc, 0.013, "gold", halo, n=8, up=(0, 1, 0))
        kit.tube([p + V((0, 0.012, 0)) for p in arc], 0.006, "glow", halo, n=6, up=(0, 1, 0))
        m = Matrix.Translation(mid) @ Matrix.Rotation(t0, 4, "Y") @ Matrix.Translation((0, 0, R))
        kit.plate(circle(0.066, 24), 0.070, m, "plate", halo, bevel=0.010)
        kit.plate(circle(0.070, 24), 0.018, m, "gold", halo, bevel=0.003)
        kit.plate([(0, 0.040), (0.014, 0.010), (0.034, -0.020), (0, -0.008), (-0.034, -0.020), (-0.014, 0.010)], 0.080, m, "glow", halo)
        spike = m @ Matrix.Translation((0, 0, 0.070))
        kit.plate([(-0.018, 0), (0.018, 0), (0, 0.090 if k % 2 else 0.055)], 0.016, spike, "gold", halo)

    # Umhang und Schurz
    z = waist + 0.0
    for name, x, y, w, parts, trim in (("CoatL", -0.13, -0.19, 0.25, 5, "glow"), ("CoatR", 0.13, -0.19, 0.25, 5, "glow"), ("CoatF", 0, 0.205, 0.20, 4, "gold")):
        sgn = -1 if y < 0 else 1
        pts = [V((x * (1 + 0.12 * i), y + sgn * 0.020 * i, z - 0.155 * i)) for i in range(parts + 1)]
        names = rigs.add_chain(rig, name, pts, HIPS)
        kit.cloth(pts, [w * 0.8, w, w * 1.08, w * 1.1, w * 1.05], (1, -x * 1.2, 0), "cloth", names, trim=trim, root=HIPS, notch=-0.08, bend=-sgn * 0.02)

    hand = J[B("R", "Hand")]
    rigs.add_chain(rig, "Blade", [hand + V((0.100, 0.22, -0.036)), hand + V((0.100, 1.50, 0.124))], B("R", "Hand"))
    blade(kit, hand + V((0.100, 0.0, -0.036)), 1.30, 0.092, 0.16, B("R", "Hand"), "metal", "glow", "cloth", "gold", 0.44)
