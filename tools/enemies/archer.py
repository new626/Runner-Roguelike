"""Gegner: Knochenbogenschütze. Skelett mit Geweih, Fellkragen aus Lumpen, Köcher und Knochenbogen."""
import math

from mathutils import Matrix, Vector as V

import rig as rigs
from common import B, CHEST, HEAD, SIDES
from parts import around, curve
from skeleton import SKELETON, arm, leg, skull, trunk

ARCHER = {**SKELETON, "cloth": "#2a2338", "hem": "#1a1524", "bow": "#5a4634", "string": "#d9cdb0"}

# Name: (Clip, Start, Ende, Art, Tempo)
ARCHER_CLIPS = {
    "idle": ("one-hand-weapon-idle", 0, None, "loop", 1), "walk": ("zombie-walk", 0, None, "loop", 1.2),
    "run": ("run-stealth", 0, None, "loop", 1), "shoot": ("bow-pull", 0, None, "", 1), "hit": ("hit-chest", 0, None, "", 1),
}


def archer(kit, rig, body, J):
    trunk(kit, rig, J)
    skull(kit, J[HEAD])
    for side, sx in SIDES:
        arm(kit, J, side, sx)
        leg(kit, J, side, sx)
        _antler(kit, J[HEAD], sx)
    _mantle(kit, J)
    _quiver(kit, J)
    _bow(kit, rig, J[B("L", "Hand")] + V((-0.086, 0, -0.032)))


def _antler(kit, head, sx):
    root = head + V((sx * 0.045, -0.012, 0.215))
    tip = 0.30 if sx < 0 else 0.20  # rechts abgebrochen
    beam = curve([root, root + V((sx * 0.075, -0.03, 0.075)), root + V((sx * 0.145, -0.05, 0.170)), root + V((sx * 0.120, -0.01, tip))], 12)
    n = len(beam) - 1
    kit.tube(beam, [0.0165 * (1 - 0.8 * i / n) for i in range(n + 1)], "old", HEAD, n=6)
    for k, size in ((4, 0.095), (8, 0.080)):
        p = beam[k]
        kit.tube([p, p + V((sx * 0.010, 0.045, size * 0.5)), p + V((sx * -0.004, 0.060, size))], [0.011, 0.008, 0.001], "old", HEAD, n=5)


def _mantle(kit, J):
    """Zerfetzter Umhang um die Schultern."""
    neck, a = J[B("C", "Neck")], J[B("R", "UpperArm")]
    fn = around((0, -0.012, a.z - 0.075), (0, -0.004, neck.z + 0.020), (0, -1, 0), 0.158, 0.222, 180, flare=((0, 1.06), (0.45, 1.0), (0.8, 0.74), (1, 0.44)))
    lo = [(-1 + k / 9, (0.10, -0.42, 0.05, -0.75, 0.0, -0.30)[k % 6]) for k in range(19)]
    kit.broken(fn, lo, [(-1, 1), (1, 1)], "cloth", CHEST, solid=0.008, trim="hem", trim_r=0.0045, nu=48, nv=7, closed=True, shade=(0.5, 1.0))


def _quiver(kit, J):
    z = J[CHEST].z
    a, b = V((-0.02, -0.165, z - 0.10)), V((0.125, -0.175, z + 0.235))
    d = (b - a).normalized()
    kit.tube([a, a + d * 0.02, b - d * 0.02, b], [0.040, 0.050, 0.058, 0.060], "leather", CHEST, n=10)
    kit.tube([b - d * 0.030, b], [0.064, 0.064], "worn", CHEST, n=10)
    for k in range(5):
        o = V((math.cos(k * 1.257), math.sin(k * 1.257), 0)) * 0.026
        p, q = b + o, b + o * 1.5 + d * (0.10 + 0.02 * (k % 2))
        kit.tube([p, q], 0.0045, "old", CHEST, n=5)
        kit.tube([q - d * 0.055, q - d * 0.045, q], [0.002, 0.014, 0.011], "cloth" if k % 2 else "bone", CHEST, n=4, flat=0.25)


def _bow(kit, rig, grip):
    """Knochenbogen quer zur Hand, Sehne zum Körper hin. Sehne und Pfeil hängen an `String_1` und `Nock_1`,
    die enemies/archer/bow_string.gd bewegt."""
    hand = B("L", "Hand")
    bend = lambda t: 0.185 * abs(t) ** 1.7 - (0.055 * max(0, abs(t) - 0.82) / 0.18)
    pts = [grip + V((bend(t), t * 0.62, 0)) for t in (i / 10 for i in range(-10, 11))]
    kit.tube(pts, [0.006 + 0.013 * (1 - abs(i - 10) / 10) ** 0.6 for i in range(21)], "bow", hand, n=7, flat=1.4)
    for t in (-0.62, -0.36, 0.36, 0.62):  # Knochendornen und Wicklungen
        p = grip + V((bend(t), t * 0.62, 0))
        kit.tube([p, p + V((-0.052, math.copysign(0.030, t), 0))], [0.012, 0.001], "bone", hand, n=5)
        kit.tube([p - V((0, 0.014, 0)), p + V((0, 0.014, 0))], 0.0175, "bone", hand, n=7)
    kit.tube([grip - V((0, 0.055, 0)), grip + V((0, 0.055, 0))], 0.0195, "leather", hand, n=8)
    ends = pts[0], pts[-1]
    mid = V((ends[0].x, grip.y, grip.z))
    rigs.add_chain(rig, "Blade", [grip, grip + V((-0.3, 0, 0))], hand)  # Abschusspunkt
    string = rigs.add_chain(rig, "String", [mid, mid + V((-0.1, 0, 0))], hand)[0]
    nock = rigs.add_chain(rig, "Nock", [mid, mid + V((-0.1, 0, 0))], hand)[0]
    kit.tube([ends[0], mid, ends[1]], 0.0032, "string", lambda t: {string: 1.0} if 0.25 < t < 0.75 else {hand: 1.0}, n=5)
    # Pfeil auf der Sehne, gleiche Form wie enemies/archer/arrow.tscn
    kit.tube([mid, mid + V((-0.74, 0, 0))], 0.0065, "old", nock, n=6)
    kit.tube([mid + V((-0.72, 0, 0)), mid + V((-0.745, 0, 0)), mid + V((-0.84, 0, 0))], [0.006, 0.021, 0.001], "glow", nock, n=4)
    m = Matrix.Translation(mid)
    for turn in (0, math.pi / 2):
        kit.plate([(-0.02, 0.0), (-0.03, 0.026), (-0.12, 0.022), (-0.15, 0.0), (-0.12, -0.022), (-0.03, -0.026)], 0.003,
                  m @ Matrix.Rotation(turn, 4, "X"), "cloth", nock, bevel=0)
