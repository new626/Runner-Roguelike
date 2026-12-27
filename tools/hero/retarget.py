"""Überträgt Mesh2Motion-Clips (CC0) auf das VRoid-Skelett."""
import numpy as np

FINGERS = {"Thumb": "thumb", "Index": "index", "Middle": "middle", "Ring": "ring", "Little": "pinky"}
BONES = {"J_Bip_C_Hips": "pelvis", "J_Bip_C_Spine": "spine_01", "J_Bip_C_Chest": "spine_02",
         "J_Bip_C_UpperChest": "spine_03", "J_Bip_C_Neck": "neck_01", "J_Bip_C_Head": "head"}
for S, s in (("L", "l"), ("R", "r")):
    for a, b in (("Shoulder", "clavicle"), ("UpperArm", "upperarm"), ("LowerArm", "lowerarm"), ("Hand", "hand"),
                 ("UpperLeg", "thigh"), ("LowerLeg", "calf"), ("Foot", "foot"), ("ToeBase", "ball")):
        BONES[f"J_Bip_{S}_{a}"] = f"{b}_{s}"
    for a, b in FINGERS.items():
        for k in (1, 2, 3):
            BONES[f"J_Bip_{S}_{a}{k}"] = f"{b}_0{k}_{s}"
Q180 = np.array([0.0, 1.0, 0.0, 0.0])  # Quelle blickt nach +Z, die Figur nach -Z


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(np.asarray(a, float), -1, 0)
    bx, by, bz, bw = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def inv(q):
    return np.asarray(q, float) * [-1, -1, -1, 1]


def rot(q, v):
    q, v = np.asarray(q, float), np.asarray(v, float)
    t = 2 * np.cross(q[..., :3], v)
    return v + q[..., 3:] * t + np.cross(q[..., :3], t)


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def between(a, b):
    a, b = unit(a), unit(b)
    return unit(np.append(np.cross(a, b), 1 + a @ b))


def from_matrix(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.copysign(np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2, m[2, 1] - m[1, 2])
    y = np.copysign(np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2, m[0, 2] - m[2, 0])
    z = np.copysign(np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2, m[1, 0] - m[0, 1])
    return unit(np.array([x, y, z, w]))


def frame(d, across):
    d = unit(d)
    n = unit(np.cross(d, across))
    return np.stack([d, np.cross(n, d), n], 1)


def slerp(a, b, t):
    b = np.where((a * b).sum(-1, keepdims=True) < 0, -b, b)
    return unit(a * (1 - t) + b * t)  # Stützstellen liegen dicht, nlerp reicht


def sample(times, vals, t, quat):
    times = times.ravel()
    i = np.clip(np.searchsorted(times, t, "right") - 1, 0, max(len(times) - 2, 0))
    k = np.minimum(i + 1, len(times) - 1)
    span = np.where(k > i, times[k] - times[i], 1)
    f = np.clip((t - times[i]) / span, 0, 1)[:, None]
    return slerp(vals[i], vals[k], f) if quat else vals[i] * (1 - f) + vals[k] * f


def source_globals(src, t=None):
    """Weltrotation und -position je Knoten; ohne t die Ruhepose."""
    n = 1 if t is None else len(t)
    loc = {}
    for i, node in enumerate(src.j["nodes"]):
        loc[i] = [np.tile(np.array(node.get("rotation", [0, 0, 0, 1]), float), (n, 1)),
                  np.tile(np.array(node.get("translation", [0, 0, 0]), float), (n, 1))]
    if t is not None:
        a = src.j["animations"][0]
        for c in a["channels"]:
            s, path = a["samplers"][c["sampler"]], c["target"]["path"]
            if path in ("rotation", "translation"):
                v = sample(src.acc(s["input"]), src.acc(s["output"]).astype(float), t, path == "rotation")
                loc[c["target"]["node"]][path == "translation"] = v
    out = {}

    def glob(i):
        if i not in out:
            q, p = loc[i]
            if i in src.parent:
                Q, P = glob(src.parent[i])
                q, p = mul(Q, q), P + rot(Q, p)
            out[i] = (q, p)
        return out[i]

    return {node["name"]: glob(i) for i, node in enumerate(src.j["nodes"])}


def alignment(rest, pos):
    """Drehung je Zielknochen von der T-Pose in die Ruhepose der Quelle."""
    s = {k: rot(Q180, v[1][0]) for k, v in rest.items()}
    out = {}
    for S, l in (("L", "l"), ("R", "r")):
        T = lambda b: pos[f"J_Bip_{S}_{b}"]
        for a, b, sa, sb in (("UpperArm", "LowerArm", "upperarm", "lowerarm"), ("LowerArm", "Hand", "lowerarm", "hand"),
                             ("UpperLeg", "LowerLeg", "thigh", "calf"), ("LowerLeg", "Foot", "calf", "foot")):
            out[f"J_Bip_{S}_{a}"] = between(T(b) - T(a), s[f"{sb}_{l}"] - s[f"{sa}_{l}"])
        ta, sa = T("Little1") - T("Index1"), s[f"pinky_01_{l}"] - s[f"index_01_{l}"]
        align = lambda td, sd: from_matrix(frame(sd, sa) @ frame(td, ta).T)
        out[f"J_Bip_{S}_Hand"] = align(T("Middle1") - T("Hand"), s[f"middle_01_{l}"] - s[f"hand_{l}"])
        for F, f in FINGERS.items():
            for k in (1, 2, 3):
                a, b = (k, k + 1) if k < 3 else (2, 3)
                td, sd = T(f"{F}{b}") - T(f"{F}{a}"), s[f"{f}_0{k + 1}_{l}" if k < 3 else f"{f}_04_leaf_{l}"] - s[f"{f}_0{k}_{l}"]
                out[f"J_Bip_{S}_{F}{k}"] = between(td, sd) if F == "Thumb" else align(td, sd)
    return out


def retarget(src, rest, parents, pos, fps=30, start=0.0, end=None, inplace=False):
    """Liefert Zeiten, lokale Rotationen je Knochen und die Hüftposition."""
    a = src.j["animations"][0]
    dur = max(src.j["accessors"][s["input"]]["max"][0] for s in a["samplers"])
    end = min(end or dur, dur)
    t = np.linspace(start, end, max(2, round((end - start) * fps) + 1))
    g, al, world = source_globals(src, t), alignment(rest, pos), {}
    for tb, sb in BONES.items():
        d = mul(g[sb][0], inv(rest[sb][0]))
        world[tb] = mul(mul(mul(Q180, d), inv(Q180)), al.get(tb, [0, 0, 0, 1]))
    local = {}
    for tb in BONES:
        p = parents.get(tb)
        while p and p not in world:
            p = parents.get(p)
        q = unit(mul(inv(world[p]), world[tb]) if p else world[tb])
        sign = np.cumprod(np.r_[1, np.where((q[1:] * q[:-1]).sum(-1) < 0, -1, 1)])
        local[tb] = q * sign[:, None]
    scale = pos["J_Bip_C_Hips"][1] / rest["pelvis"][1][0][1]
    hips = rot(Q180, g["pelvis"][1] - rest["pelvis"][1][0]) * scale + pos["J_Bip_C_Hips"]
    if inplace:  # gleichmäßige Fortbewegung herausrechnen, das Wippen bleibt
        for ax in (0, 2):
            hips[:, ax] -= (hips[-1, ax] - hips[0, ax]) * np.linspace(0, 1, len(t))
    return t - start, local, hips
