"""Kleiner glTF-Binary-Leser und -Schreiber (nur numpy)."""
import json
import struct

import numpy as np

DT = {5120: "i1", 5121: "u1", 5122: "i2", 5123: "u2", 5125: "u4", 5126: "f4"}
CT = {"uint8": 5121, "uint16": 5123, "uint32": 5125, "float32": 5126}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
TY = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}


def meshopt(data, count, stride):
    """EXT_meshopt_compression, Modus ATTRIBUTES (Version 0 des Vertex-Formats)."""
    if data[0] != 0xA0:
        raise ValueError("unbekannte meshopt-Version")
    d, at = np.frombuffer(data, "u1"), 1
    last = d[len(d) - stride:].astype(int)
    out, size = np.zeros((count, stride), "u1"), min(256, (8192 // stride) & ~15)
    for start in range(0, count, size):
        n = min(size, count - start)
        groups = (n + 15) // 16
        for k in range(stride):
            head, at = d[at:at + (groups + 3) // 4], at + (groups + 3) // 4
            delta = np.zeros(groups * 16, int)
            for g in range(groups):
                bits = (0, 2, 4, 8)[head[g // 4] >> (g % 4 * 2) & 3]
                if bits == 8:
                    delta[g * 16:g * 16 + 16], at = d[at:at + 16], at + 16
                elif bits:
                    packed, at = d[at:at + 2 * bits].astype(int), at + 2 * bits
                    shifts = np.arange(8 - bits, -1, -bits)
                    v = (packed[:, None] >> shifts & (1 << bits) - 1).ravel()
                    big = v == (1 << bits) - 1
                    v[big], at = d[at:at + big.sum()], at + int(big.sum())
                    delta[g * 16:g * 16 + 16] = v
            delta = np.where(delta & 1, -(delta >> 1) - 1, delta >> 1)
            col = last[k] + np.cumsum(delta[:n])
            out[start:start + n, k], last[k] = col & 255, col[-1] & 255
    return out


def unfilter(raw, kind):
    if kind == "EXPONENTIAL":
        v = raw.reshape(-1).view("<i4")
        return np.ldexp((v << 8 >> 8).astype("f8"), v >> 24).astype("<f4").tobytes()
    if kind == "QUATERNION" and raw.shape[1] == 8:
        q = raw.reshape(-1).view("<i2").reshape(-1, 4).astype(int)
        v = q[:, :3] / (np.sqrt(2) * (q[:, 3:] | 3))
        w = np.sqrt(np.maximum(0, 1 - (v ** 2).sum(1)))
        out, big, r = np.zeros(q.shape), q[:, 3] & 3, np.arange(len(q))
        for k, c in ((1, v[:, 0]), (2, v[:, 1]), (3, v[:, 2]), (0, w)):
            out[r, (big + k) % 4] = c
        return np.round(out * 32767).astype("<i2").tobytes()
    if kind != "NONE":
        raise ValueError(f"meshopt-Filter {kind} fehlt")
    return raw.tobytes()


class Reader:
    def __init__(self, path):
        data = open(path, "rb").read()
        if data[:4] != b"glTF":
            raise ValueError(f"{path} ist keine GLB/VRM-Datei")
        n = struct.unpack("<I", data[12:16])[0]
        self.j = json.loads(data[20:20 + n])
        self.b = data[20 + n + 8:]
        self.cache = {}
        self.parent = {c: i for i, n in enumerate(self.j["nodes"]) for c in n.get("children", [])}
        self.name = {n.get("name"): i for i, n in enumerate(self.j["nodes"])}

    def view(self, i):
        v = self.j["bufferViews"][i]
        c = v.get("extensions", {}).get("EXT_meshopt_compression")
        if c and c["mode"] != "ATTRIBUTES":
            raise ValueError(f"meshopt-Modus {c['mode']} fehlt")
        if c and i not in self.cache:
            o = c.get("byteOffset", 0)
            raw = meshopt(self.b[o:o + c["byteLength"]], c["count"], c["byteStride"])
            self.cache[i] = unfilter(raw, c.get("filter", "NONE"))
        o = v.get("byteOffset", 0)
        return self.cache[i] if c else self.b[o:o + v["byteLength"]]

    def acc(self, i):
        a = self.j["accessors"][i]
        dt, nc = np.dtype(DT[a["componentType"]]), NC[a["type"]]
        if "bufferView" in a:
            v = self.j["bufferViews"][a["bufferView"]]
            stride = v.get("byteStride", dt.itemsize * nc)
            out = np.ndarray((a["count"], nc), dt, self.view(a["bufferView"]), a.get("byteOffset", 0), (stride, dt.itemsize)).copy()
        else:
            out = np.zeros((a["count"], nc), dt)
        if "sparse" in a:
            s = a["sparse"]
            si, sv = s["indices"], s["values"]
            idx = np.frombuffer(self.view(si["bufferView"]), DT[si["componentType"]], s["count"], si.get("byteOffset", 0))
            out[idx] = np.frombuffer(self.view(sv["bufferView"]), dt, s["count"] * nc, sv.get("byteOffset", 0)).reshape(-1, nc)
        if a.get("normalized") and dt.kind != "f":
            out = np.maximum(out / np.iinfo(dt).max, -1.0)
        return out


class Writer:
    def __init__(self):
        self.b = bytearray()
        self.j = {"asset": {"version": "2.0", "generator": "tools/hero/build_hero.py"}, "scene": 0,
                  "bufferViews": [], "accessors": [], "nodes": [], "meshes": [], "skins": [],
                  "materials": [], "textures": [], "images": [], "samplers": [{"wrapS": 10497, "wrapT": 10497}],
                  "animations": []}

    def view(self, raw, target=None):
        self.b += b"\0" * (-len(self.b) % 4)
        v = {"buffer": 0, "byteOffset": len(self.b), "byteLength": len(raw)}
        if target:
            v["target"] = target
        self.b += raw
        self.j["bufferViews"].append(v)
        return len(self.j["bufferViews"]) - 1

    def acc(self, a, target=None, minmax=False):
        a = np.asarray(a)
        a = a.reshape(len(a), -1)
        d = {"bufferView": self.view(a.tobytes(), target), "componentType": CT[a.dtype.name],
             "count": len(a), "type": TY[a.shape[1]]}
        if minmax:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.j["accessors"].append(d)
        return len(self.j["accessors"]) - 1

    def image(self, png, name):
        self.j["images"].append({"name": name, "mimeType": "image/png", "bufferView": self.view(png)})
        self.j["textures"].append({"sampler": 0, "source": len(self.j["images"]) - 1})
        return len(self.j["textures"]) - 1

    def save(self, path):
        self.b += b"\0" * (-len(self.b) % 4)
        self.j["buffers"] = [{"byteLength": len(self.b)}]
        js = json.dumps({k: v for k, v in self.j.items() if v != []}, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(self.b)))
            f.write(struct.pack("<I4s", len(js), b"JSON") + js)
            f.write(struct.pack("<I4s", len(self.b), b"BIN\0") + self.b)
