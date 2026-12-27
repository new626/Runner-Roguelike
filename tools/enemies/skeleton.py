"""Gegner: Skelettkrieger. Vergilbte Knochen mit Glut in Schädel und Brustkorb, Reste einer Rüstung, schartiges Schwert."""
import math

from mathutils import Matrix, Vector as V

import rig as rigs
from common import B, CHEST, HEAD, HIPS, SIDES, bump, mask_surface, ring, steps
from parts import around, curve

SKELETON = {"suit": "#0f0c10", "joint": "#0f0c10", "bone": "#d6c9a8", "old": "#9c8b6b", "steel": "#33323a", "worn": "#77727a",
            "leather": "#432c20", "cloth": "#4a1c2a", "hem": "#24101a", "glow": "#ff7a1a", "ember": "#6b2606"}

# Name: (Clip, Start, Ende, Art, Tempo)
SKELETON_CLIPS = {
    "idle": ("idle-hurt", 0, None, "loop", 1), "walk": ("zombie-walk", 0, None, "loop", 1.2),
    "run": ("zombie-run", 0, None, "loop", 1), "slam": ("sword-attack", 0, None, "pin", 1), "rise": ("zombie-rise", 0, None, "pin", 1.6),
    "hit": ("hit-chest", 0, None, "", 1),
}


def long_bone(kit, a, b, r, bone, mat="bone", n=8):
    """Röhrenknochen: dicke Gelenkenden, schlanker Schaft."""
    a, b = V(a), V(b)
    stops = ((0.0, 0.9), (0.035, 1.75), (0.09, 1.7), (0.17, 1.05), (0.5, 0.82), (0.83, 1.0), (0.91, 1.6), (0.965, 1.65), (1.0, 0.8))
    kit.tube([a.lerp(b, t) for t, _ in stops], [r * k for _, k in stops], mat, bone, n=n, shade=(0.55, 1.0))


def skeleton(kit, rig, body, J):
    trunk(kit, rig, J)
    skull(kit, J[HEAD])
    _hood(kit, J[HEAD])
    for side, sx in SIDES:
        arm(kit, J, side, sx)
        leg(kit, J, side, sx)
    _pauldron(kit, J)
    _sword(kit, rig, J[B("R", "Hand")] + V((0.086, 0, -0.032)))


