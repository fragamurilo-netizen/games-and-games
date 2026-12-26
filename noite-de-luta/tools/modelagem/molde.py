#!/usr/bin/env python3
"""Molde do rosto de cada atleta (3.82): quanto cada ponto do rosto desenhado precisa andar para ficar
onde a foto mostra. Só deslocamentos entram no jogo (data/world/moldes_rosto.bin). As fotos, os 478
pontos e as máscaras ficam fora do repositório.

  medir:   molde.py medir --retratos PASTA --parte 0/4     (retratos de molde_retratos.gd)
  gravar:  molde.py gravar --fotos PASTA_P478 --retratos PASTA [--sobre moldes_rosto.bin] [--ver a,b]

`gravar` põe foto e retrato de frente pela matriz de pose, alinha os dois só com giro, escala e
deslocamento, e resolve uma placa fina (TPS) com o que sobrou. O alto da cabeça e a linha do cabelo
vêm das máscaras de cabelo. Com --sobre, soma a correção ao molde usado nos retratos (segunda passada).
"""
import argparse
import glob
import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/world/moldes_rosto.bin")
# Nós da grade no espaço do rosto (u em meias larguras, v de 0 = olhos/centro a 1 = queixo). Iguais em face_mould.gd.
KU = np.array([-1.7, -1.3, -1.05, -0.9, -0.75, -0.6, -0.45, -0.3, -0.15, 0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.3, 1.7])
KV = np.array([-1.8, -1.45, -1.15, -0.95, -0.75, -0.55, -0.4, -0.28, -0.18, -0.08, 0.02, 0.12, 0.24, 0.36, 0.46, 0.56, 0.66, 0.78, 0.9, 1.02, 1.2, 1.7])
STEP = 0.005
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150,
        136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]
LIPS = [61, 40, 37, 0, 267, 270, 291, 321, 314, 17, 84, 91, 13, 14]
FACE = [70, 63, 105, 66, 107, 336, 296, 334, 293, 300, 53, 52, 55, 283, 282, 285,
        33, 160, 158, 133, 153, 144, 159, 145, 362, 385, 387, 263, 373, 380, 386, 374, 468, 473,
        168, 6, 4, 2, 64, 294, 98, 327, 50, 280, 205, 425]
CTRL = OVAL + LIPS + FACE
WEIGHT = np.array([1.0] * len(OVAL) + [1.0] * len(LIPS) + [1.0] * len(FACE))
WEIGHT[[CTRL.index(i) for i in (10, 338, 297, 109, 67)]] = 0.25
WEIGHT[[CTRL.index(i) for i in (50, 280, 205, 425)]] = 0.4
SEG_W, SEG_H, SEG_SPAN, SEG_EYE = 160, 200, 4.2, 0.45



def aligned_seg(models, img, crop, z, off, p):
    seg = np.asarray(models["seg"].segment(img).category_mask.numpy_view())
    seg = seg.reshape(seg.shape[:2]).astype(np.uint8)
    h, w = crop.shape[:2]
    a, b = p[468, :2], p[473, :2]
    d = np.linalg.norm(b - a)
    ax = (b - a) / d
    dn = np.array([-ax[1], ax[0]])
    st = SEG_SPAN * d / SEG_W
    gx, gy = np.meshgrid((np.arange(SEG_W) + .5 - SEG_W * .5) * st, (np.arange(SEG_H) + .5 - SEG_H * SEG_EYE) * st)
    q = ((((a + b) / 2 + gx[..., None] * ax + gy[..., None] * dn) - off) * z).round().astype(int)
    ok = (q[..., 0] >= 0) & (q[..., 1] >= 0) & (q[..., 0] < w) & (q[..., 1] < h)
    out = np.full((SEG_H, SEG_W), 9, np.uint8)
    out[ok] = seg[q[..., 1][ok], q[..., 0][ok]]
    return out


def measure(args):
    models = medir.load_models(args.modelos)
    mp = models["mp"]
    k, n = map(int, args.parte.split("/"))
    out = {}
    files = sorted(glob.glob(os.path.join(args.retratos, "*_[lc].png")))
    slugs = sorted({os.path.basename(f)[:-6] for f in files})[k::n]
    for slug in slugs:
        for kind in "lc":
            file = os.path.join(args.retratos, "%s_%s.png" % (slug, kind))
            if not os.path.exists(file):
                continue
            rgb = medir.read_rgb(file)
            h, w = rgb.shape[:2]
            img = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb))
            r = models["face"].detect(img)
            if not r.face_landmarks:
                print("sem rosto", slug, kind)
                continue
            p = np.array([[q.x * w, q.y * h, q.z * w] for q in r.face_landmarks[0]])
            item = {"p": p.astype(np.float32), "m": np.asarray(r.facial_transformation_matrixes[0]).astype(np.float32)}
            if kind == "c":
                item["seg"] = aligned_seg(models, img, rgb, 1.0, np.zeros(2), p)
            out["%s_%s" % (slug, kind)] = item
    np.save(os.path.join(args.retratos, "medidas_%d.npy" % k), out, allow_pickle=True)
    print("ok", k, len(out))


