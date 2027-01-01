"""Leitor do esqueleto CMU em GLB (codepawl/cmu-mocap-glb), com a mesma saída de bvh.load.

O quadro 0 é a pose em T; as rotações do arquivo já são relativas a ela. 60 quadros por segundo."""
import json, struct
import numpy as np

NOMES = {"root": "Hips", "thorax": "Spine1", "lowerneck": "Neck", "upperneck": "Neck1", "head": "Head"}
for _l, _n in (("l", "Left"), ("r", "Right")):
    for _a, _b in dict(femur="UpLeg", tibia="Leg", foot="Foot", toes="ToeBase", humerus="Arm", radius="ForeArm", wrist="Hand", fingers="HandIndex1").items():
        NOMES[_l + _a] = _n + _b


def load(path, step=1):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n]); bruto = b[28 + n:]

    def ler(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        w = dict(SCALAR=1, VEC3=3, VEC4=4)[a["type"]]
        return np.frombuffer(bruto, "<f4", a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w).astype(float)

    an = j["animations"][0]; rot, tra, q = {}, {}, 0
    for c in an["channels"]:
        x = ler(an["samplers"][c["sampler"]]["output"])
        q = len(x); (rot if c["target"]["path"] == "rotation" else tra)[c["target"]["node"]] = x
    ns = j["nodes"]; pai = [-1] * len(ns)
    for i, x in enumerate(ns):
        for k in x.get("children", []):
            pai[k] = i
    R = np.zeros((q + 1, len(ns), 3, 3)); P = np.zeros((q + 1, len(ns), 3))
    for i, x in enumerate(ns):
        T = np.tile(np.array(x.get("translation", [0, 0, 0]), float), (q + 1, 1))
        L = np.tile(np.eye(3), (q + 1, 1, 1))
        if i in tra:
            T[1:] = tra[i]
        if i in rot:
            a, e, c, w = rot[i].T
            L[1:] = np.stack([1 - 2 * (e * e + c * c), 2 * (a * e - c * w), 2 * (a * c + e * w),
                              2 * (a * e + c * w), 1 - 2 * (a * a + c * c), 2 * (e * c - a * w),
                              2 * (a * c - e * w), 2 * (e * c + a * w), 1 - 2 * (a * a + e * e)], 1).reshape(-1, 3, 3)
        p = pai[i]
        assert p < i
        if p < 0:
            R[:, i] = L; P[:, i] = T
        else:
            R[:, i] = R[:, p] @ L
            P[:, i] = P[:, p] + np.einsum("nij,nj->ni", R[:, p], T)
    s = np.r_[0, 1:q + 1:step]
    return dict(names=[NOMES.get(x["name"], x["name"]) for x in ns], P=P[s], R=R[s], dt=step / 60, n=len(s))
