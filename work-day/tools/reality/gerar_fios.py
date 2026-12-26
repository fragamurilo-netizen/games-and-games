#!/usr/bin/env python3
"""Desenha o atlas de fios de cabelo (assets/reality/fios/fios.png) e os fios do rosto (data/reality/fios.json).

Uso, na pasta work-day: python3 tools/reality/gerar_fios.py
Precisa de numpy e Pillow. Tudo é gerado aqui, sem imagem de fora.

O atlas tem 8 faixas lado a lado, da raiz (em cima) até a ponta (embaixo):
  0 a 2 mecha densa, 3 e 4 mecha média, 5 fios soltos, 6 mecha crespa, 7 um fio só, afinando.
Canais: R = tom do fio, G = lado do fio (0 esquerda, 0,5 meio, 1 direita), B = fundura (1 = por cima), A = cobertura.
"""
import json
import sys
import numpy as np
from PIL import Image

TILES, TW, TH = 8, 256, 1024
rng = np.random.default_rng(11)


def tile(n, wide, wave, clump, short, crimp=0.0):
    """n fios de largura `wide` px; `clump` junta as pontas; `short` = quanto os fios variam de comprimento."""
    tone = np.full((TH, TW), 0.5, np.float32)
    side = np.full((TH, TW), 0.5, np.float32)
    deep = np.zeros((TH, TW), np.float32)
    cover = np.zeros((TH, TW), np.float32)
    v = np.linspace(0, 1, TH, dtype=np.float32)[:, None]
    px = np.arange(TW, dtype=np.float32)[None, :]
    order = np.linspace(0.35, 1.0, n)
    for z in order:                                   # de baixo para cima
        # mais fio no meio que na beirada: a mecha não termina numa linha reta, como uma fita
        x0 = (0.5 + 0.45 * np.clip(rng.normal() * 0.50, -1, 1)) * TW if not crimp else rng.uniform(0.06, 0.94) * TW
        mid = TW * (0.5 + 0.10 * rng.normal())
        x = x0 + (mid - x0) * clump * v ** 1.6
        for _ in range(2):
            x = x + wave * TW * rng.uniform(0.3, 1) * np.sin(v * rng.uniform(2, 7) + rng.uniform(0, 6.28)) * v
        if crimp:
            x = x + crimp * TW * np.sin(v * rng.uniform(44, 62) + rng.uniform(0, 6.28)) * np.minimum(1, v * 12)
        end = 1.0 - short * rng.random() ** 1.5
        start = rng.uniform(0, 0.035)
        life = np.clip((v - start) / 0.03, 0, 1) * np.clip((end - v) / 0.10, 0, 1)
        half = wide * rng.uniform(0.75, 1.3) * (0.45 + 0.55 * life) * (1 - 0.35 * v) * 0.5
        d = (px - x) / np.maximum(half, 0.4)
        a = np.clip((1.0 - np.abs(d)) * half + 0.5, 0, 1) * (life > 0.02) * np.clip(life * 1.4, 0, 1)
        t = rng.uniform(0.1, 0.95)
        tone = tone * (1 - a) + t * a
        side = side * (1 - a) + np.clip(d * 0.5 + 0.5, 0, 1) * a
        deep = deep * (1 - a) + z * a
        cover = cover + a * (1 - cover)
    return np.stack([tone, side, deep, cover], -1)


def one():
    v = np.linspace(0, 1, TH, dtype=np.float32)[:, None]
    px = np.arange(TW, dtype=np.float32)[None, :]
    half = TW * 0.45 * np.clip(1.02 - v ** 1.7, 0.0, 1)
    d = (px - TW / 2) / np.maximum(half, 0.4)
    a = np.clip((1 - np.abs(d)) * half * 0.25, 0, 1) * (half > 1)
    return np.stack([np.full_like(a, 0.5), np.clip(d * 0.5 + 0.5, 0, 1), np.ones_like(a), a], -1)


