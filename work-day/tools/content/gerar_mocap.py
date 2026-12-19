#!/usr/bin/env python3
"""Converte animações de captura (Universal Animation Library do Quaternius, CC0) para o esqueleto
de 60 ossos do Work Day.

Uso: python3 tools/content/gerar_mocap.py <AnimationLibrary_Godot_Standard.gltf>
Saída: assets/animacoes/ual.bin e assets/animacoes/ual.json

Para cada clipe escolhido e cada quadro (30 por segundo) grava, por osso nosso, o giro do osso de
origem no mundo em relação ao descanso dele (W = Q_quadro * Q_descanso^-1) e, uma vez, a direção de
descanso do osso de origem no mundo. No jogo, MocapClips acha o giro que leva essa direção para a
direção do osso do nosso personagem (C) e usa Q = W * C^-1 como giro do nosso osso no mundo.
Assim serve para qualquer altura e proporção, do corpo MakeHuman e do corpo feito por código.
"""
import json
import math
import os
import struct
import sys

import numpy as np

FPS = 30
# clipe de origem -> (nome no jogo, laço)
CLIPS = {
    "Idle_Loop": ("parado", True),
    "Idle_Talking_Loop": ("falando", True),
    "Walk_Loop": ("andar", True),
    "Walk_Formal_Loop": ("andar_formal", True),
    "Jog_Fwd_Loop": ("trote", True),
    "Sitting_Idle_Loop": ("sentado", True),
    "Sitting_Talking_Loop": ("sentado_falando", True),
    "Sitting_Enter": ("sentar", False),
    "Sitting_Exit": ("levantar", False),
    "Interact": ("mexer", False),
    "PickUp_Table": ("pegar_mesa", False),
    "Push_Loop": ("empurrar", True),
    "Fixing_Kneeling": ("consertar_ajoelhado", True),
}

# nosso osso (índice em bones.gd) -> nó de origem
FINGERS = ["thumb", "f_index", "f_middle", "f_ring", "f_pinky"]
MAP = {0: "DEF-hips", 1: "DEF-spine.001", 2: "DEF-spine.003", 3: "DEF-neck", 4: "DEF-head",
       5: "DEF-shoulder.L", 6: "DEF-upper_arm.L", 7: "DEF-forearm.L", 8: "DEF-hand.L",
       9: "DEF-shoulder.R", 10: "DEF-upper_arm.R", 11: "DEF-forearm.R", 12: "DEF-hand.R",
       13: "DEF-thigh.L", 14: "DEF-shin.L", 15: "DEF-foot.L",
       16: "DEF-thigh.R", 17: "DEF-shin.R", 18: "DEF-foot.R",
       28: "DEF-toe.L", 29: "DEF-toe.R"}
for side, base in (("L", 30), ("R", 45)):
    for f, name in enumerate(FINGERS):
        for seg in range(3):
            MAP[base + f * 3 + seg] = "DEF-%s.%02d.%s" % (name, seg + 1, side)


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by,
                     aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw,
                     aw * bw - ax * bx - ay * by - az * bz])


def qinv(q):
    return np.array([-q[0], -q[1], -q[2], q[3]])


def qrot(q, v):
    p = np.array([v[0], v[1], v[2], 0.0])
    r = qmul(qmul(q, p), qinv(q))
    return r[:3]


def qslerp(a, b, t):
    d = float(np.dot(a, b))
    if d < 0:
        b = -b
        d = -d
    if d > 0.9995:
        r = a + (b - a) * t
        return r / np.linalg.norm(r)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


