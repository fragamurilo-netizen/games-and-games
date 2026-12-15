#!/usr/bin/env python3
"""Treina o detector de pontos do rosto que roda dentro do jogo (GDScript, sem rede).

Método: cascata de árvores de regressão (Kazemi e Sullivan, "One Millisecond Face Alignment
with an Ensemble of Regression Trees", CVPR 2014), a mesma família do preditor de pontos do
dlib. Os alvos são os 60 pontos que o MediaPipe acha nas fotos (base_pontos.py). O começo vem
de uma caixa do detector de Viola-Jones (haarcascade_frontalface_alt do OpenCV), que o jogo
também roda (scripts/generation/face_finder.gd).

Também treina o "de frente": uma regressão linear dos pontos na foto para os mesmos pontos
vistos de frente, para as proporções não mudarem com o giro da cabeça.

    /opt/mpvenv/bin/python -I tools/modelagem/treinar_pontos.py --base /opt/treino/base_lfw.npz \
        --saida data/modelagem/pontos.bin [--niveis 10 --arvores 250]

Arquivo de saída (little-endian), lido por scripts/generation/face_points.gd:
  "CPP1", u32 pontos, u32 k, u32 níveis, u32 árvores, u32 profundidade, u32 pool, f32 lado de trabalho
  f32[pontos*2] forma média; f32[2*pontos*k] base; f32[6] caixa do detector → começo
  f32[2*pontos*2*pontos + 2*pontos] de frente (matriz e deslocamento)
  por nível: pool * (u8 âncora, f32 dx, f32 dy); por árvore: nós * (u16 u, u16 v, f32 limiar),
             folhas * k * f16
"""
import argparse
import os
import struct
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402

EYE_A = medir.P[468]
EYE_B = medir.P[473]


def similarity(src, dst):
    """Melhor A (2x2, rotação e escala) e t com dst ≈ src @ A.T + t, em lote (N,60,2)."""
    ms = src.mean(1, keepdims=True)
    md = dst.mean(1, keepdims=True)
    a = src - ms
    b = dst - md
    norm = (a ** 2).sum((1, 2))
    p = ((a * b).sum((1, 2))) / norm
    q = ((a[:, :, 0] * b[:, :, 1] - a[:, :, 1] * b[:, :, 0]).sum(1)) / norm
    A = np.stack([np.stack([p, -q], -1), np.stack([q, p], -1)], 1)
    t = md[:, 0] - np.einsum("nij,nj->ni", A, ms[:, 0])
    return A, t


def normalize(shapes):
    """Tira posição, escala e rotação (pela linha das pupilas)."""
    c = shapes.mean(1, keepdims=True)
    s = np.sqrt(((shapes - c) ** 2).sum(2).mean(1))[:, None, None]
    v = shapes[:, EYE_B] - shapes[:, EYE_A]
    ang = np.arctan2(v[:, 1], v[:, 0])
    cs, sn = np.cos(-ang), np.sin(-ang)
    R = np.stack([np.stack([cs, -sn], -1), np.stack([sn, cs], -1)], 1)
    return np.einsum("nij,npj->npi", R, (shapes - c) / s)


def haar_boxes(gray):
    import cv2
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    out = []
    for g in gray:
        r = det.detectMultiScale(g, scaleFactor=1.1, minNeighbors=3, minSize=(40, 40))
        out.append(r)
    return out


def sample_pixels(gray, idx, shapes, A, pool_anchor, pool_off):
    """Intensidade (vizinho mais próximo) em cada ponto do pool, em lote."""
    pos = shapes[:, pool_anchor] + np.einsum("nij,pj->npi", A, pool_off)
    h, w = gray.shape[1:]
    x = np.clip(np.rint(pos[..., 0]), 0, w - 1).astype(np.int32)
    y = np.clip(np.rint(pos[..., 1]), 0, h - 1).astype(np.int32)
    return gray[idx[:, None], y, x].astype(np.float32)


