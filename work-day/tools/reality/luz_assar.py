#!/usr/bin/env python3
"""Calcula a luz que rebate dentro da casa do VIGIADOS e grava em data/reality/luz/.

Uso, na pasta work-day (depois de luz_exportar.gd):
    pip install numpy numba embreex
    python3 tools/reality/luz_assar.py PASTA_DO_EXPORTAR [--raios=256] [--voltas=5] [--nucleos=4] [--saida=DIR]
Prova curta, sem tocar nos dados do jogo (uns 2 min): --raios=24 --voltas=2 --saida=/tmp/luz_prova

O que sai (lido por scripts/reality/view/house_light.gd, amostrado por reality_luz.gdshaderinc):
- volume.bin: grade de 25 cm sobre a casa e o quintal. Para cada camada (céu, luminárias e nove posições
  do sol), a luz média que chega em cada ponto (RGBE) e de que lado ela vem (RGBA8, com a fração da luz
  direta das luminárias que não está tapada no canal A da camada das luminárias).
- piso.bin: chão a cada 4 cm. R = quanto da luz direta das luminárias chega; G = quanto do entorno o ponto enxerga.
- volume.json: medidas da grade e a fração do dia de cada posição do sol.

Método: de cada ponto da grade saem raios em todas as direções. Onde batem, soma-se a luz direta (sol e
luminárias, com sombra) e a luz do próprio volume da volta anterior, vezes a cor da superfície. Cinco voltas
bastam para a luz ir da varanda ao fundo do corredor.
"""
import json
import multiprocessing as mp
import resource
import sys
import time
import zlib
from pathlib import Path

import numba as nb
import numpy as np

RAIZ = Path(__file__).resolve().parents[2]
CEL = 0.25
ORIGEM = np.array([-1.0, 0.0, -1.0], np.float32)
SOL_F = [0.05, 0.14, 0.25, 0.375, 0.5, 0.625, 0.75, 0.86, 0.95]      # fração do dia (set_daylight)
CAMADAS = 2 + len(SOL_F)
VOLTAS = 5
PISO = 25                                                              # pontos por metro
G: dict = {}


def sol_dir(f):
    a = np.pi * f
    v = np.array([np.cos(a), max(0.05, np.sin(a) * 1.05), 0.62])
    return (v / np.linalg.norm(v)).astype(np.float32)


@nb.njit(cache=True)
def giro(seed):
    """Rotação aleatória uniforme a partir de um inteiro."""
    np.random.seed(seed)
    q = np.random.normal(0.0, 1.0, 4)
    q /= np.sqrt((q * q).sum())
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
                     [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
                     [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])


@nb.njit(cache=True)
def direcoes(ids, base, out):
    n = base.shape[0]
    for k in range(len(ids)):
        r = giro(int(ids[k]) + 7919)
        for i in range(n):
            for c in range(3):
                out[k * n + i, c] = r[c, 0] * base[i, 0] + r[c, 1] * base[i, 1] + r[c, 2] * base[i, 2]


def fibonacci(n):
    i = np.arange(n) + 0.5
    y = 1 - 2 * i / n
    r = np.sqrt(1 - y * y)
    a = np.pi * (1 + 5 ** 0.5) * i
    return np.stack([np.cos(a) * r, y, np.sin(a) * r], 1)


