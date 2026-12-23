"""Passo 3: separa cada base em pele limpa, cabelo e barba, no quadro da cabeça média.

- pele: o rosto sem cabelo e sem barba. O couro cabeludo e o queixo cobertos
  vêm de bases raspadas, com a luz e a cor desta pessoa.
- cabelo: fios com transparência real (matting de forma fechada).
- barba: quanto cada ponto escurece em relação à pele limpa.
"""
import glob
import os
import sys
import cv2
import numpy as np
from pymatting import estimate_alpha_cf, estimate_foreground_ml
import fontes
import malha

L = malha.LADO
PELE, NARIZ, _, OLHO_E, OLHO_D, SOBR_E, SOBR_D, OR_E, OR_D, DENTES, LABIO_S, LABIO_I, CABELO, CHAPEU, BRINCO, COLAR, PESCOCO, ROUPA = range(1, 19)
OBRA = fontes.OBRA
# Bases de rosto e cabeça raspados que emprestam o que o cabelo e a barba escondem.
CARECAS = ["002", "006", "010", "037"]
LIMPAS = ["000", "001", "009", "012", "015"]


def borra(x, s):
    if s < 24:
        return cv2.GaussianBlur(x, (0, 0), s)
    k = 8
    y = cv2.resize(x, (L // k, L // k), interpolation=cv2.INTER_AREA)
    return cv2.resize(cv2.GaussianBlur(y, (0, 0), s / k), (L, L), interpolation=cv2.INTER_CUBIC)


def estende(x, m, escalas=(6, 14, 30, 64, 130, 260)):
    """Continua `x` para fora de `m` com médias cada vez mais largas."""
    m = m.astype(np.float32)
    out = x * m[..., None]
    w = m.copy()
    for s in escalas:
        n, d = borra(x * m[..., None], s), borra(m, s)
        falta = 1 - w
        v = n / np.maximum(d, 1e-4)[..., None]
        k = falta * np.clip(d * 12, 0, 1)
        out += v * k[..., None]
        w += k
    return out / np.maximum(w, 1e-4)[..., None]


def carrega():
    ids = [os.path.basename(f)[:-4] for f in sorted(glob.glob(f"{OBRA}/seg/*.npz"))]
    D = {i: dict(np.load(f"{OBRA}/seg/{i}.npz")) for i in ids}
    E = np.stack([D[i]["e"] for i in ids])
    P = np.stack([D[i]["p"] for i in ids])
    # Orelha escondida: usa a média deslocada com a largura do rosto.
    med = np.nanmean(E, 0)
    oval = P[:, malha.OVAL, 0]
    larg = (oval.max(1) - oval.min(1))
    for a in range(len(ids)):
        f = larg[a] / larg.mean()
        alvo = med.copy()
        alvo[:, 0] = 512 + (alvo[:, 0] - 512) * f
        lado = 1
        E[a] = np.where(np.isnan(E[a]) | (np.abs(E[a] - alvo) > 90), alvo, E[a])
    return ids, D, P, E


def tela(B, g=2.2):
    return np.clip(B, 0, 1) ** g


def main():
    ids, D, P, E = carrega()
    base = sorted(i for i in ids if i.isdigit())
    arq = f"{OBRA}/malha.npz"
    k = [ids.index(i) for i in base]
    M = malha.Malha(P[k], E[k])
    np.savez(arq, canon=M.canon, tri=M.tri, media=M.media, extra=M.extra_media)
    os.makedirs(f"{OBRA}/cam", exist_ok=True)
    F = {}
    for a, i in enumerate(ids):
        F[i] = M.forma(P[a], E[a])
    np.savez(f"{OBRA}/formas.npz", ids=ids, f=np.stack([F[i] for i in ids]), z=P[:, :, 2])

    def abre(i):
        im = cv2.imread(f"{OBRA}/seg/{i}.png", cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
        im = M.desdobra(im, F[i])
        seg = M.desdobra(D[i]["seg"], F[i], interp=cv2.INTER_NEAREST)
        cab = M.desdobra(D[i]["cab"], F[i], interp=cv2.INTER_LINEAR).astype(np.float32) / 255
        return im[..., :3].clip(0, 1), im[..., 3].clip(0, 1), seg, cab

    if sys.argv[1:] == ["malha"]:
        return
    limpos = f"{OBRA}/limpos.npz"
    if not os.path.exists(limpos):
        prepara_limpos(abre, M, limpos)
    C = np.load(limpos)
    resto, modulo = int(sys.argv[1]), int(sys.argv[2])
    so = sys.argv[3].split(",") if len(sys.argv) > 3 else None
    for a, i in enumerate(ids):
        if a % modulo != resto or (so and i not in so) or (not so and os.path.exists(f"{OBRA}/cam/{i}_pele.png")):
            continue
        camada(i, abre, M, C, i[0] == "w" or (i.isdigit() and fontes.mulher(int(i))))
        print(i, flush=True)


def prepara_limpos(abre, M, arq):
    """Couro cabeludo e parte de baixo do rosto sem pelos, em relação à luz larga da própria foto."""
    det, sil, n = 0, 0, 0
    for i in CARECAS:
        im, al, seg, _ = abre(i)
        ok = np.isin(seg, (PELE, NARIZ)) | ((seg == CABELO))
        ok = cv2.erode(ok.astype(np.uint8), np.ones((9, 9)))
        cont = estende(im, ok)
        det = det + np.log(np.maximum(cont, .01)) - np.log(np.maximum(borra(cont, 26), .01))
        sil = sil + (cv2.GaussianBlur(al, (0, 0), 1.2))
        n += 1
    # A média suaviza demais os poros: fica só o relevo largo, e um couro real dá o fino.
    im, al, seg, _ = abre("037")
    ok = cv2.erode(np.isin(seg, (PELE, NARIZ, CABELO)).astype(np.uint8), np.ones((9, 9)))
    c = estende(im, ok)
    fino = np.log(np.maximum(c, .01)) - np.log(np.maximum(borra(c, 7), .01))
    # Queixo raspado: relevo e sombra em relação à cor continuada das bochechas,
    # na mesma conta que `tira_barba` usa em quem tem barba.
    qh = []
    rb = regiao_barba(M)
    for i in LIMPAS:
        im, al, seg, _ = abre(i)
        larga = larga_do_rosto(im, seg, rb, M.canon)
        ok = cv2.erode((np.isin(seg, (PELE, NARIZ, LABIO_S, LABIO_I, PESCOCO))).astype(np.uint8), np.ones((5, 5)))
        c = estende(im, ok)
        qh.append(np.log(np.maximum(c, .01)) - np.log(np.maximum(larga, .01)))
    qh = np.stack(qh)
    largo = np.stack([borra(q, 9) for q in qh])
    # Sombra pela mediana de cinco pessoas, poro de uma só.
    qh = np.median(largo, 0) + (qh[3] - largo[3])
    s = np.clip((borra(sil / n, 4) - .72) * 9 + .5, 0, 1)
    np.savez(arq, couro=np.maximum(det / n, -.22).astype(np.float32), fino=fino.astype(np.float32), sil=cv2.GaussianBlur(s, (0, 0), 1.5).astype(np.float32), qh=qh.astype(np.float32))


def larga_do_rosto(im, seg, rb, c):
    y = np.mgrid[0:L, 0:L][0]
    pele = np.isin(seg, (PELE, NARIZ)) & (rb < .05) & (y > c[159, 1] + 26) & (y < c[454, 1] + 120)
    pele = cv2.erode(pele.astype(np.uint8), np.ones((9, 9))) > 0
    return estende(im, pele, (12, 28, 60, 120, 240))


def regiao_barba(M):
    c = M.canon
    y, x = np.mgrid[0:L, 0:L].astype(np.float32)
    nariz, boca, queixo = c[2, 1], c[13, 1], c[152, 1]
    f = 46
    pts = [c[234] + (2, 14), c[93] + (-10, 0), c[132] + (-f * .7, 0), c[58] + (-f, 0), c[172] + (-f, 30), (c[150][0] - 50, queixo + 90), (512, queixo + 200), (c[379][0] + 50, queixo + 90),
           c[397] + (f, 30), c[288] + (f, 0), c[361] + (f * .7, 0), c[323] + (10, 0), c[454] + (-2, 14), c[323] + (-46, 24), c[436] + (6, 6), c[326] + (6, 4), c[2] + (0, 2), c[97] + (-6, 4), c[216] + (-6, 6), c[93] + (46, 24)]
    m = np.zeros((L, L), np.uint8)
    cv2.fillPoly(m, [np.array(pts, np.int32)], 255)
    return cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), 7)


def camada(i, abre, M, C, fem):
    im, al, seg, cab = abre(i)
    c = M.canon
    y, x = np.mgrid[0:L, 0:L].astype(np.float32)
    # ---- cabelo ----
    # Fundo cinza conhecido fora da cabeça e pele por dentro.
    h = (seg == CABELO) | (cab > .5)
    acima = y < c[152, 1] + 40
    h &= al > .3
    careca = h[: int(c[10, 1])].mean() < .012
    fundo = np.isin(seg, (0,)) | (al < .04)
    k = lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
    hu = h.astype(np.uint8)
    dentro = cv2.erode(hu, k(11))
    perto = cv2.dilate(hu, k(17))
    e = 2
    peq = cv2.resize(im, (L // e, L // e), interpolation=cv2.INTER_AREA).astype(np.float64)
    tri = np.full((L, L), .5)
    tri[dentro > 0] = 1
    tri[perto == 0] = 0
    sobr = cv2.dilate(np.isin(seg, (SOBR_E, SOBR_D, OLHO_E, OLHO_D)).astype(np.uint8), k(5)) > 0
    tri[sobr & (hu == 0)] = 0
    t2 = cv2.resize(tri, (L // e, L // e), interpolation=cv2.INTER_NEAREST)
    if careca or (t2 == 1).sum() < 200:
        A = np.zeros((L, L), np.float32)
        fio = im.copy()
    else:
        a2 = estimate_alpha_cf(peq, t2)
        A = cv2.resize(a2, (L, L), interpolation=cv2.INTER_CUBIC).astype(np.float32).clip(0, 1)
        A = refina(im, A, tri)
        fio = estimate_foreground_ml(im.astype(np.float64), A.astype(np.float64)).astype(np.float32).clip(0, 1)
    # ---- pele ----
    coberto = cv2.dilate(((A > .02) | (hu > 0)).astype(np.uint8), k(5)) > 0
    firme = np.isin(seg, (PELE, NARIZ, OLHO_E, OLHO_D, SOBR_E, SOBR_D, DENTES, LABIO_S, LABIO_I)) & ~coberto
    orelha = np.isin(seg, (OR_E, OR_D)) & ~coberto
    pesc = (seg == PESCOCO) & ~coberto
    B = np.zeros((L, L), np.float32)
    barba = np.zeros((L, L, 4), np.float32)
    rb = regiao_barba(M)
    limpa = im.copy()
    if not fem:
        limpa, barba = tira_barba(im, seg, firme, pesc, rb * np.clip((al - .5) * 4, 0, 1), C, c, x, y)
    # Couro: luz larga continuada da testa, com o relevo de cabeças raspadas.
    ok = cv2.erode((firme & (y < c[2, 1])).astype(np.uint8), k(7)) > 0
    semolho = ok & ~sobr & (np.abs(x - 512) < 300)
    larga = estende(limpa, semolho & (y < c[168, 1] - 12), (10, 24, 50, 100, 200, 300))
    couro = np.exp(np.log(np.maximum(larga, .01)) + C["couro"] * 1.0 + C["fino"] * .8).clip(0, 1)
    m = cv2.GaussianBlur((coberto | ~(firme | orelha | pesc)).astype(np.float32), (0, 0), 5)
    m = np.clip(m * 1.6 - .1, 0, 1)
    baixo = y > c[454, 1] + 10
    lado = estende(limpa, (firme | orelha | pesc), (4, 9, 20, 44, 90, 180))
    topo = np.clip((c[127, 1] + 20 - y) / 60, 0, 1)[..., None]
    resto = couro * topo + lado * (1 - topo)
    pele = limpa * (1 - m[..., None]) + resto * m[..., None]
    # Silhueta sem cabelo: crânio médio no alto; orelha e pescoço próprios.
    s = np.isin(seg, (PELE, NARIZ, OLHO_E, OLHO_D, SOBR_E, SOBR_D, OR_E, OR_D, DENTES, LABIO_S, LABIO_I, PESCOCO)) & (al > .4)
    s = cv2.GaussianBlur(s.astype(np.float32), (0, 0), 2.2)
    alto = np.clip((c[127, 1] + 6 - y) / 26, 0, 1)
    sil = np.maximum(s * (1 - alto), C["sil"] * alto * (np.abs(x - 512) < 330))
    miolo = np.zeros((L, L), np.uint8)
    cv2.fillPoly(miolo, [np.vstack([c[malha.OVAL]]).astype(np.int32)], 255)
    colo = np.zeros((L, L), np.uint8)
    cv2.fillPoly(colo, [np.array([c[172], c[397], (M.extra_media[7][0], M.extra_media[7][1]), (M.extra_media[9][0], M.extra_media[9][1]), (M.extra_media[9][0], L), (M.extra_media[8][0], L),
                                  (M.extra_media[8][0], M.extra_media[8][1]), (M.extra_media[6][0], M.extra_media[6][1])], np.int32)], 255)
    sil = np.maximum(sil, cv2.GaussianBlur(np.maximum(miolo, colo).astype(np.float32) / 255, (0, 0), 2))
    sai = f"{OBRA}/cam/{i}"
    g = lambda q: (q.clip(0, 1) * 255 + .5).astype(np.uint8)
    cv2.imwrite(sai + "_pele.png", g(np.dstack([pele, sil])))
    if A.max() > 0:
        cv2.imwrite(sai + "_cabelo.png", g(np.dstack([fio, A])))
    if barba[..., 3].max() > .15:
        cv2.imwrite(sai + "_barba.png", g(barba))
    ch = np.median(limpa[semolho & (y > c[159, 1]) & (y < c[2, 1])], 0) if (semolho & (y > c[159, 1])).any() else np.median(limpa[ok], 0)
    np.savez(sai + ".npz", tom=ch[::-1])


def refina(im, A, tri):
    """Filtro guiado no tamanho cheio: devolve os fios finos que a conta em meia escala perde."""
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
    r, eps = 7, 2e-4
    b = lambda q: cv2.blur(q, (2 * r + 1, 2 * r + 1))
    mg, ma = b(g), b(A)
    a = (b(g * A) - mg * ma) / (b(g * g) - mg * mg + eps)
    q = b(a) * g + b(ma - a * mg)
    w = (tri == .5).astype(np.float32)
    return np.clip(A * (1 - w) + (q * .6 + A * .4) * w, 0, 1).astype(np.float32)


def tira_barba(im, seg, firme, pesc, rb, C, c, x, y):
    lab = np.isin(seg, (LABIO_S, LABIO_I, DENTES))
    lab = cv2.GaussianBlur(cv2.dilate(lab.astype(np.uint8), np.ones((3, 3))).astype(np.float32), (0, 0), 1.6)
    larga = larga_do_rosto(im, np.where(firme, seg, 0), rb, c)
    S = np.exp(np.log(np.maximum(larga, .01)) + C["qh"]).clip(0, 1)
    Y = lambda q: q @ np.array([.114, .587, .299], np.float32)
    i0, s0 = Y(im), Y(S)
    reg = rb * (1 - lab)
    forte = (reg > .5)
    dif = np.clip((s0 - i0) / np.maximum(s0, .05), 0, 1)
    med = borra(dif * reg, 12) / np.maximum(borra(reg, 12), .05)
    # Pele lisa desta pessoa: diferença pequena e sem textura escura fina.
    escuro = np.percentile(i0[forte], 4)
    H = max(.02, escuro * .85)
    a = np.clip((s0 * .97 - i0) / np.maximum(s0 * .97 - H, .06), 0, 1)
    tem = np.clip((borra(a * reg, 9) / np.maximum(borra(reg, 9), .05) - .13) / .16, 0, 1)
    a = a * reg * tem
    peso = np.clip(borra(tem * reg, 6) * 1.35, 0, 1)[..., None]
    limpa = im * (1 - peso) + S * peso
    limpa = limpa * (1 - lab[..., None]) + im * lab[..., None]
    cor = (im - (1 - a[..., None]) * limpa) / np.maximum(a[..., None], .08)
    cor = np.where(a[..., None] > .12, cor, im * .6).clip(0, 1)
    return limpa, np.dstack([cor, a]).astype(np.float32)


if __name__ == "__main__":
    main()
