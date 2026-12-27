"""Gegner: runenverfluchter Ritter. Zerbrochene schwarze Rüstung ohne Körper, von roter Runenenergie gehalten."""
import math

from mathutils import Matrix, Vector as V

import rig as rigs
from common import B, CHEST, HEAD, HIPS, SIDES, bump, mask_surface, ring, steps
from parts import around, curve

KNIGHT = {"suit": "#0d0b12", "joint": "#30303c", "steel": "#2a2b35", "dark": "#1a1a22", "worn": "#858899", "brass": "#8f6b38",
          "leather": "#4b3022", "cloth": "#5e1428", "blade": "#50525f", "glow": "#ff1a34", "ember": "#5c0614"}

# Name: (Clip, Start, Ende, Art, Tempo)
KNIGHT_CLIPS = {
    "idle": ("one-hand-weapon-idle", 0, None, "loop", 0.9), "walk": ("walk-large", 0, None, "loop", 0.95),
    "run": ("polearm-run", 0, None, "loop", 1), "attack_1": ("sword-regular-a", 0, None, "", 0.8),
    "attack_combo": ("sword-regular-combo", 0, None, "", 0.8), "slam": ("two-handed-overhead-slam", 0, None, "pin", 1),
    "sweep": ("two-handed-horizontal-swing", 0, None, "pin", 0.95), "block": ("sword-block", 0, None, "", 1),
    "rise": ("zombie-rise", 0, None, "pin", 1.2), "hit": ("hit-chest", 0, None, "", 1), "death": ("death-b", 0, None, "", 1),
}


def strand(kit, a, b, bone, r, seed, sway=0.016, mat="glow", n=7):
    """Gezackter Energiefaden zwischen zwei Punkten."""
    a, b = V(a), V(b)
    side = (b - a).cross(V((0.31, 0.8, 0.2))).normalized()
    other = (b - a).cross(side).normalized()
    pts = []
    for i in range(n + 1):
        t = i / n
        env = math.sin(math.pi * t) * sway
        pts.append(a.lerp(b, t) + side * math.sin(seed + i * 2.4) * env + other * math.cos(seed * 1.7 + i * 1.9) * env)
    kit.tube(pts, [r * (0.6 + 0.4 * math.sin(seed + i * 1.3)) for i in range(n + 1)], mat, bone, n=6)


def shard(kit, rig, k, center, size, parent, seed):
    """Schwebender Splitter mit eigenem Knochen."""
    c = V(center)
    bone = rigs.add_chain(rig, f"Shard{k}", [c, c + V((0, 0, 0.06))], parent)[0]
    out = [(math.cos(a + seed) * size * f, math.sin(a + seed) * size * f * 1.3) for a, f in ((0, 1.0), (1.3, 0.62), (2.3, 1.05), (3.6, 0.7), (5.0, 0.9))]
    m = Matrix.Translation(c) @ Matrix.Rotation(seed * 1.9, 4, "Z") @ Matrix.Rotation(seed, 4, "X")
    kit.plate(out, 0.016, m, "steel", bone, bevel=0.003)
    kit.plate([(x * 0.45, z * 0.45) for x, z in out], 0.003, m @ Matrix.Translation((0, 0.012, 0)), "glow", bone, bevel=0)


def knight(kit, rig, body, J):
    head, neck, chest, hips = J[HEAD], J[B("C", "Neck")], J[CHEST], J[HIPS]
    waist, arm = J[B("C", "Spine")].z, J[B("R", "UpperArm")]
    _torso(kit, rig, head, neck, chest, hips, waist, arm)
    _helm(kit, head)
    for side, sx in SIDES:
        _arm(kit, rig, J, side, sx)
        _leg(kit, J, side, sx)
    _sword(kit, rig, J[B("R", "Hand")] + V((0.086, 0, -0.032)))