@nb.njit(cache=True, fastmath=True)
def le_volume(vol, nx, ny, nz, p, n, out):
    """Luz ambiente (E/pi) em p olhando para n, de todas as camadas: out[camada, 3]."""
    fx = (p[0] + n[0] * 0.15 + 1.0) / CEL - 0.5
    fy = p[1] / CEL + n[1] * 0.15 / CEL - 0.5
    fz = (p[2] + n[2] * 0.15 + 1.0) / CEL - 0.5
    fx = min(max(fx, 0.0), nx - 1.001)
    fy = min(max(fy, 0.0), ny - 1.001)
    fz = min(max(fz, 0.0), nz - 1.001)
    ix, iy, iz = int(fx), int(fy), int(fz)
    tx, ty, tz = fx - ix, fy - iy, fz - iz
    L = vol.shape[1]
    out[:] = 0.0
    for dz in range(2):
        for dy in range(2):
            for dx in range(2):
                w = (tx if dx else 1 - tx) * (ty if dy else 1 - ty) * (tz if dz else 1 - tz)
                if w <= 0.0:
                    continue
                v = vol[((iz + dz) * ny + iy + dy) * nx + ix + dx]
                a = 2.0 * n[0]
                b = 2.0 * n[1]
                c = 2.0 * n[2]
                for l in range(L):
                    for q in range(3):
                        out[l, q] += w * (v[l, q, 0] + a * v[l, q, 1] + b * v[l, q, 2] + c * v[l, q, 3])


@nb.njit(cache=True, fastmath=True)
def soma(ids, nr, dirs, prim, tfar, ng, org, albedo, brilho, vol, dims, indireto, acc, ruins):
    """Soma o que cada raio trouxe: céu, brilho próprio e (se indireto) o volume da volta anterior."""
    L = vol.shape[1]
    amb = np.zeros((L, 3), np.float32)
    rad = np.zeros((L, 3), np.float32)
    n = np.zeros(3, np.float32)
    p = np.zeros(3, np.float32)
    for k in range(len(ids)):
        verso = 0
        for i in range(nr):
            r = k * nr + i
            d = dirs[r]
            rad[:] = 0.0
            t = prim[r]
            if t < 0:
                if not indireto and d[1] > -0.02:
                    rad[0, :] = 1.0
            else:
                l = np.sqrt(ng[r, 0] ** 2 + ng[r, 1] ** 2 + ng[r, 2] ** 2) + 1e-12
                s = 1.0 / l
                dn = (ng[r, 0] * d[0] + ng[r, 1] * d[1] + ng[r, 2] * d[2]) * s
                if dn > 0:
                    s = -s
                    if tfar[r] < 0.6:
                        verso += 1
                if indireto:
                    for c in range(3):
                        n[c] = ng[r, c] * s
                        p[c] = org[r, c] + d[c] * tfar[r]
                    le_volume(vol, dims[0], dims[1], dims[2], p, n, amb)
                    for a in range(L):
                        for c in range(3):
                            rad[a, c] = max(amb[a, c], 0.0) * albedo[t, c]
                else:
                    for c in range(3):
                        rad[1, c] = brilho[t, c]
            for a in range(L):
                for c in range(3):
                    v = rad[a, c] / nr
                    if v > 0:
                        acc[k, a, c, 0] += v
                        acc[k, a, c, 1] += v * d[0]
                        acc[k, a, c, 2] += v * d[1]
                        acc[k, a, c, 3] += v * d[2]
        ruins[k] = verso / nr


@nb.njit(cache=True, fastmath=True)
def soma_direta(camada, nr, dirs, sel, valor, acc):
    for j in range(len(sel)):
        r = sel[j]
        k = r // nr
        d = dirs[r]
        for c in range(3):
            v = valor[j, c] / nr
            acc[k, camada, c, 0] += v
            acc[k, camada, c, 1] += v * d[0]
            acc[k, camada, c, 2] += v * d[1]
            acc[k, camada, c, 3] += v * d[2]


def atenua(l, rel, dist):
    """Mesma queda de luz do Godot (light_get_omni_attenuation e o cone do spot)."""
    nd = np.clip(1 - (dist / l["alcance"]) ** 4, 0, None) ** 2
    at = nd * np.maximum(dist, 1e-3) ** -l["at"]
    if l["foco"]:
        c0 = np.cos(np.radians(l["angulo"]))
        c = np.maximum(-(rel @ np.array(l["d"], np.float32)) / np.maximum(dist, 1e-4), c0)
        at = at * (1 - np.maximum(1e-4, (1 - c) / (1 - c0)) ** l["at_ang"])
    return at


