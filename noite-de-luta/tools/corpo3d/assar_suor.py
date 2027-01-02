"""Assa o suor da pele (assets/corpo3d/suor.webp de 1024 e pc/imagem/suor.webp de 2048). Precisa de numpy e pillow.
python3 tools/corpo3d/assar_suor.py [pasta de provas]

Duas folhas que se repetem, uma embaixo da outra na mesma imagem:
  gotas  24 x 24 cm de pele. Gotas paradas de 0,3 a 2,4 mm, redondas de meio milímetro e irregulares quando grandes.
  fios   32 cm de largura por 64 cm de descida. Caminhos que o suor abre ao escorrer, com as contas que ficam para trás.
Canais: R e G inclinação da água (de -2 a 2, apontando para fora da gota), B altura de nascimento (a água aparece onde
B passa de 1 menos o suor, então a gota nasce no meio e cresce) e A, nas gotas a espessura do filme entre elas e nos
fios o sorteio de cada caminho, que decide a hora em que a gota desce por ele.
"""
import os, sys
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
JOGO = os.path.join(AQUI, "../..")
N = 2048
TETO = 2.0


def ruido(n, celulas, rng, eixo=2):
    """Ruído de valor que se repete na borda, com curva suave entre os pontos."""
    t = np.arange(n) / n * celulas
    i = np.floor(t).astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a, b = i % celulas, (i + 1) % celulas
    if eixo == 1:
        g = rng.random(celulas)
        return g[a] * (1 - f) + g[b] * f
    g = rng.random((celulas, celulas))
    alto = g[a] * (1 - f)[:, None] + g[b] * f[:, None]
    return alto[:, a] * (1 - f) + alto[:, b] * f


def gotas(rng):
    mm = N / 240.0
    alto = np.zeros((N, N), np.float32)   # nascimento
    sx = np.zeros((N, N), np.float32)
    sy = np.zeros((N, N), np.float32)
    ocupa = np.zeros((N, N), bool)
    cheio = .55 * ruido(N, 9, rng) + .45 * ruido(N, 23, rng)
    tamanhos = np.concatenate([
        rng.uniform(1.55, 2.35, 120), rng.uniform(1.0, 1.55, 520),
        rng.uniform(.62, 1.0, 2100), rng.uniform(.34, .62, 6200)])
    postas = 0
    for raio in tamanhos:
        r = raio * mm
        for _ in range(7):
            cx, cy = rng.integers(0, N, 2)
            if cheio[cy, cx] < rng.uniform(.22, .62):
                continue
            folga = int(r * 1.16) + 1
            ys = np.arange(cy - folga, cy + folga + 1)
            xs = np.arange(cx - folga, cx + folga + 1)
            if ocupa[np.ix_(ys % N, xs % N)].any():
                continue
            break
        else:
            continue
        lado = int(r * 1.5) + 3
        ys = np.arange(cy - lado, cy + lado + 1)
        xs = np.arange(cx - lado, cx + lado + 1)
        gy, gx = np.meshgrid(ys - cy, xs - cx, indexing="ij")
        gira = rng.uniform(0, np.pi)
        c, s = np.cos(gira), np.sin(gira)
        estica = 1 + rng.uniform(.0, .10 + .13 * min(raio, 1.6))
        u = (gx * c + gy * s) / (r * estica)
        v = (-gx * s + gy * c) * estica / r
        ang = np.arctan2(v, u)
        # A borda agarra nos poros: quanto maior a gota, menos redonda.
        torto = min(raio, 2.) * .055
        borda = 1 + torto * (np.sin(2 * ang + rng.uniform(0, 7)) * .6 + np.sin(3 * ang + rng.uniform(0, 7)) * .7
                             + np.sin(5 * ang + rng.uniform(0, 7)) * .35)
        d = np.hypot(u, v) / borda
        dentro = d < 1
        # Calota de esfera: o contato da água com a pele fica entre 48 e 66 graus.
        contato = np.sin(np.radians(rng.uniform(48, 66)))
        seno = np.clip(d * contato, 0, .97)
        incl = seno / np.sqrt(1 - seno * seno)
        dist = np.maximum(np.hypot(gx, gy), 1e-3)
        # A gota fina nasce primeiro; a grande só existe no corpo encharcado. De longe o shader corta as grandes por aqui.
        pico = rng.uniform(.52, 1.0) if raio < .62 else rng.uniform(.40, .80) if raio < 1.0 else rng.uniform(.20, .52)
        b = pico * (.34 + .66 * np.sqrt(np.clip(1 - d * d, 0, 1)))
        iy, ix = ys % N, xs % N
        sel = np.ix_(iy, ix)
        troca = dentro & (b > alto[sel])
        alto[sel] = np.where(troca, b, alto[sel])
        sx[sel] = np.where(troca, incl * gx / dist, sx[sel])
        sy[sel] = np.where(troca, incl * gy / dist, sy[sel])
        ocupa[sel] |= d < 1.14
        postas += 1
    filme = (.30 * ruido(N, 7, rng) + .30 * ruido(N, 17, rng) + .22 * ruido(N, 41, rng) + .18 * ruido(N, 97, rng))
    filme = np.clip((filme - .24) / .52, 0, 1)
    print("gotas", postas, "cobertura %.3f" % (alto > 0).mean())
    return np.dstack([sx, sy, alto, filme.astype(np.float32)])


