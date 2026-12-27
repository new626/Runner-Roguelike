"""Gemeinsames aller Figuren: Knochennamen, Grundfarben, Beine, Maskenform, Schwert."""
import math

from mathutils import Matrix, Vector as V

SIDES = (("L", -1), ("R", 1))
ARMOR = {"suit": "#17131f", "joint": "#241c33", "cloth": "#3a1a4a", "plate": "#e9e2ee", "dark": "#2c2740",
         "metal": "#8d93ad", "glow": "#ff2f7e"}


def B(side, name):
    return f"J_Bip_{side}_{name}"


HEAD, CHEST, HIPS = B("C", "Head"), B("C", "UpperChest"), B("C", "Hips")


def legs(kit, J, mat, width, boot, hem=0.10):
    """Weite Hose, unten gerafft, und Stiefel."""
    for side, sx in SIDES:
        hip, knee, foot = J[B(side, "UpperLeg")], J[B(side, "LowerLeg")], J[B(side, "Foot")]
        up, low = B(side, "UpperLeg"), B(side, "LowerLeg")
        x = hip.x

        def weight(h, hip=hip, knee=knee, up=up, low=low):
            k = min(max((h - knee.z) / 0.14 + 0.5, 0), 1)
            t = min(max((h - hip.z + 0.06) / 0.12, 0), 1) * 0.6
            return {low: 1 - k, up: k * (1 - t), HIPS: k * t} if t else {low: 1 - k, up: k}

        w = width
        kit.loft([(foot.z + hem - 0.04, x, foot.y * 0.8, 0.052 * w, 0.056 * w),
                  (foot.z + hem + 0.04, x, foot.y * 0.6, 0.060 * w, 0.064 * w),
                  (knee.z - 0.17, x + sx * 0.002, foot.y * 0.3, 0.066 * w, 0.072 * w),
                  (knee.z - 0.12, x + sx * 0.006, 0.0, 0.084 * w, 0.092 * w),
                  (knee.z - 0.06, x + sx * 0.010, 0.006, 0.098 * w, 0.104 * w),
                  (knee.z + 0.08, x + sx * 0.012, 0.008, 0.104 * w, 0.112 * w),
                  (hip.z - 0.10, x + sx * 0.008, 0, 0.104 * w, 0.120 * w),
                  (hip.z + 0.03, x * 0.9, -0.01, 0.098 * w, 0.118 * w)],
                 mat, ("h", weight), n=26, power=2.1, sub=4, shade=(0.45, 1.0))
        # Stiefel: Schaft und Fuß
        b = boot
        kit.loft([(foot.z - 0.06, x, foot.y + 0.01, 0.045 * b, 0.055 * b), (foot.z + 0.02, x, foot.y, 0.044 * b, 0.050 * b),
                  (foot.z + hem + 0.03, x, foot.y * 0.8, 0.056 * b, 0.058 * b)], "dark", low, n=20, sub=3)
        toe = J[B(side, "ToeBase")]
        y0 = foot.y - 0.075 * b

        def foot_weight(h, toe=toe, side=side):
            return {B(side, "Foot"): 1.0} if h < toe.y else {B(side, "ToeBase"): 1.0}

        rows = [(y0, x, 0.040, 0.030, 0.034), (y0 + 0.02, x, 0.045, 0.040, 0.043), (foot.y + 0.02, x, 0.056, 0.043, 0.055),
                (toe.y - 0.01, x, 0.043, 0.048, 0.042), (toe.y + 0.05, x, 0.034, 0.047, 0.033), (toe.y + 0.10, x, 0.026, 0.032, 0.024)]
        rows = [(h, cx, cz, rx * b, rz * (b * 0.5 + 0.5)) for h, cx, cz, rx, rz in rows]
        kit.loft(rows, "dark", ("h", foot_weight), n=20, sub=3, axis="y", power=2.6)
        kit.loft([(h, cx, 0.010, rx * 1.10, 0.010) for h, cx, _, rx, _ in rows], "glow", ("h", foot_weight), n=16, sub=2,
                 axis="y", power=4)


