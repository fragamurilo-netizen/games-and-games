#!/usr/bin/env python3
"""Grade do rosto (3.23): a foto vista numa grade presa aos olhos, igual ao PhotoLayers do jogo.

A grade tem 49 x 57 pontos, de 0,125 em 0,125 da distância entre as pupilas (IOD), de -3 a +3 na
horizontal e de -3,5 a +3,5 na vertical, com a origem entre as pupilas. A foto é reduzida (Lanczos)
para a IOD ficar com 16 px e cada ponto é lido em bilinear. Cada ponto vira 14 números (posição,
cor Lab, diferença para a pele e para o fundo, textura e "dentro da foto") que a rede pequena de
data/modelagem/camadas.json classifica em fundo, cabelo, pele do corpo, pele do rosto e roupa.

As mesmas contas estão em scripts/generation/photo_layers.gd. Mudou aqui, mude lá.
"""
import numpy as np

NU, NV = 49, 57
STEP = 0.125
U0, V0 = -3.0, -3.5
IOD_PX = 16.0
CLASSES = ["fundo", "cabelo", "corpo", "rosto", "roupa"]
NF = 14


def lab(rgb):
    """sRGB 0..1 (N x 3) → Lab D65 (N x 3)."""
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    x = (c[:, 0] * 0.4124 + c[:, 1] * 0.3576 + c[:, 2] * 0.1805) / 0.95047
    y = (c[:, 0] * 0.2126 + c[:, 1] * 0.7152 + c[:, 2] * 0.0722)
    z = (c[:, 0] * 0.0193 + c[:, 1] * 0.1192 + c[:, 2] * 0.9505) / 1.08883
    def f(t):
        return np.where(t > 0.008856, np.cbrt(t), 7.787 * t + 16.0 / 116.0)
    fx, fy, fz = f(x), f(y), f(z)
    return np.stack([116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)], 1)


def frame(pts, P):
    a, b = pts[P[468]].astype(float), pts[P[473]].astype(float)
    if b[0] < a[0]:
        a, b = b, a
    d = b - a
    iod = float(np.hypot(d[0], d[1]))
    ang = float(np.arctan2(d[1], d[0]))
    return (a + b) * 0.5, iod, ang


def grid_uv():
    u = U0 + STEP * np.arange(NU)
    v = V0 + STEP * np.arange(NV)
    V, U = np.meshgrid(v, u, indexing="ij")  # [NV, NU]
    return U, V


def bilinear(img, x, y):
    """img H x W x 3 float; x, y em coordenadas de pixel (centro do pixel i em i + 0,5)."""
    h, w = img.shape[:2]
    xs = np.clip(x - 0.5, 0, w - 1.0001)
    ys = np.clip(y - 0.5, 0, h - 1.0001)
    x0 = np.floor(xs).astype(int)
    y0 = np.floor(ys).astype(int)
    fx = (xs - x0)[..., None]
    fy = (ys - y0)[..., None]
    p = img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x0 + 1] * fx * (1 - fy)
    p += img[y0 + 1, x0] * (1 - fx) * fy + img[y0 + 1, x0 + 1] * fx * fy
    return p


def sample(rgb, pts, P):
    """Devolve (pontos na foto original [NV,NU,2], cores Lab [NV,NU,3], dentro [NV,NU], quadro)."""
    from PIL import Image
    o, iod, ang = frame(pts, P)
    k = IOD_PX / max(iod, 1.0)
    h, w = rgb.shape[:2]
    sw, sh = max(1, round(w * k)), max(1, round(h * k))
    small = np.asarray(Image.fromarray(rgb).resize((sw, sh), Image.LANCZOS)).astype(float) / 255.0
    kx, ky = sw / w, sh / h
    U, V = grid_uv()
    cs, sn = np.cos(ang), np.sin(ang)
    gx = o[0] + (U * cs - V * sn) * iod
    gy = o[1] + (U * sn + V * cs) * iod
    x, y = gx * kx, gy * ky
    inside = ((x >= 0) & (x <= sw) & (y >= 0) & (y <= sh)).astype(float)
    col = bilinear(small, x, y)
    L = lab(col.reshape(-1, 3)).reshape(NV, NU, 3)
    # Fundo: 16 pontos em cada borda da foto reduzida.
    t = (np.arange(16) + 0.5) / 16
    bx = np.concatenate([t * sw, t * sw, np.full(16, 1.0), np.full(16, sw - 1.0)])
    by = np.concatenate([np.full(16, 1.0), np.full(16, sh - 1.0), t * sh, t * sh])
    border = lab(bilinear(small, bx, by))
    return np.stack([gx, gy], -1), L, inside, (o, iod, ang), np.median(border, 0)