def bleed(t):
    """Espalha tom e lado do fio para o vazio, senão o mip puxa cor errada na borda."""
    rgb, a = t[..., :3].copy(), t[..., 3:]
    acc, w = rgb * a, a.copy()
    for s in (1, 2, 4, 8, 16):
        for ax, sh in ((1, s), (1, -s), (0, s), (0, -s)):
            acc = acc + np.roll(acc, sh, ax) * 0.5
            w = w + np.roll(w, sh, ax) * 0.5
        m = np.maximum(w.max(), 1e-6)
        acc, w = acc / m, w / m
    fill = acc / np.maximum(w, 1e-6)
    t[..., :3] = np.where(a > 0.02, rgb, np.clip(fill, 0, 1))
    return t


def atlas():
    ts = [tile(84, 5.0, 0.05, 0.30, 0.34), tile(76, 5.2, 0.07, 0.42, 0.46), tile(92, 4.8, 0.04, 0.20, 0.30),
          tile(44, 4.8, 0.09, 0.42, 0.52), tile(28, 4.6, 0.11, 0.25, 0.58), tile(8, 4.4, 0.16, 0.10, 0.55),
          tile(38, 7.0, 0.05, 0.25, 0.35, 0.030), one()]
    img = np.concatenate([bleed(t) for t in ts], 1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save("assets/reality/fios/fios.png", compress_level=9)


def lashes():
    """Cada cílio do MakeHuman é uma lâmina de 13 (ou 12) colunas por 5 linhas: aqui vira [coluna][linha], da pálpebra à ponta."""
    d = json.load(open("assets/humanos/makehuman/cartoes.json"))["cilios"]
    base = np.fromfile("assets/humanos/makehuman/base.bin", "<f4").reshape(-1, 3)
    r = np.array(d["refs"]).reshape(-1, 9)
    p = sum(base[r[:, k].astype(int)] * r[:, 3 + k:4 + k] for k in range(3)) + r[:, 6:9] * 0.1
    pv, tri = np.array(d["pv"]), np.array(d["tri"]).reshape(-1, 3)
    near = {i: set() for i in range(len(p))}
    seen = {}
    for t in tri:
        a = [int(pv[k]) for k in t]
        for i in range(3):
            e = tuple(sorted((a[i], a[(i + 1) % 3])))
            seen[e] = seen.get(e, 0) + 1
            near[e[0]].add(e[1])
            near[e[1]].add(e[0])
    groups, left = [], set(near)
    while left:
        todo, g = [left.pop()], set()
        while todo:
            i = todo.pop()
            g.add(i)
            for k in near[i]:
                if k in left:
                    left.discard(k)
                    todo.append(k)
        groups.append(g)
    out = {}
    eye = np.array(json.load(open("assets/humanos/makehuman/malha.json"))["juntas"]["l-eye"])
    ey = base[eye].mean(0)
    for g in groups:
        c = p[list(g)].mean(0)
        name = ("cima" if c[1] > ey[1] else "baixo") + ("_e" if c[0] > 0 else "_d")
        rim = {}
        for (a, b), n in seen.items():
            if n == 1 and a in g:
                rim.setdefault(a, []).append(b)
                rim.setdefault(b, []).append(a)
        loop, prev = [next(iter(rim))], None
        while True:
            nx = [k for k in rim[loop[-1]] if k != prev]
            prev = loop[-1]
            if nx[0] == loop[0] or len(loop) > len(rim):
                break
            loop.append(nx[0])
        # os quatro cantos são as quinas mais fechadas do contorno, a 4 linhas de distância
        rows, m = 5, len(loop)
        cols = len(g) // rows
        eyec = np.array([np.sign(c[0]) * ey[0], ey[1], ey[2]])
        best = None
        for s in range(m):
            root = [loop[(s + k) % m] for k in range(cols)]
            tip = [loop[(s + cols - 1 + rows - 1 + k) % m] for k in range(cols)][::-1]
            sc = sum(np.linalg.norm(p[i] - eyec) for i in tip) - sum(np.linalg.norm(p[i] - eyec) for i in root)
            if best is None or sc > best[0]:
                best = (sc, root, tip)
        _, root, tip = best
        grid = []
        for a, b in zip(root, tip):
            # caminho mais reto entre a pálpebra e a ponta
            path, cur, done = [a], a, {a}
            while cur != b and len(path) < rows:
                k = rows - len(path)
                aim = p[cur] + (p[b] - p[cur]) / k
                cur = min((q for q in near[cur] if q not in done), key=lambda q: np.linalg.norm(p[q] - aim))
                path.append(cur)
                done.add(cur)
            grid.append(path)
        if p[grid[0][0]][0] * np.sign(c[0]) > p[grid[-1][0]][0] * np.sign(c[0]):
            grid = grid[::-1]                          # do canto do nariz para fora
        out[name] = grid
        ln = [np.linalg.norm(p[q[-1]] - p[q[0]]) for q in grid]
        print(name, len(grid), "colunas; comprimento em mm:", [round(x * 1000, 1) for x in ln])
    return out


def brows():
    """Raízes dos fios de sobrancelha, sorteadas onde a textura do cartão MakeHuman tem pelo:
    [vértice a, b, c, peso b, peso c, ao longo 0..1 (nariz para fora), altura -1..1]."""
    cards = json.load(open("assets/humanos/makehuman/cartoes.json"))
    rng = np.random.default_rng(11)
    out = {}
    for name in ("sobrancelha", "sobrancelha_fina"):
        d = cards[name]
        a = np.asarray(Image.open("assets/humanos/makehuman/cartao_%s.png" % name).getchannel("A").resize((512, 512), Image.BOX), dtype=np.float32) / 255
        uv = np.array(d["uv"], dtype=float).reshape(-1, 2) * 511
        tri = np.array(d["tri"]).reshape(-1, 3)
        pv = d["pv"]
        e1, e2 = uv[tri[:, 1]] - uv[tri[:, 0]], uv[tri[:, 2]] - uv[tri[:, 0]]
        area = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])
        pick = rng.choice(len(tri), size=9000, p=area / area.sum())
        w = rng.random((9000, 2))
        w = np.where(w.sum(1, keepdims=True) > 1, 1 - w, w)
        q = uv[tri[pick, 0]] * (1 - w.sum(1, keepdims=True)) + uv[tri[pick, 1]] * w[:, :1] + uv[tri[pick, 2]] * w[:, 1:]
        cov = a[np.clip(q[:, 1].astype(int), 0, 511), np.clip(q[:, 0].astype(int), 0, 511)]
        # as duas sobrancelhas ficam uma em cada metade da textura
        ys = q[cov > 0.2][:, 1]
        cutv = (ys.min() + ys.max()) / 2
        lst = []
        for low in (False, True):
            m = ((q[:, 1] > cutv) == low) & (cov > 0.10)
            ix = np.where(m)[0]
            x = q[ix, 0]
            u = (x - x.min()) / (x.max() - x.min())
            thick = [np.ptp(q[ix[(u > k / 10) & (u <= (k + 1) / 10)], 1]) if ((u > k / 10) & (u <= (k + 1) / 10)).sum() > 3 else 0 for k in range(10)]
            if sum(thick[:4]) < sum(thick[6:]):            # a cabeça grossa fica do lado do nariz
                u = 1 - u
            mid = np.poly1d(np.polyfit(u, q[ix, 1], 5))(u)
            v = -(q[ix, 1] - mid)
            half = np.interp(u, np.linspace(0, 1, 11), [np.abs(v[(u >= k / 10 - 0.05) & (u <= k / 10 + 0.05)]).max(initial=1) for k in range(11)])
            keep = rng.random(len(ix)) < np.clip(cov[ix] * 1.5, 0.15, 1)
            sel = np.where(keep)[0]
            sel = rng.permutation(sel)[:300]
            for k in sel:
                t = tri[pick[ix[k]]]
                lst.append([int(pv[t[0]]), int(pv[t[1]]), int(pv[t[2]]), round(float(w[ix[k], 0]), 3), round(float(w[ix[k], 1]), 3), round(float(u[k]), 3), round(float(np.clip(v[k] / half[k], -1, 1)), 2)])
        out[name] = lst
        print(name, len(lst), "fios")
    return out


if __name__ == "__main__":
    atlas()
    if "--so-atlas" in sys.argv:
        sys.exit()
    data = {"_doc": "Fios do rosto (tools/reality/gerar_fios.py). cilios: [coluna][linha], índices de cartoes.json > cilios. sobrancelha: raízes [a, b, c, peso b, peso c, ao longo, altura] em cartoes.json > sobrancelha.",
            "cilios": lashes()}
    data.update(brows())
    json.dump(data, open("data/reality/fios.json", "w"), ensure_ascii=False, separators=(",", ":"))
