"""Idade e expressão medidas em pares: a mesma pessoa neutra e rindo, com raiva, mais velha...
De cada par saem o deslocamento dos pontos (o que o músculo ou os anos fazem com a forma) e um mapa de razão
(o que a dobra faz com a luz). Boca aberta traz também o recorte dos dentes. Uso: 6_movimento.py [ids x_...]"""
import glob, importlib, json, os, sys
import cv2
import numpy as np
from quadro import *
molde = importlib.import_module("2_molde")
cam = importlib.import_module("3_camadas")
deg, borra, estende, LUM = cam.deg, cam.borra, cam.estende, cam.LUM

FIRMES = [10, 151, 9, 8, 168, 6, 197, 127, 356, 234, 454, 162, 389, 21, 251, 103, 332]
IRIS = {0: (468, 469, 470, 471, 472, 33, 133), 1: (473, 474, 475, 476, 477, 263, 362)}
PALPEBRAS = ([(246, 7), (161, 163), (160, 144), (159, 145), (158, 153), (157, 154), (173, 155)], [(466, 249), (388, 390), (387, 373), (386, 374), (385, 380), (384, 381), (398, 382)])
CIMA = [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308]
BAIXO = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308]
BOCA = (192, 96)              # recorte da boca aberta, guardado no canto vazio do mapa
IDADES = ("i19", "i42", "i55", "i68")
UX, UY = cam.UX, cam.UY


def semelhanca(a, b):
    """Rotação, escala e translação que leva `a` até `b`."""
    ca, cb = a.mean(0), b.mean(0)
    x, y = a - ca, b - cb
    u, s, vt = np.linalg.svd(x.T @ y)
    d = np.sign(np.linalg.det(vt.T @ u.T))
    R = vt.T @ np.diag([1, d]) @ u.T
    k = (s * [1, d]).sum() / (x ** 2).sum()
    return lambda p: (p - ca) @ R.T * k + cb


