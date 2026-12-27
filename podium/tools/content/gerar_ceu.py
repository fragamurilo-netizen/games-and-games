#!/usr/bin/env python3
"""Céu das provas ao ar livre: atmosfera e nuvens calculadas, e não pintadas.

    pip install numpy numba scipy pillow OpenEXR
    python3 tools/content/gerar_ceu.py [manha tarde dia]      # sem nome, faz os três
    LARGURA=2048 SAIDA=/tmp python3 tools/content/gerar_ceu.py dia      # ensaio rápido em outra pasta

Para cada hora do dia sai em assets/ceu/:
- atm_<hora>.exr: cor do céu limpo (espalhamento de Rayleigh, Mie e ozônio, com segundo espalhamento aproximado),
  256 x 128. u = azimute a partir do sol (0 a 180 graus, espelhado), v = raiz da altura sobre o horizonte.
- nuvens_<hora>.webp: cúmulos em volume, 8192 x 2048. R = luz do sol, G = luz do céu, B = distância, A = opacidade.
  u = azimute a partir do sol (volta inteira), v = altura com mais pontos perto do horizonte (altura = 90 * v ^ 1,6).
O shader sky.gdshader junta as duas, gira tudo para o lado do sol da cena e põe as cores.
"""
import os
import sys

import numpy as np
from numba import njit, prange
from PIL import Image
from scipy.spatial import cKDTree

OUT = os.environ.get("SAIDA") or os.path.join(os.path.dirname(__file__), "../../assets/ceu")
ALT = {"dia": 50.0, "manha": 28.0, "tarde": 17.0}      # altura do sol, igual à de Stage.sky
COB = {"dia": 0.49, "manha": 0.47, "tarde": 0.52}      # cobertura
SEED = {"dia": 3, "manha": 11, "tarde": 23}
W = int(os.environ.get("LARGURA", 8192))
H = W // 4
CURVA = 1.6
# ------------------------------------------------------------------ atmosfera

RG, RT = 6360e3, 6420e3
BR = np.array([5.8e-6, 13.5e-6, 33.1e-6])
BM = 7.0e-6
BO = np.array([0.65e-6, 1.88e-6, 0.085e-6])
HR, HM = 8000.0, 1200.0


def dens(h):
    h = np.maximum(h, 0.0)
    return np.exp(-h / HR), np.exp(-h / HM), np.maximum(0.0, 1.0 - np.abs(h - 25000.0) / 15000.0)


def tau_to_top(h, mu, n=24):
    r = RG + h
    L = -r * mu + np.sqrt(np.maximum(r * r * (mu * mu - 1.0) + RT * RT, 0.0))
    o = np.zeros(np.shape(mu) + (3,))
    for i in range(n):
        t = L * (i + 0.5) / n
        hh = np.sqrt(r * r + t * t + 2 * r * mu * t) - RG
        a, m, z = dens(hh)
        o += (a[..., None] * BR + m[..., None] * BM * 1.1 + z[..., None] * BO) * (L / n)[..., None]
    return o