def trunk(kit, rig, J):
    head, neck, chest, hips = J[HEAD], J[B("C", "Neck")], J[CHEST], J[HIPS]
    waist, top = J[B("C", "Spine")].z, neck.z - 0.02
    low = waist + 0.105
    # Wirbelsäule, leicht geschwungen
    count = 18
    for i in range(count):
        t = i / (count - 1)
        z = hips.z + 0.01 + (head.z + 0.01 - hips.z) * t
        y = -0.052 * math.sin(math.pi * min(t * 1.15, 1)) - 0.006
        bone = HIPS if z < waist else B("C", "Spine") if z < J[B("C", "Chest")].z else B("C", "Chest") if z < chest.z else CHEST if z < neck.z else HEAD
        r = 0.031 - 0.011 * t
        kit.tube([(0, y, z - 0.014), (0, y, z - 0.008), (0, y, z + 0.008), (0, y, z + 0.014)], [r * 0.8, r, r, r * 0.8], "bone", bone, n=8)
        kit.tube([(0, y - r * 0.6, z), (0, y - r - 0.026, z - 0.014)], [0.009, 0.004], "old", bone, n=5)
    # Rippen: sieben Paare, zwei gebrochen
    for i in range(7):
        t = i / 6
        z = top - 0.025 - (top - low - 0.02) * t
        w = 0.080 + 0.068 * math.sin(math.pi * min(0.22 + t * 0.62, 1))
        front = 0.088 + 0.012 * math.sin(math.pi * t)
        drop = 0.030 + 0.050 * t
        for sx in (-1, 1):
            pts = [V((sx * 0.018, -0.055, z)), V((sx * w * 0.62, -0.088, z + 0.004)), V((sx * w, -0.030, z - drop * 0.35)),
                   V((sx * w * 0.94, 0.040, z - drop * 0.75)), V((sx * w * 0.52, front, z - drop))]
            if i < 5:
                pts.append(V((sx * 0.018, front + 0.012, z - drop + 0.022)))
            line = curve(pts, 20)
            if (i, sx) in ((3, -1), (5, 1)):
                line = line[:int(len(line) * 0.58)]
            n = len(line) - 1
            kit.tube(line, [0.0105 * (0.75 + 0.35 * math.sin(math.pi * k / n)) for k in range(n + 1)], "bone" if i % 3 else "old",
                     CHEST, n=6, flat=1.35, shade=(0.6, 1.0))
    kit.tube([(0, 0.100, top - 0.045), (0, 0.112, top - 0.10), (0, 0.108, top - 0.19), (0, 0.098, top - 0.225)], [0.018, 0.021, 0.014, 0.004], "bone", CHEST, n=6, flat=0.6)
    for sx in (-1, 1):  # Schlüsselbein und Schulterblatt
        arm = J[B("L" if sx < 0 else "R", "UpperArm")]
        kit.tube(curve([(sx * 0.02, 0.095, top - 0.035), (sx * 0.075, 0.075, top - 0.005), (arm.x - sx * 0.012, 0.0, arm.z + 0.022)], 8), 0.0115, "bone", CHEST, n=6)
        m = Matrix.Translation((sx * 0.105, -0.108, top - 0.10)) @ Matrix.Rotation(sx * -0.45, 4, "Z")
        kit.plate([(-0.045 * sx, 0.055), (0.055 * sx, 0.075), (0.030 * sx, 0.0), (-0.012 * sx, -0.085)][::sx], 0.014, m, "bone", CHEST, bevel=0.005)
    # Glut im Brustkorb
    kit.tube([(0, 0.005, top - 0.19), (0, 0.012, top - 0.13), (0, 0.005, top - 0.06)], [0.004, 0.046, 0.004], "glow", CHEST, n=6)

    # Becken: zwei Schaufeln, Kreuzbein
    z0 = hips.z
    for sx in (-1, 1):
        fn = around((sx * 0.006, -0.008, z0 - 0.055), (sx * 0.016, -0.012, z0 + 0.085), (sx, 0.10, 0), 0.115, 0.082, 86, flare=((0, 0.55), (0.45, 0.86), (1, 1.12)))
        kit.broken(fn, [(-1, 0.25), (-0.3, 0.0), (0.3, 0.0), (1, 0.25)], [(-1, 0.75), (-0.4, 1.05), (0.3, 1.0), (1, 0.62)], "bone", HIPS, solid=0.016, nu=16, nv=5)
        kit.tube(curve([(sx * 0.070, 0.045, z0 - 0.040), (sx * 0.040, 0.068, z0 - 0.062), (0, 0.070, z0 - 0.055)], 6), 0.014, "bone", HIPS, n=6)
    kit.tube([(0, -0.055, z0 + 0.06), (0, -0.070, z0), (0, -0.045, z0 - 0.075)], [0.042, 0.032, 0.008], "old", HIPS, n=6, flat=0.6)

    # Gürtel und zerfetzter Stoff
    kit.tube(ring(V((0, -0.006, z0 + 0.055)), 0.134, 0.100, z=lambda a: 0.010 * math.cos(a)), 0.013, "leather", HIPS, closed=True, flat=1.7)
    kit.plate([(0, 0.032), (0.026, 0), (0, -0.032), (-0.026, 0)], 0.018, Matrix.Translation((0.0, 0.100, z0 + 0.055)), "worn", HIPS)
    for name, x, y, w, parts, rag in (("CoatF", 0.02, 0.104, 0.14, 3, 0.16), ("CoatB", -0.01, -0.112, 0.22, 4, 0.22)):
        sgn = 1 if y > 0 else -1
        pts = [V((x, y + sgn * 0.012 * i, z0 + 0.045 - 0.150 * i)) for i in range(parts + 1)]
        names = rigs.add_chain(rig, name, pts, HIPS)
        kit.cloth(pts, [w * 0.9, w, w * 1.05, w], (1, 0, 0), "cloth", names, root=HIPS, rag=rag, cols=10)