def fios(rng):
    mmx, mmy = N / 320.0, N / 640.0
    alto = np.zeros((N, N), np.float32)
    sx = np.zeros((N, N), np.float32)
    sy = np.zeros((N, N), np.float32)
    perto = np.full((N, N), 1e9, np.float32)
    sorte = np.zeros((N, N), np.float32)
    xs = np.arange(N)
    caminhos = 15
    for j in range(caminhos):
        # Desce quase reto e dá passos para o lado onde um poro ou um pelo segura a água.
        centro = (j + rng.uniform(.2, .8)) / caminhos * N
        for celulas, mm in ((3, 11.), (7, 5.5), (17, 2.6), (43, 1.0), (89, .42)):
            centro = centro + (ruido(N, celulas, rng, 1) - .5) * 2 * mm * mmx
        meia = rng.uniform(.75, 1.55) * mmx * (.62 + .76 * ruido(N, 29, rng, 1))
        # Contas que o rastro deixa: a água se junta a cada 6 a 14 mm.
        conta = np.zeros(N)
        y = rng.uniform(0, 20) * mmy
        while y < N:
            tam = rng.uniform(.9, 1.9) * mmy * 1.35
            dy = (np.arange(N) - y + N / 2) % N - N / 2
            conta = np.maximum(conta, np.sqrt(np.clip(1 - (dy / tam) ** 2, 0, 1)) * rng.uniform(.35, 1.0))
            y += rng.uniform(5, 15) * mmy
        meia = np.maximum(meia, conta * 1.75 * mmx)
        forca = rng.uniform(.30, .92) + .30 * (ruido(N, 11, rng, 1) - .5) + .16 * (ruido(N, 37, rng, 1) - .5) + .16 * conta
        forca = np.clip(forca, .08, 1.0)
        dx = (xs[None, :] - centro[:, None] + N / 2) % N - N / 2
        d = np.abs(dx) / meia[:, None]
        perfil = np.sqrt(np.clip(1 - d * d, 0, 1))
        b = forca[:, None] * (.34 + .66 * perfil)
        seno = np.clip(d * np.sin(np.radians(44)), 0, .9)
        incl = seno / np.sqrt(1 - seno * seno) * np.sign(dx)
        # Inclinação ao longo da descida: só as contas têm começo e fim.
        h = perfil * meia[:, None] / mmx * .40
        ao_longo = -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2 * mmy
        troca = (d < 1) & (b > alto)
        alto = np.where(troca, b, alto)
        sx = np.where(troca, incl, sx)
        sy = np.where(troca, np.clip(ao_longo, -1.4, 1.4), sy)
        vizinho = np.abs(dx)
        troca = vizinho < perto
        perto = np.where(troca, vizinho, perto)
        sorte = np.where(troca, (j * .6180339 + .13) % 1.0, sorte)
    print("fios, cobertura %.3f" % (alto > 0).mean())
    return np.dstack([sx, sy, alto, sorte]).astype(np.float32)


def metade(a):
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) * .25


def grava(folhas, caminho):
    a = np.concatenate(folhas, 0)
    px = np.empty(a.shape, np.uint8)
    px[..., :2] = np.clip(np.round((a[..., :2] / TETO * .5 + .5) * 254), 0, 254)
    px[..., 2:] = np.clip(np.round(a[..., 2:] * 255), 0, 255)
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    Image.fromarray(px, "RGBA").save(caminho, lossless=True, quality=100, method=6, exact=True)
    print(caminho, px.shape, os.path.getsize(caminho) // 1024, "KB")


if __name__ == "__main__":
    rng = np.random.default_rng(20270101)
    folhas = [gotas(rng), fios(rng)]
    grava(folhas, os.path.join(JOGO, "pc/imagem/suor.webp"))
    grava([metade(f) for f in folhas], os.path.join(JOGO, "assets/corpo3d/suor.webp"))
    if len(sys.argv) > 1:
        for nome, f in zip(("gotas", "fios"), folhas):
            luz = np.clip(.5 + .5 * (f[..., 1] * -.6 + f[..., 0] * -.25), 0, 1)
            Image.fromarray(np.uint8(np.dstack([luz, f[..., 2], f[..., 3]]) * 255)).save(os.path.join(sys.argv[1], "suor_%s.png" % nome))
