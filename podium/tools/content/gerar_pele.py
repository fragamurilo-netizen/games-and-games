#!/usr/bin/env python3
"""Mapas da pele, feitos a partir do corpo esculpido (Blender Studio, CC0) e de ruído. Nada vem de foto.

- pele_relevo_m.png e pele_relevo_f.png (2048): R, G relevo do esculpido sobre a malha do jogo (músculo, tendão, clavícula,
  dobras do rosto); B oclusão (órbita, narina, orelha, axila); A curvatura (0,5 = plano; claro = saliência, escuro = sulco).
- pele_zonas.png (1024): R sangue (bochecha, nariz, orelha, juntas), G melanina (olheira, cotovelo, joelho; palma clara),
  B tamanho do poro, A oleosidade. 0,5 = neutro em R e G.
- ../../texturas/pele_fina.png (1024, repete): R, G relevo de poros e linhas finas; B altura; A aspereza.

Uso: python3 tools/content/gerar_pele.py PASTA_DO_ESCULPIDO PASTA_DO_ENCAIXE
(as duas pastas de exporta_esculpido.py e gerar_anatomia.py). Precisa de numpy, scipy, pillow, trimesh e embreex."""
import json
import os
import sys

import numpy as np
import trimesh
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

import gerar_anatomia as ga

D = ga.D
ESC, ENC = sys.argv[1], sys.argv[2]
SO = sys.argv[3] if len(sys.argv) > 3 else "relevo,zonas,fina"
pele = ga.malha["partes"]["pele"]
V, UV = np.array(pele["v"]), np.array(pele["uv"]).reshape(-1, 2)
T = np.array(pele["tri"]).reshape(-1, 3)


def fino():
    d = json.load(open(D + "rosto_fino.json"))
    b = open(D + "rosto_fino.bin", "rb").read()
    le = lambda k, t: np.frombuffer(b[d[k][0]:d[k][0] + d[k][1]], t)
    ini, idx, pes = le("ini", "<i4"), le("idx", "<i4"), le("pes", "<f4")
    dono = np.repeat(np.arange(d["n"]), np.diff(ini))
    pais, pw = le("pais", "<i4").reshape(-1, 4), le("pesos", "<f4").reshape(-1, 4)
    return dict(n=d["n"], dono=dono, idx=idx, pes=pes, pais=pais, pw=pw, tri=le("tri", "<i4").reshape(-1, 3), solda=le("solda", "<i4"), faces=le("faces", "<i4"))


F = fino()