def par(M, i):
    _, b, nome = i.split("_")
    idade = nome in IDADES
    pb, cb, ob, _ = molde.medida(b)
    pe, ce, oe, _ = molde.medida(i)
    A, B = M.forma(pe, ce, oe), M.forma(pb, cb, ob)
    f = semelhanca(pe[FIRMES], pb[FIRMES])
    d = np.zeros((M.n, 2))
    d[:478] = f(pe[:478]) - pb[:478]
    for lado in (0, 1):
        q = IRIS[lado]
        # A menina dos olhos não anda com a careta: quem manda no olhar é outro controle.
        d[list(q[:5])] = d[list(q[5:])].mean(0)
        # Olho que arregala descobriria íris que a foto neutra não tem: a pálpebra abre só um terço do que abriu.
        olho = PALPEBRAS[lado]
        for alta, baixa in olho:
            abre_ = (d[baixa, 1] - d[alta, 1])
            if abre_ > 0:
                d[alta, 1] += abre_ * .62 * .75
                d[baixa, 1] -= abre_ * .62 * .25
    # Raiz do cabelo, orelha e ombro quase não se movem; o resto acompanha o contorno do rosto.
    src = np.concatenate([M.canon[OVAL], M.canon[M.novo[M.i["cranio"]]], M.canon[M.novo[M.i["ombro"]]]])
    dst = np.concatenate([d[OVAL], np.zeros((len(M.i["cranio"]) + len(M.i["ombro"]), 2))])
    g = RBFInterpolator(src, dst, kernel="thin_plate_spline", smoothing=60., degree=1)
    resto = np.arange(478, M.n)
    resto = resto[~np.isin(resto, M.novo[np.concatenate([M.i["cranio"], M.i["ombro"], M.i["borda"], M.i["aura0"], M.i["aura1"]])])]
    d[resto] = g(M.canon[resto]) * (.35 if not idade else .6)
    if idade:
        q = M.novo[M.i["ombro"]]
        d[q] = (A[q] - B[q]) * .35
        d[478:484] = (A[478:484] - B[478:484]) * .6
    # O tamanho dos traços da pessoa: devolve o movimento à escala da cabeça média.
    k = np.linalg.norm(M.canon[454] - M.canon[234]) / np.linalg.norm(pb[454] - pb[234])
    d *= np.clip(k, .85, 1.15)

    def abre(j, pos):
        im = cam.foto(j)
        im[..., :3] *= im[..., 3:]
        u = M.desdobra(im, pos)
        a = u[..., 3].clip(0, 1)
        return (u[..., :3] / np.maximum(a, .05)[..., None]).clip(0, 1), a
    E, aE = abre(i, A)
    N, aN = abre(b, B)
    ok = ((aE > .97) & (aN > .97)).astype(np.float32)
    calmo = (ok > 0) & (UY > 180) & (UY < 700) & (cam.R < 200)
    lE, lN = E @ LUM, N @ LUM
    ganho = np.median((E[calmo] + .02) / (N[calmo] + .02), 0)
    r = (lE + .02) / (lN + .02) / (ganho @ LUM)
    # Detalhe que não casa entre as duas fotos (pelo, pinta, poro) vira fantasma: guarda a dobra, larga o grão.
    r = np.exp(borra(np.log(r.clip(.2, 4)).astype(np.float32), 1.3))
    largo = np.exp(borra((np.log(r) * ok).astype(np.float32), 90) / np.maximum(borra(ok, 90), .05))
    r = r / largo ** (.75 if idade else .85)
    cor = np.stack([borra(np.log(((E[..., c] + .02) / (N[..., c] + .02) / ganho[c]).clip(.3, 3)).astype(np.float32), 9) - borra(np.log(((lE + .02) / (lN + .02) / (ganho @ LUM)).clip(.3, 3)).astype(np.float32), 9) for c in range(3)], 2)
    z = np.log(r)[..., None] + cor * .8
    sobr = np.zeros((cam.PX, cam.PX), np.uint8)
    for q in ([70, 63, 105, 66, 107, 55, 65, 52, 53, 46], [300, 293, 334, 296, 336, 285, 295, 282, 283, 276]):
        cv2.fillPoly(sobr, [sub(M.canon[q], cam.PX / LADO).astype(np.int32)], 1)
    sobr = borra(cv2.dilate(sobr, np.ones((13, 13))).astype(np.float32), 4)
    forca = ok * (1 - .85 * sobr)
    forca *= borra(cv2.erode(ok.astype(np.uint8), np.ones((9, 9))).astype(np.float32), 3)
    forca *= 1 - deg(800, 900, UY) * (.4 if idade else .7)
    forca *= deg(20, 60, UY)
    # Em cima da risca da boca a foto aberta mostra dente ou escuro: isso não é dobra de pele.
    linha = np.zeros((cam.PX, cam.PX), np.uint8)
    cv2.polylines(linha, [sub((M.canon[CIMA] + M.canon[BAIXO]) / 2, cam.PX / LADO).astype(np.int32)], False, 1, 3)
    forca *= 1 - (deg(26, 9, cv2.distanceTransform(1 - linha, cv2.DIST_L2, 5) * LADO / cam.PX) if not idade else 0)
    z = z * forca[..., None]
    # Pálpebra: o claro que aparece é do olho fundo desta pessoa, não de todas.
    olho = np.maximum(*[deg(1.25, .7, np.hypot((UX - c) / 74, (UY - 384) / 44)) for c in (408, 618)])[..., None]
    z = np.where(z > 0, z * (1 - .72 * olho), z * (1 - .25 * olho))
    lim = (-1.05, .30)
    mapa = np.exp(z.clip(*lim))
    # Boca aberta: recorte entre os lábios, coluna a coluna.
    qi = f(pe[:478])
    alt = qi[BAIXO, 1] - qi[CIMA, 1]
    boca = None
    if not idade and alt.max() > 14:
        w, h = BOCA
        im = cam.foto(i)[..., :3]
        t = np.linspace(0, len(CIMA) - 1, w)
        ix = np.arange(len(CIMA))
        cima = np.stack([np.interp(t, ix, pe[CIMA, c]) for c in (0, 1)], 1)
        baixo = np.stack([np.interp(t, ix, pe[BAIXO, c]) for c in (0, 1)], 1)
        v = np.linspace(0, 1, h)[:, None, None]
        g_ = sub(cima[None] * (1 - v) + baixo[None] * v, cam.PX / LADO).astype(np.float32) - .5
        boca = cv2.remap(im, g_[..., 0], g_[..., 1], cv2.INTER_CUBIC).clip(0, 1) / ganho
    return nome, b, d, mapa, boca, alt


if __name__ == "__main__":
    M = molde.malha()
    cam.M = M
    ids = sys.argv[1:] or sorted(os.path.basename(f)[:-4] for f in glob.glob(f"{OBRA}/ler/x_*.npz") if not os.path.exists(f"{OBRA}/cam/{os.path.basename(f)}"))
    for i in ids:
        nome, b, d, mapa, boca, alt = par(M, i)
        im = (mapa / 2 * 255 + .5).clip(0, 255).astype(np.uint8)
        cv2.imwrite(f"{OBRA}/cam/{i}_mapa.png", im[..., ::-1])
        np.savez(f"{OBRA}/cam/{i}.npz", d=d, boca=(np.zeros(1) if boca is None else (boca * 255 + .5).clip(0, 255).astype(np.uint8)), alt=alt)
        print(i, "deslocamento máximo", round(float(np.abs(d).max()), 1), "boca", round(float(alt.max()), 1), flush=True)
