#!/usr/bin/env python3
"""Gera assets/animacoes/clipes.{bin,json} a partir de captura de movimento livre:

* CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), em BVH por Bruce Hahne
  (https://github.com/una-dinosauria/cmu-mocap). Uso livre, inclusive em jogos vendidos.
* Universal Animation Library do Quaternius (CC0), em glTF
  (https://github.com/J-Ponzo/gltf-universal-animation-library).

Uso: python3 tools/content/gerar_clipes.py <pasta cmu-mocap/data> <AnimationLibrary_Godot_Standard.gltf>

Cada quadro guarda o giro local dos 21 ossos principais já no nosso esqueleto (descanso sem giro)
e a posição do quadril em alturas de quadril (y = 1 em pé), com o clipe virado para +Z.
"""
import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from bvh import Bvh  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "animacoes")
FPS = 60
# ossos do nosso esqueleto (scripts/athlete/bones.gd), na ordem gravada
OURS = list(range(19)) + [28, 29]
PARENT = {0: -1, 1: 0, 2: 1, 3: 2, 4: 3, 5: 2, 6: 5, 7: 6, 8: 7, 9: 2, 10: 9, 11: 10, 12: 11, 13: 0, 14: 13, 15: 14, 16: 0, 17: 16,
          18: 17, 28: 15, 29: 18}
CHILD = {5: 6, 6: 7, 7: 8, 8: 36, 9: 10, 10: 11, 11: 12, 12: 51, 13: 14, 14: 15, 16: 17, 17: 18}
BVH = {0: "Hips", 1: "LowerBack", 2: "Spine1", 3: "Neck1", 4: "Head", 5: "LeftShoulder", 6: "LeftArm", 7: "LeftForeArm",
       8: "LeftHand", 9: "RightShoulder", 10: "RightArm", 11: "RightForeArm", 12: "RightHand", 13: "LeftUpLeg", 14: "LeftLeg",
       15: "LeftFoot", 16: "RightUpLeg", 17: "RightLeg", 18: "RightFoot", 28: "LeftToeBase", 29: "RightToeBase"}
BVH_DIR = {5: ("LeftShoulder", "LeftArm"), 6: ("LeftArm", "LeftForeArm"), 7: ("LeftForeArm", "LeftHand"), 8: ("LeftHand", "LeftHandIndex1"),
           9: ("RightShoulder", "RightArm"), 10: ("RightArm", "RightForeArm"), 11: ("RightForeArm", "RightHand"),
           12: ("RightHand", "RightHandIndex1"), 13: ("LeftUpLeg", "LeftLeg"), 14: ("LeftLeg", "LeftFoot"),
           16: ("RightUpLeg", "RightLeg"), 17: ("RightLeg", "RightFoot")}
GLTF = {0: "DEF-hips", 1: "DEF-spine.001", 2: "DEF-spine.003", 3: "DEF-neck", 4: "DEF-head", 5: "DEF-shoulder.L", 6: "DEF-upper_arm.L",
        7: "DEF-forearm.L", 8: "DEF-hand.L", 9: "DEF-shoulder.R", 10: "DEF-upper_arm.R", 11: "DEF-forearm.R", 12: "DEF-hand.R",
        13: "DEF-thigh.L", 14: "DEF-shin.L", 15: "DEF-foot.L", 16: "DEF-thigh.R", 17: "DEF-shin.R", 18: "DEF-foot.R", 28: "DEF-toe.L",
        29: "DEF-toe.R"}

