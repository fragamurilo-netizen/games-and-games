"""Esculpe o relevo muscular do boneco da luta 2D (assets/anatomy/sculpt.png). Precisa de numpy, scipy e Pillow.

python3 tools/bake_sculpt.py [--previa /tmp/previa.png]

Três painéis de 512 x 512 lado a lado: tronco (meia volta, do esterno à coluna; o outro lado é espelhado),
braço e perna (volta inteira: 0 = frente, 90 = lado de fora, 180 = trás, 270 = lado de dentro). O shader dos
lutadores (StageFX.ACTORS) lê o painel pelo ângulo de cada ponto da pele, então o músculo gira com o corpo.
R e G: inclinação do relevo (volta e comprimento; 128 = plano). B: oclusão dos sulcos (255 = aberto).
As medidas são as do Rig2D (1 U perto de 20 cm): cada músculo é um contorno na pele, com altura própria.
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

OUT = Path(__file__).resolve().parents[1] / "assets/anatomy/sculpt.png"
SIZE, PAD, SS = 512, 16, 2
INNER = SIZE - 2 * PAD
SLOPE = 1.2          # inclinação que ocupa a faixa inteira do canal


class Panel:
    """Pele aberta: x em U ao longo da volta, y em U ao longo do membro."""

    def __init__(self, width, top, bottom, wrap, grow):
        self.w, self.top, self.bottom, self.wrap = width, top, bottom, wrap
        self.grow = grow      # quanto cada ventre avança além do contorno, para encostar no vizinho
        self.nx, self.ny = INNER * SS, SIZE * SS
        self.sx, self.sy = self.nx / width, self.ny / (bottom - top)
        # Três voltas, para um músculo poder cruzar a emenda.
        self.h = np.zeros((self.ny, self.nx * 3), np.float32)
        ys, xs = np.mgrid[0:self.ny, 0:self.nx * 3].astype(np.float32)
        self.X = xs / self.sx - width
        self.Y = ys / self.sy + top

    def _mask(self, pts):
        # Curva fechada de Catmull-Rom: nenhum músculo tem canto vivo.
        p = np.array(pts, float)
        n, out = len(p), []
        for i in range(n):
            a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
            for t in np.linspace(0, 1, 14, endpoint=False):
                out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                  + (3 * b - a - 3 * c + d) * t ** 3))
        q = [((x + self.w) * self.sx, (y - self.top) * self.sy) for x, y in out]
        img = Image.new("L", (self.nx * 3, self.ny), 0)
        ImageDraw.Draw(img).polygon(q, fill=255)
        return np.asarray(img) > 0

    def muscle(self, pts, height, round_=0.16, peak=None, fibre=None, fine=0.0, mode="max"):
        """Ventre: sobe da borda em `round_` U e culmina em `peak`; `fibre` é a direção das fibras (graus)."""
        shifts = [0.0] if not self.wrap else [-self.w, 0.0, self.w]
        for s in shifts:
            m = self._mask([(x + s, y) for x, y in pts])
            if not m.any():
                continue
            grown = distance_transform_edt(~m, sampling=(1 / self.sy, 1 / self.sx)) < min(self.grow, round_ * 0.4)
            d = distance_transform_edt(grown, sampling=(1 / self.sy, 1 / self.sx)).astype(np.float32)
            k = np.clip(d / round_, 0, 1)
            dome = np.sqrt(np.maximum(0.0, 1 - (1 - k) ** 2))
            if peak is not None:
                px, py, rx, ry = peak
                r = ((self.X - px - s) / rx) ** 2 + ((self.Y - py) / ry) ** 2
                dome = dome * (0.56 + 0.44 * np.exp(-0.9 * r))
            if fibre is not None and fine > 0:
                a = np.radians(fibre)
                across = -(self.X - s) * np.sin(a) + self.Y * np.cos(a)
                along = (self.X - s) * np.cos(a) + self.Y * np.sin(a)
                wave = np.sin(across * 62 + 2.1 * np.sin(along * 3.7 + across * 9.0)) + 0.6 * np.sin(across * 111 + 1.7 * along)
                dome = dome * (1 + 0.2 * fine * wave * k)
            v = dome * height
            if mode == "max":
                self.h = np.maximum(self.h, v)
            else:
                self.h = self.h + v

    def groove(self, pts, depth, width):
        """Sulco ao longo de uma linha (linha alba, coluna, borda de tendão)."""
        for s in ([0.0] if not self.wrap else [-self.w, 0.0, self.w]):
            img = Image.new("L", (self.nx * 3, self.ny), 255)
            q = [((x + s + self.w) * self.sx, (y - self.top) * self.sy) for x, y in pts]
            ImageDraw.Draw(img).line(q, fill=0, width=2, joint="curve")
            d = distance_transform_edt(np.asarray(img) > 0, sampling=(1 / self.sy, 1 / self.sx)).astype(np.float32)
            self.h -= depth * np.exp(-(d / width) ** 2)

    def mirror(self):
        c = self.h[:, self.nx:2 * self.nx]
        self.h = np.concatenate([c[:, ::-1], c, c[:, ::-1]], axis=1)

    def bake(self, soft):
        if not self.wrap:
            self.mirror()
        # A fáscia e a pele não descem até o fundo entre dois músculos: esticam de um para o outro.
        h = self.h
        for r, k in ((0.11, .55), (0.05, .6)):
            wide = gaussian_filter(h, (r * self.sy, r * self.sx))
            h = np.maximum(h, h + k * np.maximum(0.0, wide - h))
        h = 0.72 * gaussian_filter(h, (soft * self.sy, soft * self.sx)) + 0.28 * gaussian_filter(h, (4 * soft * self.sy, 4 * soft * self.sx))
        gy, gx = np.gradient(h)
        gx, gy = gx * self.sx, gy * self.sy
        # Oclusão: quanto o ponto está abaixo da pele em volta, em duas distâncias.
        ao = np.zeros_like(h)
        for r, k in ((0.05, 7.5), (0.14, 5.0)):
            ao += k * np.maximum(0.0, gaussian_filter(h, (r * self.sy, r * self.sx)) - h)
        ao = np.exp(-1.35 * ao)
        a, b = self.nx - PAD * SS, 2 * self.nx + PAD * SS
        maps = [np.clip(0.5 + 0.5 * gx / SLOPE, 0, 1), np.clip(0.5 + 0.5 * gy / SLOPE, 0, 1), np.clip(ao, 0, 1)]
        out = np.stack([m[:, a:b].reshape(SIZE, SS, SIZE, SS).mean((1, 3)) for m in maps], -1)
        return (out * 255 + 0.5).astype(np.uint8)


def torso():
    # x: 0 = esterno, 1,25 = lado, 2,5 = coluna. y = 2,56 - t (0 na base do pescoço, 2,08 no cós).
    p = Panel(2.5, 0.0, 2.08, False, .05)
    # Costas: o grande dorsal abre da lombar à axila; por cima vêm trapézio e escápula.
    p.muscle([(1.08, .60), (1.32, .52), (1.75, .74), (2.2, .98), (2.43, 1.28), (2.38, 1.72), (2.05, 1.62), (1.68, 1.36),
              (1.32, 1.1), (1.12, .88)], .15, .34, (1.42, .84, .42, .42), 38, .035)
    p.muscle([(2.18, 1.0), (2.46, .92), (2.47, 2.08), (2.2, 2.06), (2.12, 1.6)], .118, .15, (2.32, 1.55, .3, .6), 88, .02)
    p.muscle([(1.52, .36), (1.95, .42), (2.16, .66), (1.92, .84), (1.6, .72), (1.36, .56)], .128, .18, (1.78, .58, .3, .2), 14, .035)
    p.muscle([(1.2, .62), (1.58, .7), (1.84, .88), (1.56, .93), (1.24, .82)], .125, .13, (1.45, .77, .3, .14), 18, .03)
    p.muscle([(2.48, .02), (1.92, .02), (1.5, .2), (1.62, .34), (2.06, .42), (2.24, .78), (2.42, 1.16), (2.49, 1.2)], .135, .2,
             (2.16, .3, .36, .3), -24, .035)
    # Flanco: oblíquo externo e as pontas do serrátil entre as costelas.
    p.muscle([(.52, 1.12), (.8, 1.04), (1.16, 1.1), (1.48, 1.42), (1.62, 1.8), (1.42, 2.02), (1.0, 2.06), (.62, 1.86), (.47, 1.5)],
             .092, .2, (.98, 1.66, .5, .4), 54, .045)
    for i in range(5):
        x, y = .99 - .062 * i, .80 + .125 * i
        p.muscle([(x + .22, y - .085), (x + .07, y - .045), (x - .11, y + .055), (x - .125, y + .1), (x + .03, y + .085), (x + .2, y + .02)],
                 .09 - .006 * i, .075)
    # Peitoral: feixe clavicular e esternal, com a borda de baixo mais grossa.
    p.muscle([(.05, .2), (.4, .13), (.76, .16), (.98, .36), (.98, .54), (.86, .74), (.62, .855), (.3, .87), (.08, .8), (.03, .5)],
             .158, .19, (.54, .64, .42, .24), -12, .035)
    p.groove([(.06, .36), (.4, .345), (.8, .4)], .014, .05)
    # Reto do abdome: três pares e a faixa longa de baixo.
    for y, hh, w, z in ((1.0, .105, .3, .098), (1.235, .108, .31, .104), (1.48, .12, .3, .1)):
        p.muscle([(.028, y - hh), (w * .6, y - hh * 1.05), (w, y - hh * .8), (w + .02, y), (w, y + hh * .8), (w * .6, y + hh), (.028, y + hh)],
                 z, .085)
    p.muscle([(.02, 1.625), (.2, 1.62), (.31, 1.7), (.27, 1.92), (.14, 2.12), (.02, 2.12)], .084, .12)
    p.groove([(0.0, .9), (0.0, 2.1)], .034, .028)
    p.groove([(.385, .98), (.41, 1.3), (.4, 1.62), (.3, 1.98)], .026, .055)
    p.groove([(0.0, .1), (0.0, .88)], .034, .04)
    p.groove([(0.0, 1.695), (.004, 1.71)], .05, .032)
    p.groove([(2.5, .5), (2.5, 2.1)], .06, .05)
    # Clavícula e borda da escápula.
    p.muscle([(.06, .06), (.42, .035), (.9, .06), (.9, .115), (.42, .105), (.07, .135)], .115, .05)
    p.groove([(2.12, .5), (2.02, .74), (1.82, .9)], .022, .055)
    return p.bake(.011)


def deg(panel_w):
    return lambda a: a / 360.0 * panel_w


def arm():
    W = 1.72
    g = deg(W)
    p = Panel(W, 0.0, 2.6, True, .045)
    E = lambda pts: [(g(a), y) for a, y in pts]
    P = lambda a, y, ra, ry: (g(a), y, g(ra), ry)
    # Tríceps: cabeça longa, cabeça lateral e o tendão chato que leva ao cotovelo.
    p.muscle(E([(188, .12), (222, .22), (236, .5), (226, .86), (204, 1.06), (186, .9), (178, .5)]), .118, .14, P(208, .55, 32, .34), 90, .03)
    p.muscle(E([(150, .2), (176, .22), (180, .52), (172, .84), (150, .92), (126, .76), (120, .5), (132, .3)]), .122, .13, P(148, .52, 30, .28), 82, .03)
    p.muscle(E([(182, .84), (206, 1.02), (200, 1.26), (180, 1.33), (160, 1.24), (152, 1.0), (170, .84)]), .062, .1)
    # Braquial e bíceps.
    p.muscle(E([(64, .62), (92, .66), (100, .95), (86, 1.24), (58, 1.28), (48, .95)]), .076, .1)
    p.muscle(E([(-44, .34), (0, .26), (38, .38), (54, .68), (46, 1.0), (14, 1.22), (-12, 1.22), (-46, 1.0), (-60, .68)]), .138, .19, P(-2, .74, 44, .3), 90, .025)
    p.groove(E([(-2, .34), (0, .62)]), .012, .04)
    # Deltoide em três feixes que convergem no úmero.
    p.muscle(E([(-16, -.1), (90, -.24), (196, -.1), (184, .2), (142, .46), (98, .66), (76, .64), (38, .42), (2, .2)]), .165, .24, P(88, .16, 78, .32), 84, .04)
    p.groove(E([(52, -.1), (62, .2), (80, .5)]), .024, .05)
    p.groove(E([(132, -.1), (122, .22), (98, .52)]), .024, .05)
    # Antebraço: braquiorradial, extensores, flexores, ulna e tendões do punho.
    p.muscle(E([(84, 1.06), (104, 1.28), (92, 1.58), (58, 1.9), (30, 2.08), (22, 1.86), (40, 1.5), (58, 1.2)]), .112, .12, P(72, 1.46, 34, .26), 100, .035)
    p.muscle(E([(112, 1.3), (134, 1.42), (136, 1.76), (116, 2.12), (92, 2.26), (84, 2.0), (92, 1.64)]), .1, .1, P(112, 1.64, 26, .28), 98, .04)
    p.muscle(E([(144, 1.42), (166, 1.52), (164, 1.86), (146, 2.2), (132, 2.1), (136, 1.74)]), .084, .08)
    p.muscle(E([(196, 1.38), (246, 1.3), (300, 1.34), (338, 1.42), (330, 1.76), (290, 2.1), (240, 2.12), (204, 1.8)]), .108, .16, P(262, 1.6, 60, .28), 92, .035)
    p.groove(E([(180, 1.44), (182, 1.9), (178, 2.4)]), .022, .04)
    p.groove(E([(268, 1.42), (276, 1.8), (284, 2.2)]), .016, .04)
    for a in (-14, 10, 100, 124):
        p.muscle(E([(a - 5, 2.1), (a + 5, 2.1), (a + 4, 2.58), (a - 4, 2.58)]), .02, .022, mode="add")
    p.muscle(E([(160, 1.24), (180, 1.2), (200, 1.24), (198, 1.42), (180, 1.5), (162, 1.42)]), .082, .08)
    p.groove(E([(-34, 1.31), (0, 1.35), (34, 1.31)]), .03, .05)
    return p.bake(.010)


def leg():
    W = 2.35
    g = deg(W)
    p = Panel(W, 0.0, 3.7, True, .065)
    E = lambda pts: [(g(a), y) for a, y in pts]
    P = lambda a, y, ra, ry: (g(a), y, g(ra), ry)
    # Coxa: reto femoral, vastos, trato iliotibial, posteriores e adutores.
    p.muscle(E([(230, .0), (300, -.05), (318, .5), (300, 1.0), (268, 1.3), (238, .9), (224, .4)]), .1, .25)
    p.muscle(E([(118, .1), (170, .05), (178, .7), (168, 1.3), (146, 1.8), (124, 1.72), (118, 1.2), (110, .6)]), .13, .2, P(146, .95, 34, .5), 90, .03)
    p.muscle(E([(184, .05), (238, .2), (242, .8), (226, 1.4), (212, 1.86), (192, 1.7), (182, 1.0)]), .126, .2, P(210, .9, 34, .5), 90, .03)
    p.muscle(E([(34, .3), (92, .2), (106, .8), (98, 1.3), (66, 1.66), (38, 1.7), (26, 1.4), (30, .8)]), .142, .2, P(64, 1.12, 38, .5), 72, .04)
    p.muscle(E([(-40, .1), (26, .05), (36, .6), (28, 1.2), (12, 1.56), (-10, 1.56), (-28, 1.2), (-42, .6)]), .15, .2, P(-2, .8, 36, .5), 90, .035)
    p.muscle(E([(-34, 1.0), (-14, 1.3), (-14, 1.62), (-34, 1.84), (-62, 1.72), (-72, 1.4), (-56, 1.12)]), .142, .15, P(-42, 1.52, 28, .22), 110, .035)
    p.groove(E([(106, .3), (110, 1.0), (108, 1.7)]), .03, .05)
    # Joelho: patela, tendão e as duas almofadas ao lado.
    p.muscle(E([(-20, 1.74), (0, 1.68), (20, 1.74), (22, 1.9), (0, 2.02), (-22, 1.9)]), .118, .085)
    p.muscle(E([(-11, 1.96), (11, 1.96), (9, 2.24), (-9, 2.24)]), .075, .05)
    p.muscle(E([(28, 1.86), (62, 1.84), (66, 2.04), (34, 2.08)]), .068, .09)
    p.muscle(E([(-28, 1.86), (-62, 1.84), (-66, 2.04), (-34, 2.08)]), .068, .09)
    # Perna: tibial anterior, fibulares, sóleo e os dois gêmeos, o de dentro mais baixo.
    p.muscle(E([(64, 2.12), (96, 2.2), (104, 2.7), (92, 3.2), (76, 3.1), (66, 2.6)]), .074, .09, None, 90, .03)
    p.muscle(E([(108, 2.4), (132, 2.6), (140, 3.0), (164, 3.3), (150, 3.4), (116, 3.1), (100, 2.7)]), .078, .12)
    p.muscle(E([(252, 2.4), (228, 2.7), (220, 3.0), (196, 3.3), (210, 3.4), (244, 3.1), (260, 2.7)]), .078, .12)
    p.muscle(E([(112, 2.0), (172, 1.9), (179, 2.3), (170, 2.74), (142, 2.84), (112, 2.62), (100, 2.3)]), .142, .19, P(140, 2.36, 36, .32), 84, .03)
    p.muscle(E([(181, 1.92), (236, 2.0), (258, 2.34), (246, 2.76), (214, 2.98), (186, 2.8), (181, 2.3)]), .146, .19, P(216, 2.42, 38, .34), 96, .03)
    p.muscle(E([(14, 2.1), (42, 2.12), (58, 2.4), (52, 2.8), (24, 3.24), (8, 3.3), (10, 2.8), (8, 2.4)]), .106, .11, P(34, 2.46, 22, .32), 96, .035)
    p.groove(E([(4, 2.24), (4, 2.7), (0, 3.2)]), .018, .035)
    p.muscle(E([(170, 2.86), (190, 2.86), (187, 3.4), (193, 3.7), (167, 3.7), (173, 3.4)]), .1, .06)
    p.groove(E([(156, 3.2), (158, 3.6)]), .03, .06)
    p.groove(E([(204, 3.2), (202, 3.6)]), .03, .06)
    p.groove(E([(140, 1.88), (180, 1.94), (220, 1.88)]), .036, .07)
    return p.bake(.013)


if __name__ == "__main__":
    with Pool(3) as pool:
        jobs = [pool.apply_async(f) for f in (torso, arm, leg)]
        atlas = np.concatenate([j.get() for j in jobs], axis=1)
    Image.fromarray(atlas).save(OUT)
    print("ok", OUT, atlas.shape)
    if "--previa" in sys.argv:
        g = (atlas[..., :2].astype(float) / 255 * 2 - 1) * SLOPE
        n = np.dstack([-g[..., 0], -g[..., 1], np.ones(g.shape[:2])])
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        L = np.array([-.45, -.7, .55]); L /= np.linalg.norm(L)
        s = np.clip(n @ L, 0, 1) * (atlas[..., 2] / 255.0)
        Image.fromarray((np.clip(s * 1.25, 0, 1) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--previa") + 1])
