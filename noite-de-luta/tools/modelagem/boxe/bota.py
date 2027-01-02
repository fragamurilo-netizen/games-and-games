"""Relevo da sapatilha de boxe: tela, painéis de couro, cadarço, costura, dobra do tornozelo e solado.

    python3 tools/modelagem/boxe/bota.py [assets/corpo3d]

A malha é a de boxing_kit_3d.gd (`_boot`); as seções abaixo repetem as de lá para medir cada pixel em centímetros.
  bota_boxe.webp      1024: normal em x e y, sombra de vão, aspereza
  bota_boxe_cor.webp  512: vivo, cadarço e linha, tela, painel
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luva import CM, grao, ruido, sino, rampa, costura, relevo, medida

PE = [[-.24, .20, .01, .01], [-.215, .22, .15, .118], [-.145, .24, .22, .182], [.0, .255, .232, .21], [.16, .22, .205, .204], [.30, .175, .16, .193],
      [.49, .15, .132, .228], [.65, .132, .112, .23], [.79, .13, .10, .183], [.865, .124, .077, .113], [.903, .124, .015, .01]]
SOLA = [[-.244, .068, .012, .018], [-.209, .047, .047, .143], [-.135, .045, .045, .202], [.035, .043, .043, .209], [.21, .056, .041, .193], [.37, .048, .043, .214],
        [.49, .043, .043, .235], [.665, .045, .045, .239], [.807, .058, .043, .195], [.887, .081, .045, .117], [.915, .103, .014, .01]]
CANO = [[.12, .02, .162, .15], [.23, .02, .218, .214], [.35, .014, .222, .215], [.46, .003, .208, .2], [.56, 0, .211, .198], [.795, -.01, .235, .226],
        [.816, -.01, .248, .234], [.895, -.012, .259, .242], [.925, -.012, .246, .233]]


def casca(rows, h, w, chata=False, topo_chato=False):
    r = np.array(rows); y = np.linspace(r[0, 0], r[-1, 0], h); a = np.linspace(-np.pi, np.pi, w)
    off, rx, rz = (np.interp(y, r[:, 0], r[:, k])[:, None] for k in (1, 2, 3))
    u, v = np.cos(a)[None], np.sin(a)[None]
    if chata:
        m = np.ones_like(u, bool) if topo_chato else u < 0
        u = np.where(m, np.sign(u) * np.abs(u) ** .46, u); v = np.where(m, np.sign(v) * np.abs(v) ** .71, v)
    P = np.stack([(off + rx * u), np.broadcast_to(y[:, None], (h, w)), rz * v], -1) * CM
    return P, np.broadcast_to(a[None], (h, w)), np.broadcast_to(y[:, None] * CM, (h, w))


def tela(P, a, fio=.16):
    """Malha respirável: furinhos em colmeia, medidos na pele da peça."""
    du, dv = medida(P); x = np.cumsum(du, 1); x = x - x[:, x.shape[1] // 2:x.shape[1] // 2 + 1]; y = np.cumsum(dv, 0)
    i = np.floor(y / (fio * .87)); q = (x / fio + .5 * (i % 2)) % 1 - .5; r = (y / (fio * .87)) % 1 - .5
    return np.clip(1 - np.hypot(q, r) / .34, 0, 1)


def cadarco(alt, cor, x, y, de, ate, passo, aba=1.5):
    """Língua funda entre duas abas com ilhoses e cadarço cruzado de verdade: um por cima, outro por baixo."""
    dentro = rampa(y, de - .6, de) * rampa(ate + .3 - y, 0, .3)
    vao = rampa(aba - np.abs(x), -.05, .12) * dentro
    alt -= .30 * vao
    for s in (-1, 1):
        d = (np.abs(x) - aba - .28); p, tinta = costura(d + .0, y, .36); alt += p * dentro; cor[..., 1] = np.maximum(cor[..., 1], tinta * dentro * .8)
    n = int((ate - de) / passo) + 1
    for k in range(n):
        yk = de + k * passo
        for s in (-1, 1):
            r = np.hypot(x - s * (aba + .72), y - yk); alt += .08 * sino(r - .24, .07) - .15 * (r < .14); cor[..., 0] = np.maximum(cor[..., 0], rampa(.33 - r, 0, .06) * (r > .14))
            if k < n - 1:
                m = passo / (2 * (aba + .72)); dd = ((y - yk) - (s * x + aba + .72) * m) / np.hypot(1, m); lado = np.abs(x) < aba + .72
                corpo = np.sqrt(np.clip(1 - (dd / .24) ** 2, 0, 1)) * lado
                alt += corpo * (.24 + .07 * (s if k % 2 else -s) * np.sign(x)) + corpo * .018 * np.sin((x * 9 + y * 9 * s))
                cor[..., 1] = np.maximum(cor[..., 1], rampa(corpo, .05, .3))
        barra = np.sqrt(np.clip(1 - ((y - yk) / .22) ** 2, 0, 1)) * (np.abs(x) < aba + .72) * (k == 0)
        alt += .2 * barra; cor[..., 1] = np.maximum(cor[..., 1], rampa(barra, .05, .3))
    return alt


def volta_cm(P):
    du, _ = medida(P); x = np.cumsum(du, 1); return x - x[:, x.shape[1] // 2:x.shape[1] // 2 + 1]


def painel(alt, cor, d, corre, canal=None, alto=.09):
    """Recorte de couro por cima da tela: degrau, costura dupla na borda."""
    dentro = rampa(d, 0, .07); alt = alt * (1 - .8 * dentro) + alto * dentro
    for c in (.22, .48):
        p, tinta = costura(d - c, corre, .34, .045); alt += p; cor[..., 1] = np.maximum(cor[..., 1], tinta * .55)
    cor[..., 2] *= 1 - dentro
    if canal is not None: cor[..., canal] = np.maximum(cor[..., canal], dentro)
    return alt


def pe():
    P, a, y = casca(PE, 376, 1016, True); x = volta_cm(P); corre = np.cumsum(medida(P)[1], 0)
    cor = np.zeros(P.shape[:2] + (4,)); furo = tela(P, a); alt = .02 - .07 * furo; cor[..., 2] = 1
    alt += .05 * ruido(P, .5, 3)
    alt = painel(alt, cor, (y - 13.8 + 2.2 * np.cos(np.clip(a, -1.8, 1.8) * .9)), x)            # biqueira
    alt = painel(alt, cor, (-1.6 - y + 1.4 * np.cos(a)), x)                                        # contraforte
    alt = painel(alt, cor, (np.abs(a) - 2.02) * 4.6, corre)                                        # beirada junto da sola
    alt = painel(alt, cor, 1.15 - np.abs(y - 6.6 + 2.6 * (np.abs(a) - 1.3)) - 3 * rampa(.72 - np.abs(a), 0, .1), x, 0, .12)   # faixa de lado
    dob = y - 11.4; alt += .06 * np.sin(dob * 3.6 + 1.5 * ruido(P, .7, 5)) * sino(dob, 1.5) * rampa(1.4 - np.abs(a), 0, .6)
    alt = cadarco(alt, cor, x, y, 1.0, 9.6, 1.45, 1.25)
    return P, alt + .4 * grao(P) * (1 - cor[..., 2]), np.where(cor[..., 2] > .5, .72, .46), cor


def cano():
    P, a, y = casca(CANO, 440, 1016); x = volta_cm(P)
    cor = np.zeros(P.shape[:2] + (4,)); alt = .02 - .07 * tela(P, a); cor[..., 2] = 1
    alt += .05 * ruido(P, .5, 13)
    alt = painel(alt, cor, 3.5 - np.abs(x) + .0 * y, y)                                           # aba do cadarço
    alt = painel(alt, cor, (np.abs(a) - 2.55) * 5.4, y)                                            # tira de trás
    alt = painel(alt, cor, .95 - np.abs(y - 14.6 + 1.7 * (np.abs(a) - 1.6)) - 3 * rampa(.9 - np.abs(a), 0, .1), x, 0, .12)
    dob = y - 8.6; fr = .6 + .4 * np.cos(a)
    alt += fr * (.16 * np.sin(dob * 2.1 + 1.2 * ruido(P, .5, 15)) * sino(dob, 3.0))
    gola = rampa(y, 20.7, 20.9); alt = alt * (1 - gola) + gola * (.14 + .03 * np.sin(x * 9)); cor *= (1 - gola)[..., None]; cor[..., 0] = np.maximum(cor[..., 0], gola)
    alt = cadarco(alt, cor, x, y, 7.2, 19.9, 1.45, 1.25)
    return P, alt + .4 * grao(P) * (1 - cor[..., 2]), np.where(cor[..., 2] > .5, .74, .48), cor


def sola():
    P, a, y = casca(SOLA, 184, 1016, True, True); x = volta_cm(P)
    cor = np.zeros(P.shape[:2] + (4,)); cor[..., 3] = 1
    lado = np.abs(np.abs(a) - 1.57) < .55
    alt = np.where(lado, .03 * np.sign(np.sin(y * 7)), .10 * np.maximum(np.sin(x * 4.2) * np.sin(y * 4.2), -.2))
    return P, alt, np.full(a.shape, .86), cor


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "assets/corpo3d"
    rel = np.zeros((1024, 1024, 4)); rel[..., :3] = (.5, .5, 1); cores = np.zeros((1024, 1024, 4))
    for y0, h, feito in ((0, 384, pe()), (384, 448, cano()), (832, 192, sola())):
        P, alt, asp, cor = feito; n, vao = relevo(alt, P)
        b = np.concatenate([n[..., :2] * .5 + .5, vao[..., None], asp[..., None]], -1)
        rel[y0:y0 + h] = np.pad(b, ((4, 4), (4, 4), (0, 0)), "edge"); cores[y0:y0 + h] = np.pad(np.clip(cor, 0, 1), ((4, 4), (4, 4), (0, 0)), "edge")
    Image.fromarray((rel * 255).round().clip(0, 255).astype(np.uint8), "RGBA").save(os.path.join(saida, "bota_boxe.webp"), lossless=True, exact=True, method=6)
    Image.merge("RGBA", [Image.fromarray((cores[..., k] * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS) for k in range(4)]).save(os.path.join(saida, "bota_boxe_cor.webp"), lossless=True, exact=True, method=6)


if __name__ == "__main__":
    main()
