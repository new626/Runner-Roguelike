"""Gegner: maskierter Klingenkämpfer."""
import math

from mathutils import Vector as V

import rig as rigs
from common import ARMOR, B, CHEST, HEAD, HIPS, SIDES, blade, bump, greaves, legs, mask_surface, ring, steps
from parts import curve

RONIN = {**ARMOR, "mask": "#f3edf6", "sash": "#d3164e"}

# Name: (Clip, Start, Ende, Art, Tempo)
RONIN_CLIPS = {
    "idle": ("idle-sword", 0, None, "loop", 1), "walk": ("walk-stealth", 0, None, "loop", 1),
    "run": ("run-stealth", 0, None, "loop", 1), "attack_1": ("sword-attack", 0, None, "pin", 1),
    "attack_combo": ("sword-regular-combo", 0, None, "", 1), "jump_attack": ("jump-attack", 0, None, "", 1),
    "dash_attack": ("sword-dash-rm", 0, None, "pin", 1), "block": ("sword-block", 0, None, "", 1),
    "dodge_back": ("dodge-back", 0, None, "", 1), "hit": ("hit-chest", 0, None, "", 1),
    "death": ("death-b", 0, None, "", 1),
}


def ronin(kit, rig, body, J):
    """Schlanker, maskierter Klingenkämpfer: Kapuze, glatte Knochenmaske, ein Leuchtschlitz, wehende Schärpe."""
    head, neck, chest, hips = J[HEAD], J[B("C", "Neck")], J[CHEST], J[HIPS]
    legs(kit, J, "cloth", 0.94, 1.0)
    greaves(kit, J, "plate", "glow", 0.080, 0.106)

    # Rumpf
    waist = J[B("C", "Spine")].z
    arm = J[B("R", "UpperArm")]
    torso = lambda h: {CHEST: 1.0} if h > chest.z else {B("C", "Chest"): 1.0}
    kit.loft([(hips.z - 0.10, 0, -0.005, 0.125, 0.105), (hips.z, 0, -0.005, 0.158, 0.122), (waist + 0.02, 0, 0, 0.135, 0.105)],
             "cloth", HIPS, sub=4)
    kit.loft([(waist + 0.05, 0, 0, 0.122, 0.095), (chest.z - 0.04, 0, 0.004, 0.142, 0.110), (chest.z + 0.05, 0, 0.008, 0.166, 0.128),
              (arm.z - 0.06, 0, 0.002, 0.168, 0.122), (arm.z + 0.015, 0, -0.012, 0.128, 0.096), (neck.z + 0.01, 0, -0.012, 0.075, 0.070)],
             "dark", ("h", torso), sub=4, power=2.4, shade=(0.6, 1.0))
    # Brustplatte in zwei Hälften mit Leuchtfuge
    for sx in (-1, 1):
        kit.shell((sx * 0.004, 0.006, arm.z + 0.004), (0, 0.006, chest.z - 0.075), (0, 1, 0), 0.142, 0.180, 34, "plate", CHEST,
                  flare=((0, 0.80), (0.35, 1.0), (1, 0.86)), center=sx * 40, tip=0.03, trim="metal", trim_r=0.004, ridge=0.05)
    kit.tube(curve([(0, 0.112, arm.z), (0, 0.138, chest.z + 0.05), (0, 0.118, chest.z - 0.09)]), 0.007, "glow", CHEST)
    kit.shell((0, -0.004, arm.z + 0.0), (0, -0.004, chest.z - 0.06), (0, -1, 0), 0.128, 0.176, 66, "plate", CHEST,
              flare=((0, 0.84), (0.4, 1.0), (1, 0.84)), tip=0.06, trim="metal", trim_r=0.004, ridge=0.08)
    # Gürtel und Hüftplatten
    kit.tube(ring(V((0, 0, waist + 0.03)), 0.140, 0.112), 0.019, "sash", HIPS, closed=True, flat=1.7)
    kit.tube([(0.05, 0.115, waist + 0.03), (0.085, 0.112, waist + 0.03)], 0.027, "sash", HIPS, n=10)
    for sx in (-1, 1):
        for k, (z, r) in enumerate(((0.0, 1.0), (-0.065, 1.09))):
            kit.shell((0, 0, waist + z), (sx * 0.03, 0, waist + z - 0.10), (sx, 0.15, 0), 0.158 * r, 0.128 * r, 42, "plate" if k == 0 else "dark",
                      HIPS, flare=((0, 1), (1, 1.12)), tip=0.035, trim="glow" if k else "metal", trim_r=0.004)

    # Schultern: rechts groß und gestuft, links klein
    for side, sx in SIDES:
        a, e, h = J[B(side, "UpperArm")], J[B(side, "LowerArm")], J[B(side, "Hand")]
        d = (e - a).normalized()
        big = side == "R"
        for k in range(3 if big else 2):
            s = a + d * (-0.045 + 0.060 * k)
            kit.shell(s, s + d * 0.085, (-sx * 0.12, 0, 1), 0.098 + 0.004 * k if big else 0.080, 0.092 if big else 0.076, 74, "plate" if k % 2 == 0 else "dark",
                      B(side, "UpperArm"), flare=((0, 0.80 if k == 0 else 0.98), (0.5, 1.0), (1, 1.10)), tip=0.030, trim="glow" if big and k == 2 else "metal",
                      trim_r=0.0045, ridge=0.10)
        # Unterarmschienen
        kit.shell(e + (h - e) * 0.10, e + (h - e) * 0.84, (0, -0.3, 1), 0.054, 0.056, 128, "plate", B(side, "LowerArm"),
                  flare=((0, 1.12), (0.4, 1.06), (1, 0.82)), tip=0.02, trim="metal", trim_r=0.004, ridge=0.12)
        kit.tube([e + (h - e) * 0.3 + V((0, 0, 0.064)), e + (h - e) * 0.8 + V((0, 0, 0.056))], 0.005, "glow", B(side, "LowerArm"))

    # Kapuze
    c = V((0, 0.014, 0))
    kit.shell(c + V((0, 0, neck.z - 0.005)), c + V((0, -0.075, head.z + 0.31)), (0, -1, 0), 0.120, 0.119, 142, "cloth", HEAD,
              flare=((0, 1.02), (0.2, 0.98), (0.45, 1.04), (0.65, 0.98), (0.80, 0.78), (0.92, 0.46), (1, 0.06)), nu=48, nv=36, solid=0.012,
              trim="glow", trim_r=0.0035, shade=(0.5, 1.0))
    kit.loft([(head.z - 0.02, 0, 0, 0.082, 0.085), (head.z + 0.10, 0, 0, 0.100, 0.104), (head.z + 0.22, 0, -0.01, 0.075, 0.085)], "suit", HEAD, sub=3)
    for k, (z, r) in enumerate(((0.0, 1.0), (0.030, 0.88))):
        kit.tube(ring(V((0, 0.0, neck.z + z)), 0.112 * r, 0.108 * r, z=lambda t: -0.022 * math.sin(t)), 0.028 - 0.004 * k, "sash", CHEST, closed=True, n=10)

    # Maske: glatt, spitzes Kinn, ein schräger Schlitz
    def relief(u, v):
        return (0.016 * bump(u, v, 0, 0.42, 9, 0.22) + 0.010 * bump(abs(u), v, 40, 0.46, 18, 0.12) - 0.010 * bump(abs(u), v, 27, 0.62, 17, 0.08)
                + 0.010 * bump(abs(u), v, 24, 0.76, 24, 0.07) + 0.006 * bump(u, v, 0, 0.04, 14, 0.10))
    face = mask_surface(V((0, 0.012, head.z + 0.092)), 0.093, 0.106, 0.215, relief)
    kit.grid(face, steps(-74, 74, 40), steps(0, 1, 34), "mask", HEAD, shade=(0.55, 1.0))
    for sx in (-1, 1):
        kit.patch(face, [(sx * 5, 0.545), (sx * 22, 0.55), (sx * 44, 0.63), (sx * 60, 0.775), (sx * 32, 0.735), (sx * 14, 0.67)], "suit", HEAD, rise=0.005)
        kit.patch(face, [(sx * 9, 0.575), (sx * 24, 0.59), (sx * 52, 0.725), (sx * 31, 0.685), (sx * 15, 0.64)], "glow", HEAD, rise=0.011)
        kit.patch(face, [(sx * 30, 0.54), (sx * 35, 0.54), (sx * 25, 0.18), (sx * 23, 0.18)], "sash", HEAD, rise=0.004)
    kit.patch(face, [(-4, 0.99), (4, 0.99), (0, 0.74)], "sash", HEAD, rise=0.005)
    # Hörner, eines abgebrochen
    for sx, length in ((-1, 1.0), (1, 0.42)):
        pts = curve([(sx * 0.045, 0.092, head.z + 0.185), (sx * 0.075, 0.120, head.z + 0.235), (sx * 0.088, 0.108, head.z + 0.31), (sx * 0.070, 0.060, head.z + 0.40)], 18)
        pts = pts[:max(4, int(len(pts) * length))]
        full = len(pts) if length < 1 else len(pts) - 1
        kit.tube(pts, [0.017 * (1 - 0.93 * i / max(full, 1) * (1 if length == 1 else 0.45)) for i in range(len(pts))], "dark" if length == 1 else "plate", HEAD, n=10)

    # Stoff
    for sx in (-1, 1):
        pts = [V((sx * 0.055, -0.105, neck.z)), V((sx * 0.075, -0.20, neck.z - 0.10)), V((sx * 0.09, -0.27, neck.z - 0.26)),
               V((sx * 0.10, -0.32, neck.z - 0.44)), V((sx * 0.11, -0.36, neck.z - 0.62)), V((sx * 0.12, -0.39, neck.z - 0.80 - 0.05 * sx))]
        names = rigs.add_chain(rig, f"Sash_{'L' if sx < 0 else 'R'}", pts, CHEST)
        kit.cloth(pts, [0.07, 0.10, 0.11, 0.115, 0.12, 0.10], (1, 0.1 * sx, 0), "sash", names, trim="glow", root=CHEST, notch=-0.05 * 1.0)
    z = waist + 0.01
    for name, x, y, w, parts in (("CoatB", 0, -0.125, 0.23, 4), ("CoatF", 0, 0.128, 0.14, 3)):
        sgn = -1 if y < 0 else 1
        pts = [V((x, y + sgn * 0.012 * i, z - 0.135 * i)) for i in range(parts + 1)]
        names = rigs.add_chain(rig, name, pts, HIPS)
        kit.cloth(pts, [w * 0.8, w, w * 1.05, w], (1, 0, 0), "cloth", names, trim="glow", root=HIPS, notch=-0.10, bend=-sgn * 0.02)

    hand = J[B("R", "Hand")]
    rigs.add_chain(rig, "Blade", [hand + V((0.082, 0.12, -0.03)), hand + V((0.082, 0.90, 0.02))], B("R", "Hand"))
    blade(kit, hand + V((0.082, 0.0, -0.030)), 0.78, 0.046, 0.05, B("R", "Hand"), "metal", "glow", "sash", "dark", 0.25)