def _torso(kit, rig, head, neck, chest, hips, waist, arm):
    mid = B("C", "Chest")
    # Energie im Inneren: Säule und Kern, die Schwachstelle
    kit.tube([(0, 0, hips.z - 0.05), (0, 0.0, waist + 0.03)], [0.030, 0.022], "ember", HIPS, n=10)
    kit.tube([(0, 0.0, waist + 0.02), (0, 0, chest.z)], [0.022, 0.040], "ember", mid, n=10)
    for s in range(4):
        strand(kit, (0.03 * math.cos(s * 1.6), 0.03 * math.sin(s * 1.6), hips.z - 0.02), (0.06 * math.cos(s * 1.6), 0.05 * math.sin(s * 1.6), waist + 0.08), HIPS, 0.007, s * 2.1, 0.03)
    core = V((-0.055, 0.060, chest.z + 0.075))
    for k, (r, mat) in enumerate(((0.046, "glow"), (0.064, "ember"))):
        kit.tube([core - V((0, 0.0, r * 1.7)), core, core + V((0, 0.0, r * 1.7))], [0.002, r, 0.002], mat, CHEST, n=6 if k == 0 else 4)
    for s in range(5):
        a = s * 1.257
        strand(kit, core, core + V((math.cos(a) * 0.11, -0.03, math.sin(a) * 0.13)), CHEST, 0.0055, s * 1.3, 0.02)

    # Brustpanzer: vorn links aufgebrochen, der Kern liegt frei
    flare = ((0, 0.80), (0.3, 0.92), (0.62, 1.05), (0.85, 0.97), (1, 0.74))
    front = around((0, 0.004, chest.z - 0.085), (0, 0.0, arm.z + 0.035), (0, 1, 0), 0.150, 0.200, 88, flare=flare, ridge=0.16)
    # u < 0 ist die linke Seite (d = +Z, Blick +Y)
    left = -1 if front(-0.5, 0.5).x < 0 else 1
    bite = [(left * u, v) for u, v in ((-1.0, 1), (0.10, 1), (0.16, 0.80), (0.30, 0.74), (0.36, 0.40), (0.50, 0.30), (0.60, 0.44), (0.74, 0.40), (0.82, 0.78), (1.0, 0.86))]
    kit.broken(front, [(-1, 0), (0, -0.16), (1, 0)], sorted(bite), "steel", CHEST, solid=0.014, trim="worn", trim_r=0.0042, nu=44, nv=9, inner="ember")
    for path in ([(0.36, 0.40), (0.26, 0.30), (0.20, 0.12), (0.10, 0.02)], [(0.16, 0.80), (0.02, 0.70), (-0.08, 0.74), (-0.20, 0.62), (-0.26, 0.66)],
                 [(0.74, 0.40), (0.80, 0.22), (0.92, 0.12)], [(0.30, 0.58), (0.14, 0.50), (0.05, 0.38), (-0.10, 0.36)]):
        kit.crack(front, [(left * u, v) for u, v in path], "glow", CHEST, 0.0055)
    back = around((0, -0.004, chest.z - 0.085), (0, -0.012, arm.z + 0.045), (0, -1, 0), 0.144, 0.198, 88, flare=flare, ridge=0.05)
    kit.broken(back, [(-1, 0), (-0.4, -0.05), (-0.2, 0.12), (0.0, -0.10), (1, 0)], [(-1, 0.86), (-0.6, 1), (0.5, 1), (0.62, 0.86), (1, 0.86)], "steel", CHEST, trim="worn", trim_r=0.004, inner="ember")
    kit.crack(back, [(-0.2, 0.12), (-0.1, 0.34), (-0.24, 0.5), (-0.12, 0.72)], "glow", CHEST)

    # Halsberge, schwebt mit Abstand
    collar = around((0, -0.004, neck.z - 0.055), (0, 0.004, neck.z + 0.045), (0, 1, 0), 0.098, 0.104, 180, flare=((0, 1.28), (0.4, 1.0), (1, 1.12)))
    kit.broken(collar, [(-1, 0), (1, 0)], [(-1, 1.5), (-0.5, 1.2), (-0.12, 0.72), (0.2, 0.66), (0.34, 0.95), (0.5, 1.25), (0.62, 0.7), (0.72, 1.4), (1, 1.5)], "dark", CHEST, trim="brass", trim_r=0.0035, closed=False)
    for s in range(5):
        a = s * 1.257
        strand(kit, (0.045 * math.cos(a), 0.045 * math.sin(a), neck.z - 0.02), (0.03 * math.cos(a + 0.6), 0.03 * math.sin(a + 0.6), head.z + 0.07), HEAD, 0.007, s * 1.9, 0.016)
    kit.tube([(0, 0, neck.z - 0.04), (0, 0, head.z + 0.05)], [0.040, 0.026], "ember", HEAD, n=8)

    # Bauchschienen mit Lücken dazwischen
    for k, z in enumerate((waist + 0.075, waist + 0.028)):
        lame = around((0, 0.002, z), (0, 0.002, z + 0.036), (0, 1, 0), 0.112 + 0.004 * k, 0.142 + 0.004 * k, 120, flare=((0, 1.05), (1, 0.98)))
        kit.broken(lame, [(-1, 0), (0, -0.4), (1, 0)], [(-1, 1), (-0.5, 1), (-0.42, 0.4), (-0.3, 0.9), (1, 1)] if k else [(-1, 0.6), (-0.8, 1), (1, 1)], "dark", mid, trim="worn", trim_r=0.003, nv=2)

    # Gürtel, Schoßplatten
    kit.tube(ring(V((0, 0, waist - 0.004)), 0.146, 0.118), 0.015, "leather", HIPS, closed=True, flat=1.7)
    kit.plate([(0, 0.040), (0.030, 0.012), (0.024, -0.026), (0, -0.046), (-0.024, -0.026), (-0.030, 0.012)], 0.022, Matrix.Translation((0, 0.126, waist - 0.004)), "brass", HIPS)
    kit.plate([(0, 0.020), (0.010, 0), (0, -0.026), (-0.010, 0)], 0.030, Matrix.Translation((0, 0.126, waist - 0.004)), "glow", HIPS)
    for deg in (-125, -52, 52, 125):
        t = math.radians(deg)
        out = V((math.sin(t), math.cos(t), 0))
        w = {HIPS: 0.6, B("R" if deg > 0 else "L", "UpperLeg"): 0.4}
        for k in range(2):
            a = V((0, 0, waist - 0.022 - 0.085 * k)) + out * 0.010 * k
            fn = around(a, a + V((0, 0, -0.105)) + out * 0.030, out, 0.140 + 0.018 * k, 0.152 + 0.018 * k, 31)
            torn = deg == -52 and k == 1
            hi = [(-1, 0.55), (-0.4, 0.8), (-0.1, 0.35), (0.3, 0.6), (1, 1.0)] if torn else [(-1, 1), (0, 1.38 if k else 1.1), (1, 1)]
            kit.broken(fn, [(-1, 0), (1, 0)], hi, "steel" if k else "dark", lambda i, w=w: w, trim="worn", trim_r=0.0042, nu=12, nv=3)
            if k and not torn:
                kit.crack(fn, [(0.0, 0.15), (0.12, 0.45), (-0.10, 0.70), (0.02, 1.15)], "glow", HIPS if abs(deg) > 90 else (lambda i, w=w: w), 0.004)

    # Zerfetzter Stoff
    for name, x, y, w, parts, rag in (("CoatF", 0.0, 0.112, 0.17, 4, 0.16), ("CoatB", 0, -0.115, 0.24, 4, 0.20)):
        sgn = 1 if y > 0 else -1
        pts = [V((x, y + sgn * 0.014 * i, waist - 0.02 - 0.165 * i)) for i in range(parts + 1)]
        names = rigs.add_chain(rig, name, pts, HIPS)
        kit.cloth(pts, [w * 0.85, w, w * 1.1, w * 1.05], (1, 0, 0), "cloth", names, root=HIPS, rag=rag, cols=12)
    for sx, parts in ((-1, 6), (1, 5)):
        pts = [V((sx * (0.066 + 0.013 * i), -0.128 - 0.035 * min(i, 3), arm.z + 0.03 - 0.180 * i)) for i in range(parts + 1)]
        names = rigs.add_chain(rig, f"Cape_{'L' if sx < 0 else 'R'}", pts, CHEST)
        kit.cloth(pts, [0.17, 0.21, 0.25, 0.28, 0.28, 0.26], (1, 0.18 * sx, 0), "cloth", names, root=CHEST, rag=0.30, cols=14, bend=0.02)