def atmosphere(name):
    el_s = np.radians(ALT[name])
    sun = np.array([np.cos(el_s), np.sin(el_s), 0.0])
    w, h = 256, 128
    az = np.pi * (np.arange(w) + 0.5) / w
    el = np.radians(90.0) * ((np.arange(h) + 0.5) / h) ** 2
    az, el = np.meshgrid(az, el)
    d = np.stack([np.cos(el) * np.cos(az), np.sin(el), np.cos(el) * np.sin(az)], -1)
    mu = d[..., 1]
    r0 = RG + 60.0
    L = -r0 * mu + np.sqrt(r0 * r0 * (mu * mu - 1.0) + RT * RT)
    cs = d @ sun
    pr = 3.0 / (16.0 * np.pi) * (1.0 + cs * cs)
    g = 0.76
    pm = 3.0 / (8 * np.pi) * (1 - g * g) * (1 + cs * cs) / ((2 + g * g) * (1 + g * g - 2 * g * np.minimum(cs, 0.985)) ** 1.5)
    out = np.zeros((h, w, 3))
    od = np.zeros((h, w, 3))
    n = 64
    prev = np.zeros_like(L)
    for i in range(n):
        t1 = L * ((i + 1) / n) ** 2
        t = (prev + t1) * 0.5
        dt = t1 - prev
        prev = t1
        p = d * t[..., None]
        p[..., 1] += r0
        r = np.linalg.norm(p, axis=-1)
        a, m, z = dens(r - RG)
        ext = a[..., None] * BR + m[..., None] * BM * 1.1 + z[..., None] * BO
        od += ext * dt[..., None] * 0.5
        mus = (p @ sun) / r
        ts = np.exp(-tau_to_top(np.maximum(r - RG, 0.0), mus))
        T = np.exp(-od)
        ms = 0.045 * (ts * 0.75 + 0.25)                  # segundo espalhamento, igual para todo lado
        s = ts * (a * pr)[..., None] * BR + ts * (m * pm)[..., None] * BM + ms * (a[..., None] * BR + m[..., None] * BM)
        out += s * T * dt[..., None]
        od += ext * dt[..., None] * 0.5
    out *= 20.0
    sc = np.exp(-tau_to_top(np.array([60.0]), np.array([np.sin(el_s)])))[0]
    import OpenEXR
    a = out[::-1].astype(np.float16)
    os.makedirs(OUT, exist_ok=True)
    with OpenEXR.File({"compression": OpenEXR.ZIP_COMPRESSION, "type": OpenEXR.scanlineimage}, {"RGB": np.ascontiguousarray(a)}) as f:
        f.write(os.path.join(OUT, "atm_%s.exr" % name))
    print(name, "sol", np.round(sc, 3), "horizonte", np.round(out[4, ::60], 2).tolist(), "zênite", np.round(out[-1, 0], 3))


# ------------------------------------------------------------------ ruídos que se repetem

