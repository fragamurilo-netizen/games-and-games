"""Relevo do protetor genital de boxe (coquilha): cinto acolchoado, concha na frente, asa dos quadris, costura e marca.

    python3 tools/modelagem/boxe/coquilha.py [assets/corpo3d]

A forma é tirada do calção do próprio atleta em boxing_guard_3d.gd. Aqui a peça aparece aberta, com a volta da cintura em x (0 as
costas, .5 a frente) e a altura em y (0 a borda de baixo, 1 a de cima). O contorno de baixo (QUEDA) é o mesmo nos dois arquivos.
  coquilha_boxe.webp      1024 x 512: normal em x e y, sombra de vão, aspereza. Linhas 0 a 383 a peça, 384 a 511 o cinto que aparece acima do cós
  coquilha_boxe_cor.webp  512 x 256: vivo, linha e marca, forro, painel
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luva import grao, ruido, sino, rampa, costura, relevo

QUEDA = ([0, .30, .50, .72, 1.2, 2.2, np.pi], [23.0, 21.5, 16.5, 12.0, 11.0, 8.5, 7.0])


def peca(h=376, w=1016):
    a = np.linspace(-np.pi, np.pi, w)[None].repeat(h, 0); v = np.linspace(0, 1, h)[:, None].repeat(w, 1)
    x = a * 14.5; lado = np.abs(a); alto = np.interp(lado, *QUEDA) + 2; y = v * alto; topo = alto - y
    P = np.stack([np.cos(a) * 14.5, y, np.sin(a) * 14.5], -1)
    alt = .5 * grao(P) + .03 * ruido(P, .5, 2); cor = np.zeros((h, w, 4)); asp = np.full((h, w), .40)
    for d in (y - 1., topo - 1.):
        alt += .12 * sino(d, .28) - .10 * sino(d - .42, .09); cor[..., 0] = np.maximum(cor[..., 0], rampa(.34 - np.abs(d), 0, .07))
        s, t = costura(d - .75, x, .36); alt += s; cor[..., 1] = np.maximum(cor[..., 1], t * .7)
    dentro = rampa(y, 1.4, 1.6) * rampa(topo, 1.4, 1.6)
    # Cinto separado do resto por um sulco, concha oval na frente, gomos nas asas do quadril.
    def sulco(d, ao_longo, onde):
        nonlocal alt
        alt += dentro * onde * (-.17 * sino(d, .17) + .05 * np.sin(ao_longo * 4.2 + 2 * ruido(P, .9, 4)) * np.exp(-np.abs(d) / .9))
        for s in (-.32, .32):
            q, t = costura(d - s, ao_longo, .36); alt += q * dentro * onde; cor[..., 1] = np.maximum(cor[..., 1], t * dentro * onde * .7)
    concha = np.hypot(x / 6.2, (topo - 14.2) / 8.4) - 1
    sulco((topo - 5.4), x, rampa(concha, .02, .05) * rampa(2.3 - lado, 0, .02))
    sulco(concha * 6.8, np.arctan2(topo - 14.2, x) * 7.2, rampa(topo, 5.0, 5.2) * 1.)
    for c in (.98, 1.62, 2.3):
        sulco((lado - c) * 14.5, y, 1.)
    cor[..., 3] = rampa(-concha, 0, .02) * rampa(topo, 5.4, 5.5) * dentro
    # Elástico canelado nas costas.
    el = rampa(lado - 2.34, 0, .01) * dentro; alt += el * .05 * np.sin(y * 2 * np.pi / .55); asp = np.where(el > .5, .82, asp); cor[..., 2] = np.maximum(cor[..., 2], el)
    yy = topo - 3.3
    f = np.maximum(np.abs(x) - 2.0, np.abs(np.abs(yy - .5 * np.abs(x) + .55) - .48) - .22); m = rampa(-f, -.02, .06); alt += .03 * m; cor[..., 1] = np.maximum(cor[..., 1], m)
    return relevo(alt, P) + (asp, cor)


def cinto(h=120, w=1016):
    x = np.linspace(-45, 45, w)[None].repeat(h, 0); y = np.linspace(-1.7, 1.7, h)[:, None].repeat(w, 1); P = np.stack([x, y, 0 * x], -1)
    alt = .5 * grao(P) + .10 * rampa(1.45 - np.abs(y), 0, .2); cor = np.zeros((h, w, 4)); cor[..., 0] = rampa(np.abs(y), 1.3, 1.36)
    for c in (-1., 1.):
        s, t = costura(y - c, x, .36); alt += s; cor[..., 1] = np.maximum(cor[..., 1], t * .8)
    return relevo(alt, P) + (np.full((h, w), .44), cor)


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "assets/corpo3d"
    rel, cores = np.zeros((512, 1024, 4)), np.zeros((512, 1024, 4))
    for y0, (n, vao, asp, cor) in ((0, peca()), (384, cinto())):
        b = np.concatenate([n[..., :2] * .5 + .5, vao[..., None], asp[..., None]], -1); h = b.shape[0] + 8
        rel[y0:y0 + h] = np.pad(b, ((4, 4), (4, 4), (0, 0)), "edge"); cores[y0:y0 + h] = np.pad(np.clip(cor, 0, 1), ((4, 4), (4, 4), (0, 0)), "edge")
    Image.fromarray((rel * 255).round().clip(0, 255).astype(np.uint8), "RGBA").save(os.path.join(saida, "coquilha_boxe.webp"), lossless=True, exact=True, method=6)
    Image.merge("RGBA", [Image.fromarray((cores[..., k] * 255).astype(np.uint8)).resize((512, 256), Image.LANCZOS) for k in range(4)]).save(os.path.join(saida, "coquilha_boxe_cor.webp"), lossless=True, exact=True, method=6)


if __name__ == "__main__":
    main()