def _helm(kit, head):
    c = V((0, -0.004, head.z))
    # Glut im Inneren
    kit.tube([c + V((0, 0, 0.03)), c + V((0, 0, 0.12)), c + V((0, -0.01, 0.23))], [0.035, 0.070, 0.030], "ember", HEAD, n=10)
    # Schale: hinten geschlossen, rechts oben fehlt ein Stück
    dome = around(c + V((0, -0.006, 0.020)), c + V((0, -0.026, 0.300)), (0, -1, 0), 0.122, 0.104, 180,
                  flare=((0, 1.08), (0.12, 0.98), (0.35, 0.99), (0.6, 0.99), (0.75, 0.88), (0.88, 0.64), (0.96, 0.36), (1, 0.08)))
    right = 1 if dome(0.5, 0.5).x > 0 else -1
    lo = [(-1, 0.62), (-0.66, 0.62), (-0.60, 0.0), (0.60, 0.0), (0.66, 0.62), (1, 0.62)]
    hi = sorted((right * u, v) for u, v in ((-1, 1), (0.10, 1), (0.18, 0.86), (0.30, 0.80), (0.36, 0.60), (0.48, 0.66), (0.58, 0.72), (0.66, 0.90), (0.80, 1), (1, 1)))
    kit.broken(dome, lo, hi, "steel", HEAD, solid=0.010, trim="worn", trim_r=0.0035, nu=60, nv=14)
    for path in ([(0.36, 0.60), (0.30, 0.42), (0.38, 0.28), (0.28, 0.12)], [(0.18, 0.86), (0.0, 0.78), (-0.08, 0.62), (-0.2, 0.58)]):
        kit.crack(dome, [(right * u, v) for u, v in path], "glow", HEAD, 0.005)
    for s in range(5):  # Energie schlägt aus dem Bruch
        p = dome(right * (0.24 + 0.08 * s), 0.68)
        strand(kit, c + V((0, 0, 0.16)), p + (p - c - V((0, 0, 0.12))) * (0.35 + 0.2 * (s % 2)) + V((0, 0, 0.05)), HEAD, 0.0055, s * 1.7, 0.018)

    # Visier mit scharfem Grat und Sehschlitz
    def relief(u, v):
        ridge = 0.034 * max(0, 1 - abs(u) / 30) * (0.35 + 0.65 * math.sin(math.pi * min(max(v, 0), 1)))
        return ridge + 0.010 * bump(abs(u), v, 30, 0.72, 40, 0.05) - 0.006 * bump(abs(u), v, 38, 0.36, 16, 0.18)
    face = mask_surface(c + V((0, 0.012, 0.098)), 0.108, 0.114, 0.225, relief)
    mid = c + V((0, 0, 0))

    def fn(u, v):  # Stirn läuft nach oben hin zusammen
        p = face(u * 82, v)
        k = 1 - 0.30 * max(0, v - 0.66) ** 1.2 / 0.4
        return V((mid.x + (p.x - mid.x) * k, mid.y + (p.y - mid.y) * k, p.z))
    kit.broken(fn, [(-1, 0.10), (-0.4, 0.02), (0, -0.10), (0.4, 0.02), (1, 0.10)], [(-1, 0.52), (-0.6, 0.555), (-0.12, 0.50), (0, 0.46), (0.12, 0.50), (0.6, 0.555), (1, 0.52)],
               "dark", HEAD, solid=0.008, trim="worn", trim_r=0.0035, nv=12)
    kit.broken(fn, [(-1, 0.68), (-0.6, 0.690), (-0.12, 0.61), (0, 0.585), (0.12, 0.61), (0.6, 0.690), (1, 0.68)], [(-1, 0.94), (-0.4, 0.97), (0, 1.10), (0.4, 0.97), (1, 0.94)],
               "steel", HEAD, solid=0.010, trim="worn", trim_r=0.0040, nv=8)
    kit.grid(lambda u, v: face(u, v) * 0.86 + (c + V((0, 0, 0.11))) * 0.14, steps(-80, 80, 20), steps(0.30, 0.80, 6), "suit", HEAD)
    for sx in (-1, 1):
        kit.patch(face, [(sx * 9, 0.530), (sx * 24, 0.560), (sx * 46, 0.625), (sx * 28, 0.638), (sx * 13, 0.592)], "glow", HEAD, rise=-0.004)
        for k in range(3):  # Atemschlitze
            u = 15 + 11 * k
            kit.patch(face, [(sx * (u - 1.6), 0.38 - 0.03 * k), (sx * (u + 1.6), 0.38 - 0.03 * k), (sx * u, 0.12 + 0.03 * k)], "glow" if k == 1 else "suit", HEAD, rise=0.007)
    # Zackenkrone, zwei Spitzen abgebrochen
    for deg, size in ((-82, 0.13), (-42, 0.19), (0, 0.15), (42, 0.055), (82, 0.17)):
        t = math.radians(deg)
        out = V((math.sin(t), math.cos(t), 0))
        base = c + V((math.sin(t) * 0.100, math.cos(t) * 0.112 - 0.006, 0.200))
        pts = curve([base, base + out * 0.026 + V((0, 0, size * 0.45)), base + out * 0.012 + V((0, 0, size))], 8)
        end = 0.02 if size > 0.06 else 0.75
        kit.tube(pts, [0.021 * (1 - (1 - end) * i / (len(pts) - 1)) for i in range(len(pts))], "worn", HEAD, n=4, flat=0.6)
    kit.plate([(0, 0.034), (0.017, 0), (0, -0.034), (-0.017, 0)], 0.026, Matrix.Translation(c + V((0, 0.128, 0.182))), "brass", HEAD, bevel=0.004)