def frontal(p, m):
    """Os 478 pontos girados para a frente, em unidades da distância entre as pupilas."""
    r = np.asarray(m, float)[:3, :3]
    r = r / np.linalg.norm(r, axis=0)
    q = np.asarray(p, float) * [1, -1, -1]
    q = q - q.mean(0)
    q = q @ r  # R^T aplicado a cada linha
    q = q * [1, -1, -1]
    e = (q[468, :2] + q[473, :2]) / 2
    d = np.linalg.norm(q[473, :2] - q[468, :2])
    ax = (q[473, :2] - q[468, :2]) / d
    rot = np.array([[ax[0], ax[1]], [-ax[1], ax[0]]])
    out = q.copy()
    out[:, :2] = (q[:, :2] - e) @ rot.T
    out[:, 2] = q[:, 2] - q[468, 2]
    return out / d


def similarity(src, dst, w):
    w = w / w.sum()
    cs, cd = (src * w[:, None]).sum(0), (dst * w[:, None]).sum(0)
    a, b = src - cs, dst - cd
    den = (w * (a ** 2).sum(1)).sum()
    c = (w * (a * b).sum(1)).sum() / den
    s = (w * (a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])).sum() / den
    rot = np.array([[c, -s], [s, c]])
    return lambda q: (q - cs) @ rot.T + cd


RAYS = np.radians([-164, -150, -135, -120, -105, -90, -75, -60, -45, -30, -16])


def outline(seg):
    """Raio do alto da cabeça (pele ou cabelo) em cada direção, em distâncias de pupila. NaN = cortado."""
    st = SEG_SPAN / SEG_W
    out = []
    for a in RAYS:
        r = np.arange(0.25, 2.4, st)
        x = (SEG_W * .5 + np.cos(a) * r / st).astype(int)
        y = (SEG_H * SEG_EYE + np.sin(a) * r / st).astype(int)
        ok = (x >= 0) & (y >= 0) & (x < SEG_W) & (y < SEG_H)
        v = np.full(len(r), 9)
        v[ok] = seg[y[ok], x[ok]]
        # Fim da cabeça: três passos seguidos de fundo (uma falha solta da máscara não corta o crânio).
        back = v == 0
        gap = np.where(back[:-2] & back[1:-1] & back[2:] & (r[:-2] > 0.8))[0]
        cut = np.where(v == 9)[0]
        out.append(np.nan if not len(gap) or (len(cut) and cut[0] < gap[0]) else r[gap[0]])
    return np.array(out)


LINES = [-0.5, -0.25, 0.0, 0.25, 0.5]


def hairline(seg):
    """Altura da linha do cabelo em cinco colunas (y para baixo, 0 = pupilas). NaN = sem cabelo."""
    st = SEG_SPAN / SEG_W
    out = []
    for u in LINES:
        x = int(SEG_W * .5 + u / st)
        col = seg[:int(SEG_H * SEG_EYE - 0.45 / st), x][::-1]
        hair = col == 1
        run = hair[:-4] & hair[1:-3] & hair[2:-2] & hair[3:-1]
        i = np.where(run)[0]
        out.append(-(0.45 + i[0] * st) if len(i) and i[0] > 2 else np.nan)
    return np.array(out)


def kernel(d2):
    return np.where(d2 < 1e-12, 0, d2 * np.log(np.maximum(d2, 1e-12)) * .5)


def tps(src, delta, w, at, smooth):
    n = len(src)
    k = kernel(((src[:, None] - src[None]) ** 2).sum(-1)) + np.diag(smooth / np.maximum(w, 1e-3))
    p = np.c_[np.ones(n), src]
    a = np.block([[k, p], [p.T, np.zeros((3, 3))]])
    c = np.linalg.solve(a, np.r_[delta, np.zeros((3, 2))])
    return kernel(((at[:, None] - src[None]) ** 2).sum(-1)) @ c[:n] + np.c_[np.ones(len(at)), at] @ c[n:]