def main(path):
    g = json.load(open(path))
    base = os.path.dirname(path)
    blob = open(os.path.join(base, g["buffers"][0]["uri"]), "rb").read()

    def acc(i):
        a = g["accessors"][i]
        bv = g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        data = struct.unpack_from("<%df" % (a["count"] * n), blob, off)
        return np.array(data).reshape(a["count"], n) if n > 1 else np.array(data)

    nodes = g["nodes"]
    name_of = [n.get("name", "") for n in nodes]
    idx = {nm: i for i, nm in enumerate(name_of)}
    parent = [-1] * len(nodes)
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    order = []

    def visit(i):
        order.append(i)
        for c in nodes[i].get("children", []):
            visit(c)
    for r in g["scenes"][0]["nodes"]:
        visit(r)

    def rest_trs(i):
        n = nodes[i]
        return (np.array(n.get("translation", [0, 0, 0]), float), np.array(n.get("rotation", [0, 0, 0, 1]), float))

    def globals_(local):
        gq = {}
        gp = {}
        for i in order:
            t, q = local[i]
            p = parent[i]
            if p < 0:
                gq[i] = q / np.linalg.norm(q)
                gp[i] = t
            else:
                gq[i] = qmul(gq[p], q)
                gq[i] /= np.linalg.norm(gq[i])
                gp[i] = gp[p] + qrot(gq[p], t)
        return gq, gp

    rest_local = {i: rest_trs(i) for i in range(len(nodes))}
    rq, rp = globals_(rest_local)
    ours = sorted(MAP)
    src = [idx[MAP[b]] for b in ours]
    # direção de descanso de cada osso de origem (os ossos do Blender apontam para +Y local)
    rest_dir = [qrot(rq[s], [0, 1, 0]) for s in src]
    hips = idx["DEF-hips"]
    ground = min(rp[idx["DEF-toe.L"]][1], rp[idx["DEF-foot.L"]][1])
    hip_h = float(rp[hips][1] - ground)
    toe_z = rp[idx["DEF-toe.L"]][2] - rp[idx["DEF-foot.L"]][2]
    print("altura do quadril", hip_h, "frente", "+z" if toe_z > 0 else "-z")

    out = {"fonte": "Universal Animation Library (Quaternius), CC0 1.0", "fps": FPS,
           "ossos": ours, "quadril_origem": hip_h, "direcoes": [[round(float(x), 5) for x in d] for d in rest_dir],
           "clipes": {}}
    data = bytearray()
    for anim in g["animations"]:
        if anim["name"] not in CLIPS:
            continue
        name, loop = CLIPS[anim["name"]]
        chans = []
        length = 0.0
        for ch in anim["channels"]:
            s = anim["samplers"][ch["sampler"]]
            times = acc(s["input"])
            vals = acc(s["output"])
            length = max(length, float(times[-1]))
            chans.append((ch["target"]["node"], ch["target"]["path"], times, vals, s.get("interpolation", "LINEAR")))
        n_frames = max(1, int(round(length * FPS))) + (0 if loop else 1)
        frames_off = len(data)
        foot_z = []
        hips_y = []
        for f in range(n_frames):
            tt = min(f / FPS, length)
            local = dict(rest_local)
            for node, path, times, vals, interp in chans:
                if path == "scale":
                    continue
                k = int(np.searchsorted(times, tt, side="right")) - 1
                k = max(0, min(k, len(times) - 1))
                if interp == "STEP" or k == len(times) - 1:
                    v = vals[k]
                else:
                    u = (tt - times[k]) / max(times[k + 1] - times[k], 1e-9)
                    v = qslerp(vals[k], vals[k + 1], u) if path == "rotation" else vals[k] + (vals[k + 1] - vals[k]) * u
                t0, q0 = local[node]
                local[node] = (np.array(v, float), q0) if path == "translation" else (t0, np.array(v, float))
            gq, gp = globals_(local)
            for s in src:
                w = qmul(gq[s], qinv(rq[s]))
                w = w / np.linalg.norm(w)
                if w[3] < 0:
                    w = -w
                data += struct.pack("<4h", *[int(round(c * 32767)) for c in w])
            d = gp[hips] - rp[hips]
            data += struct.pack("<3f", float(d[0]), float(d[1]), float(d[2]))
            foot_z.append(float(gp[idx["DEF-foot.L"]][2]))
            hips_y.append(float(d[1]))
        clip = {"quadros": n_frames, "duracao": length, "laco": loop, "inicio": frames_off}
        if "Walk" in anim["name"] or "Jog" in anim["name"]:
            # distância de um ciclo (dois passos): o pé de apoio varre o chão duas vezes
            clip["ciclo"] = round(2.0 * (max(foot_z) - min(foot_z)), 4)
        out["clipes"][name] = clip
        print(name, n_frames, "quadros", round(length, 3), "s", clip.get("ciclo", ""))
    dst = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "animacoes")
    os.makedirs(dst, exist_ok=True)
    open(os.path.join(dst, "ual.bin"), "wb").write(bytes(data))
    out["bytes_por_quadro"] = len(src) * 8 + 12
    json.dump(out, open(os.path.join(dst, "ual.json"), "w"), ensure_ascii=False, indent=1)
    print("ual.bin", len(data), "bytes")


if __name__ == "__main__":
    main(sys.argv[1])
