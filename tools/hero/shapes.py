"""Formen für Kleidung: Flächen aus Punktgittern, Schalen über dem Körper, Schnallen und gemalte Stoffe."""
import numpy as np
from PIL import Image, ImageDraw


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def spline(t, keys, values, soft=4):
    """Werte zwischen Stützstellen, mit weichen Übergängen."""
    values = np.asarray(values, float).reshape(len(keys), -1)
    out = np.stack([np.interp(t, keys, v) for v in values.T], 1)
    for _ in range(soft):
        out[1:-1] = (out[:-2] + 2 * out[1:-1] + out[2:]) / 4
    return out


def sheet(P, closed=False, outward=None):
    """Fläche aus einem Gitter (Reihen, Spalten, 3). outward: Punkt(e), von denen die Normalen wegzeigen."""
    n, m, _ = P.shape
    du = np.gradient(P, axis=1)
    if closed:  # erste und letzte Spalte liegen aufeinander
        du[:, 0] = du[:, -1] = (P[:, 1] - P[:, -2]) / 2
    N = unit(np.cross(np.gradient(P, axis=0), du))
    if outward is not None and (N * (P - outward)).sum() < 0:
        N = -N
    UV = np.stack(np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, n)), -1)
    i, k = np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing="ij")
    q = (i * m + k).ravel()
    F = np.concatenate([np.stack([q, q + 1, q + m], 1), np.stack([q + 1, q + m + 1, q + m], 1)])
    return orient(P.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), F)


def orient(P, N, UV, F):
    """Dreiecke so drehen, dass ihre Vorderseite zur Normalen passt."""
    F = F.copy()
    flip = (np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]) * N[F].sum(1)).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return P, N, UV, F


def join(*parts):
    base, out = 0, [[] for _ in parts[0]]
    for p in parts:
        for o, a in zip(out, p[:-1]):
            o.append(a)
        out[-1].append(p[-1] + base)
        base += len(p[0])
    return tuple(np.concatenate(o) for o in out)


def two_sided(P, thick, outward):
    """Dünner Stoff mit Vorder- und Rückseite: ((P, N, UV, F) außen, dasselbe innen)."""
    a = sheet(P, outward=outward)
    inner = a[0] - a[1] * thick
    return a, orient(inner, -a[1], a[2], a[3])


# ---------- Schalen: Stücke des Körpers, nach außen versetzt ----------

def clip(mesh, f):
    """f je Punkt. Behält den Teil mit f >= 0 und schneidet Dreiecke an der Grenze sauber durch.
    mesh = (P, N, UV, J, W, F); Die Gewichte werden am Schnitt gemischt, sonst reißt es beim Beugen."""
    P, N, UV, J, W, F = mesh
    keep = f[F] >= 0
    whole = F[keep.all(1)]
    cols = [[a] for a in (P, N, UV, J, W)]
    faces, base, cache = [whole], len(P), {}

    def cut(a, b):
        nonlocal base
        key = (min(a, b), max(a, b))
        if key not in cache:
            a, b = key
            t = f[a] / (f[a] - f[b])
            mixed = {}
            for q, share in ((a, 1 - t), (b, t)):
                for j, w in zip(J[q], W[q]):
                    mixed[j] = mixed.get(j, 0) + w * share
            top = sorted(mixed.items(), key=lambda x: -x[1])[:4] + [(0, 0.0)] * 4
            jw = np.array(top[:4], float)
            for c, v in zip(cols, (P[a] + (P[b] - P[a]) * t, unit(N[a] + (N[b] - N[a]) * t), UV[a] + (UV[b] - UV[a]) * t,
                                   jw[:, 0].astype(J.dtype), jw[:, 1] / jw[:, 1].sum())):
                c.append(v[None])
            cache[key] = base
            base += 1
        return cache[key]

    part = []
    for tri in F[keep.any(1) & ~keep.all(1)]:
        poly = []
        for a, b in zip(tri, np.roll(tri, -1)):
            if f[a] >= 0:
                poly.append(a)
            if (f[a] >= 0) != (f[b] >= 0):
                poly.append(cut(a, b))
        part += [[poly[0], poly[i], poly[i + 1]] for i in range(1, len(poly) - 1)]
    if part:
        faces.append(np.array(part))
    F = np.concatenate(faces)
    used, inv = np.unique(F, return_inverse=True)
    return tuple(np.concatenate(c)[used] for c in cols) + (inv.reshape(-1, 3),)