def _arm(kit, rig, J, side, sx):
    a, e, h = J[B(side, "UpperArm")], J[B(side, "LowerArm")], J[B(side, "Hand")]
    up, low = B(side, "UpperArm"), B(side, "LowerArm")
    d = (e - a).normalized()
    for s in range(3):
        o = V((0, math.cos(s * 2.1), math.sin(s * 2.1))) * 0.018
        strand(kit, a + o - d * 0.05, e + o, up, 0.0075, s * 2.3 + sx, 0.018)
        strand(kit, e + o, h + o * 0.6, low, 0.0065, s * 1.7 + sx, 0.014)
    kit.tube([a - d * 0.04, e], [0.026, 0.016], "ember", up, n=8)
    kit.tube([e, h], [0.018, 0.014], "ember", low, n=8)
    z = V((-sx * 0.10, 0, 1))
    big = side == "L"
    # Schulter: links wuchtig, rechts zersprungen
    for k in range(3 if big else 1):
        r = (0.150 + 0.007 * k) if big else 0.118
        s = a + d * (-0.070 + 0.066 * k)
        fn = around(s, s + d * 0.090, z, r, r * 0.95, 78, flare=((0, 0.72 if k == 0 else 0.96), (0.4, 1.0), (1, 1.08)), ridge=0.08)
        hi = [(-1, 0.9), (0, 1.35), (1, 0.9)] if big else [(-1, 0.4), (-0.6, 0.9), (-0.45, 0.45), (-0.1, 0.85), (0.1, 0.35), (0.5, 0.75), (0.7, 0.3), (1, 0.6)]
        kit.broken(fn, [(-1, 0), (1, 0)], hi, "steel" if k % 2 == 0 else "dark", up, solid=0.013, trim="worn", trim_r=0.0045, nu=22, nv=5, inner="ember" if not big else None)
        if k != 1:
            kit.crack(fn, [(-0.2, 0.1), (0.0, 0.42), (0.18, 0.5), (0.24, 0.8)] if big else [(0.1, 0.35), (0.0, 0.2), (0.12, 0.05)], "glow", up, 0.005)
    if big:
        for y, size in ((-0.06, 0.13), (0.012, 0.21), (0.076, 0.10)):
            p = a + V((sx * 0.0, y, 0.140))
            kit.tube([p, p + V((sx * 0.018, y * 0.3, size * 0.5)), p + V((sx * 0.052, y * 0.5, size))], [0.021, 0.014, 0.001], "worn", up, n=5)
    else:
        for k, (x, y, zz, size) in enumerate(((0.10, 0.05, 0.150, 0.042), (0.165, -0.03, 0.128, 0.034), (0.03, -0.06, 0.175, 0.030), (0.205, 0.045, 0.085, 0.026))):
            shard(kit, rig, k + 1, a + V((sx * x, y, zz)), size, up, 0.8 + k * 1.4)
    # Oberarm- und Unterarmschiene mit Spalten, Ellbogen
    fn = around(a + d * 0.12, e - d * 0.045, z, 0.055, 0.055, 150, flare=((0, 1.06), (1, 0.92)))
    kit.broken(fn, [(-1, 0), (1, 0)], [(-1, 1), (-0.3, 1), (-0.15, 0.62), (0.05, 0.9), (0.2, 0.7), (1, 1)], "dark", up, trim="worn", trim_r=0.003, nu=20, nv=4)
    kit.shell(e - d * 0.045, e + d * 0.045, (0, -1, 0.3), 0.064, 0.060, 95, "steel", low, flare=((0, 0.85), (0.5, 1.12), (1, 0.85)), trim="worn", trim_r=0.0035, ridge=0.35)
    fn = around(e + d * 0.055, h - d * 0.012, z, 0.052, 0.054, 180, flare=((0, 1.26), (0.35, 1.06), (0.8, 0.84), (1, 1.10)), ridge=0.06)
    kit.broken(fn, [(-1, 0), (-0.3, 0), (0, -0.16), (0.3, 0), (1, 0)] if big else [(-1, 0.2), (-0.5, 0), (-0.2, 0.25), (0.1, 0.05), (0.5, 0.2), (1, 0.2)], [(-1, 1), (1, 1)], "steel", low, trim="worn", trim_r=0.0036, nu=26, nv=7)
    kit.crack(fn, [(0.0, 0.12), (0.10, 0.34), (-0.06, 0.52), (0.05, 0.80)], "glow", low, 0.0045)
    kit.shell(h - d * 0.004, h + d * 0.085, (0, 0, 1), 0.030, 0.052, 72, "dark", B(side, "Hand"), tip=0.012, trim="worn", trim_r=0.003, ridge=0.2)