def suave(l, p, rng):
    """Fita da sanca ou difusor do embutido vistos de p: direção, distância e força por unidade de cor."""
    n = len(p)
    alvo = np.array(l["p"], np.float32) + (rng.uniform(-0.5, 0.5, (n, 1)) * np.array(l["fio"])).astype(np.float32)
    rel = alvo - p
    dist = np.linalg.norm(rel, axis=1) + 1e-5
    at = np.clip(1 - (dist / l["alcance"]) ** 4, 0, None) ** 2 * np.maximum(dist, l["perto"]) ** -l["at"]
    if l["lobulo"] > 0:
        at = at * np.clip(rel[:, 1] / dist, 0, 1) ** 0.6       # disco leitoso: quase igual para todo lado, nada para cima
    return rel / dist[:, None], dist, at


def prepara(pasta):
    d = np.fromfile(Path(pasta) / "casa.bin", np.float32, offset=4).reshape(-1, 15)
    G["V"] = d[:, :9].reshape(-1, 3, 3).copy()
    G["albedo"] = np.minimum(d[:, 9:12], 0.86).copy()
    G["brilho"] = d[:, 12:15].copy()
    G["info"] = json.loads((Path(pasta) / "casa.json").read_text())
    G["suaves"] = G["info"].get("suaves", [])
    G["luzes"] = [l for l in G["info"]["luzes"] if not l["preenche"]]


def cena():
    if "cena" not in G:
        from embreex import rtcore_scene as rs
        from embreex.mesh_construction import TriangleMesh
        G["cena"] = rs.EmbreeScene()
        TriangleMesh(G["cena"], G["V"])
    return G["cena"]


def livre(o, d, dist):
    return cena().run(o.astype(np.float32), d.astype(np.float32), dist.astype(np.float32), query="OCCLUDED") < 0