def shell(mesh, offset, *limits):
    """Kleidungsstück: Körperteil mit limits(P) >= 0, um offset nach außen versetzt und am Rand geschlossen."""
    for limit in limits:
        mesh = clip(mesh, limit(mesh[0]))
    P, N, UV, J, W, F = mesh
    _, weld = np.unique(P.round(5), axis=0, return_inverse=True)
    weld = weld.ravel()
    edges = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    _, first, count = np.unique(np.sort(weld[edges], 1), axis=0, return_index=True, return_counts=True)
    rim = edges[first[count == 1]]
    out = P + N * offset
    n, a, b = len(P), rim[:, 0], rim[:, 1]
    k = np.arange(len(rim))
    side = lambda v: np.concatenate([v[a], v[b], v[a], v[b]])  # noqa: E731
    wall = np.concatenate([out[a], out[b], P[a], P[b]])
    r = len(rim)
    WF = np.concatenate([np.stack([k, k + 2 * r, k + r], 1), np.stack([k + r, k + 2 * r, k + 3 * r], 1)]) + n
    return (np.concatenate([out, wall]), np.concatenate([N, side(N)]), np.concatenate([UV, side(UV)]),
            np.concatenate([J, side(J)]), np.concatenate([W, side(W)]), np.concatenate([F, WF]))


def strap(mesh, offset, across, half, along, *limits):
    """Gurt: Band um den Körper, across(P) ist der Abstand zur Bandmitte, along(P) der Winkel rundherum (0 bis 1).
    Bekommt eigene UVs: u in gemessener Länge rundherum, v quer. So bleiben Löcher rund und Kanten scharf."""
    P, N, _, J, W, F = shell(mesh, offset, *limits, lambda P: half - across(P), lambda P: half + across(P))
    i = F.ravel()
    v = np.clip(across(P) / half * 0.5 + 0.5, 0, 1)
    angle = along(P)
    side = np.sign(P[:, 0]) if along(P * [-1, 1, 1]).round(3).tolist() == angle.round(3).tolist() else np.ones(len(P))
    u = np.zeros(F.shape)
    for s in np.unique(side):  # Winkel in Länge umrechnen, je Bein oder Arm für sich
        own = side == s
        bins = np.linspace(0, 1, 49)
        slot = np.clip(np.digitize(angle, bins) - 1, 0, 47)
        there = [k for k in range(48) if (own & (slot == k)).any()]
        mid = np.array([P[own & (slot == k)].mean(0) for k in there])
        length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]
        tri = own[F[:, 0]]
        a = angle[F[tri]]
        a = np.where(a.max(1, keepdims=True) - a > 0.5, a + 1, a)  # Naht rundherum
        full = length[-1] * 48 / 47
        at = np.interp(a % 1.0000001, (np.array(there) + 0.5) / 48, length) + full * (a > 1)
        u[tri] = at / (32 * half)
    return P[i], N[i], np.stack([u.ravel(), v[i]], 1), J[i], W[i], np.arange(len(i)).reshape(-1, 3)


# ---------- Kleinteile ----------

def frame_at(n, up=(0, 1, 0)):
    """Achsen (rechts, oben, außen) für ein Teil, das flach auf einer Fläche mit Normale n liegt."""
    n = unit(np.asarray(n, float))
    x = unit(np.cross(np.asarray(up, float), n))
    return np.stack([x, np.cross(n, x), n])


def box(size, bevel=0.25):
    """Quader mit weichen Kanten: aufgeblasene Kugel, dadurch ohne harte Normalen (gut für Outlines)."""
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 25), np.linspace(0.001, np.pi - 0.001, 13))
    d = np.stack([np.sin(b) * np.sin(a), np.cos(b), np.sin(b) * np.cos(a)], -1)
    return sheet(np.sign(d) * np.abs(d) ** bevel * np.asarray(size) / 2, True, np.zeros(3))