def _leg(kit, J, side, sx):
    hip, knee, foot, toe = (J[B(side, n)] for n in ("UpperLeg", "LowerLeg", "Foot", "ToeBase"))
    up, low = B(side, "UpperLeg"), B(side, "LowerLeg")
    x = V((sx * 0.012, 0, 0))
    for s in range(3):
        o = V((math.cos(s * 2.1), math.sin(s * 2.1), 0)) * 0.024
        strand(kit, hip + o, knee + o, up, 0.009, s * 2.9 + sx, 0.022)
        strand(kit, knee + o, foot + o * 0.7, low, 0.008, s * 1.4 + sx, 0.018)
    kit.tube([hip + V((0, 0, 0.03)), knee], [0.036, 0.022], "ember", up, n=8)
    kit.tube([knee, foot], [0.024, 0.018], "ember", low, n=8)
    f = V((sx * 0.25, 1, 0))
    # Oberschenkel
    fn = around(hip + x - V((0, 0, 0.055)), knee + x + V((0, 0, 0.085)), f, 0.092, 0.088, 150, flare=((0, 1.05), (0.5, 1.0), (1, 0.84)), ridge=0.05)
    hi = [(-1, 1), (-0.2, 1), (0, 1.08), (0.2, 1), (1, 1)] if side == "R" else [(-1, 0.8), (-0.5, 0.95), (-0.3, 0.55), (-0.05, 0.75), (0.2, 0.62), (0.45, 0.95), (1, 1)]
    kit.broken(fn, [(-1, 0.0), (0, 0.06), (1, 0.0)], hi, "steel", up, trim="worn", trim_r=0.004, nu=30, nv=8)
    kit.crack(fn, [(-0.05, 0.75), (0.06, 0.52), (-0.06, 0.38), (0.04, 0.2)], "glow", up, 0.0055)
    # Knie
    k0 = knee + x
    kit.shell(k0 - V((0, 0.0, 0.050)), k0 + V((0, 0.0, 0.050)), f, 0.080, 0.074, 78, "dark", low, flare=((0, 0.92), (0.5, 1.10), (1, 0.94)), tip=0.045, trim="brass", trim_r=0.004, ridge=0.22)
    # Unterschenkel
    fn = around(k0 - V((0, 0, 0.082)), foot + V((0, 0, 0.035)), f, 0.074, 0.070, 180, flare=((0, 1.0), (0.25, 1.06), (0.75, 0.80), (1, 0.86)), ridge=0.10)
    lo = [(-1, 0), (0, -0.06), (1, 0)] if side == "L" else [(-1, 0), (-0.35, 0.02), (-0.2, 0.24), (0.0, 0.12), (0.15, 0.30), (0.3, 0.0), (1, 0)]
    kit.broken(fn, lo, [(-1, 1), (1, 1)], "steel", low, trim="worn", trim_r=0.004, nu=34, nv=9)
    kit.crack(fn, [(0.15, 0.30), (0.05, 0.45), (0.13, 0.6), (0.02, 0.86)], "glow", low, 0.005)
    # Panzerschuh: spitze gotische Form in Schuppen
    y0 = foot.y - 0.070
    rows = [(y0, foot.x, 0.045, 0.032, 0.040), (foot.y, foot.x, 0.066, 0.046, 0.064), (foot.y + 0.07, foot.x, 0.052, 0.052, 0.050),
            (toe.y, foot.x, 0.040, 0.050, 0.038), (toe.y + 0.07, foot.x, 0.028, 0.036, 0.026), (toe.y + 0.155, foot.x, 0.020, 0.005, 0.008)]
    wf = lambda h: {B(side, "Foot"): 1.0} if h < toe.y else {B(side, "ToeBase"): 1.0}
    kit.loft(rows, "steel", ("h", wf), n=20, sub=4, axis="y", power=2.3)
    for y in (0.035, 0.080, 0.120):
        yy = foot.y + y
        w = 0.053 if y > 0.05 else 0.051
        top = 0.066 + 0.050 - y * 0.27
        kit.tube([(foot.x + math.cos(t) * w, yy - 0.012 * math.sin(t), max(0.012, math.sin(t) * (top - 0.012) + 0.012)) for t in steps(0, math.pi, 12)], 0.0035, "worn", B(side, "Foot"), n=6)