def greaves(kit, J, mat, trim, r, knee_r, tip=0.05):
    for side, sx in SIDES:
        knee, foot = J[B(side, "LowerLeg")], J[B(side, "Foot")]
        bone = B(side, "LowerLeg")
        low = V((foot.x, foot.y * 0.9, foot.z + 0.03))
        top = V((knee.x + sx * 0.006, knee.y + 0.002, knee.z - 0.115))
        kit.shell(top, low, (sx * 0.12, 1, 0), r, r, 100, mat, bone, flare=((0, 1.12), (0.35, 1.1), (1, 0.78)), trim=trim,
                  ridge=0.12, nv=9, trim_r=0.0045)
        kit.shell(V((knee.x + sx * 0.006, knee.y + 0.01, knee.z - 0.055)), V((knee.x + sx * 0.006, knee.y + 0.02, knee.z + 0.05)),
                  (sx * 0.1, 1, 0), knee_r, knee_r, 62, mat, bone, flare=((0, 1.0), (0.5, 1.12), (1, 1.02)), tip=tip, trim=trim,
                  ridge=0.16, trim_r=0.0045)


def mask_surface(center, rx, ry, height, relief):
    """u in Grad (0 = vorn), v von 0 (Kinn) bis 1 (Stirn)."""
    def fn(u, v):
        t = math.radians(u)
        taper = 0.52 + 0.48 * min(1, max(v, 0) / 0.55) ** 0.7  # schmales Kinn
        d = relief(u, v)
        x = math.sin(t) * rx * taper
        y = math.cos(t) * ry * (0.86 + 0.14 * math.sin(min(v * 1.6, 1) * math.pi / 2)) + d
        return center + V((x, y, (v - 0.5) * height))
    return fn


def bump(u, v, u0, v0, su, sv):
    return math.exp(-((u - u0) / su) ** 2 - ((v - v0) / sv) ** 2)


def steps(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def blade(kit, hand, length, width, curve_up, bone, metal, edge, wrap, guard, grip):
    """Schwert quer zur Hand, Klinge nach +Y. curve_up biegt die Spitze nach oben (+Z ist der Klingenrücken)."""
    kit.tube([hand + V((0, -grip * 0.55, 0)), hand + V((0, grip * 0.45, 0))], 0.017, wrap, bone, n=10, flat=1.25)
    for i in range(7):
        y = -grip * 0.5 + grip * 0.9 * i / 6
        kit.tube([hand + V((0.0, y - 0.004, 0)), hand + V((0, y + 0.004, 0))], 0.0205, metal, bone, n=10, flat=1.25)
    y0 = grip * 0.45
    kit.tube([hand + V((0, y0, 0)), hand + V((0, y0 + 0.014, 0))], [0.05, 0.05], guard, bone, n=8, flat=1.35)
    n = 14
    back, cut, inner = [], [], []
    for i in range(n + 1):
        t = i / n
        y = y0 + 0.012 + length * t
        z = curve_up * t * t
        w = width * (0.85 + 0.25 * t) * (1 if t < 0.86 else max(0.02, (1 - t) / 0.14) ** 0.8)
        back.append((y, z + width * 0.45))
        cut.append((y, z + width * 0.45 - w))
        inner.append((y, z + width * 0.45 - w * 0.70))
    m = Matrix.Translation(hand) @ Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    kit.plate(back + inner[::-1], 0.012, m, metal, bone, bevel=0.002, shade=(0.6, 1.0))
    kit.plate(inner + cut[::-1], 0.006, m, edge, bone, bevel=0.0)


def ring(center, rx, ry, count=40, z=lambda t: 0.0):
    return [center + V((math.cos(a) * rx, math.sin(a) * ry, z(a))) for a in (2 * math.pi * i / count for i in range(count))]