def skull(kit, head):
    c = V((0, 0.004, head.z))
    # Hirnschale
    kit.loft([(head.z + 0.055, 0, -0.030, 0.040, 0.045), (head.z + 0.085, 0, -0.022, 0.066, 0.078), (head.z + 0.130, 0, -0.012, 0.085, 0.100),
              (head.z + 0.175, 0, -0.006, 0.084, 0.103), (head.z + 0.215, 0, -0.012, 0.064, 0.082), (head.z + 0.236, 0, -0.018, 0.022, 0.030)],
             "bone", HEAD, n=20, power=2.0, sub=3, shade=(0.6, 1.0))

    def relief(u, v):
        a = abs(u)
        d = -0.034 * bump(a, v, 27, 0.60, 15, 0.13)  # Augenhöhlen
        d += 0.013 * bump(a, v, 28, 0.79, 22, 0.07)  # Brauenwulst
        d += 0.012 * bump(a, v, 44, 0.42, 14, 0.09)  # Jochbein
        d -= 0.018 * bump(a, v, 46, 0.18, 14, 0.13)  # hohle Wangen
        d -= 0.016 * bump(a, v, 0, 0.40, 7, 0.09)
        return d + 0.010 * bump(a, v, 0, 0.10, 26, 0.12)
    mask = mask_surface(c + V((0, 0.004, 0.118)), 0.078, 0.092, 0.165, relief)

    def face(u, v):  # Stirn und Schläfen laufen in die Hirnschale
        p = mask(u, v)
        k = 1 - 0.9 * max(0, v - 0.74) ** 1.5 - 0.10 * max(0, (abs(u) - 60) / 28) ** 2
        return V((p.x * k, c.y + (p.y - c.y) * k, p.z))
    kit.grid(face, steps(-88, 88, 36), steps(0, 1, 18), "bone", HEAD, solid=0.006, shade=(0.5, 1.0))
    for sx in (-1, 1):
        kit.patch(face, [(sx * u, v) for u, v in ((13, 0.62), (17, 0.70), (30, 0.72), (41, 0.65), (39, 0.53), (26, 0.48), (15, 0.53))], "suit", HEAD, rise=0.004)
        eye = face(sx * 26, 0.60) + V((0, 0.036, 0))
        kit.tube([eye - V((0, 0.012, 0)), eye, eye + V((0, 0.008, 0))], [0.004, 0.0135, 0.003], "glow", HEAD, n=8)
        kit.patch(face, [(sx * 1.2, 0.46), (sx * 8, 0.32), (sx * 1.5, 0.34)], "suit", HEAD, rise=0.004)
    # Zähne und Unterkiefer, einen Spalt geöffnet
    for row, z, y in ((0, 0.040, 0.0), (1, 0.012, -0.004)):
        for i in range(8):
            t = math.radians(-42 + 12 * i)
            p = c + V((math.sin(t) * 0.047, math.cos(t) * 0.090 + y, z))
            if (row, i) not in ((0, 5), (1, 2)):
                kit.tube([p + V((0, 0, 0.009)), p, p - V((0, 0, 0.009))], [0.0048, 0.0056, 0.0036], "bone", HEAD, n=5)
    jaw = curve([c + V((sx, y, z)) for sx, y, z in ((-0.066, -0.005, 0.070), (-0.060, 0.012, 0.010), (-0.036, 0.074, -0.010), (0, 0.092, -0.013),
                                                    (0.036, 0.074, -0.010), (0.060, 0.012, 0.010), (0.066, -0.005, 0.070))], 24)
    kit.tube(jaw, 0.0125, "bone", HEAD, n=6, flat=1.5, shade=(0.5, 0.9))
    kit.tube([c + V((0, 0.05, 0.022)), c + V((0, 0.0, 0.05)), c + V((0, -0.02, 0.10))], [0.020, 0.030, 0.030], "ember", HEAD, n=6)