# nome: (arquivo, início, fim, laço) em quadros de 120 por segundo. laço "auto" acha o melhor ciclo.
CMU = {
    "corrida": ("09_01", 1, 149, "auto"), "corrida_leve": ("16_35", 1, 163, "auto"),
    "barreira": ("127_25", 31, 168, False), "salto_corrida": ("49_04", 134, 251, False),
    "salto_parado": ("16_03", 100, 330, False), "salto_distancia_parado": ("143_05", 90, 290, False),
    "agachar_saltar": ("118_01", 143, 600, False),
    "drible": ("06_02", 193, 640, "auto"), "arremesso_basquete": ("124_05", 235, 540, False), "lance_livre": ("124_04", 387, 640, False),
    "bandeja": ("124_06", 225, 520, False), "arremesso_corrida": ("06_15", 182, 440, False),
    "defesa": ("102_27", 46, 160, False),
    "lancamento_beisebol": ("124_01", 172, 560, False), "rebatida": ("124_07", 240, 560, False),
    "lancamento_softbol": ("124_13", 150, 400, False), "passe_futebol_am": ("143_22", 291, 470, False),
    "arremesso_mao": ("141_11", 412, 620, False), "lancar_disco_mao": ("124_09", 60, 330, False),
    "golfe": ("64_01", 90, 449, False),
    "chute": ("10_05", 204, 378, False), "chute2": ("11_01", 318, 477, False), "chute_parado": ("74_05", 129, 258, False),
    "guarda": ("14_01", 3950, 4200, "auto"),
    "direto_d": ("143_23", 85, 185, False), "jab_e": ("143_23", 10, 110, False), "gancho_e": ("143_23", 170, 272, False),
    "cruzado_d": ("143_23", 262, 362, False), "uper_e": ("143_23", 545, 651, False),
    "chute_alto_d": ("135_07", 640, 890, False), "chute_alto_e": ("135_07", 310, 560, False),
    "chute_frontal_d": ("135_04", 290, 480, False), "chute_frontal_e": ("135_04", 500, 690, False),
    "chute_giro": ("88_06", 16, 184, False), "chute_f": ("144_05", 120, 700, False),
    "mortal_tras": ("88_01", 14, 135, False), "mortal_tras2": ("87_03", 99, 214, False), "rodante_mortal": ("88_05", 1, 130, False),
    "reversao_frente": ("90_14", 391, 690, False), "mortal_lado": ("90_08", 150, 292, False), "estrela": ("49_06", 145, 430, False),
    "reversao": ("90_11", 1, 120, False), "parada_mao": ("88_02", 1650, 2230, False), "salto_giro": ("85_02", 430, 700, False),
    "grand_jete": ("49_04", 134, 234, False), "arabesque": ("49_10", 1, 400, False), "pirueta": ("05_06", 295, 540, False),
    "equilibrio": ("49_18", 1, 560, False), "ginga": ("88_04", 827, 1157, False),
    "balanco_barra": ("43_02", 40, 362, False),
    "skate_remar": ("134_02", 1, 264, False), "skate_base": ("134_03", 60, 300, False), "skate_agachar_saltar": ("134_05", 151, 325, False),
    "skate_curva": ("134_15", 60, 240, False),
    "arco": ("79_86", 227, 590, False), "pistola": ("79_96", 187, 450, False),
    "rolamento": ("127_23", 24, 279, False), "escada": ("13_33", 200, 720, False),
    "comemorar_pulo": ("13_39", 1, 240, False), "polichinelo": ("14_06", 1, 400, False),
}
UAL = {
    "parado": ("Idle_Loop", True), "falando": ("Idle_Talking_Loop", True), "andar": ("Walk_Loop", True), "trote": ("Jog_Fwd_Loop", True),
    "sprint": ("Sprint_Loop", True), "pulo_ini": ("Jump_Start", False), "pulo_ar": ("Jump_Loop", True), "pulo_fim": ("Jump_Land", False),
    "jab": ("Punch_Jab", False), "cruzado": ("Punch_Cross", False), "golpe_corpo": ("Hit_Chest", False), "golpe_rosto": ("Hit_Head", False),
    "queda": ("Death01", False), "rolar": ("Roll", False), "mira": ("Pistol_Aim_Neutral", False), "tiro": ("Pistol_Shoot", False),
    "espada_parado": ("Sword_Idle", True), "espada_ataque": ("Sword_Attack", False), "nado_livre_base": ("Swim_Fwd_Loop", True),
    "nado_parado": ("Swim_Idle_Loop", True), "agachado": ("Crouch_Idle_Loop", True), "sentado": ("Sitting_Idle_Loop", True),
    "danca": ("Dance_Loop", True), "empurrar": ("Push_Loop", True), "pegar": ("PickUp_Table", False),
}