def read_moulds(path):
    b = open(path, "rb").read()
    assert b[:4] == b"CPM1"
    size = struct.unpack("<I", b[4:8])[0]
    names = json.loads(b[8:8 + size])
    cells = len(KU) * len(KV) * 2
    g = np.frombuffer(b[8 + size:], np.int8).reshape(len(names), cells)
    return {s: g[i].reshape(len(KV), len(KU), 2) * STEP for i, s in enumerate(names)}


def write_moulds(path, moulds):
    names = sorted(moulds)
    head = json.dumps(names, separators=(",", ":")).encode()
    with open(path, "wb") as f:
        f.write(b"CPM1" + struct.pack("<I", len(head)) + head)
        for s in names:
            f.write(np.clip(np.round(moulds[s] / STEP), -127, 127).astype(np.int8).tobytes())


def sample(grid, uv):
    """Leitura bilinear do molde (a mesma do jogo)."""
    u = np.clip(uv[:, 0], KU[0], KU[-1])
    v = np.clip(uv[:, 1], KV[0], KV[-1])
    i = np.clip(np.searchsorted(KU, u, "right") - 1, 0, len(KU) - 2)
    j = np.clip(np.searchsorted(KV, v, "right") - 1, 0, len(KV) - 2)
    x = ((u - KU[i]) / (KU[i + 1] - KU[i]))[:, None]
    y = ((v - KV[j]) / (KV[j + 1] - KV[j]))[:, None]
    return (grid[j, i] * (1 - x) + grid[j, i + 1] * x) * (1 - y) + (grid[j + 1, i] * (1 - x) + grid[j + 1, i + 1] * x) * y


def merge_photos(shots):
    """Um rosto só por atleta: a média das fotos, com mais peso para a grande e de frente."""
    acc, tot, segs = 0, 0, []
    for src, d in shots:
        yaw, pitch, _ = medir.euler(d["m"])
        w = (3.0 if src == "espn" else 1.0) * np.exp(-(yaw / 16) ** 2 - (pitch / 16) ** 2) * min(1.0, d["ipd"] / 60)
        acc = acc + w * frontal(d["p"], d["m"])
        tot += w
        segs.append((w * np.exp(-(yaw / 14) ** 2), d["seg"]))
    return acc / tot, tot, max(segs, key=lambda t: t[0])[1]