def lote(args):
    """Um punhado de pontos da grade. volta 0: céu, brilho e luz direta; depois: rebote."""
    ids, volta, nr = args
    nx, ny, nz = G["dims"]
    base = G["base"]
    vol = np.frombuffer(G["vol"], np.float32).reshape(nx * ny * nz, CAMADAS, 3, 4)
    novo = np.frombuffer(G["novo"], np.float32).reshape(vol.shape)
    ruim = np.frombuffer(G["ruim"], np.float32)
    pos = np.stack([ids % nx, ids // nx % ny, ids // (nx * ny)], 1).astype(np.float32)
    pos = ORIGEM + (pos + 0.5) * CEL
    org = np.repeat(pos, nr, 0).astype(np.float32)
    dirs = np.zeros_like(org)
    direcoes(ids, base[:nr] if nr == len(base) else fibonacci(nr), dirs)
    h = cena().run(org, dirs, output=1)
    prim, tfar, ng = h["primID"], h["tfar"], h["Ng"]
    acc = np.zeros((len(ids), CAMADAS, 3, 4), np.float32)
    ru = np.zeros(len(ids), np.float32)
    soma(ids, nr, dirs, prim, tfar, ng, org, G["albedo"], G["brilho"], vol, np.array([nx, ny, nz]), volta > 0, acc, ru)
    if volta == 0:
        ruim[ids] = ru
        ok = np.nonzero((prim >= 0) & (tfar < 80))[0]
        n = ng[ok] / (np.linalg.norm(ng[ok], axis=1)[:, None] + 1e-12)
        n[np.einsum("ij,ij->i", n, dirs[ok]) > 0] *= -1
        p = org[ok] + dirs[ok] * tfar[ok][:, None] + n * 0.004
        alb = G["albedo"][prim[ok]]
        for k, f in enumerate(SOL_F):
            s = sol_dir(f)
            ndl = n @ s
            q = np.nonzero(ndl > 0.01)[0]
            v = livre(p[q], np.tile(s, (len(q), 1)), np.full(len(q), 400.0))
            q = q[v]
            soma_direta(2 + k, nr, dirs, ok[q], (alb[q] * ndl[q][:, None]).astype(np.float32), acc)
        rng = np.random.default_rng(int(ids[0]))
        for l in G["luzes"]:
            rel = np.array(l["p"], np.float32) - p
            dist = np.linalg.norm(rel, axis=1)
            q = np.nonzero((dist < l["alcance"]) & (np.einsum("ij,ij->i", rel, n) > 0))[0]
            if len(q) == 0:
                continue
            at = atenua(l, rel[q], dist[q])
            q, at = q[at > 0.002], at[at > 0.002]
            alvo = np.array(l["p"], np.float32) + rng.normal(0, 0.05, (len(q), 3)).astype(np.float32) - p[q]
            dd = np.linalg.norm(alvo, axis=1)
            v = livre(p[q], alvo / dd[:, None], np.maximum(dd - 0.24, 0.01))
            q, at = q[v], at[v]
            ndl = np.einsum("ij,ij->i", rel[q], n[q]) / dist[q]
            soma_direta(1, nr, dirs, ok[q], (alb[q] * (ndl * at)[:, None] * np.array(l["cor"], np.float32)).astype(np.float32), acc)
        pp = p.astype(np.float32)
        for l in G["suaves"]:
            q = np.nonzero(((pp - np.array(l["p"], np.float32)) ** 2).sum(1) < l["alcance"] ** 2)[0]
            if len(q) == 0:
                continue
            d, dist, at = suave(l, pp[q], rng)
            ndl = np.einsum("ij,ij->i", d, n[q])
            m = (ndl > 0) & (at > 0.004)
            q, d, dist, at, ndl = q[m], d[m], dist[m], at[m], ndl[m]
            v = livre(pp[q], d, np.maximum(dist - 0.03, 0.005))
            q, at, ndl = q[v], at[v], ndl[v]
            soma_direta(1, nr, dirs, ok[q], (alb[q] * (ndl * at)[:, None] * np.array(l["cor"], np.float32)).astype(np.float32), acc)
            # a chegada direta no ponto da grade: não há luminária ao vivo para isto
            k = np.nonzero(((pos - np.array(l["p"], np.float32)) ** 2).sum(1) < l["alcance"] ** 2)[0]
            for _ in range(12):
                o = pos[k] + rng.uniform(-0.10, 0.10, (len(k), 3)).astype(np.float32)
                d, dist, at = suave(l, o, rng)
                f = at * livre(o, d, np.maximum(dist - 0.03, 0.005)) / 48.0       # /12 amostras, /4 da média na esfera
                e = f[:, None] * np.array(l["cor"], np.float32)
                acc[k, 1, :, 0] += e
                acc[k, 1, :, 1:] += e[:, :, None] * d[:, None, :]
        # quanto da luz direta das luminárias chega aqui, para quem olha para cima
        tot = np.zeros(len(ids))
        vis = np.zeros(len(ids))
        zona = G["zona"][np.clip(pos[:, 2].astype(int) + 1, 0, G["zona"].shape[0] - 1), np.clip(np.floor(pos[:, 0]).astype(int) + 1, 0, G["zona"].shape[1] - 1)]
        for l in G["luzes"]:
            rel = np.array(l["p"], np.float32) - pos
            dist = np.linalg.norm(rel, axis=1)
            q = np.nonzero((dist < l["alcance"]) & (rel[:, 1] > 0.02) & ((zona & int(l["mascara"])) != 0))[0]
            if len(q) == 0:
                continue
            w = atenua(l, rel[q], dist[q]) * rel[q][:, 1] / dist[q] * sum(l["cor"])
            for j in range(6):
                o = pos[q] + rng.uniform(-0.11, 0.11, (len(q), 3)).astype(np.float32)
                alvo = np.array(l["p"], np.float32) + rng.normal(0, 0.06, (len(q), 3)).astype(np.float32) - o
                dd = np.linalg.norm(alvo, axis=1)
                v = livre(o, alvo / dd[:, None], np.maximum(dd - 0.24, 0.01))
                tot[q] += w
                vis[q] += w * v
        np.frombuffer(G["vis"], np.float32)[ids] = np.where(tot > 1e-5, vis / np.maximum(tot, 1e-5), 1.0)
    novo[ids] = acc
    return len(ids)


def tapa(vol, ruim, sala, extra):
    """Pontos dentro de móvel ou parede copiam os vizinhos bons da mesma sala."""
    nx, ny, nz = G["dims"]
    v = vol.reshape(nz, ny, nx, -1)
    bom = (ruim.reshape(nz, ny, nx) < 0.22)
    e = extra.reshape(nz, ny, nx)
    for _ in range(8):
        falta = ~bom
        if not falta.any():
            break
        s = np.zeros_like(v)
        w = np.zeros(bom.shape, np.float32)
        se = np.zeros(bom.shape, np.float32)
        for ax, d in [(0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)]:
            b = np.roll(bom, d, ax)
            sl = [slice(None)] * 3
            sl[ax] = 0 if d == 1 else -1
            b[tuple(sl)] = False
            if ax != 1:
                b &= np.roll(sala, d, 0 if ax == 0 else 1)[:, None, :] == sala[:, None, :]
            s += np.roll(v, d, ax) * b[..., None]
            se += np.roll(e, d, ax) * b
            w += b
        ch = falta & (w > 0)
        v[ch] = s[ch] / w[ch][:, None]
        e[ch] = se[ch] / w[ch]
        bom |= ch


def rgbe(c):
    """Empacota no formato RGB9E5 da placa de vídeo."""
    c = np.clip(c, 0, 65408.0)
    m = c.max(-1)
    e = np.maximum(-16, np.floor(np.log2(np.maximum(m, 1e-20)))) + 16
    den = 2.0 ** (e - 24)
    mm = np.floor(m / den + 0.5)
    e = np.where(mm >= 512, e + 1, e)
    den = 2.0 ** (e - 24)
    q = np.clip(np.floor(c / den[..., None] + 0.5), 0, 511).astype(np.uint32)
    return q[..., 0] | q[..., 1] << 9 | q[..., 2] << 18 | e.astype(np.uint32) << 27


def linha_piso(z):
    """Uma faixa do chão, a 4 cm: sombra das luminárias e oclusão do entorno."""
    info = G["info"]
    W = info["W"] * PISO
    rng = np.random.default_rng(z)
    P = np.stack([(np.arange(W) + 0.5) / PISO, np.full(W, 0.022), np.full(W, (z + 0.5) / PISO)], 1).astype(np.float32)
    zona = G["zona"][z // PISO + 1, (P[:, 0]).astype(int) + 1]
    # tapete, colchonete e pista ficam um pouco acima do piso: o ponto sai de cima deles
    alto = P.copy()
    alto[:, 1] = 0.07
    h = cena().run(alto, np.tile(np.array([0, -1, 0], np.float32), (W, 1)), output=1)["tfar"]
    P[:, 1] = np.where(h < 0.075, 0.07 - h, 0.018) + 0.004
    tot = np.zeros(W)
    vis = np.zeros(W)
    for l in G["luzes"]:
        rel = np.array(l["p"], np.float32) - P
        dist = np.linalg.norm(rel, axis=1)
        q = np.nonzero((dist < l["alcance"]) & (rel[:, 1] > 0.02) & ((zona & int(l["mascara"])) != 0))[0]
        if len(q) == 0:
            continue
        w = atenua(l, rel[q], dist[q]) * rel[q][:, 1] / dist[q] * sum(l["cor"])
        m = w > 0.004
        q, w = q[m], w[m]
        for j in range(24):
            o = P[q] + np.stack([rng.uniform(-.02, .02, len(q)), np.zeros(len(q)), rng.uniform(-.02, .02, len(q))], 1).astype(np.float32)
            a = np.array(l["p"], np.float32) + (rng.normal(0, 0.09, (len(q), 3)) * [1, .2, 1]).astype(np.float32) - o
            dd = np.linalg.norm(a, axis=1)
            v = livre(o, a / dd[:, None], np.maximum(dd - 0.24, 0.01))
            tot[q] += w
            vis[q] += w * v
    n = 72
    i = (np.arange(n) + 0.5) / n
    fi = np.pi * (1 + 5 ** 0.5) * np.arange(n)
    r = np.sqrt(i)
    loc = np.stack([np.cos(fi) * r, np.sqrt(1 - i), np.sin(fi) * r], 1)
    a = rng.uniform(0, 2 * np.pi, W)
    ca, sa = np.cos(a)[:, None], np.sin(a)[:, None]
    d = np.stack([ca * loc[:, 0] - sa * loc[:, 2], np.tile(loc[:, 1], (W, 1)), sa * loc[:, 0] + ca * loc[:, 2]], 2).reshape(-1, 3).astype(np.float32)
    h = cena().run(np.repeat(P, n, 0), d, output=1)["tfar"].reshape(W, n)
    ao = np.minimum(h / 0.85, 1.0).mean(1)              # perto tapa mais do que longe
    return np.stack([np.where(tot > 1e-4, vis / np.maximum(tot, 1e-4), 1.0), ao], 1).astype(np.float32)


def suaviza(vol, sala, forca=0.5):
    """Tira o chuvisco dos raios sem passar luz de uma sala para outra."""
    nx, ny, nz = G["dims"]
    v = vol.reshape(nz, ny, nx, -1)
    for ax in (0, 1, 2):
        s = v.copy()
        w = np.ones(v.shape[:3], np.float32)
        for d in (1, -1):
            b = np.ones(v.shape[:3], bool)
            sl = [slice(None)] * 3
            sl[ax] = 0 if d == 1 else -1
            b[tuple(sl)] = False
            if ax != 1:
                b &= np.roll(sala, d, 0 if ax == 0 else 1)[:, None, :] == sala[:, None, :]
            s += np.roll(v, d, ax) * b[..., None] * forca
            w += b * forca
        v[:] = s / w[..., None]


def opcao(nome, padrao):
    return next((type(padrao)(a.split("=", 1)[1]) for a in sys.argv if a.startswith("--%s=" % nome)), padrao)


def main():
    pasta = sys.argv[1]
    nr = opcao("raios", 256)
    voltas = opcao("voltas", VOLTAS)
    t0 = time.time()
    prepara(pasta)
    info = G["info"]
    W, D = info["W"], info["D"]
    dims = [int((W + 2) / CEL), 16, int((D + 2) / CEL)]
    G["dims"] = dims
    n = dims[0] * dims[1] * dims[2]
    G["base"] = fibonacci(nr)
    letras = np.full((D + 2, W + 2), " ")
    letras[1:-1, 1:-1] = np.array([list(l) for l in info["planta"]])
    G["zona"] = np.vectorize(lambda c: info["zonas"].get(c, 1 << 15))(letras).astype(np.int64)
    # salas separadas por parede; estar, cozinha e jantar são um ambiente só, e o quintal também
    junta = {"K": "S", "J": "S", "F": "G", "P": "G", "E": "G", " ": "z"}
    fino = np.vectorize(lambda c: ord(junta.get(c, c)))(letras)
    sala = np.repeat(np.repeat(fino, 4, 0), 4, 1)
    for k, t in (("vol", n * CAMADAS * 12), ("novo", n * CAMADAS * 12), ("ruim", n), ("vis", n)):
        G[k] = mp.RawArray("f", t)
    vol = np.frombuffer(G["vol"], np.float32)
    novo = np.frombuffer(G["novo"], np.float32)
    ruim = np.frombuffer(G["ruim"], np.float32)
    vis = np.frombuffer(G["vis"], np.float32)
    total = np.zeros_like(vol)
    ids = np.arange(n, dtype=np.int64)
    np.random.default_rng(1).shuffle(ids)
    with mp.get_context("fork").Pool(opcao("nucleos", 4)) as pool:
        for volta in range(voltas):
            r = nr if volta < 2 else max(64, nr // 3)
            feitos = 0
            novo[:] = 0
            for q in pool.imap_unordered(lote, [(c, volta, r) for c in np.array_split(ids, n // 1500)]):
                feitos += q
            tapa(novo, ruim, sala, vis if volta == 0 else np.zeros(n, np.float32))
            if volta > 0:
                suaviza(novo, sala)
            vol[:] = novo
            total += novo
            print("volta %d: %.0f s, céu %.3f, lâmpadas %.3f, sol do meio-dia %.3f" % (volta, time.time() - t0, *[novo.reshape(n, CAMADAS, 3, 4)[:, c, 1, 0].mean() for c in (0, 1, 6)]), flush=True)
        piso = np.stack(pool.map(linha_piso, range(D * PISO), chunksize=8))
        for ax in (0, 1):                               # meia-luz lisa: o chuvisco dos raios vira degradê
            piso = piso * 0.5 + (np.roll(piso, 1, ax) + np.roll(piso, -1, ax)) * 0.25
        print("piso: %.0f s" % (time.time() - t0), flush=True)
    grava(total, vis, piso, sala, W, D)
    mb = lambda q: resource.getrusage(q).ru_maxrss / 1024
    print("pronto: %.0f s; memória: processo principal %.0f MB, maior ajudante %.0f MB" % (time.time() - t0, mb(resource.RUSAGE_SELF), mb(resource.RUSAGE_CHILDREN)))


def grava(total, vis, piso, sala, W, D):
    nx, ny, nz = G["dims"]
    n = nx * ny * nz
    total = total.copy()
    suaviza(total, sala, 0.35)
    v = total.reshape(n, CAMADAS, 3, 4)
    dest = Path(opcao("saida", str(RAIZ / "data/reality/luz")))
    dest.mkdir(parents=True, exist_ok=True)
    partes = []
    peso = np.array([0.2126, 0.7152, 0.0722], np.float32)
    # Image3D do Godot quer fatias em z; cada fatia é x por y
    for c in range(CAMADAS):
        l0 = v[:, c, :, 0]
        lum = l0 @ peso + 1e-7
        d = np.einsum("ijk,j->ik", v[:, c, :, 1:], peso) / lum[:, None]
        m = np.linalg.norm(d, axis=1)
        d *= np.minimum(1, 0.98 / np.maximum(m, 1e-6))[:, None]
        a = np.clip(vis, 0, 1) if c == 1 else np.ones(n)
        dirs = np.concatenate([d * 0.5 + 0.5, a[:, None]], 1)
        partes += [rgbe(l0).tobytes(), np.clip(np.round(dirs * 255), 0, 255).astype(np.uint8).tobytes()]
    bruto = b"".join(partes)
    (dest / "volume.bin").write_bytes(zlib.compress(bruto, 9))
    p8 = np.clip(np.round(piso * 255), 0, 255).astype(np.uint8)
    (dest / "piso.bin").write_bytes(zlib.compress(p8.tobytes(), 9))
    (dest / "volume.json").write_text(json.dumps({
        "_doc": "Luz calculada da casa, gerada por tools/reality/luz_assar.py a partir de luz_exportar.gd. Refaça quando mudar a planta, os móveis fixos ou as luminárias.",
        "origem": ORIGEM.tolist(), "celula": CEL, "dims": [nx, ny, nz], "camadas": CAMADAS, "sol": SOL_F,
        "piso": [W * PISO, D * PISO], "bytes": len(bruto)}, ensure_ascii=False, indent=1) + "\n")
    print("volume.bin %.1f MB (cru %.1f), piso.bin %.1f MB" % ((dest / "volume.bin").stat().st_size / 1e6, len(bruto) / 1e6, (dest / "piso.bin").stat().st_size / 1e6))


if __name__ == "__main__":
    main()