def _hood(kit, head):
    """Zerrissene Kapuze."""
    c = V((0, 0.004, head.z))
    hood = around(c + V((0, -0.022, -0.055)), c + V((0, -0.052, 0.275)), (0, 1, 0), 0.128, 0.112, 180,
                  flare=((0, 1.22), (0.22, 0.98), (0.5, 1.0), (0.72, 0.92), (0.88, 0.62), (0.97, 0.26), (1, 0.05)))
    rags = [(-1 + k / 8, (0.06, -0.10, 0.02, -0.16)[k % 4]) for k in range(17) if abs(-1 + k / 8) > 0.36]
    side = [(0.31, 0.10), (0.30, 0.42), (0.25, 0.60), (0.15, 0.71)]
    lo = [e for e in rags if e[0] < 0] + [(-u, v) for u, v in side] + [(0, 0.76)] + side[::-1] + [e for e in rags if e[0] > 0]
    kit.broken(hood, lo, [(-1, 1), (1, 1)], "cloth", HEAD, solid=0.008, trim="hem", trim_r=0.0045, nu=48, nv=14, shade=(0.5, 1.0))


def arm(kit, J, side, sx):
    a, e, h = J[B(side, "UpperArm")], J[B(side, "LowerArm")], J[B(side, "Hand")]
    d, low = (e - a).normalized(), B(side, "LowerArm")
    long_bone(kit, a - d * 0.012, e - d * 0.008, 0.0155, B(side, "UpperArm"))
    for y, r in ((0.012, 0.0100), (-0.012, 0.0115)):  # Elle und Speiche
        long_bone(kit, e + d * 0.010 + V((0, y, 0)), h - d * 0.008 + V((0, y, 0)), r, low, n=6)
    if side == "R":
        fn = around(e + d * 0.075, h - d * 0.015, (0, 0, 1), 0.044, 0.046, 175, flare=((0, 1.22), (0.5, 1.0), (1, 1.05)))
        kit.broken(fn, [(-1, 0), (-0.2, 0.0), (0, 0.24), (0.2, 0.06), (1, 0)], [(-1, 1), (1, 1)], "leather", low, trim="worn", trim_r=0.0035, nu=20, nv=4)
    kit.tube([h - d * 0.006, h + d * 0.014, h + d * 0.030], [0.017, 0.022, 0.016], "old", B(side, "Hand"), n=6, flat=0.7)
    for f in rigs.FINGER:
        j = [J[B(side, f"{f}{k}")] for k in (1, 2, 3)]
        if f != "Thumb":
            long_bone(kit, h + d * 0.022, j[0], 0.0058, B(side, "Hand"), n=5)
        tip = j[2] + (j[2] - j[1]) * 0.85
        for k, (p, q) in enumerate(zip(j, j[1:] + [tip])):
            long_bone(kit, p, q, 0.0062 - 0.0008 * k, B(side, f"{f}{k + 1}"), n=5)