def build_tree(F, Y, rng, pool_pos, depth, cands, lam):
    n = F.shape[0]
    nodes = []
    node_of = np.zeros(n, dtype=np.int32)
    P = F.shape[1]
    for d in range(depth):
        count = 1 << d
        new_node = np.zeros(n, dtype=np.int32)
        for j in range(count):
            idx = np.nonzero(node_of == j)[0]
            # Pares de pixels próximos têm mais chance (prior exponencial da distância).
            us = rng.integers(0, P, cands * 4)
            vs = rng.integers(0, P, cands * 4)
            dist = np.linalg.norm(pool_pos[us] - pool_pos[vs], axis=1)
            keep = (rng.random(cands * 4) < np.exp(-lam * dist)) & (us != vs)
            us, vs = us[keep][:cands], vs[keep][:cands]
            while len(us) < cands:
                u, v = rng.integers(0, P, 2)
                if u != v:
                    us = np.append(us, u)
                    vs = np.append(vs, v)
            if len(idx) == 0:
                nodes.append((int(us[0]), int(vs[0]), 0.0))
                continue
            # Limiar tirado de um exemplo do próprio nó (corta onde há dados).
            rr = idx[rng.integers(0, len(idx), cands)]
            thr = (F[rr, us].astype(np.float32) - F[rr, vs].astype(np.float32)) + rng.normal(0, 2, cands)
            D = (F[idx][:, us] - F[idx][:, vs]) > thr
            Yi = Y[idx]
            total = Yi.sum(0)
            left = D.T.astype(np.float32) @ Yi
            nl = D.sum(0).astype(np.float32)
            nr = len(idx) - nl
            right = total - left
            score = (left ** 2).sum(1) / np.maximum(nl, 1) + (right ** 2).sum(1) / np.maximum(nr, 1)
            best = int(np.argmax(score))
            nodes.append((int(us[best]), int(vs[best]), float(thr[best])))
            goes_right = ~D[:, best]
            new_node[idx] = 2 * j + goes_right.astype(np.int32)
        node_of = new_node
    leaves = np.zeros((1 << depth, Y.shape[1]), dtype=np.float32)
    counts = np.bincount(node_of, minlength=1 << depth)
    np.add.at(leaves, node_of, Y)
    leaves /= np.maximum(counts, 1)[:, None]
    return nodes, leaves, node_of


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True, action="append")
    ap.add_argument("--saida", required=True)
    ap.add_argument("--niveis", type=int, default=10)
    ap.add_argument("--arvores", type=int, default=250)
    ap.add_argument("--profundidade", type=int, default=4)
    ap.add_argument("--pool", type=int, default=400)
    ap.add_argument("--k", type=int, default=30)
    ap.add_argument("--amostras", type=int, default=8)
    ap.add_argument("--nu", type=float, default=0.1)
    ap.add_argument("--semente", type=int, default=7)
    args = ap.parse_args()
    rng = np.random.default_rng(args.semente)
    parts = [np.load(b) for b in args.base]
    gray = np.concatenate([p["gray"] for p in parts])
    pts = np.concatenate([p["pts"] for p in parts]).astype(np.float32)
    front = np.concatenate([p["front"] for p in parts]).astype(np.float32)
    N = len(gray)
    order = rng.permutation(N)
    val = order[: max(200, N // 20)]
    train = order[len(val):]
    print("rostos: %d treino, %d validação" % (len(train), len(val)), flush=True)

    # Caixa do detector → centro e escala do começo.
    t0 = time.time()
    boxes = haar_boxes(gray)
    c_true = pts.mean(1)
    s_true = np.sqrt(((pts - c_true[:, None]) ** 2).sum(2).mean(1))
    rows = []
    for i, r in enumerate(boxes):
        if len(r) == 0:
            continue
        # A caixa que contém o centro dos pontos.
        best = None
        for (x, y, w, h) in r:
            if x <= c_true[i, 0] <= x + w and y <= c_true[i, 1] <= y + h and (best is None or w > best[2]):
                best = (x, y, w, h)
        if best is not None:
            x, y, w, h = best
            rows.append((i, x + w / 2, y + h / 2, w))
    rows = np.array(rows)
    det_ok = np.zeros(N, bool)
    det_ok[rows[:, 0].astype(int)] = True
    hc = rows[:, 1:3]
    hw = rows[:, 3]
    ii = rows[:, 0].astype(int)
    ax = np.median((c_true[ii, 0] - hc[:, 0]) / hw)
    ay = np.median((c_true[ii, 1] - hc[:, 1]) / hw)
    bs = np.median(s_true[ii] / hw)
    err_c = np.std((c_true[ii] - hc - np.array([ax, ay]) * hw[:, None]) / (bs * hw[:, None]), axis=0)
    err_s = np.std(np.log(s_true[ii] / (bs * hw)))
    print("detector: %d de %d rostos (%.0f s); centro %.3f %.3f, escala %.3f; desvio centro %s escala %.3f" % (
        len(rows), N, time.time() - t0, ax, ay, bs, np.round(err_c, 3), err_s), flush=True)
    work_scale = float(np.median(s_true))

    # Forma média e base (PCA) das formas normalizadas.
    norm = normalize(pts[train])
    mean = norm.mean(0)
    for _ in range(3):
        A, t = similarity(norm, np.broadcast_to(mean, norm.shape))
        aligned = np.einsum("nij,npj->npi", A, norm) + t[:, None]
        mean = aligned.mean(0)
        mean = (mean - mean.mean(0)) / np.sqrt(((mean - mean.mean(0)) ** 2).sum(1).mean())
    flat = (aligned - mean).reshape(len(aligned), -1)
    U, S, Vt = np.linalg.svd(flat - flat.mean(0), full_matrices=False)
    var = S ** 2 / (S ** 2).sum()
    k = args.k
    # A base precisa também mover, girar e escalar a forma inteira: o começo vem da caixa do
    # detector, com erro de posição e de tamanho que a PCA das formas alinhadas não tem.
    sim = [mean.reshape(-1), np.stack([-mean[:, 1], mean[:, 0]], 1).reshape(-1),
           np.tile([1.0, 0.0], len(mean)), np.tile([0.0, 1.0], len(mean))]
    Q, _ = np.linalg.qr(np.column_stack(sim + [Vt[:k].T]))
    B = Q.astype(np.float32)  # (120, k + 4)
    print("base de %d componentes (+4 de semelhança): %.4f da variação" % (k, var[:k].sum()), flush=True)
    k = B.shape[1]

    # Começos: caixa do detector (quando achou) e ruído na mesma medida; forma de outro rosto.
    def init(ids, reps):
        out_shape, out_idx = [], []
        for i in ids:
            for r in range(reps):
                if det_ok[i] and r % 2 == 0:
                    j = np.nonzero(ii == i)[0][0]
                    c0 = hc[j] + np.array([ax, ay]) * hw[j]
                    s0 = bs * hw[j]
                else:
                    s0 = s_true[i] * np.exp(rng.normal(0, max(0.05, err_s)))
                    c0 = c_true[i] + rng.normal(0, 1, 2) * np.maximum(0.04, err_c) * s0
                c0 = c0 + rng.normal(0, 0.02, 2) * s0
                base = mean if r == 0 else norm[rng.integers(0, len(norm))]
                out_shape.append(base * s0 + c0)
                out_idx.append(i)
        return np.array(out_shape, dtype=np.float32), np.array(out_idx)

    cur, img_idx = init(train, args.amostras)
    target = pts[img_idx]
    levels = []
    pad = 0.12
    lo = mean.min(0) - pad
    hi = mean.max(0) + pad
    for lvl in range(args.niveis):
        t0 = time.time()
        # Pool do nível: pontos na caixa da forma média, presos ao ponto mais próximo.
        pool_pos = rng.uniform(lo, hi, (args.pool, 2)).astype(np.float32)
        anchor = np.argmin(((pool_pos[:, None] - mean[None]) ** 2).sum(2), axis=1)
        offset = (pool_pos - mean[anchor]).astype(np.float32)
        A, _ = similarity(np.broadcast_to(mean, cur.shape).astype(np.float32), cur)
        F = sample_pixels(gray, img_idx, cur, A, anchor, offset)
        Ainv = np.linalg.inv(A)
        resid = np.einsum("nij,npj->npi", Ainv, target - cur).reshape(len(cur), -1)
        Y = resid @ B
        delta = np.zeros_like(Y)
        trees = []
        for tr in range(args.arvores):
            nodes, leaves, leaf_of = build_tree(F, Y, rng, pool_pos, args.profundidade, 20, 10.0)
            leaves *= args.nu
            Y -= leaves[leaf_of]
            delta += leaves[leaf_of]
            trees.append((nodes, leaves.astype(np.float16)))
        step = (delta @ B.T).reshape(len(cur), -1, 2)
        cur = cur + np.einsum("nij,npj->npi", A, step)
        levels.append((anchor, offset, trees))
        io_dist = np.linalg.norm(target[:, EYE_B] - target[:, EYE_A], axis=1)
        e = (np.linalg.norm(target - cur, axis=2).mean(1) / io_dist).mean()
        print("nível %d: erro no treino %.4f da distância entre pupilas (%.0f s)" % (lvl, e, time.time() - t0), flush=True)

    # Validação, do mesmo jeito que o jogo roda.
    def run(ids, reps=1):
        c, idx = init(ids, reps)
        for anchor, offset, trees in levels:
            A, _ = similarity(np.broadcast_to(mean, c.shape).astype(np.float32), c)
            F = sample_pixels(gray, idx, c, A, anchor, offset)
            delta = np.zeros((len(c), k), np.float32)
            for nodes, leaves in trees:
                node = np.zeros(len(c), np.int32)
                for d in range(args.profundidade):
                    first = (1 << d) - 1
                    u = np.array([nodes[first + j][0] for j in range(1 << d)])[node]
                    v = np.array([nodes[first + j][1] for j in range(1 << d)])[node]
                    th = np.array([nodes[first + j][2] for j in range(1 << d)])[node]
                    right = ~((F[np.arange(len(c)), u] - F[np.arange(len(c)), v]) > th)
                    node = 2 * node + right
                delta += leaves[node].astype(np.float32)
            c = c + np.einsum("nij,npj->npi", A, (delta @ B.T).reshape(len(c), -1, 2))
        return c, idx

    vshape, vidx = run(val)
    io_dist = np.linalg.norm(pts[vidx][:, EYE_B] - pts[vidx][:, EYE_A], axis=1)
    err = np.linalg.norm(pts[vidx] - vshape, axis=2).mean(1) / io_dist
    print("validação: erro médio %.4f, mediana %.4f, 90%% abaixo de %.4f (fração da distância entre pupilas)" % (
        err.mean(), np.median(err), np.percentile(err, 90)), flush=True)

    # De frente: pontos normalizados da foto → pontos normalizados de frente (ridge).
    Xn = normalize(pts[train]).reshape(len(train), -1)
    Yn = normalize(front[train]).reshape(len(train), -1)
    Xm, Ym = Xn.mean(0), Yn.mean(0)
    lam = 1e-3 * len(train)
    W = np.linalg.solve((Xn - Xm).T @ (Xn - Xm) + lam * np.eye(Xn.shape[1]), (Xn - Xm).T @ (Yn - Ym))
    bias = Ym - Xm @ W
    Xv = normalize(vshape).reshape(len(vshape), -1)
    pred = (Xv @ W + bias).reshape(-1, 60, 2)
    truth = normalize(front[vidx])
    teacher = medir
    rp = np.array([[r for r in teacher.ratios(p).values()] for p in pred])
    rt = np.array([[r for r in teacher.ratios(p).values()] for p in truth])
    names = list(teacher.ratios(truth[0]).keys())
    corr = [np.corrcoef(rp[:, j], rt[:, j])[0, 1] for j in range(len(names))]
    print("proporções de frente, correlação jogo × MediaPipe:")
    for nm, c in zip(names, corr):
        print("  %-16s %.3f" % (nm, c))

    os.makedirs(os.path.dirname(os.path.abspath(args.saida)), exist_ok=True)
    with open(args.saida, "wb") as fh:
        fh.write(b"CPP1")
        fh.write(struct.pack("<6I", 60, k, args.niveis, args.arvores, args.profundidade, args.pool))
        fh.write(struct.pack("<f", work_scale))
        fh.write(mean.astype("<f4").tobytes())
        fh.write(B.astype("<f4").tobytes())
        fh.write(struct.pack("<6f", ax, ay, bs, float(err_c[0]), float(err_c[1]), float(err_s)))
        fh.write(W.astype("<f4").tobytes())
        fh.write(bias.astype("<f4").tobytes())
        for anchor, offset, trees in levels:
            for a, (dx, dy) in zip(anchor, offset):
                fh.write(struct.pack("<Bff", int(a), float(dx), float(dy)))
            for nodes, leaves in trees:
                for (u, v, th) in nodes:
                    fh.write(struct.pack("<HHf", u, v, th))
                fh.write(leaves.astype("<f2").tobytes())
    print("gravado %s (%.1f MB)" % (args.saida, os.path.getsize(args.saida) / 1e6))
    np.savez_compressed(os.path.splitext(args.saida)[0] + "_validacao.npz", idx=vidx, pred=vshape)


if __name__ == "__main__":
    sys.exit(main())
