"""Relevo do capacete de boxe (amador e sparring): gomos acolchoados, viés, costura, furo do ouvido, marca e tiras.

    python3 tools/modelagem/boxe/capacete.py [assets/corpo3d]

A forma é tirada da cabeça do próprio atleta em boxing_headgear_3d.gd; aqui a faixa acolchoada aparece aberta, com a volta da cabeça em x
(0 a nuca, .5 a testa) e a largura da faixa em y (0 a borda de baixo, 1 a de cima, com o forro depois de cada uma).
  capacete_boxe.webp      1024 x 512: normal em x e y, sombra de vão, aspereza. Linhas 0 a 383 a faixa, 384 a 511 as tiras
  capacete_boxe_cor.webp  512 x 256: vivo, linha e marca, forro, painel
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luva import grao, ruido, sino, rampa, costura, relevo


def faixa(h=376, w=1016):
    a = np.linspace(-np.pi, np.pi, w)[None].repeat(h, 0); v = np.linspace(0, 1, h)[:, None].repeat(w, 1)
    x = a * 10.2; lado = np.abs(a)
    alto = np.interp(lado, [0, .60, .88, 1.5, 2.2, np.pi], [8.6, 9.0, 15.5, 14.5, 13.0, 12.5]); y = v * alto
    P = np.stack([np.cos(a) * 10.2, y, np.sin(a) * 10.2], -1)
    alt = .45 * grao(P) + .03 * ruido(P, .5, 2); cor = np.zeros((h, w, 4)); asp = np.full((h, w), .42)
    # Viés nas duas bordas, forro de camurça por dentro.
    for d in (y - 1.1, alto - 1.1 - y):
        alt += .12 * sino(d, .28) - .10 * sino(d - .42, .09); cor[..., 0] = np.maximum(cor[..., 0], rampa(.34 - np.abs(d), 0, .07))
        dentro = rampa(-d, .3, .4); cor[..., 2] = np.maximum(cor[..., 2], dentro); asp = np.where(dentro > .5, .9, asp); alt -= .1 * dentro
        s, t = costura(d - .75, x, .36); alt += s; cor[..., 1] = np.maximum(cor[..., 1], t * .7)
    dentro = rampa(y, 1.5, 1.7) * rampa(alto - 1.5 - y, 0, .2)
    # Gomos: testa em três, lateral inteira, nuca em dois; cada sulco tem costura dos dois lados e franzido.
    for c in (.66, 1.95, 2.75):
        d = (lado - c) * 10.2 + .35 * np.sin(v * 3)
        alt += dentro * (-.16 * sino(d, .16) + .05 * np.sin(y * 4.4 + 2 * ruido(P, .9, 4)) * np.exp(-np.abs(d) / .9))
        for s in (-.3, .3):
            q, t = costura(d - s, y, .36); alt += q * dentro; cor[..., 1] = np.maximum(cor[..., 1], t * dentro * .7)
    cor[..., 3] = rampa(lado - .66, 0, .01) * rampa(1.95 - lado, 0, .01) * dentro
    # Furo do ouvido.
    r = np.hypot((lado - 1.66) * 10.2, y - alto * .47)
    alt += .16 * sino(r - 1.35, .25) - .35 * rampa(1.1 - r, 0, .3); cor[..., 0] = np.maximum(cor[..., 0], rampa(.28 - np.abs(r - 1.35), 0, .07)); cor[..., 2] = np.maximum(cor[..., 2], rampa(1.05 - r, 0, .1))
    # Marca na testa.
    yy = y - alto * .5
    f = np.maximum(np.abs(x) - 2.1, np.abs(np.abs(yy + .5 * np.abs(x) - .55) - .48) - .22); m = rampa(-f, -.02, .06); alt += .03 * m; cor[..., 1] = np.maximum(cor[..., 1], m)
    return relevo(alt, P) + (asp, cor)


def tira(h=120, w=1016):
    x = np.linspace(0, 40, w)[None].repeat(h, 0); y = np.linspace(-1.6, 1.6, h)[:, None].repeat(w, 1); P = np.stack([x, y, 0 * x], -1)
    alt = grao(P) + .10 * rampa(1.35 - np.abs(y), 0, .2); cor = np.zeros((h, w, 4)); cor[..., 0] = rampa(np.abs(y), 1.15, 1.2)
    for c in (-.85, .85):
        s, t = costura(y - c, x, .36); alt += s; cor[..., 1] = np.maximum(cor[..., 1], t * .8)
    return relevo(alt, P) + (np.full((h, w), .5), cor)


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "assets/corpo3d"
    rel, cores = np.zeros((512, 1024, 4)), np.zeros((512, 1024, 4))
    for y0, (n, vao, asp, cor) in ((0, faixa()), (384, tira())):
        b = np.concatenate([n[..., :2] * .5 + .5, vao[..., None], asp[..., None]], -1); h = b.shape[0] + 8
        rel[y0:y0 + h] = np.pad(b, ((4, 4), (4, 4), (0, 0)), "edge"); cores[y0:y0 + h] = np.pad(np.clip(cor, 0, 1), ((4, 4), (4, 4), (0, 0)), "edge")
    Image.fromarray((rel * 255).round().clip(0, 255).astype(np.uint8), "RGBA").save(os.path.join(saida, "capacete_boxe.webp"), lossless=True, exact=True, method=6)
    Image.merge("RGBA", [Image.fromarray((cores[..., k] * 255).astype(np.uint8)).resize((512, 256), Image.LANCZOS) for k in range(4)]).save(os.path.join(saida, "capacete_boxe_cor.webp"), lossless=True, exact=True, method=6)


if __name__ == "__main__":
    main()