def leg(kit, J, side, sx):
    hip, knee, foot, toe = (J[B(side, n)] for n in ("UpperLeg", "LowerLeg", "Foot", "ToeBase"))
    low = B(side, "LowerLeg")
    kit.tube([hip + V((-sx * 0.030, 0, 0.022)), hip, hip + V((sx * 0.020, 0, -0.018))], [0.026, 0.020, 0.022], "old", B(side, "UpperLeg"), n=7)
    long_bone(kit, hip + V((sx * 0.014, 0, 0)), knee + V((0, 0, 0.006)), 0.0215, B(side, "UpperLeg"))
    kit.tube([knee + V((0, 0.018, 0.0)), knee + V((0, 0.036, 0.0)), knee + V((0, 0.044, 0))], [0.026, 0.024, 0.008], "bone", low, n=7)
    long_bone(kit, knee - V((0, 0, 0.012)), foot + V((0, 0, 0.012)), 0.0185, low)
    long_bone(kit, knee + V((sx * 0.026, -0.012, -0.030)), foot + V((sx * 0.026, -0.006, 0.010)), 0.0085, low, "old", n=6)
    if side == "L":  # eine einzelne Beinschiene ist übrig
        fn = around(knee - V((0, 0, 0.075)), foot + V((0, 0, 0.050)), (sx * 0.2, 1, 0), 0.056, 0.054, 105, flare=((0, 1.1), (0.3, 1.12), (1, 0.82)), ridge=0.10)
        kit.broken(fn, [(-1, 0), (0, -0.08), (1, 0)], [(-1, 0.8), (-0.4, 1), (-0.1, 0.72), (0.2, 0.9), (1, 0.6)], "steel", low, trim="worn", trim_r=0.0038, nu=20, nv=6)
    f, t = B(side, "Foot"), B(side, "ToeBase")
    kit.tube([foot + V((0, 0, 0.022)), foot + V((0, 0, 0.004)), foot - V((0, 0, 0.030)), (foot.x, foot.y + 0.010, 0.030)], [0.016, 0.027, 0.024, 0.018], "old", f, n=7)
    kit.tube([(foot.x, foot.y - 0.058, 0.024), (foot.x, foot.y - 0.040, 0.030), (foot.x, foot.y + 0.012, 0.050), (foot.x, foot.y + 0.040, 0.046)], [0.014, 0.024, 0.027, 0.018], "bone", f, n=7)
    for k in range(4):
        x = (k - 1.5) * 0.0165
        long_bone(kit, (foot.x + x * 0.6, foot.y + 0.030, 0.042), (foot.x + x * 1.2, toe.y, 0.018), 0.0080, f, n=5)
        long_bone(kit, (foot.x + x * 1.2, toe.y, 0.018), (foot.x + x * 1.35, toe.y + 0.058 - abs(x) * 0.5, 0.011), 0.0068, t, n=5)


def _pauldron(kit, J):
    """Eine verbliebene Schulterplatte links, macht den Umriss ungleich."""
    bone = B("L", "UpperArm")
    a, e = J[bone], J[B("L", "LowerArm")]
    d = (e - a).normalized()
    for k in range(2):
        s = a + d * (-0.050 + 0.058 * k)
        fn = around(s, s + d * 0.080, (0.10, 0, 1), 0.094 + 0.006 * k, 0.094, 80, flare=((0, 0.70 if k == 0 else 0.96), (0.45, 1.0), (1, 1.10)), ridge=0.10)
        kit.broken(fn, [(-1, 0), (1, 0)], [(-1, 0.6), (-0.5, 0.95), (-0.25, 0.55), (0.05, 1.2), (0.5, 0.95), (1, 0.7)], "steel", bone, trim="worn", trim_r=0.004, nu=20, nv=4)


def _sword(kit, rig, hand):
    """Schartiges, abgebrochenes Kurzschwert."""
    bone = B("R", "Hand")
    m = Matrix.Translation(hand) @ Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))  # Umriss: x = nach vorn, z = oben
    rigs.add_chain(rig, "Blade", [hand + V((0, 0.10, 0)), hand + V((0, 0.80, 0))], bone)
    kit.tube([hand + V((0, -0.085, 0)), hand + V((0, 0.070, 0))], 0.0145, "leather", bone, n=8)
    kit.tube([hand + V((0, -0.115, 0)), hand + V((0, -0.098, 0)), hand + V((0, -0.080, 0))], [0.008, 0.022, 0.010], "worn", bone, n=6)
    kit.plate([(0.066, 0.088), (0.092, 0.080), (0.090, -0.080), (0.064, -0.088)], 0.028, m, "steel", bone, bevel=0.006)
    w = 0.036
    kit.plate([(0.09, w), (0.40, w * 1.02), (0.43, w * 0.62), (0.47, w), (0.70, w * 0.9), (0.735, w * 0.2), (0.80, -w * 0.25), (0.74, -w * 0.9),
               (0.58, -w), (0.555, -w * 0.55), (0.52, -w), (0.31, -w), (0.285, -w * 0.6), (0.25, -w), (0.09, -w)], 0.013, m, "worn", bone, bevel=0.005)