def bake(args):
    photos = {}
    for f in glob.glob(os.path.join(args.fotos, "f*.npy")):
        for k, v in np.load(f, allow_pickle=True).item().items():
            slug, src = k.split("|")
            photos.setdefault(slug, []).append((src, v))
    game, meta = {}, {}
    for f in glob.glob(os.path.join(args.retratos, "medidas_*.npy")):
        game.update(np.load(f, allow_pickle=True).item())
    for f in glob.glob(os.path.join(args.retratos, "retratos_*.json")):
        meta.update(json.load(open(f)))
    old = read_moulds(args.sobre) if args.sobre else {}
    slugs = [s for s in photos if s + "_l" in game]
    faces = {s: merge_photos(photos[s]) for s in slugs}
    mean = np.mean([faces[s][0] for s in slugs], 0)
    # Pares espelhados, pela própria média.
    flip = np.array([np.argmin(((mean[:, :2] * [-1, 1] - q[:2]) ** 2).sum(1) + 4 * (mean[:, 2] - q[2]) ** 2) for q in mean])
    ci = np.array(CTRL)
    gu, gv = np.meshgrid(KU, KV)
    nodes = np.c_[gu.ravel(), gv.ravel()]
    show = args.ver.split(",") if args.ver else []
    out, before = {}, []
    for s in slugs:
        q, conf, seg = faces[s]
        if conf < args.minimo:
            continue
        sym = (q + q[flip] * [-1, 1, 1]) / 2
        q = q * (1 - args.simetria) + sym * args.simetria
        ref = game[s + "_l"]
        x0, y0, fw, fh = meta[s + "_l"][:4]
        if fw <= 0:
            continue
        g = frontal(ref["p"], ref["m"])
        g = (g + g[flip] * [-1, 1, 1]) / 2
        real = ref["p"][:, :2].astype(float)
        d = np.linalg.norm(real[473] - real[468])
        to = similarity(q[ci, :2], g[ci, :2], WEIGHT)
        gap = to(q[ci, :2]) - g[ci, :2]
        before.append(np.linalg.norm(gap, axis=1).mean())
        asp = fh / fw
        iso = lambda p: (p - [x0, y0]) / fw  # espaço igual nos dois eixos, 1 = meia largura
        src = [iso(real[ci])]
        delta = [gap * d / fw * args.ganho]
        w = [WEIGHT.copy()]
        # Contorno do alto da cabeça e linha do cabelo, lidos nas duas máscaras.
        full = game.get(s + "_c")
        if full is not None:
            c0 = meta[s + "_c"]
            eye = full["p"][[468, 473], :2].astype(float)
            dc = np.linalg.norm(eye[1] - eye[0])
            mid = (eye.mean(0) - c0[:2]) / c0[2]
            k = np.linalg.norm(to(q[[473], :2]) - to(q[[468], :2]))
            shift = (to(np.zeros((1, 2)))[0]) * dc / c0[2]
            a, b = outline(seg), outline(full["seg"])
            gain = a * k - b
            if np.isfinite(gain).sum() >= 5:
                # Sem o tremor da máscara: raios vizinhos concordam, e o crânio raspado é simétrico.
                idx = np.arange(len(gain))
                fine = np.isfinite(gain)
                gain = np.interp(idx, idx[fine], gain[fine])
                part = 0.5 if np.isfinite(hairline(seg)).any() else 0.9
                gain = gain * (1 - part / 2) + gain[::-1] * part / 2
                gain = np.convolve(np.pad(gain, 1, "edge"), [0.25, 0.5, 0.25], "valid")
                for i, ang in enumerate(RAYS):
                    if not fine[i]:
                        continue
                    dirv = np.array([np.cos(ang), np.sin(ang)])
                    src.append((mid + dirv * b[i] * dc / c0[2])[None])
                    delta.append(np.clip(dirv * gain[i] * dc / c0[2] + shift, -0.42, 0.42)[None])
                    w.append([0.5])
            a, b = hairline(seg), hairline(full["seg"])
            for i, u in enumerate(LINES):
                if np.isnan(a[i]) or np.isnan(b[i]):
                    continue
                src.append((mid + np.array([u, b[i]]) * dc / c0[2])[None])
                delta.append(np.clip(np.array([0, (a[i] * k - b[i]) * dc / c0[2] + shift[1]]), -0.25, 0.25)[None])
                w.append([0.35])
        # O pescoço e o que passa longe do rosto ficam parados.
        for p in [(-1.7, 1.7), (-0.8, 1.7), (0, 1.7), (0.8, 1.7), (1.7, 1.7), (-1.7, 0.8), (1.7, 0.8), (-1.75, 0), (1.75, 0),
                  (-1.75, -1.0), (1.75, -1.0), (-1.7, -1.95), (0, -2.1), (1.7, -1.95)]:
            src.append(np.array([[p[0], p[1] * asp]]))
            delta.append(np.zeros((1, 2)))
            w.append([0.3])
        src, delta, w = np.concatenate(src), np.concatenate(delta), np.concatenate(w)
        # Com o molde anterior já no retrato, a correção é lida no lugar para onde o ponto foi.
        base = old.get(s)
        at = nodes if base is None else nodes + sample(base, nodes)
        field = tps(src, delta, w, at * [1, asp], args.alisa) / [1, asp]
        if base is not None:
            field = field + base.reshape(-1, 2)
        out[s] = np.clip(field, -0.6, 0.6).reshape(len(KV), len(KU), 2)
        if s in show:
            print(s, "conf %.2f" % conf, "erro %.3f" % before[-1], "max", np.abs(out[s]).max(axis=(0, 1)).round(3))
    print("atletas %d, erro medio em distancias de pupila: %.4f" % (len(out), np.mean(before)))
    if args.conferir:
        return
    keep = dict(old)
    keep.update(out)
    write_moulds(args.out, keep)
    print(args.out, os.path.getsize(args.out))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("acao", choices=["medir", "gravar"])
    ap.add_argument("--modelos", default="/opt/mpmodels")
    ap.add_argument("--retratos", required=True)
    ap.add_argument("--fotos")
    ap.add_argument("--parte", default="0/1")
    ap.add_argument("--sobre")
    ap.add_argument("--ver")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--conferir", action="store_true", help="só mede o erro dos retratos, sem gravar")
    ap.add_argument("--minimo", type=float, default=0.12)
    ap.add_argument("--simetria", type=float, default=0.6)
    ap.add_argument("--ganho", type=float, default=1.0)
    ap.add_argument("--alisa", type=float, default=0.004)
    a = ap.parse_args()
    measure(a) if a.acao == "medir" else bake(a)