def perlin(n, f, rng):
    g = rng.normal(size=(f, f, f, 3))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    c = np.arange(n) * f / n
    i = c.astype(int)
    fr = c - i
    u = fr ** 3 * (fr * (fr * 6 - 15) + 10)
    out = np.zeros((n, n, n), np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                gg = g[((i + dx) % f)[:, None, None], ((i + dy) % f)[None, :, None], ((i + dz) % f)[None, None, :]]
                dot = gg[..., 0] * (fr - dx)[:, None, None] + gg[..., 1] * (fr - dy)[None, :, None] + gg[..., 2] * (fr - dz)[None, None, :]
                wx = u if dx else 1 - u
                wy = u if dy else 1 - u
                wz = u if dz else 1 - u
                out += (dot * wx[:, None, None] * wy[None, :, None] * wz[None, None, :]).astype(np.float32)
    return out


def worley(n, f, rng):
    p = (np.stack(np.meshgrid(*[np.arange(f)] * 3, indexing="ij"), -1) + rng.random((f, f, f, 3))).reshape(-1, 3) / f
    q = np.stack(np.meshgrid(*[(np.arange(n) + 0.5) / n] * 3, indexing="ij"), -1).reshape(-1, 3)
    d, _ = cKDTree(p % 1.0, boxsize=1.0).query(q, workers=-1)
    return (1.0 - np.clip(d * f, 0, 1)).reshape(n, n, n).astype(np.float32)


def volumes(seed):
    rng = np.random.default_rng(seed)
    n = 128
    pe = sum(perlin(n, f, rng) * a for f, a in ((4, 1.0), (8, 0.5), (16, 0.25), (32, 0.12)))
    pe = np.clip(pe * 0.75 + 0.5, 0, 1)
    w = worley(n, 6, rng) * 0.6 + worley(n, 12, rng) * 0.27 + worley(n, 24, rng) * 0.13
    base = np.clip((pe - (1.0 - w) * 0.9 + 0.55) / 1.15, 0, 1)
    det = worley(n, 4, rng) * 0.48 + worley(n, 8, rng) * 0.27 + worley(n, 16, rng) * 0.15 + worley(n, 32, rng) * 0.10
    we = perlin(n, 5, rng)[:, :, 0] + 0.5 * perlin(n, 11, rng)[:, :, 5] + 0.25 * perlin(n, 21, rng)[:, :, 9]
    we = (we - we.min()) / (we.max() - we.min())
    return base.astype(np.float32), det.astype(np.float32), we.astype(np.float32)


@njit(inline="always", fastmath=True)
def tri(v, x, y, z):
    n = v.shape[0]
    x = x * n
    y = y * n
    z = z * n
    i = int(np.floor(x))
    j = int(np.floor(y))
    k = int(np.floor(z))
    fx = x - i
    fy = y - j
    fz = z - k
    a = n - 1
    i0 = i & a
    i1 = (i + 1) & a
    j0 = j & a
    j1 = (j + 1) & a
    k0 = k & a
    k1 = (k + 1) & a
    c0 = (v[i0, j0, k0] * (1 - fx) + v[i1, j0, k0] * fx) * (1 - fy) + (v[i0, j1, k0] * (1 - fx) + v[i1, j1, k0] * fx) * fy
    c1 = (v[i0, j0, k1] * (1 - fx) + v[i1, j0, k1] * fx) * (1 - fy) + (v[i0, j1, k1] * (1 - fx) + v[i1, j1, k1] * fx) * fy
    return c0 * (1 - fz) + c1 * fz


@njit(inline="always", fastmath=True)
def bi(v, x, y):
    n = v.shape[0]
    x = x * n
    y = y * n
    i = int(np.floor(x))
    j = int(np.floor(y))
    fx = x - i
    fy = y - j
    a = n - 1
    return (v[i & a, j & a] * (1 - fx) + v[(i + 1) & a, j & a] * fx) * (1 - fy) + (v[i & a, (j + 1) & a] * (1 - fx) + v[(i + 1) & a, (j + 1) & a] * fx) * fy


@njit(inline="always", fastmath=True)
def cloud(base, det, wea, x, h, z, cover, fine):
    # h: 0 na base, 1 no topo da camada
    if h <= 0.0 or h >= 1.0:
        return 0.0
    c = bi(wea, x / 17000.0 + 0.13, z / 17000.0 + 0.41)
    c = (c - (1.0 - cover)) / 0.22
    if c <= 0.0:
        return 0.0
    if c > 1.0:
        c = 1.0
    top = 0.25 + 0.75 * c                       # nuvem cheia sobe mais
    if h > top:
        return 0.0
    g = h / 0.07 if h < 0.07 else 1.0           # base quase reta
    q = h / top
    g *= 1.0 - q * q * q
    b = tri(base, x / 4100.0, h * 1500.0 / 4100.0, z / 4100.0)
    d = b - (1.0 - g * c * 0.90)
    if d <= 0.0:
        return 0.0
    if fine:
        # quatro tamanhos de recorte; a base sai esfiapada e o topo em gomos de couve-flor
        w = tri(det, x / 1300.0 + 0.2, h * 1500.0 / 1300.0, z / 1300.0) - 0.5
        xx = x + w * 210.0
        zz = z - w * 170.0
        yy = h * 1500.0 + w * 90.0
        e = tri(det, xx / 900.0, yy / 900.0, zz / 900.0) * 0.36 + tri(det, xx / 310.0 + 0.3, yy / 310.0, zz / 310.0) * 0.30 + tri(det, xx / 104.0 + 0.7, yy / 104.0, zz / 104.0) * 0.20 + tri(det, xx / 37.0 + 0.1, yy / 37.0, zz / 37.0) * 0.14
        k = q * 4.0
        if k > 1.0:
            k = 1.0
        e = e * (1.0 - k) + (1.0 - e) * k
        d -= e * 0.66 * (1.0 - min(d * 0.95, 1.0))
        if d <= 0.0:
            return 0.0
    return min(d * 3.2, 1.0)


@njit(parallel=True, fastmath=True)
def march(base, det, wea, cover, sel, w, h, curva):
    out = np.zeros((h, w, 4), np.float32)
    R = 6360e3
    B0 = 1100.0
    TH = 1500.0
    sx = np.cos(sel)
    sy = np.sin(sel)
    sig = 0.034
    for j in prange(h):
        el = np.radians(90.0) * ((j + 0.5) / h) ** curva
        se = np.sin(el)
        ce = np.cos(el)
        t0 = -R * se + np.sqrt(R * R * se * se + 2 * R * B0 + B0 * B0)
        t1 = -R * se + np.sqrt(R * R * se * se + 2 * R * (B0 + TH) + (B0 + TH) ** 2)
        if t0 > 70000.0:
            continue
        # passo largo no ar limpo e curto dentro da nuvem; perto do horizonte o raio cruza dezenas de quilômetros
        fim = min(t1, t0 + 42000.0)
        largo = 55.0 + 60.0 * (1.0 - se) ** 6
        curto = 15.0 + t0 * 0.0011
        for i in range(w):
            az = 2 * np.pi * (i + 0.5) / w
            dx = ce * np.cos(az)
            dz = ce * np.sin(az)
            cs = dx * sx + se * sy
            jit = (np.sin(i * 12.9898 + j * 78.233) * 43758.5453) % 1.0
            T = 1.0
            L = 0.0
            A = 0.0
            Dw = 0.0
            Dd = 0.0
            t = t0 + jit * curto
            vazio = 9
            while t < fim:
                x = dx * t
                z = dz * t
                y = np.sqrt(R * R + t * t + 2 * R * t * se) - R
                hh = (y - B0) / TH
                if vazio > 5:
                    if cloud(base, det, wea, x, hh, z, cover, False) <= 0.0:
                        t += largo
                        continue
                    # entrou: volta meio passo e segue fino
                    t = max(t0, t - largo * 0.75) + jit * curto
                    vazio = 0
                    continue
                ds = curto
                d = cloud(base, det, wea, x, hh, z, cover, True)
                if d <= 0.0:
                    vazio += 1
                    t += ds * 1.6
                    if vazio > 5:
                        t += largo * 0.5
                    continue
                vazio = 0
                tau = 0.0
                step = 22.0
                pos = 0.0
                for k in range(8):
                    pos += step * 0.5
                    tau += cloud(base, det, wea, x + sx * pos, hh + sy * pos / TH, z, cover, k < 4) * step
                    pos += step * 0.5
                    step *= 1.70
                tau *= sig
                # três ordens de espalhamento: a luz que entra fundo perde força e direção
                sun = 0.0
                a = 1.0
                b = 1.0
                g = 0.80
                for k in range(3):
                    p1 = (1 - g * g) / (1 + g * g - 2 * g * cs) ** 1.5
                    p2 = (1 - 0.09) / (1 + 0.09 + 0.6 * cs) ** 1.5
                    sun += a * np.exp(-tau * b) * (p1 * 0.55 + p2 * 0.45)
                    a *= 0.52
                    b *= 0.30
                    g *= 0.5
                amb = 0.35 + 0.65 * hh ** 0.7
                e = np.exp(-d * sig * ds)
                k = T * (1.0 - e)
                L += k * sun
                A += k * amb
                Dw += k
                Dd += k * t
                T *= e
                t += ds
                if T < 0.01:
                    T = 0.0
                    break
            al = 1.0 - T
            if al > 0.003:
                out[j, i, 0] = L / al
                out[j, i, 1] = A / al
                out[j, i, 2] = Dd / Dw
                out[j, i, 3] = al
    return out


def clouds(name):
    base, det, wea = volumes(SEED[name])
    ss = 1
    a = march(base, det, wea, COB[name], np.radians(ALT[name]), W * ss, H * ss, CURVA)
    r = np.clip(a[..., 0] / 3.0, 0, 1) ** 0.5
    g = np.clip(a[..., 1], 0, 1)
    b = np.clip(a[..., 2] / 45000.0, 0, 1) ** 0.5
    im = np.stack([r, g, b, a[..., 3]], -1)
    # cor de quem é quase transparente: espalha a dos vizinhos para o filtro não puxar preto
    from scipy.ndimage import gaussian_filter
    al = a[..., 3:4]
    bl = gaussian_filter(im[..., :3] * al, (6, 6, 0), mode=("nearest", "wrap", "nearest")) / (gaussian_filter(al, (6, 6, 0), mode=("nearest", "wrap", "nearest")) + 1e-4)
    k = np.clip(al * 6.0, 0, 1)
    im[..., :3] = im[..., :3] * k + bl * (1 - k)
    q = (np.clip(im[::-1], 0, 1) * 255 + 0.5).astype(np.uint8)
    p = os.path.join(OUT, "nuvens_%s.webp" % name)
    Image.fromarray(q, "RGBA").save(p, quality=90, method=4, exact=True)
    print(name, "nuvens", round(float((a[..., 3] > 0.5).mean()), 3), "sol máx", round(float(a[..., 0].max()), 2), "med", round(float(np.median(a[..., 0][a[..., 3] > 0.5])), 2), os.path.getsize(p) // 1024, "KB")


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(ALT):
        atmosphere(nm)
        clouds(nm)