def malha_do_jogo(p):
    """Malha que o jogo desenha: corpo da base e cabeça subdividida. Devolve pontos, normais, uv e triângulos."""
    pf = np.zeros((F["n"], 3))
    np.add.at(pf, F["dono"], p[F["idx"]] * F["pes"][:, None])
    nb = ga.normais(p, ga.TRI)[V]
    ns = np.zeros((F["solda"].max() + 1, 3))
    f = np.cross(pf[F["tri"][:, 1]] - pf[F["tri"][:, 0]], pf[F["tri"][:, 2]] - pf[F["tri"][:, 0]])
    for k in range(3):
        np.add.at(ns, F["solda"][F["tri"][:, k]], f)
    ns = ns[F["solda"]]
    ns /= np.maximum(np.linalg.norm(ns, axis=1, keepdims=True), 1e-12)
    uf = (UV[F["pais"]] * F["pw"][..., None]).sum(1)
    fica = np.ones(len(T) // 2, bool)
    fica[F["faces"]] = False
    t = T.reshape(-1, 2, 3)[fica].reshape(-1, 3)
    return np.r_[p[V], pf], np.r_[nb, ns], np.r_[UV, uf], np.r_[t, F["tri"] + len(V)]


def desenha(uv, tri, n):
    """Em cada ponto da textura: triângulo e pesos (v da textura para baixo)."""
    px = np.stack([uv[:, 0] * n - 0.5, (1 - uv[:, 1]) * n - 0.5], 1)
    qt, qw = np.full((n, n), -1, np.int32), np.zeros((n, n, 3), np.float32)
    for i, t in enumerate(tri):
        a, b, c = px[t]
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        x0, x1 = max(0, int(min(a[0], b[0], c[0]))), min(n - 1, int(max(a[0], b[0], c[0])) + 1)
        y0, y1 = max(0, int(min(a[1], b[1], c[1]))), min(n - 1, int(max(a[1], b[1], c[1])) + 1)
        x, y = np.arange(x0, x1 + 1)[None], np.arange(y0, y1 + 1)[:, None]
        w0 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / d
        w1 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / d
        w2 = 1 - w0 - w1
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        qt[y0:y1 + 1, x0:x1 + 1][m] = i
        qw[y0:y1 + 1, x0:x1 + 1][m] = np.stack([w0, w1, w2], -1)[m]
    return qt, qw


def sangra(img, ok):
    """Estende a cor para fora das ilhas, para a emenda não aparecer de longe."""
    i = distance_transform_edt(~ok, return_distances=False, return_indices=True)
    return img[i[0], i[1]]


def grava(nome, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(nome, compress_level=6)
    print(os.path.basename(nome), os.path.getsize(nome) // 1024, "KB")


def u3(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-12)


def relevo(sexo, sai, n=2048):
    enc = np.load(os.path.join(ENC, "enc_%s.npz" % sexo))
    k, off = float(enc["k"]), enc["off"]
    p, nn, uv, tri = malha_do_jogo((enc["V"] - off) / k)
    e = np.load(os.path.join(ESC, "%s_3.npz" % sexo))
    ev, et = e["V"].astype(float), e["T"]
    en = ga.normais(ev, et)
    # curvatura do esculpido, na escala de meio centímetro
    ar = np.unique(np.sort(np.vstack([et[:, [0, 1]], et[:, [1, 2]], et[:, [2, 0]]]), 1), axis=0)
    c, q = np.zeros(len(ev)), np.zeros(len(ev))
    d = ev[ar[:, 1]] - ev[ar[:, 0]]
    l2 = np.maximum((d * d).sum(1), 1e-12)
    np.add.at(c, ar[:, 0], (d * en[ar[:, 0]]).sum(1) / l2)
    np.add.at(c, ar[:, 1], -(d * en[ar[:, 1]]).sum(1) / l2)
    np.add.at(q, ar.ravel(), 1)
    c /= q
    for _ in range(6):
        s, w = c.copy(), np.ones(len(ev))
        np.add.at(s, ar[:, 0], c[ar[:, 1]])
        np.add.at(s, ar[:, 1], c[ar[:, 0]])
        np.add.at(w, ar.ravel(), 1)
        c = s / w
    # oclusão: raios curtos (9 cm) contra o esculpido
    cena = trimesh.Trimesh(*[np.load(os.path.join(ESC, "%s_2.npz" % sexo))[x] for x in "VT"], process=False)
    raio = trimesh.ray.ray_pyembree.RayMeshIntersector(cena)
    r = 48
    g = (np.arange(r) + 0.5) / r
    fi = np.arange(r) * 2.39996
    dirs = np.stack([np.cos(fi) * np.sqrt(g), np.sin(fi) * np.sqrt(g), np.sqrt(1 - g)], 1)
    a = u3(np.cross(nn, np.where(np.abs(nn[:, :1]) > 0.8, [[0, 1.0, 0]], [[1.0, 0, 0]])))
    b = np.cross(nn, a)
    ao = np.zeros(len(p))
    for z in dirs:
        w = a * z[0] + b * z[1] + nn * z[2]
        loc, ir, _ = raio.intersects_location(p + nn * 0.0022, w, multiple_hits=False)
        dist = np.full(len(p), 9.0)
        dist[ir] = np.linalg.norm(loc - p[ir], axis=1)
        ao += np.clip(dist / 0.09, 0, 1) ** 0.7 / r
    qt, qw = desenha(uv, tri, n)
    ok = qt >= 0
    t, w = tri[qt[ok]], qw[ok][..., None]
    w = w / w.sum(1, keepdims=True)
    pp, pn = (p[t] * w).sum(1), u3((nn[t] * w).sum(1))
    _, i = cKDTree(ev).query(pp, k=8, workers=-1)
    peso = np.exp(-(np.linalg.norm(ev[i] - pp[:, None], axis=2) / 0.0013) ** 2) * ((en[i] * pn[:, None]).sum(2) > 0.35) + 1e-9
    ns = u3((en[i] * peso[..., None]).sum(1))
    cv = (c[i] * peso).sum(1) / peso.sum(1)
    longe = np.linalg.norm(ev[i[:, 0]] - pp, axis=1)
    fia = np.clip((0.0075 - longe) / 0.0035, 0, 1) * np.clip(((ns * pn).sum(1) - 0.45) / 0.3, 0, 1)
    # mão e pé continuam os do MakeHuman: sem relevo emprestado
    ext = (ga.PESO * np.isin(ga.OSSO, [8, 12, 15, 18, 28, 29] + list(range(30, 60)))).sum(1)
    ev_ = np.r_[ext[V], (ext[V][F["pais"]] * F["pw"]).sum(1)]
    mao = np.clip((ev_[t] * w[..., 0]).sum(1) * 1.6, 0, 1)
    fia *= 1 - mao
    # a oclusão vale inteira na cabeça, pela metade no corpo (que se mexe) e nada na mão e no pé
    cab = np.clip((pp[:, 1] - 1.40) / 0.06, 0, 1)
    ns = u3(pn + (ns - pn) * fia[:, None])
    # base de relief() em athlete_light.gdshaderinc: cotangente de u e de v
    d1, d2 = p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]
    u1, u2 = uv[t[:, 1]] - uv[t[:, 0]], uv[t[:, 2]] - uv[t[:, 0]]
    c2, c1 = np.cross(d2, pn), np.cross(pn, d1)
    det = np.sign((np.cross(d1, d2) * pn).sum(1))[:, None]
    X, Y = (c2 * u1[:, :1] + c1 * u2[:, :1]) * det, (c2 * u1[:, 1:] + c1 * u2[:, 1:]) * det
    m = np.maximum(np.maximum((X * X).sum(1), (Y * Y).sum(1)), 1e-24) ** -0.5
    X, Y = X * m[:, None], Y * m[:, None]
    alvo = ns / np.maximum((ns * pn).sum(1), 0.3)[:, None] - pn
    xx, xy, yy = (X * X).sum(1), (X * Y).sum(1), (Y * Y).sum(1)
    ax, ay = (alvo * X).sum(1), (alvo * Y).sum(1)
    den = np.maximum(xx * yy - xy * xy, 1e-6)
    qx, qy = (ax * yy - ay * xy) / den, (ay * xx - ax * xy) / den
    out = np.zeros((n, n, 4))
    out[ok] = np.stack([qx * 0.5 + 0.5, qy * 0.5 + 0.5, 1 - (1 - (ao[t] * w[..., 0]).sum(1)) * (0.45 + 0.55 * cab) * (1 - mao), 0.5 - cv / 160 * (1 - mao)], 1)
    out = sangra(out, ok)
    out[..., :2] = gaussian_filter(out[..., :2], (0.8, 0.8, 0))
    print(sexo, "relevo médio", np.abs(np.stack([qx, qy])).mean().round(3), "oclusão", np.percentile(ao, [1, 10, 50]).round(2), "curvatura", np.percentile(cv, [2, 50, 98]).round(1))
    grava(D + sai, out)


def banda(n, lo, hi, seed):
    f = np.fft.fft2(np.random.default_rng(seed).standard_normal((n, n)))
    k = np.fft.fftfreq(n) * n
    d = np.hypot(*np.meshgrid(k, k)) + 1e-9
    x = np.real(np.fft.ifft2(f * np.exp(-(np.log(d / np.sqrt(lo * hi)) / np.log(np.sqrt(hi / lo) + 0.05)) ** 2)))
    return x / x.std()


def ruido3(p, freq, seed):
    """Ruído de valor suave no espaço do corpo: não tem emenda de textura."""
    q = p * freq + 100
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    o = 0
    for c in range(8):
        b = np.array([c & 1, c >> 1 & 1, c >> 2])
        h = i + b
        v = np.sin((h * [127.1, 311.7, 74.7]).sum(1) + seed * 17.3) * 43758.5453
        o = o + (v - np.floor(v)) * np.prod(np.where(b, f, 1 - f), 1)
    return o * 2 - 1


def zonas(n=1024):
    enc = np.load(os.path.join(ENC, "enc_male.npz"))
    p0 = (enc["V"] - enc["off"]) / float(enc["k"])
    p, nn, uv, tri = malha_do_jogo(p0)
    qt, qw = desenha(uv, tri, n)
    ok = qt >= 0
    t, w = tri[qt[ok]], qw[ok][..., None]
    x, nx = (p[t] * w).sum(1), u3((nn[t] * w).sum(1))
    j = {k: p0[np.array(v)].mean(0) for k, v in ga.malha["juntas"].items()}
    lx = x * [1, 1, 1]
    lx[:, 0] = np.abs(x[:, 0])

    def bola(c, r):
        return np.exp(-(((lx - np.array(c)) / np.array(r)) ** 2).sum(1))
    sangue = 0.95 * bola((0.044, 1.545, 0.115), (0.022, 0.017, 0.035)) + 0.75 * bola((0, 1.540, 0.158), (0.017, 0.013, 0.016)) \
        + 0.55 * bola((0.018, 1.535, 0.140), (0.007, 0.008, 0.012)) + 0.9 * bola((0.080, 1.553, 0.030), (0.014, 0.036, 0.026)) \
        + 0.35 * bola((0, 1.476, 0.140), (0.020, 0.012, 0.03)) + 0.5 * bola((0.032, 1.566, 0.125), (0.022, 0.008, 0.02)) \
        - 0.35 * bola((0, 1.615, 0.130), (0.050, 0.028, 0.05)) + 0.25 * bola((0, 1.36, 0.08), (0.10, 0.07, 0.08))
    mel = 0.55 * bola((0.032, 1.562, 0.125), (0.022, 0.010, 0.02)) + 0.40 * bola((0.030, 1.584, 0.125), (0.022, 0.007, 0.02)) \
        + 0.25 * bola((0, 1.505, 0.145), (0.034, 0.024, 0.03)) + 0.20 * bola((0, 1.615, 0.130), (0.060, 0.035, 0.05)) - 0.15 * bola((0.044, 1.545, 0.115), (0.022, 0.02, 0.035))
    poro = 0.30 + 0.60 * bola((0, 1.545, 0.150), (0.020, 0.022, 0.03)) + 0.55 * bola((0.030, 1.545, 0.130), (0.020, 0.020, 0.03)) + 0.3 * bola((0, 1.60, 0.14), (0.045, 0.028, 0.04)) \
        + 0.35 * bola((0, 1.478, 0.140), (0.022, 0.014, 0.03)) - 0.35 * bola((0.033, 1.572, 0.125), (0.020, 0.012, 0.02))
    oleo = 0.25 + 0.65 * bola((0, 1.615, 0.135), (0.036, 0.026, 0.04)) + 0.8 * bola((0, 1.545, 0.158), (0.013, 0.026, 0.03)) + 0.35 * bola((0, 1.478, 0.145), (0.015, 0.010, 0.03)) \
        + 0.35 * bola((0.050, 1.555, 0.11), (0.018, 0.010, 0.04))
    for s, sd in ((1, "l"), (-1, "r")):
        for nome, r, sg, ml in (("elbow", 0.034, 0.7, 0.8), ("knee", 0.050, 0.55, 0.6), ("ankle", 0.04, 0.35, 0.3)):
            c = j[sd + "-" + nome]
            tras = -nx[:, 2] if nome == "elbow" else nx[:, 2]
            g = np.exp(-(np.linalg.norm(x - c, axis=1) / r) ** 2 * 0.6) * np.clip(tras * 1.4 + 0.1, 0, 1)
            sangue, mel = sangue + sg * g, mel + ml * g
        # mão: palma clara e corada, nós dos dedos mais escuros
        ao_longo = u3(j[sd + "-finger-3-1"] - j[sd + "-hand"])
        palma = u3(np.cross(j[sd + "-finger-2-1"] - j[sd + "-finger-5-1"], ao_longo))
        if (palma * (j[sd + "-finger-3-4"] - j[sd + "-finger-3-1"])).sum() < 0:
            palma = -palma
        ext = (ga.PESO * np.isin(ga.OSSO, [8] + list(range(30, 45)) if s == 1 else [12] + list(range(45, 60)))).sum(1)
        ev = np.r_[ext[V], (ext[V][F["pais"]] * F["pw"]).sum(1)]
        ma = np.clip((ev[t] * w[..., 0]).sum(1) * 1.5 - 0.4, 0, 1)
        dentro = ma * np.clip((nx * palma).sum(1) * 1.8 + 0.35, 0, 1)
        sangue, mel = sangue + 0.65 * dentro, mel - 2.0 * dentro
        for f in range(1, 6):
            for g_ in (1, 2, 3):
                c = j.get("%s-finger-%d-%d" % (sd, f, g_))
                if c is not None:
                    g = np.exp(-(np.linalg.norm(x - c, axis=1) / 0.011) ** 2) * (ma - dentro).clip(0, 1)
                    sangue, mel = sangue + 0.6 * g, mel + 0.7 * g
        pe = np.clip((np.array([0, 0.012, 0])[1] - x[:, 1]) / 0.012, 0, 1) * np.clip(-nx[:, 1] * 1.5, 0, 1) * (np.sign(x[:, 0]) == s)
        sangue, mel = sangue + 0.6 * pe, mel - 1.8 * pe
    # manchas largas e médias, como em pele de verdade
    sangue = sangue + 0.16 * ruido3(x, 38, 1) + 0.13 * ruido3(x, 95, 2) + 0.12 * ruido3(x, 260, 3)
    mel = mel + 0.12 * ruido3(x, 22, 4) + 0.11 * ruido3(x, 70, 5) + 0.13 * ruido3(x, 210, 6) + 0.09 * ruido3(x, 430, 7)
    out = np.zeros((n, n, 4))
    out[ok] = np.stack([0.5 + 0.32 * sangue, 0.5 + 0.22 * mel, poro, oleo], 1)
    grava(D + "pele_zonas.png", sangra(out, ok))


def fina(n=1024):
    """Poros e a malha de linhas finas da pele, que se repete. 1024 pontos = uns 45 mm."""
    r = np.random.default_rng(5)
    # poros espalhados por igual (pontos com distância mínima), de tamanhos variados
    pts = []
    grade = 58
    for i in range(grade):
        for k in range(grade):
            pts.append(((i + 0.5 + r.uniform(-0.38, 0.38)) / grade * n, (k + 0.5 + r.uniform(-0.38, 0.38)) / grade * n))
    pts = np.array(pts)
    y, x = np.mgrid[0:n, 0:n]
    kd = cKDTree(pts, boxsize=n)
    d, i = kd.query(np.stack([x.ravel() % n, y.ravel() % n], 1), k=3, workers=-1)
    tam = r.uniform(1.6, 3.4, len(pts))
    fundo = r.uniform(0.35, 1.0, len(pts))
    h = -(fundo[i[:, 0]] * np.exp(-(d[:, 0] / tam[i[:, 0]]) ** 2)).reshape(n, n) * 1.15
    # a pele entre os poros forma ilhas: sulco fino onde dois poros ficam à mesma distância
    borda = np.exp(-((d[:, 1] - d[:, 0]) / 1.9) ** 2).reshape(n, n)
    h -= 0.42 * borda * (0.6 + 0.4 * banda(n, 6, 20, 8).clip(-1, 1))
    h += 0.10 * banda(n, 40, 110, 9) + 0.07 * banda(n, 140, 300, 10) + 0.10 * banda(n, 8, 24, 11)
    h = gaussian_filter(h, 0.7, mode="wrap")
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 1.6, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 1.6
    l = np.sqrt(gx * gx + gy * gy + 1)
    asp = 0.5 + 0.22 * banda(n, 20, 90, 12).clip(-2, 2) * 0.5 - 0.35 * h.clip(-1, 0.3)
    grava(D + "../../texturas/pele_fina.png", np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, (h - h.min()) / np.ptp(h), asp], -1))


if __name__ == "__main__":
    if "relevo_m" in SO or "relevo" == SO.split(",")[0]:
        relevo("male", "pele_relevo_m.png")
    if "relevo_f" in SO or "relevo" == SO.split(",")[0]:
        relevo("female", "pele_relevo_f.png")
    if "zonas" in SO:
        zonas()
    if "fina" in SO:
        fina()