def _sword(kit, rig, hand):
    """Zerbrochenes Großschwert: das vordere Stück schwebt, Runenenergie hält es."""
    bone = B("R", "Hand")
    m = Matrix.Translation(hand) @ Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))  # Umriss: x = nach vorn, z = oben
    rigs.add_chain(rig, "Blade", [hand + V((0, 0.16, 0)), hand + V((0, 1.30, 0))], bone)
    kit.tube([hand + V((0, -0.17, 0)), hand + V((0, 0.105, 0))], 0.016, "leather", bone, n=10)
    for i in range(6):
        kit.tube(ring(V(hand) + V((0, 0, 0)), 0, 0, 3) and [hand + V((0, -0.15 + 0.045 * i, 0)), hand + V((0, -0.142 + 0.045 * i, 0))], 0.019, "dark", bone, n=10)
    kit.tube([hand + V((0, -0.215, 0)), hand + V((0, -0.19, 0)), hand + V((0, -0.165, 0))], [0.008, 0.028, 0.012], "brass", bone, n=6)
    guard = [(0.105, 0.030), (0.150, 0.055), (0.128, 0.115), (0.170, 0.165), (0.112, 0.130), (0.095, 0.05)]
    kit.plate(guard + [(x, -z) for x, z in guard[::-1]], 0.034, m, "brass", bone, bevel=0.006)
    kit.plate([(0.125, 0.018), (0.142, 0), (0.125, -0.018), (0.108, 0)], 0.044, m, "glow", bone, bevel=0)
    w = 0.058
    main = [(0.145, w * 0.8), (0.20, w), (0.66, w * 0.92), (0.715, w * 0.90), (0.690, 0.030), (0.760, 0.012), (0.715, -0.014), (0.800, -w * 0.45), (0.775, -w * 0.88), (0.20, -w), (0.145, -w * 0.8)]
    second = [(0.765, w * 0.88), (0.96, w * 0.82), (0.985, 0.020), (0.950, -0.010), (1.010, -w * 0.80), (0.845, -w * 0.86), (0.862, -w * 0.4), (0.785, -0.010), (0.830, 0.016), (0.745, 0.034)]
    tip = [(1.010, w * 0.80), (1.12, w * 0.70), (1.30, 0.0), (1.13, -w * 0.70), (1.060, -w * 0.76), (1.005, -0.008), (1.040, 0.022)]
    for piece, lift in ((main, 0), (second, 0.010), (tip, -0.012)):
        kit.plate(piece, 0.020, m @ Matrix.Translation((0, 0, lift)), "blade", bone, bevel=0.007)
    kit.plate([(0.16, 0.011), (0.60, 0.007), (0.60, -0.007), (0.16, -0.011)], 0.0225, m, "suit", bone, bevel=0)
    for i in range(5):  # Runen in der Hohlkehle
        x = 0.215 + 0.085 * i
        for (x0, z0), (x1, z1) in (((0, -0.028), (0, 0.028)), ((0, 0.026 if i % 2 else 0.004), (0.020, 0.010 if i % 2 else 0.020)), ((0, -0.004 if i % 3 else -0.026), (-0.018 if i % 3 else 0.018, -0.018 if i % 3 else -0.012))):
            for s in (-1, 1):
                kit.tube([m @ V((x + x0, s * 0.0125, z0)), m @ V((x + x1, s * 0.0125, z1))], 0.0032, "glow", bone, n=5)
    for k, (x0, x1) in enumerate(((0.66, 0.84), (0.68, 0.90), (0.93, 1.09), (0.94, 1.10))):
        z = (0.022, -0.026)[k % 2]
        strand(kit, m @ V((x0, 0, z)), m @ V((x1, 0, z * 0.8)), bone, 0.0065, k * 1.9, 0.014)