rest = json.load(open(os.path.join(HERE, "repouso.json")))
OP = np.array(rest["ossos"])


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def arc(a, b):
    """Matriz do menor giro que leva a em b."""
    a, b = unit(a), unit(b)
    v = np.cross(a, b)
    c = float(a @ b)
    if c < -0.9999:
        ax = unit(np.cross(a, [1, 0, 0]) if abs(a[0]) < 0.9 else np.cross(a, [0, 1, 0]))
        return 2 * np.outer(ax, ax) - np.eye(3)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def our_dir(b):
    return OP[CHILD[b]] - OP[b]


def mat_to_quat(M):
    """(…, 3, 3) -> (…, 4) xyzw."""
    M = np.asarray(M)
    sh = M.shape[:-2]
    M = M.reshape(-1, 3, 3)
    q = np.zeros((len(M), 4))
    for i, m in enumerate(M):
        t = np.trace(m)
        if t > 0:
            s = np.sqrt(t + 1) * 2
            q[i] = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
        else:
            k = int(np.argmax(np.diag(m)))
            a, b, c = k, (k + 1) % 3, (k + 2) % 3
            s = np.sqrt(max(1 + m[a, a] - m[b, b] - m[c, c], 1e-12)) * 2
            v = [0, 0, 0, 0]
            v[a] = s / 4
            v[b] = (m[b, a] + m[a, b]) / s
            v[c] = (m[c, a] + m[a, c]) / s
            v[3] = (m[c, b] - m[b, c]) / s
            q[i] = v
        q[i] /= np.linalg.norm(q[i])
    return q.reshape(*sh, 4)


