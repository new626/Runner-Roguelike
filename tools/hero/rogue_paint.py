"""Farben und Stoffmuster für build_rogue.py: raues Leder, rote Flammenzacken, Tuschekanten."""
import numpy as np

from build_hero import line, ramp, smooth
from shapes import flecks, jag, rough

INK, DARK, BROWN = (0.055, 0.03, 0.03), (0.20, 0.14, 0.13), (0.33, 0.24, 0.22)
LEATHER_LO, LEATHER, TAN = (0.17, 0.085, 0.055), (0.36, 0.195, 0.125), (0.52, 0.36, 0.26)
RED_LO, RED = (0.36, 0.02, 0.025), (0.78, 0.14, 0.09)
BONE_LO, BONE = (0.50, 0.42, 0.33), (0.80, 0.72, 0.60)
SKIN = (1.0, 0.90, 0.80)
BLOND_LO, BLOND, BLOND_HI = (0.60, 0.36, 0.14), (0.93, 0.70, 0.33), (1.0, 0.88, 0.58)


def grid(h, w):
    v, u = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing="ij")
    return u, v


def mix(c, color, k):
    return c + (np.asarray(color) - c) * np.clip(k, 0, 1)[..., None]


# ---------- nach Position am Körper gemalt ----------

def suit(p):
    """Korsett, Hose, Strümpfe und Handschuhe in einer Textur."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    h, w = x.shape
    f = flecks(h, w, h * w // 700, 3, 16)
    c = ramp(0.55 + 0.25 * np.sin(y * 22 + x * 14), DARK, BROWN)
    arm, front = y > 1.2, z < 0.0
    body = (y > 0.93) & (x < 0.17)
    # Korsettstäbe: Naht mit heller Kante
    for s, top in ((0.030, 2.0), (0.072, 1.165)):
        seam = s + 0.25 * np.maximum(y - 1.10, 0) + 0.10 * np.maximum(1.05 - y, 0)
        c = mix(c, LEATHER, body * (y < top) * line(x - seam, 0.0055))
        c = mix(c, INK, body * (y < top) * np.maximum(line(x - seam - 0.006, 0.0018), line(x - seam + 0.006, 0.0018)))
    neck = 1.235 + x * 0.75 - y
    trim = body & front & (neck < 0.011)
    c = mix(c, LEATHER, trim)
    c = mix(c, INK, body * front * line(neck - 0.012, 0.002))
    c = mix(c, INK, (y < 0.93) * (y > 0.75) * line(x - 0.10 - 0.02 * np.sin(y * 30), 0.002) * front)
    # Strümpfe: Falten an Knie und Oberrand
    sock = y < 0.70
    c = mix(c, INK, sock * line(np.sin(y * 95 + p[..., 0] * 50) - 1, 0.10) * (np.abs(y - 0.55) < 0.05))
    # Handschuhe: Kanten an den Fingern, Nähte auf dem Handrücken
    c = mix(c, INK, arm * (x > 0.5) * np.maximum(line(x - 0.623, 0.003), line(x - 0.585, 0.002)))
    return rough(c, f)


def skin(c, p):
    x, y = np.abs(p[..., 0]), p[..., 1]
    warm = c * SKIN
    under = ((y > 0.79) & (y < 1.21) & (x < 0.2)) | (y < 0.67) | ((x > 0.51) & (x < 0.605) & (p[..., 2] > -0.06)) | ((y > 1.31) & (x < 0.075))
    return mix(warm, DARK, under * 1.0)


def hair(c):
    lum = c.mean(-1)
    lo, hi = np.percentile(lum, [3, 99.5])
    t = np.clip((lum - lo) / (hi - lo), 0, 1) ** 0.55
    return np.where((t > 0.55)[..., None], ramp((t - 0.55) / 0.45, BLOND, BLOND_HI), ramp(t / 0.55, BLOND_LO, BLOND))


def iris(c):
    return ramp(np.clip(c.max(-1) * 1.1, 0, 1) ** 0.9, (0.06, 0.01, 0.01), (0.62, 0.17, 0.10))


# ---------- Stoffe mit eigenen UVs ----------

def flame(u, v, depth, teeth, seed, reach=0.6):
    """Rote Zacken vom Rand v=1 nach oben: große und kleine Flammen übereinander. Werte > 0 sind rot."""
    row = u[0]
    top = depth * (1 - reach * jag(row, teeth, seed, 0.3)) - depth * 0.35 * jag(row, teeth * 3, seed + 1, 0.4) * jag(row, teeth, seed + 2)
    return v - (1 - depth) - (depth - top[None])


def fabric(h, w, seed, lo=DARK, hi=BROWN, folds=7):
    u, v = grid(h, w)
    wave = np.sin(u * folds * 6.28 + np.sin(v * 5 + seed) * 0.9)
    c = ramp(0.55 + 0.45 * np.sign(wave) * np.abs(wave) ** 0.5, lo, hi)
    crease = smooth(0.94, 0.99, -wave) * smooth(0.10, 0.35, v) * smooth(1.0, 0.7, v)
    return u, v, mix(c, INK, crease * 0.8), flecks(h, w, h * w // 420, seed)


def red(u, v, c, k, edge=0.006):
    """Rote Fläche mit dunklem Übergang dort, wo k > 0."""
    tone = ramp(np.clip(0.75 + 0.5 * np.sin(u * 60 + v * 9), 0, 1), (0.60, 0.05, 0.04), RED)
    c = mix(c, RED_LO, smooth(-0.045, -0.035, k))
    c = np.where((k > 0)[..., None], tone, c)
    return mix(c, INK, line(k + 0.002, edge) * 0.5)


def cape(seed=7, side=0.0):
    u, v, c, f = fabric(1024, 1024, seed)
    across = np.abs(u * 2 - 1)
    k = np.maximum(flame(u, v, 0.42, 11, seed), flame(v, across, 0.40, 6, seed + 5, 0.75) * smooth(0.10, 0.25, v) - side)
    return rough(red(u, v, c, k), f), None


def cape_in():
    u, v, c, f = fabric(512, 512, 4, (0.05, 0.018, 0.018), (0.11, 0.04, 0.035))
    k = flame(u, v, 0.55, 8, 3)
    return rough(np.where((k > 0)[..., None], ramp(v, (0.16, 0.01, 0.015), (0.42, 0.03, 0.03)), c), f), None


def collar():
    u, v, c, f = fabric(384, 1536, 9, folds=14)
    return rough(red(u, v, c, flame(u, v, 0.72, 19, 5, 0.45), 0.012), f), None


def hood():
    u, v, c, f = fabric(1024, 1024, 12, folds=3)
    # v=0 ist der Saum am Gesicht, u=0 oben. Links hinten reicht das Rot weiter.
    far = 0.17 + 0.16 * np.exp(-((np.abs(u - 0.5) - 0.32) / 0.09) ** 2) + 0.12 * np.exp(-((u - 0.76) / 0.09) ** 2)
    row = u[0]
    k = far * (0.35 + 0.65 * jag(row, 15, 21, 0.45))[None] - v
    k = np.where(np.abs(u - 0.5) < 0.13, -1, k)
    return rough(red(u, v, c, k), f), None


def scarf():
    h, w = 1024, 256
    u, v = grid(h, w)
    wave = np.sin(u * 31.4 + np.sin(v * 18) * 1.4)
    c = ramp(0.5 + 0.5 * wave, (0.52, 0.04, 0.04), RED)
    return rough(mix(c, RED_LO, smooth(0.80, 0.95, -wave)), flecks(h, w, 900, 6)), None


def plain(lo, hi, seed, h=256, w=256):
    def make():
        u, v = grid(h, w)
        c = ramp(0.6 + 0.3 * np.sin(u * 12 + np.sin(v * 7) * 2), lo, hi)
        return rough(c, flecks(h, w, h * w // 380, seed, 12)), None
    return make


def strap(holes=14):
    h, w = 96, 1536
    u, v = grid(h, w)
    c = ramp(0.45 + 0.35 * np.sin(v * np.pi) + 0.15 * np.sin(u * 40), LEATHER_LO, LEATHER)
    c = mix(c, TAN, np.maximum(line(v - 0.16, 0.05), line(v - 0.84, 0.05)) * 0.8)
    x = (u * holes * 2 % 1 - 0.5) * w / holes / 2 / h
    r = np.hypot(x, v - 0.5)
    c = mix(mix(c, TAN, smooth(0.19, 0.16, r) * 0.6), INK, smooth(0.13, 0.10, r))
    c = rough(c, flecks(h, w, 420, 2, 16))
    return mix(c, INK, smooth(0.075, 0.045, np.minimum(v, 1 - v))), None


def cuff():
    u, v = grid(256, 512)
    c = rough(ramp(0.5 + 0.3 * np.cos((u - 0.5) * 12.6), (0.34, 0.23, 0.17), (0.60, 0.45, 0.34)), flecks(256, 512, 260, 8))
    c = mix(c, INK, line(u - 0.5, 0.004) * 0.8)
    return mix(c, INK, np.maximum(line(v - 0.36, 0.012), line(v - 0.63, 0.012))), None


def bandage():
    u, v = grid(512, 256)
    lap = (v * 6 + 0.05 * np.sin(u * 6.28)) % 1
    c = rough(ramp(lap, BONE_LO, BONE), flecks(512, 256, 260, 4), 0.18)
    return mix(c, INK, smooth(0.10, 0.04, lap) * 0.85), None


def lock():
    u, v = grid(256, 128)
    s = np.sin(u * 25 + v * 2)
    c = np.where((s > 0.75)[..., None], BLOND_HI, np.where((s > -0.85)[..., None], BLOND, (0.80, 0.55, 0.24)))
    return mix(c, BLOND_LO, smooth(0.35, 0.0, v)), None


def brass():
    u, v = grid(128, 128)
    c = ramp(0.55 + 0.45 * np.sin(u * 12.6 + 0.8), (0.48, 0.39, 0.32), (0.88, 0.80, 0.68))
    return rough(c, flecks(128, 128, 40, 5)), None


def vial():
    u, v = grid(128, 64)
    c = ramp(0.5 + 0.5 * np.sin(u * 6.28), (0.55, 0.02, 0.02), (0.95, 0.12, 0.08))
    glass = v < 0.32
    c = np.where(glass[..., None], (0.80, 0.74, 0.70), c)
    c = mix(c, (1.0, 0.85, 0.80), line(u - 0.30, 0.05) * (v > 0.12) * (v < 0.9))
    return c, np.where(glass[..., None], 0.0, c * 0.35)


def weapon(kind):
    """Katana in den Farben der Figur: brauner Griff, heller Stahl, kein Neon."""
    h, w = 512, 128
    v, u = np.meshgrid(np.linspace(0, 1, h), np.linspace(-1, 1, w), indexing="ij")
    if kind == "blade":  # u=+1 ist die Schneide
        c = ramp(np.where(u > 0.1, 1.0, 0.25), (0.20, 0.17, 0.17), (0.88, 0.84, 0.80))
        return c, smooth(0.5, 0.95, u)[..., None] * (0.75, 0.10, 0.06)
    if kind == "grip":
        wrap = (np.sin(v * 70 + u * 3) * np.sin(v * 70 - u * 3)) > -0.15
        c = np.where(wrap[..., None], LEATHER, INK)
    else:  # Scheide und Beschläge
        c = rough(ramp(0.5 + 0.4 * np.sin(u * 3), DARK, BROWN), flecks(h, w, 160, 3))
        c = mix(c, TAN, np.maximum(line(v - 0.12, 0.025), line(v - 0.9, 0.025)))
    return c, None


CLOTH = {
    "cape": cape, "cape_top": lambda: cape(19), "cape_in": cape_in, "collar": collar, "hood": hood, "scarf": scarf,
    "hood_rim": plain((0.50, 0.04, 0.04), RED, 2, 64, 512), "lining": plain((0.045, 0.022, 0.022), (0.085, 0.045, 0.042), 3),
    "mask": plain(DARK, (0.27, 0.19, 0.175), 5, 512, 512), "leather": plain((0.18, 0.115, 0.10), (0.33, 0.21, 0.17), 7),
    "leather_brown": plain(LEATHER_LO, LEATHER, 9), "strap": strap, "strap_plain": plain(LEATHER, TAN, 1, 64, 64),
    "sole": plain((0.12, 0.075, 0.065), (0.21, 0.135, 0.115), 8), "cuff": cuff, "bandage": bandage, "lock": lock, "brass": brass, "vial": vial,
}