def skin_of(L, U, V):
    m = (np.abs(U) >= 0.4) & (np.abs(U) <= 1.0) & (V >= 0.35) & (V <= 0.85)
    return np.median(L[m], 0)


def features(L, inside, skin, bg):
    U, V = grid_uv()
    Lp = np.pad(L[..., 0], 1, mode="edge")
    tex = (np.abs(Lp[1:-1, 2:] - Lp[1:-1, :-2]) + np.abs(Lp[2:, 1:-1] - Lp[:-2, 1:-1])) / 200.0
    F = np.zeros((NV, NU, NF))
    F[..., 0] = U / 3.0
    F[..., 1] = V / 3.5
    F[..., 2] = np.abs(U) / 3.0
    F[..., 3:6] = L / 100.0
    F[..., 6:9] = (L - skin) / 100.0
    F[..., 9:12] = (L - bg) / 100.0
    F[..., 12] = tex
    F[..., 13] = inside
    return F


def mlp(net, F):
    x = F.reshape(-1, NF)
    x = (x - net["mu"]) / net["sd"]
    h = np.maximum(0, x @ net["W1"] + net["b1"])
    z = h @ net["W2"] + net["b2"]
    z -= z.max(1, keepdims=True)
    e = np.exp(z)
    p = e / e.sum(1, keepdims=True)
    p = p.reshape(NV, NU, -1)
    # 3 x 3 na grade (as bordas repetem o vizinho).
    pp = np.pad(p, ((1, 1), (1, 1), (0, 0)), mode="edge")
    out = np.zeros_like(p)
    for dy in range(3):
        for dx in range(3):
            out += pp[dy:dy + NV, dx:dx + NU]
    return out / 9.0


def load_net(path):
    import json
    d = json.load(open(path))
    return {k: np.array(v, dtype=float) for k, v in d["rede"].items()}


# --- Descritores ----------------------------------------------------------------------------------
HAIR_CELLS = (12, 9)   # u de -3 a 3, v de -3,5 a 1 (células de 0,5)
BEARD_U = (-1.75, 1.75)
BEARD_V = (0.75, 3.25)


def descriptors(L, prob, skin):
    """Cabelo, barba e cores a partir das probabilidades da grade."""
    U, V = grid_uv()
    hair = prob[..., 1]
    face = prob[..., 3]
    out = {}
    hm = np.zeros((HAIR_CELLS[1], HAIR_CELLS[0]))
    for cj in range(HAIR_CELLS[1]):
        for ci in range(HAIR_CELLS[0]):
            hm[cj, ci] = hair[cj * 4:cj * 4 + 4, ci * 4:ci * 4 + 4].mean()
    out["mapa"] = hm.reshape(-1)
    top = (V < -0.3) & (hair > 0.55)
    if top.sum() >= 6:
        hc = np.median(L[top], 0)
    else:
        hc = np.array([np.nan, np.nan, np.nan])
    out["cor_cabelo"] = hc
    scalp = (np.abs(U) < 0.8) & (V >= -2.5) & (V <= -1.2)
    out["couro"] = float(face[scalp].mean())
    out["fios"] = float(hair[scalp].mean())
    # Contraste do cabelo com a pele: raspado e careca ficam perto de zero.
    if top.sum() >= 6:
        d = L[top] - skin
        out["contraste"] = float(np.median(np.hypot(d[:, 0], np.hypot(d[:, 1], d[:, 2]))))
    else:
        out["contraste"] = 0.0
    # Barba: escuro em relação à pele, dentro do rosto ou do cabelo, da altura do nariz para baixo.
    bm = (U >= BEARD_U[0]) & (U < BEARD_U[1]) & (V >= BEARD_V[0]) & (V < BEARD_V[1])
    dark = np.clip((skin[0] - L[..., 0] - 6.0) / 14.0, 0, 1) * np.clip(face + hair, 0, 1)
    nb_u = int(round((BEARD_U[1] - BEARD_U[0]) / 0.5))
    nb_v = int(round((BEARD_V[1] - BEARD_V[0]) / 0.5))
    i0 = int(round((BEARD_U[0] - U0) / STEP))
    j0 = int(round((BEARD_V[0] - V0) / STEP))
    bmap = np.zeros((nb_v, nb_u))
    for cj in range(nb_v):
        for ci in range(nb_u):
            bmap[cj, ci] = dark[j0 + cj * 4:j0 + cj * 4 + 4, i0 + ci * 4:i0 + ci * 4 + 4].mean()
    out["barba"] = bmap.reshape(-1)
    sel = bm & (dark > 0.5)
    out["cor_barba"] = np.median(L[sel], 0) if sel.sum() >= 4 else np.array([np.nan] * 3)
    out["pele"] = skin
    return out