def quat_to_mat(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
                     np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


def finish(G, pos, loop, name, clips, blob, meta_extra=None):
    """G: (n, 21, 3, 3) giros globais no nosso esqueleto; pos: (n, 3) quadril em alturas de quadril."""
    n = len(G)
    # virar para +Z: média da frente do quadril nos primeiros quadros
    f = G[:max(3, n // 12), 0] @ np.array([0, 0, 1.0])
    f = f.mean(0)
    a = np.arctan2(f[0], f[2])
    c, s = np.cos(-a), np.sin(-a)
    Y = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    G = Y @ G
    pos = pos @ Y.T
    pos = pos - np.array([pos[0, 0], 0, pos[0, 2]])
    info = {}
    if loop:
        # n quadros + 1 de fechamento: corrige a deriva para o ciclo fechar
        d = pos[-1] - pos[0]
        info["avanco"] = round(float(d[2]), 4)
        t = np.linspace(0, 1, n)[:, None]
        pos = pos - d * t
        q = mat_to_quat(G)
        q0, q1 = q[0], q[-1]
        dot = np.sum(q0 * q1, -1, keepdims=True)
        q1 = np.where(dot < 0, -q1, q1)
        # espalha a diferença no último terço
        w = np.clip((np.linspace(0, 1, n) - 0.6) / 0.4, 0, 1)
        w = w * w * (3 - 2 * w)
        for k in range(n):
            for b in range(q.shape[1]):
                qa = q[k, b]
                tgt = q0[b] if (qa @ q0[b]) > 0 else -q0[b]
                r = qa * (1 - w[k] * 1.0) + tgt * w[k] if k == n - 1 else qa + (tgt - (q1[b] if (qa @ q1[b]) > 0 else -q1[b])) * w[k]
                q[k, b] = r / np.linalg.norm(r)
        G = quat_to_mat(q)
        G, pos = G[:-1], pos[:-1]
        n -= 1
    # giros locais
    L = np.zeros_like(G)
    for k, b in enumerate(OURS):
        p = PARENT[b]
        L[:, k] = G[:, k] if p < 0 else np.swapaxes(G[:, OURS.index(p)], -1, -2) @ G[:, k]
    q = mat_to_quat(L)
    for k in range(1, n):
        flip = np.sum(q[k] * q[k - 1], -1) < 0
        q[k][flip] *= -1
    clips[name] = {"inicio": len(blob) // (21 * 8 + 12), "quadros": n, "duracao": round(n / FPS, 4), "laco": bool(loop), **info, **(meta_extra or {})}
    for k in range(n):
        blob.extend(np.round(q[k] * 32767).astype("<i2").tobytes())
        blob.extend(pos[k].astype("<f4").tobytes())


def best_loop(R, P, lo=0.4, hi=1.7, dt=1 / 120.0):
    """Ciclo com menor diferença de pose (em quadros)."""
    n = len(R)
    X = (P - P[:, :1]).reshape(n, -1)
    V = np.vstack([np.diff(X, axis=0), np.zeros((1, X.shape[1]))])
    best = None
    for L in range(int(lo / dt), min(int(hi / dt), n - 4)):
        d = np.sum((X[:n - L] - X[L:]) ** 2, 1) + 30 * np.sum((V[:n - L] - V[L:]) ** 2, 1)
        d = d[:-2] if len(d) > 4 else d
        k = int(np.argmin(d))
        sc = d[k]
        if best is None or sc < best[0]:
            best = (sc, k, L)
    return best[1], best[1] + best[2]


def cmu(folder, clips, blob):
    cache = {}
    for name, (fid, a, b, loop) in CMU.items():
        path = os.path.join(folder, "%03d" % int(fid.split("_")[0]), fid + ".bvh")
        if fid not in cache:
            cache[fid] = Bvh(path)
        B = cache[fid]
        n = len(B.data)
        b = min(b, n - 1)
        Rr, Pr = B.globals([0])
        ground = Pr[0, :, 1].min()
        hip = Pr[0, 0, 1] - ground
        if loop == "auto":
            fr = np.arange(a, b)
            R, P = B.globals(fr)
            keep = [i for i, nm in enumerate(B.names) if "Finger" not in nm and "Thumb" not in nm]
            i0, i1 = best_loop(R, P[:, keep], 0.4, 1.1 if name in ("corrida", "corrida_leve") else 2.2)
            a, b = a + i0, a + i1
        fr = np.arange(a, b + 1, 120 // FPS)
        if loop and fr[-1] != b:
            fr = np.append(fr, b)
        R, P = B.globals(fr)
        G = np.zeros((len(fr), 21, 3, 3))
        for k, o in enumerate(OURS):
            W = R[:, B.idx[BVH[o]]]
            if o in BVH_DIR:
                u, v = BVH_DIR[o]
                src = B.off[B.idx[v]]
                G[:, k] = W @ arc(our_dir(o), src)
            else:
                G[:, k] = W
        pos = (P[:, 0] - [0, ground, 0]) / hip
        # instantes de maior velocidade (mãos e pés), úteis para o momento do golpe
        ev = {}
        for nm, key in (("LeftHand", "mao_e"), ("RightHand", "mao_d"), ("LeftFoot", "pe_e"), ("RightFoot", "pe_d")):
            x = P[:, B.idx[nm]]
            if len(x) > 4:
                sp = np.linalg.norm(x[2:] - x[:-2], axis=1)
                ev[key] = round((int(np.argmax(sp)) + 1) / FPS, 3)
        finish(G, pos, bool(loop), name, clips, blob, {"pico": ev, "fonte": "CMU " + fid})
        print(name, clips[name]["quadros"], clips[name]["duracao"], clips[name].get("avanco", ""), ev)


def ual(path, clips, blob):
    g = json.load(open(path))
    raw = open(os.path.join(os.path.dirname(path), g["buffers"][0]["uri"]), "rb").read()

    def acc(i):
        a = g["accessors"][i]
        bv = g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        d = np.frombuffer(raw, "<f4", a["count"] * n, off).astype(float)
        return d.reshape(-1, n) if n > 1 else d

    nodes = g["nodes"]
    idx = {nd.get("name", ""): i for i, nd in enumerate(nodes)}
    par = [-1] * len(nodes)
    for i, nd in enumerate(nodes):
        for c in nd.get("children", []):
            par[c] = i
    order = []

    def visit(i):
        order.append(i)
        for c in nodes[i].get("children", []):
            visit(c)
    for r in g["scenes"][0]["nodes"]:
        visit(r)

    def world(T, Q):
        n = len(next(iter(Q.values())))
        gr, gp = {}, {}
        for i in order:
            m = quat_to_mat(Q[i] / np.linalg.norm(Q[i], axis=-1, keepdims=True))
            if par[i] < 0:
                gr[i], gp[i] = m, T[i]
            else:
                gr[i] = gr[par[i]] @ m
                gp[i] = gp[par[i]] + np.einsum("nij,nj->ni", gr[par[i]], T[i])
        assert n
        return gr, gp

    T0 = {i: np.array([nd.get("translation", [0, 0, 0])], float) for i, nd in enumerate(nodes)}
    Q0 = {i: np.array([nd.get("rotation", [0, 0, 0, 1])], float) for i, nd in enumerate(nodes)}
    rr, rp = world(T0, Q0)
    ground = min(rp[idx["DEF-toe.L"]][0, 1], rp[idx["DEF-foot.L"]][0, 1])
    hip = rp[idx["DEF-hips"]][0, 1]
    foot_h = ground
    anims = {a["name"]: a for a in g["animations"]}
    for name, (src, loop) in UAL.items():
        an = anims[src]
        ch = []
        length = 0
        for c in an["channels"]:
            s = an["samplers"][c["sampler"]]
            t, v = acc(s["input"]), acc(s["output"])
            length = max(length, t[-1])
            ch.append((c["target"]["node"], c["target"]["path"], t, v))
        n = max(2, int(round(length * FPS)) + 1)
        ts = np.linspace(0, length, n)
        T = {i: np.repeat(T0[i], n, 0) for i in T0}
        Q = {i: np.repeat(Q0[i], n, 0) for i in Q0}
        for node, pth, t, v in ch:
            if pth == "scale":
                continue
            k = np.clip(np.searchsorted(t, ts, side="right") - 1, 0, len(t) - 2) if len(t) > 1 else np.zeros(n, int)
            if len(t) == 1:
                val = np.repeat(v[:1], n, 0)
            else:
                u = np.clip((ts - t[k]) / np.maximum(t[k + 1] - t[k], 1e-9), 0, 1)[:, None]
                va, vb = v[k], v[k + 1]
                if pth == "rotation":
                    vb = np.where(np.sum(va * vb, -1, keepdims=True) < 0, -vb, vb)
                val = va + (vb - va) * u
            (T if pth == "translation" else Q)[node] = val
        gr, gp = world(T, Q)
        G = np.zeros((n, 21, 3, 3))
        for k, o in enumerate(OURS):
            s = idx[GLTF[o]]
            W = gr[s] @ np.swapaxes(rr[s], -1, -2)
            if o in CHILD:
                src_d = rr[s][0] @ np.array([0, 1.0, 0])
                G[:, k] = W @ arc(our_dir(o), src_d)
            else:
                G[:, k] = W
        pos = (gp[idx["DEF-hips"]] - [0, foot_h, 0]) / (hip - foot_h)
        extra = {"fonte": "UAL " + src}
        if loop:
            fz = gp[idx["DEF-foot.L"]][:, 2] / (hip - foot_h)
            extra["passada"] = round(2 * float(fz.max() - fz.min()), 4)
        finish(G, pos, loop, name, clips, blob, extra)
        print(name, clips[name]["quadros"], clips[name]["duracao"], extra.get("passada", ""))


if __name__ == "__main__":
    clips, blob = {}, bytearray()
    cmu(sys.argv[1], clips, blob)
    ual(sys.argv[2], clips, blob)
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, "clipes.bin"), "wb").write(bytes(blob))
    json.dump({"fps": FPS, "ossos": OURS, "clipes": clips}, open(os.path.join(OUT, "clipes.json"), "w"), indent=1)
    print(len(clips), "clipes,", len(blob) // 1024, "KB")
