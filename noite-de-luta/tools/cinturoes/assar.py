"""Assa os cinturões: do desenho em relevo para os arquivos que o jogo lê.

    python3 tools/cinturoes/assar.py [comum] [desenho ...] [--pc]

Sai um `data/modelagem/cinturoes/<desenho>.bin` por desenho e `comum.bin` (ambiente de reflexo, grão do
couro e riscos do metal). Com `--pc` saem os de `pc/cinturoes/`, que só o computador leva: atlas de
3072 e malha seis vezes mais densa. O formato está em `scripts/ui/belts/belt_forge.gd`.
"""
import io
import json
import math
import os
import struct
import sys
import time
import zlib
import numpy as np
import cv2
from PIL import Image
from scipy.spatial import Delaunay
import fast_simplification
import forja as f
import luz
import prova

JOGO = os.path.join(f.AQUI, "..", "..")
SAIDA = os.path.join(JOGO, "data", "modelagem", "cinturoes")
TAM = 1536                      # lado do atlas
DENSO = 1                       # quantas vezes mais triângulos
MEIA = 610.0                    # metade do couro, em mm
ALT_FAIXA = 300.0
def azulejos():
    u = TAM // 3
    return {"placa": (0, 0, 2 * u, 2 * u), "lado_a": (2 * u, 0, u, u), "lado_b": (2 * u, u, u, u), "faixa": (0, 2 * u, 3 * u, u)}


CAMADAS = ["nx", "ny", "ao", "m2", "esm", "fosco"]


# ---------------------------------------------------------------- malhas
def borda(c):
    """Contorno da silhueta em mm, com as quinas guardadas."""
    m = (c.sil > 0.5).astype(np.uint8)
    cs, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    p = max(cs, key=cv2.contourArea)[:, 0, :].astype(np.float32)
    q = cv2.approxPolyDP(p.reshape(-1, 1, 2), 0.22 * c.k, True)[:, 0, :].astype(float)
    x = (q[:, 0] + 0.5) / c.k - c.w / 2; y = c.h / 2 - (q[:, 1] + 0.5) / c.k
    pts = np.stack([x, y], 1)
    out = []
    for i in range(len(pts)):
        a = pts[i]; b = pts[(i + 1) % len(pts)]
        n = max(1, int(round(np.hypot(*(b - a)) / 2.6)))
        for j in range(n):
            out.append(a + (b - a) * j / n)
    return np.array(out)


