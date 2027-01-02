"""O couro dos cinturões: contorno que acompanha as placas, costura, lavor e as pontas."""
import math
import numpy as np
import cv2
import forja as f
from forja import Campo

MEIA = 610.0
ALT = 300.0
KC = 4.0


def uniao(a, b, k):
    """União de duas formas com o encontro arredondado."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.maximum(a, b) + h * h * k * 0.25


def leva(c, de, s0):
    """Distância até a silhueta da peça `de`, já no lugar dela sobre o couro."""
    m = np.zeros((c.ph, c.pw), np.float32)
    k = c.k / de.k
    cx = (s0 - MEIA / 2 + c.w / 2) * c.k; cy = c.h / 2 * c.k
    A = np.float32([[k, 0, cx - de.pw / 2 * k], [0, k, cy - de.ph / 2 * k]])
    m = cv2.warpAffine(cv2.GaussianBlur(de.sil, (0, 0), 0.5 / k), A, (c.pw, c.ph), flags=cv2.INTER_LINEAR)
    return c.dist((m * 255).astype(np.uint8), 1.0)


def costura(c, d, em, passo=4.4, fio=0.62, alt=0.42):
    """Pesponto que corre a `em` mm da beirada. Devolve altura e cobertura da linha."""
    m = (d > em).astype(np.uint8)
    cs, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    if not cs:
        return np.zeros_like(d), np.zeros_like(d)
    a = np.zeros_like(d); cob = np.zeros_like(d)
    for cont in cs:
        p = cont[:, 0, :].astype(float)
        if len(p) < 40:
            continue
        x = (p[:, 0] + 0.5) / c.k - c.w / 2; y = c.h / 2 - (p[:, 1] + 0.5) / c.k
        pts = np.stack([x, y], 1)
        k = 9
        pad = np.vstack([pts[-k:], pts, pts[:k]])
        nuc = np.ones(2 * k + 1) / (2 * k + 1)
        pts = np.stack([np.convolve(pad[:, i], nuc, "valid") for i in (0, 1)], 1)
        L = f.reamostra(pts, 0.5)[2][-1]
        n = int(L / passo)
        q, t, _ = f.reamostra(pts, L / n)
        seg = []; raio = []
        for (px, py), (tx, ty) in zip(q, t):
            if abs(px + c.w / 2) < 0.6:      # a beirada do meio do atlas não é beirada do couro
                continue
            e = passo * 0.34
            ca = 0.97; sa = 0.24
            ux = tx * ca - ty * sa; uy = tx * sa + ty * ca
            seg += [(px - ux * e, py - uy * e), (px + ux * e, py + uy * e)]
            raio += [fio, fio]
            seg.append((px + ux * e, py + uy * e)); raio.append(-1.0)
        c.traco(seg, raio, -alt / fio, 0, (a, cob))
    return a, cob


def faixa(placa, lados, hb=(46.0, 40.0), meia=600.0, margem=13.0, folga=9.0, lavor="contorno", rebites=True, ponta="couro", chevron=False, corda=False, fusao=34.0, colunas=7):
    """Monta o couro para estas placas. `lados` = [(posição, campo)]."""
    c = Campo(MEIA, ALT, KC)
    S = c.X + MEIA / 2
    larg = hb[0] + (hb[1] - hb[0]) * f.suave((S - 120) / (meia - 160))
    banda = np.minimum(larg - np.abs(c.Y), meia - S)
    # Ponta arredondada.
    r = 24.0
    qx = S - (meia - r); qy = np.abs(c.Y) - (larg - r)
    canto = r - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    banda = np.where((qx > 0) & (qy > 0), canto, banda)
    dP = leva(c, placa, 0.0)
    d = uniao(banda, dP + margem, fusao)
    dL = np.full_like(d, -1e3)
    for s0, peca in lados:
        dl = leva(c, peca, s0)
        dL = np.maximum(dL, dl)
        d = uniao(d, dl + folga, fusao * 0.6)
    d = cv2.GaussianBlur(d, (0, 0), 1.2 * c.k)
    fora = np.maximum(dP, dL)           # > 0 embaixo das placas
    c.sil = c.cob(d)
    c.esm[:] = 1.0                      # 1 = couro
    # Beirada boleada, vinco, pesponto e segundo vinco.
    c.alt += 1.1 * (f.redondo(d / 3.2) - 1)
    vinco = lambda em, w, h: -h * np.exp(-((d - em) / w) ** 2)
    c.alt += vinco(5.0, 0.55, 0.50)
    a, k = costura(c, d, 7.6)
    c.alt += a - 0.22 * np.exp(-((d - 7.6) / 0.9) ** 2)
    c.fosco = np.maximum(c.fosco, k)
    c.alt += vinco(10.2, 0.55, 0.50)
    ini = 12.0
    if corda:
        q = d - 14.6
        dentro = np.exp(-(q / 1.5) ** 2)
        ang = (S * 0.9 + np.abs(c.Y) * 0.9) * 1.25
        c.alt += dentro * (0.55 + 0.35 * np.sin(ang + q * 1.4))
        c.alt += vinco(17.4, 0.5, 0.45)
        ini = 19.0
    # Lavor: o desenho batido no couro, só onde não há placa em cima.
    campo = np.clip((d - ini) / 1.0, 0, 1) * np.clip((-fora - 2.0) / 1.5, 0, 1)
    c.alt += lavra(c, S, d, fora, lavor) * campo
    c.alt += 0.35 * np.exp(-np.maximum(0, -fora) / 2.2)
    # Peças de metal presas ao couro.
    metal = np.full_like(d, -1e3)
    if chevron:
        x0 = placa.w / 2 - 4
        for lado in (1,):
            a0 = 176.0
            pts = [(a0 - 14 - MEIA / 2, 27), (a0 + 9 - MEIA / 2, 10.5), (a0 + 9 - MEIA / 2, -10.5), (a0 - 14 - MEIA / 2, -27), (a0 - 9 - MEIA / 2, -24), (a0 - 1.5 - MEIA / 2, -9.0), (a0 - 1.5 - MEIA / 2, 9.0), (a0 - 9 - MEIA / 2, 24)]
            dc = c.poligono(pts)
            metal = np.maximum(metal, dc)
    if ponta == "metal":
        x1 = meia - MEIA / 2
        L = hb[1]
        pts = [(x1 - 46, L + 1), (x1 - 17, L + 1), (x1 + 1, L * 0.42), (x1 + 1, -L * 0.42), (x1 - 17, -L - 1), (x1 - 46, -L - 1), (x1 - 30, 0)]
        dt = np.minimum(c.poligono(pts), d - 0.2)
        metal = np.maximum(metal, dt)
        rec = np.minimum(dt - 4.5, 99)
        c.alt += np.where(dt > 0, -0.8 * f.suave(rec / 0.8) + 0.9 * f.redondo((rec - 2.0) / 1.2), 0)
    km = c.cob(metal)
    c.alt = c.alt + km * 2.6 * f.redondo(metal / 1.6)
    c.esm = c.esm * (1 - km)
    c.fosco = c.fosco * (1 - km) + 0.12 * km
    # Para a sombra de contato: as placas contam como relevo alto.
    c.sombra = c.cob(fora) * 5.5
    # Contorno para a malha.
    cols = (c.sil > 0.5)
    H = cols.shape[0]
    ys = c.h / 2 - (np.arange(H) + 0.5) / c.k
    topo = np.zeros(c.pw); base = np.zeros(c.pw)
    for j in range(c.pw):
        idx = np.where(cols[:, j])[0]
        if len(idx):
            topo[j] = ys[idx[0]]; base[j] = ys[idx[-1]]
        elif j:
            topo[j] = topo[j - 1] * 0.5; base[j] = base[j - 1] * 0.5
    sx = (np.arange(c.pw) + 0.5) / c.k
    lt = lambda s: float(np.interp(s, sx, topo)); lb = lambda s: float(np.interp(s, sx, base))
    rb = []
    if rebites:
        ult = max(s0 + peca.w / 2 for s0, peca in lados) if lados else placa.w / 2 + 30
        ini_r = ult + 30
        fim = meia - (62 if ponta == "metal" else 40)
        n = max(3, min(colunas, int((fim - ini_r) / 19)))
        for i in range(n):
            x = fim - i * 19.0
            for y in (-13.5, 13.5):
                rb.append((x, y, 5.2))
    return {"campo": c, "topo": lt, "base": lb, "meia": meia, "rebites": rb}


def lavra(c, S, d, fora, nome):
    """Desenhos batidos no couro (altura em mm)."""
    X = S; Y = c.Y
    if nome == "liso":
        return np.zeros_like(d)
    if nome == "contorno":
        # Linhas que repetem o contorno das placas e viram diagonais longe delas.
        q = np.minimum(-fora, d * 1.25)
        l = np.abs(((q / 4.6) % 1.0) - 0.5) * 2
        perto = np.clip((60 - np.minimum(-fora, 99)) / 20, 0, 1)
        t, dd = f.telhas_hex(c, 7.5, 0.9, 0.45, math.pi / 6)
        linhas = -0.55 * np.clip((l - 0.62) / 0.38, 0, 1)
        return linhas * perto + (t - 0.45) * (1 - perto)
    if nome == "octo":
        p = 15.0
        x = np.abs(((X / p) % 1.0) - 0.5) * p; y = np.abs(((Y / p + 0.5) % 1.0) - 0.5) * p
        o = np.minimum(p / 2 - 0.6 - np.maximum(x, y), (p * 0.73 - 0.6) - (x + y))
        q = np.minimum((x + y) - p * 0.73 - 0.6, 99)
        return 0.55 * f.redondo(o / 1.2) + 0.55 * f.redondo(q / 1.2) - 0.22 * f.suave((o - 3.0) / 0.8)
    if nome == "cesto":
        p = 9.0
        i = np.floor(X / p); j = np.floor(Y / p)
        par = ((i + j) % 2) == 0
        u = X / p - i; v = Y / p - j
        a = np.where(par, u, v); b = np.where(par, v, u)
        return 0.75 * np.sin(np.pi * np.clip(a, 0, 1)) ** 0.6 * (0.55 + 0.45 * np.abs(np.sin(np.pi * 3 * b)) ** 0.7)
    if nome == "escama":
        r = 9.5
        a = np.zeros_like(X)
        linha = np.floor(Y / (r * 0.5))
        for k in (0, 1, 2):
            l = linha + k
            cy = l * r * 0.5
            dx = ((X / (2 * r) + 0.5 * (l % 2)) % 1.0 - 0.5) * 2 * r
            q = np.hypot(dx, Y - cy) / r
            z = np.where(q < 1, 0.75 * f.redondo((1 - q) * r / 1.6) * (0.55 + 0.45 * np.abs(np.cos(q * np.pi * 2.0))) + (2 - k) * 0.0, 0)
            a = np.where((a == 0) & (q < 1), z, a)
        return a
    if nome == "losango":
        p = 17.0
        u = ((X + Y * 1.35) / p) % 1.0; v = ((X - Y * 1.35) / p) % 1.0
        e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * p * 0.6
        return 0.95 * f.redondo(e / 5.5) - 0.35
    if nome == "trama":
        p = 6.4
        i = np.floor(X / p); j = np.floor(Y / p)
        par = ((i + j) % 2) == 0
        return np.where(par, 0.45 * np.sin(np.pi * (X / p - i)), 0.45 * np.sin(np.pi * (Y / p - j)))
    if nome == "florao":
        reg = np.minimum(d - 13, -fora - 3)
        a, k = f.arabesco(c, reg, 15, 4.5, 0.8, semente=7, simetria=False, folga=0.6)
        ponto = f.martelado(c, 2.4, 0.30) - 0.35
        return np.maximum(a * 0.55, 0) + ponto * (1 - k)
    if nome == "raiado":
        a = np.arctan2(Y, X)
        t = np.abs(((a * 30 / np.pi) % 1.0) - 0.5) * 2
        return -0.55 * np.clip((t - 0.55) / 0.45, 0, 1)
    raise KeyError(nome)