def rod(a, b, r, sides=10, flat=1.0):
    """Stab mit runden Enden von a nach b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, [0.3, 0.2, 0.9]))
    y = np.cross(d, x)
    t = np.array([0.0, 0.0, 0.06, 0.94, 1.0, 1.0])
    s = np.array([0.02, 0.75, 1.0, 1.0, 0.75, 0.02]) * r
    q = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.cos(q)[:, None] * x + np.sin(q)[:, None] * y * flat
    return sheet((a + (b - a) * t[:, None])[:, None] + ring[None] * s[:, None, None], True, (a + b) / 2)


def loop(points, r, sides=8):
    """Geschlossener Ring entlang der Punkte."""
    p = np.asarray(points, float)
    d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    n = unit(np.cross(p - p.mean(0), np.roll(p, -1, 0) - p.mean(0)).sum(0))
    x = np.cross(d, n)
    q = np.linspace(0, 2 * np.pi, sides + 1)
    P = p[:, None] + r * (np.cos(q)[None, :, None] * x[:, None] + np.sin(q)[None, :, None] * n)
    P = np.concatenate([P, P[:1]])
    return sheet(P, True, np.concatenate([p, p[:1]])[:, None])


def buckle(w, h, r=0.0035):
    """Schnalle in der xy-Ebene, z zeigt nach außen: Rahmen, Steg und Dorn."""
    c, k = np.array([w, h]) / 2, 0.22 * min(w, h)
    corners = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
    pts = []
    for i, (x, y) in enumerate(corners):
        a, b = np.array([x * c[0], y * c[1]]), k * np.array([x, y])
        ends = [a - [0, b[1]], a - b * 0.25, a - [b[0], 0]]
        pts += ends if i % 2 == 0 else ends[::-1]
    pts = np.array([[*p, 0.0] for p in pts])
    dense = np.concatenate([np.linspace(a, b, 4, endpoint=False) for a, b in zip(pts, np.roll(pts, -1, 0))])
    return join(loop(dense, r), rod([-c[0] * 0.15, -c[1], 0], [-c[0] * 0.15, c[1], 0], r * 0.7),
                rod([-c[0] * 0.15, 0, r * 0.6], [c[0] * 1.05, 0, r * 1.3], r * 0.7))


def place(part, axes, pos):
    P, N, UV, F = part
    return P @ axes + pos, N @ axes, UV, F


# ---------- Gemalte Stoffe ----------

def jag(u, teeth, seed, low=0.35):
    """Unregelmäßige Zacken: 0 im Tal, bis 1 an der Spitze. Für Säume und Flammenmuster."""
    rng = np.random.default_rng(seed)
    k = np.linspace(0, 1, teeth * 2 + 1)
    k[1:-1] += rng.uniform(-0.3, 0.3, len(k) - 2) / (teeth * 2)
    v = np.where(np.arange(len(k)) % 2, rng.uniform(1 - low, 1, len(k)), rng.uniform(0, low, len(k)))
    return np.interp(u, k, v)


def flecks(h, w, count, seed, length=14):
    """Kurze Striche wie im Vorbild: rauer Stoff und abgewetztes Leder. Werte -1 (dunkel) bis 1 (hell)."""
    rng = np.random.default_rng(seed)
    img = Image.new("L", (w, h), 128)
    d = ImageDraw.Draw(img)
    for x, y, a, s, v in zip(rng.uniform(0, w, count), rng.uniform(0, h, count), rng.uniform(0, np.pi, count), rng.uniform(0.3, 1, count), rng.uniform(0, 1, count)):
        dx, dy = np.cos(a) * length * s / 2, np.sin(a) * length * s / 2
        d.line((x - dx, y - dy, x + dx, y + dy), fill=30 if v < 0.55 else 225, width=2 if s > 0.6 else 1)
    return (np.asarray(img, float) - 128) / 100


def rough(c, f, amount=0.25):
    """Striche auf eine Farbe legen."""
    f = f[..., None]
    return c * (1 + np.minimum(f, 0) * amount * 1.4) + np.maximum(f, 0) * amount * (0.25 + c) * 0.5