def malha(c, tris, passo=1.3):
    """Triângulos da placa com o relevo grande de verdade; o miúdo fica no mapa.

    A beirada tem três voltas paralelas ao contorno: sem isso o chanfro sai serrilhado."""
    b = borda(c)
    z = cv2.GaussianBlur(c.alt, (0, 0), 0.75 * c.k)
    d = cv2.distanceTransform((c.sil > 0.5).astype(np.uint8), cv2.DIST_L2, 5) / c.k
    d = d.astype(np.float32)

    def le(img, q):
        u = np.clip((q[:, 0] + c.w / 2) * c.k - 0.5, 0, c.pw - 1); v = np.clip((c.h / 2 - q[:, 1]) * c.k - 0.5, 0, c.ph - 1)
        n = len(u); w = 256; h = -(-n // w)
        pu = np.zeros(w * h, np.float32); pv = np.zeros(w * h, np.float32)
        pu[:n] = u; pv[:n] = v
        return cv2.remap(img, pu.reshape(h, w), pv.reshape(h, w), cv2.INTER_LINEAR).ravel()[:n]
    liso = cv2.GaussianBlur(d, (0, 0), 1.2 * c.k)
    gx = cv2.Sobel(liso, cv2.CV_32F, 1, 0, ksize=3); gy = -cv2.Sobel(liso, cv2.CV_32F, 0, 1, ksize=3)
    n = np.stack([le(gx, b), le(gy, b)], 1)
    n /= np.maximum(1e-6, np.linalg.norm(n, axis=1))[:, None]
    fina = cv2.GaussianBlur(c.alt, (0, 0), 0.25 * c.k)
    voltas = [b]; alturas = [np.full(len(b), 0.3)]
    for e in (0.55, 1.5, 2.9):
        q = b + n * e
        # Nas quinas as voltas se cruzam; fica só quem está mesmo a essa distância da beirada.
        ok = le(d, q) > e * 0.8
        voltas.append(q[ok]); alturas.append(le(fina if e < 2 else z, q[ok]))
    gx = np.arange(-c.w / 2, c.w / 2, passo); gy = np.arange(-c.h / 2, c.h / 2, passo)
    X, Y = np.meshgrid(gx, gy)
    X[1::2] += passo / 2
    p = np.stack([X.ravel(), Y.ravel()], 1)
    p = p[le(d, p) > 2.9 + passo * 0.6]
    q = np.vstack(voltas + [p])
    zz = np.concatenate(alturas + [le(z, p)])
    t = Delaunay(q).simplices
    m = q[t].mean(1)
    t = t[le(d, m) > 0.05]
    v = np.column_stack([q, zz]).astype(np.float32)
    if len(t) > tris:
        for agg in (4, 7, 10):
            v2, t2 = fast_simplification.simplify(v, t.astype(np.int32), target_count=tris, agg=agg)
            if len(t2) < tris * 1.15:
                break
        v, t = v2, t2
    # Frente para fora (anti-horário visto de +z).
    a = v[t[:, 1]] - v[t[:, 0]]; e = v[t[:, 2]] - v[t[:, 0]]
    inv = (a[:, 0] * e[:, 1] - a[:, 1] * e[:, 0]) < 0
    t[inv] = t[inv][:, ::-1]
    return v, t


class Malha:
    """Todas as peças num só desenho. uv2 = (posição ao longo do couro, tipo + índice/64)."""
    COURO, AVESSO, METAL, PEDRA, LISO = 0, 1, 2, 3, 4

    def __init__(s):
        s.v = []; s.n = []; s.uv = []; s.u2 = []; s.i = []; s.q = 0

    def poe(s, v, n, uv, s0, tipo, tri):
        k = len(v)
        s.v.append(np.asarray(v, np.float32)); s.n.append(np.asarray(n, np.float32)); s.uv.append(np.asarray(uv, np.float32))
        s0 = np.broadcast_to(np.asarray(s0, np.float32), (k,)); tipo = np.broadcast_to(np.asarray(tipo, np.float32), (k,))
        s.u2.append(np.stack([s0, tipo], 1)); s.i.append(np.asarray(tri, np.int32) + s.q)
        s.q += k

    def placa(s, c, azulejo, s0, tris, z0):
        x0, y0, w, h = azulejos()[azulejo]
        v, t = malha(c, tris)
        u = (v[:, 0] + c.w / 2) / c.w; r = (c.h / 2 - v[:, 1]) / c.h
        m = 1.0  # um ponto de folga para o filtro não buscar o azulejo vizinho
        uv = np.stack([(x0 + np.clip(u * w, m, w - m)) / TAM, (y0 + np.clip(r * h, m, h - m)) / TAM], 1)
        v = v.copy(); v[:, 2] += z0
        n = np.tile([0, 0, 1.0], (len(v), 1))
        s.poe(v, n, uv, s0, s.METAL, t)
        for i, g in enumerate(c.pedras):
            s.pedra(g[0], g[1], g[2], s0, z0 + s.altura(c, g), g[3] if len(g) > 3 else 0, i)

    @staticmethod
    def altura(c, g):
        i = int((c.h / 2 - g[1]) * c.k); j = int((g[0] + c.w / 2) * c.k)
        r = max(1, int(g[2] * 1.15 * c.k))
        anel = []
        for a in np.linspace(0, 2 * np.pi, 12, endpoint=False):
            ii = min(c.ph - 1, max(0, i + int(r * np.sin(a)))); jj = min(c.pw - 1, max(0, j + int(r * np.cos(a))))
            anel.append(c.alt[ii, jj])
        return float(np.median(anel)) - g[2] * 0.20

    def pedra(s, x, y, r, s0, z, tipo, idx):
        """Lapidação redonda: mesa e coroa. As facetas finas o shader desenha."""
        m = 9 if DENSO == 1 else 16
        a = np.arange(m) / m * 2 * np.pi + 0.3
        e0 = np.stack([np.cos(a) * r, np.sin(a) * r, np.zeros(m)], 1)
        e1 = np.stack([np.cos(a) * r * 0.84, np.sin(a) * r * 0.84, np.full(m, r * 0.30)], 1)
        e2 = np.stack([np.cos(a) * r * 0.52, np.sin(a) * r * 0.52, np.full(m, r * 0.46)], 1)
        v = np.vstack([e0, e1, e2, [[0, 0, r * 0.47]]])
        n = np.vstack([e0 / r * 0.95 + [0, 0, 0.3], e1 / r * 0.7 + [0, 0, 0.7], e2 / r * 0.35 + [0, 0, 0.95], [[0, 0, 1]]])
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t = []
        for i in range(m):
            j = (i + 1) % m
            t += [(i, j, m + i), (j, m + j, m + i), (m + i, m + j, 2 * m + i), (m + j, 2 * m + j, 2 * m + i), (2 * m + i, 2 * m + j, 3 * m)]
        uv = v[:, :2] / r
        s.poe(v + [x, y, z], n, uv, s0, s.PEDRA + (tipo * 32 + idx % 32) / 64.0 * 0.999, t)

    def rebite(s, sx, y, r, z):
        """Botão de pressão do couro: uma calota com aro."""
        m = 9 if DENSO == 1 else 24
        per = [(1.0, 0.0, 0.25), (0.86, 0.33, 0.8), (0.55, 0.56, 0.9)] if DENSO == 1 else [(1.0, 0.0, 0.2), (0.98, 0.20, 0.3), (0.84, 0.34, 0.9), (0.74, 0.34, 0.75), (0.60, 0.50, 0.85), (0.32, 0.64, 0.97)]
        a = np.arange(m) / m * 2 * np.pi
        v = []; n = []
        for k, h, nz in per:
            nr = math.sqrt(max(0, 1 - nz * nz))
            v.append(np.stack([np.cos(a) * r * k, np.sin(a) * r * k, np.full(m, r * h)], 1))
            n.append(np.stack([np.cos(a) * nr, np.sin(a) * nr, np.full(m, nz)], 1))
        v = np.vstack(v + [[[0, 0, r * 0.68]]]); n = np.vstack(n + [[[0, 0, 1.0]]])
        t = []
        for l in range(len(per) - 1):
            for i in range(m):
                j = (i + 1) % m
                t += [(l * m + i, l * m + j, (l + 1) * m + i), (l * m + j, (l + 1) * m + j, (l + 1) * m + i)]
        l = len(per) - 1
        for i in range(m):
            t.append((l * m + i, l * m + (i + 1) % m, len(per) * m))
        s.poe(v + [0, y, z], n, v[:, :2] / r, sx, s.LISO, t)

    def faixa(s, topo, base, meia, n=89, esp=3.6):
        n = n if DENSO == 1 else 241
        # O couro: frente, avesso e as duas beiradas. `topo` e `base` em mm para cada |s|.
        t = np.linspace(-1, 1, n)
        ss = np.sign(t) * (np.abs(t) ** 0.94) * (meia - 0.2)
        cols = np.array([0.0, 0.022, 0.075, 0.24, 0.5, 0.76, 0.925, 0.978, 1.0])
        zf = np.array([0.12, 0.72, 1.0, 1.0, 1.0, 1.0, 1.0, 0.72, 0.12]) * esp / 2
        nf = np.array([-0.95, -0.55, -0.1, 0, 0, 0, 0.1, 0.55, 0.95])
        x0, y0, w, h = azulejos()["faixa"]
        V = []; N = []; U = []; S = []
        for a in ss:
            tp, bs = topo(abs(a)), base(abs(a))
            y = bs + (tp - bs) * cols
            V.append(np.stack([np.zeros(9), y, zf], 1))
            N.append(np.stack([np.zeros(9), nf, np.sqrt(1 - nf ** 2)], 1))
            U.append(np.stack([np.full(9, (x0 + 1 + abs(a) / MEIA * (w - 2)) / TAM), (y0 + np.clip((ALT_FAIXA / 2 - y) / ALT_FAIXA * h, 1, h - 1)) / TAM], 1))
            S.append(np.full(9, a))
        T = []
        for i in range(n - 1):
            for j in range(8):
                a = i * 9 + j; b = a + 9
                T += [(a, b, a + 1), (b, b + 1, a + 1)]
        s.poe(np.vstack(V), np.vstack(N), np.vstack(U), np.concatenate(S), s.COURO, T)
        # Avesso
        V = []; N = []; U = []; S = []
        cb = np.array([0.0, 0.03, 0.5, 0.97, 1.0]); zb = np.array([0.12, -0.8, -1.0, -0.8, 0.12]) * esp / 2
        nb = np.array([-0.95, -0.45, 0, 0.45, 0.95])
        for a in ss:
            tp, bs = topo(abs(a)), base(abs(a))
            y = bs + (tp - bs) * cb
            V.append(np.stack([np.zeros(5), y, zb], 1)); N.append(np.stack([np.zeros(5), nb, -np.sqrt(1 - nb ** 2)], 1))
            U.append(np.stack([np.full(5, a / 60.0), y / 60.0], 1)); S.append(np.full(5, a))
        T = []
        for i in range(n - 1):
            for j in range(4):
                a = i * 5 + j; b = a + 5
                T += [(a, a + 1, b), (b, a + 1, b + 1)]
        s.poe(np.vstack(V), np.vstack(N), np.vstack(U), np.concatenate(S), s.AVESSO, T)

    def bytes(s):
        v = np.round(np.vstack(s.v) * 32) / 32
        n = np.round(np.vstack(s.n) * 128) / 128
        uv = np.round(np.vstack(s.uv) * 8192) / 8192
        u2 = np.vstack(s.u2); u2[:, 0] = np.round(u2[:, 0] * 16) / 16
        i = np.vstack(s.i)[:, ::-1].ravel()      # o Godot quer a frente em sentido horário
        return [v.astype("<f4").tobytes(), n.astype("<f4").tobytes(), uv.astype("<f4").tobytes(), u2.astype("<f4").tobytes(), i.astype("<i4").tobytes()], len(v), len(i)


# ---------------------------------------------------------------- atlas
def atlas(pecas):
    """As seis camadas em tons de cinza, cada uma do tamanho do atlas."""
    out = [np.full((TAM, TAM), {"nx": 128, "ny": 128, "ao": 255}.get(k, 0), np.uint8) for k in CAMADAS]
    for nome, c in pecas.items():
        if c is None:
            continue
        x, y, w, h = azulejos()[nome]
        m = prova.mapas(c, (w, h))
        for i, k in enumerate(CAMADAS):
            a = m[k]
            a = np.clip(a * 127 + 128, 1, 255) if k in ("nx", "ny") else np.clip(a, 0, 1) * 255
            out[i][y:y + h, x:x + w] = np.round(a).astype(np.uint8)
    return out


def webp(img, q):
    b = io.BytesIO()
    Image.fromarray(img).convert("RGB").save(b, "WEBP", quality=q, method=6)
    return b.getvalue()


def grava(nome, meta, blocos, pasta=None):
    """CINT + cabeçalho JSON + blocos. Cada bloco diz se está comprimido (zlib) ou pronto (webp)."""
    pasta = pasta or SAIDA
    os.makedirs(pasta, exist_ok=True)
    corpo = b""; lista = []
    for k, dado, modo in blocos:
        d = zlib.compress(dado, 9) if modo == "z" else dado
        lista.append({"n": k, "em": len(corpo), "tam": len(d), "cru": len(dado), "z": modo == "z"})
        corpo += d
    meta = dict(meta, blocos=lista)
    j = json.dumps(meta, separators=(",", ":"), ensure_ascii=False).encode()
    p = os.path.join(pasta, nome + ".bin")
    open(p, "wb").write(b"CINT" + struct.pack("<I", len(j)) + j + corpo)
    return os.path.getsize(p)


def assa(nome):
    global TAM
    import desenhos
    t0 = time.time()
    if DENSO == 1:
        TAM = 1536 if nome in desenhos.GRANDES else 1152
    d = desenhos.TODOS[nome]()
    m = Malha()
    fx = d["faixa"]
    m.faixa(fx["topo"], fx["base"], fx["meia"])
    z0 = 2.0
    m.placa(d["placa"], "placa", 0.0, d.get("tris", 5200) * DENSO, z0)
    for s0, az in d["lados"]:
        m.placa(d[az], az, s0, 900 * DENSO, z0)
    for sx, y, r in fx["rebites"]:
        for sg in (-1, 1):
            m.rebite(sg * sx, y, r, 1.6)
    bl, nv, ni = m.bytes()
    img = atlas({"placa": d["placa"], "lado_a": d.get("lado_a"), "lado_b": d.get("lado_b"), "faixa": fx["campo"]})
    # A inclinação é o que o olho vê no metal; máscaras aguentam mais compressão.
    w = [webp(a, {"nx": 84, "ny": 84, "ao": 72, "fosco": 60}.get(k, 60)) for k, a in zip(CAMADAS, img)]
    meta = {"v": 1, "nome": nome, "verts": nv, "inds": ni, "tam": TAM, "camadas": CAMADAS, "meia": fx["meia"], "curva": d.get("curva", 250.0),
            "largura": d["placa"].w, "altura": d["placa"].h, "marcas": d["marcas"],
            "azulejos": {k: [v / TAM for v in r] for k, r in azulejos().items()}, "campos": {k: [d[k].w, d[k].h] for k in ("placa", "lado_a", "lado_b") if d.get(k) is not None}}
    n = grava(nome, meta, [("v", bl[0], "z"), ("n", bl[1], "z"), ("uv", bl[2], "z"), ("u2", bl[3], "z"), ("i", bl[4], "z")] + [(f"c{i}", x, "") for i, x in enumerate(w)])
    print(f"{nome}: {nv} vértices, {ni // 3} triângulos, atlas {sum(map(len, w)) // 1024} KB, arquivo {n // 1024} KB, {time.time() - t0:.1f} s")
    return img


# ---------------------------------------------------------------- comum
def rgbe(c):
    """RGB com expoente comum, 9-9-9-5 bits: cabe a luz forte em 4 bytes por ponto."""
    c = np.clip(c, 0, 65408.0)
    mx = np.maximum(c.max(-1), 1e-9)
    e = np.maximum(-16, np.floor(np.log2(mx))) + 1 + 15
    den = np.exp2(e - 15 - 9)
    up = np.floor(mx / den + 0.5) == 512
    den = np.where(up, den * 2, den); e = np.where(up, e + 1, e)
    q = np.floor(c / den[..., None] + 0.5).astype(np.uint32)
    return (q[..., 0] | (q[..., 1] << 9) | (q[..., 2] << 18) | (e.astype(np.uint32) << 27)).astype("<u4")


def couro(n=512):
    """Grão de couro que se repete sem emenda: ilhotas de tamanhos variados e poros."""
    rng = np.random.default_rng(11)
    pts = []
    for i in range(46):
        for j in range(46):
            pts.append(((i + rng.uniform(-0.42, 0.42)) / 46, (j + rng.uniform(-0.42, 0.42)) / 46))
    p = np.array(pts) % 1.0
    g = (np.arange(n) + 0.5) / n
    X, Y = np.meshgrid(g, g)
    from scipy.spatial import cKDTree
    q = np.vstack([p + [dx, dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    d, _ = cKDTree(q).query(np.stack([X.ravel(), Y.ravel()], 1), k=2)
    sulco = (d[:, 1] - d[:, 0]).reshape(n, n) * 46
    h = f.redondo(sulco / 0.55)
    z = rng.standard_normal((n, n)).astype(np.float32)
    z = cv2.GaussianBlur(np.tile(z, (3, 3)), (0, 0), 1.2)[n:2 * n, n:2 * n]
    h = h + 0.10 * z / z.std()
    t = np.tile(h.astype(np.float32), (3, 3))
    t = cv2.GaussianBlur(t, (0, 0), 0.9)
    gx = (cv2.Sobel(t, cv2.CV_32F, 1, 0, ksize=3) / 8)[n:2 * n, n:2 * n]; gy = (-cv2.Sobel(t, cv2.CV_32F, 0, 1, ksize=3) / 8)[n:2 * n, n:2 * n]
    k = 0.42 / max(gx.std(), gy.std()) / 2.2
    return np.stack([np.clip(-gx * k * 127 + 128, 0, 255), np.clip(-gy * k * 127 + 128, 0, 255), np.clip(t[n:2 * n, n:2 * n] / 1.25, 0, 1) * 255], -1).astype(np.uint8)


def riscos(n=512):
    """R = riscos finos do polimento, G = manchas de dedo, B = granulado."""
    rng = np.random.default_rng(23)
    r = np.zeros((n * 3, n * 3), np.uint8)
    for _ in range(1500):
        x, y = rng.uniform(n, 2 * n, 2); a = rng.normal(0.25, 0.5) if rng.random() < 0.7 else rng.uniform(0, np.pi)
        l = rng.exponential(70) + 12
        for dx in (-n, 0, n):
            for dy in (-n, 0, n):
                p0 = (int((x + dx) * 16), int((y + dy) * 16)); p1 = (int((x + dx + math.cos(a) * l) * 16), int((y + dy + math.sin(a) * l) * 16))
                cv2.line(r, p0, p1, int(rng.uniform(30, 190)), 1, cv2.LINE_AA, 4)
    r = r[n:2 * n, n:2 * n]
    z = np.zeros((n, n), np.float32)
    for s, k in ((40, 1.0), (18, 0.5), (8, 0.25)):
        w = cv2.GaussianBlur(np.tile(rng.standard_normal((n, n)).astype(np.float32), (3, 3)), (0, 0), s)[n:2 * n, n:2 * n]
        z += k * w / w.std()
    g = np.clip(0.5 + z * 0.17, 0, 1) * 255
    b = cv2.GaussianBlur(np.tile(rng.standard_normal((n, n)).astype(np.float32), (3, 3)), (0, 0), 0.8)[n:2 * n, n:2 * n]
    return np.stack([r, g, np.clip(0.5 + b / b.std() * 0.2, 0, 1) * 255], -1).astype(np.uint8)


def comum():
    bl = []
    for nome, fn in (("estudio", luz.estudio), ("arena", luz.arena)):
        nv = luz.niveis(fn())
        dado = b"".join(rgbe(m).tobytes() for m in nv)
        # O Godot pede a pirâmide até 1 x 1.
        w, h = nv[-1].shape[1], nv[-1].shape[0]
        ult = nv[-1]
        while w > 1 or h > 1:
            w = max(1, w // 2); h = max(1, h // 2)
            ult = cv2.resize(ult, (w, h), interpolation=cv2.INTER_AREA).reshape(h, w, 3)
            dado += rgbe(ult).tobytes()
        bl.append((nome, dado, "z"))
    for nome, img in (("couro", couro()), ("riscos", riscos())):
        b = io.BytesIO(); Image.fromarray(img).save(b, "WEBP", quality=90, method=6)
        bl.append((nome, b.getvalue(), ""))
    n = grava("comum", {"v": 1, "amb": [luz.W, luz.H, luz.NIVEIS]}, bl)
    print("comum:", n // 1024, "KB")


if __name__ == "__main__":
    import desenhos
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--pc" in sys.argv:
        TAM = 3072; DENSO = 6; f.ESCALA = 1.75
        SAIDA = os.path.join(JOGO, "pc", "cinturoes")
    for n in args or (["comum"] + list(desenhos.TODOS)):
        if n == "comum":
            comum()
        else:
            img = assa(n)
            if os.environ.get("CINTUROES_VER"):
                cv2.imwrite(os.path.join(os.environ["CINTUROES_VER"], f"atlas_{n}.png"), np.vstack([np.hstack(img[:3]), np.hstack(img[3:])]))
