"""Tatuagens desenhadas por conta: faixas que dão a volta, mandalas, geometria, tribal, letra, símbolo e peça de mão, pé, rosto e cabeça.

monta.py importa `desenhos()`: fichas iguais às de catalogo.py com `chapa`, uma função que devolve a densidade da tinta (0 a 1).
Nada aqui copia tatuagem de ninguém: tudo sai de régua, compasso e curva. As letras usam fontes livres (OFL) da pasta FONTES,
baixadas por baixar.py.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from catalogo import PARTES

FONTES = os.environ.get("TINTA_FONTES", "/root/work/tinta/f")
K = 4  # desenha quatro vezes maior e reduz
LISTA = []


def D(ident, nome, tema, partes, cm, estilo, fazer, volta=False):
    LISTA.append(dict(id=ident, nome=nome, tema=tema, partes=[PARTES[c] for c in partes], cm=cm, estilo=estilo, volta=volta, chapa=fazer))


def desenhos():
    return LISTA


# --- Lápis ------------------------------------------------------------------------------------------------------------

class Folha:
    """Tela com medida em pixels da chapa. `gira`: a faixa fecha a volta, e o que sai de um lado entra pelo outro."""

    def __init__(self, w, h, gira=False):
        self.w, self.h, self.gira = w, h, gira
        self.im = Image.new("L", (round(w * K), round(h * K)), 0)
        self.d = ImageDraw.Draw(self.im)

    def _voltas(self, pts):
        yield [(x * K, y * K) for x, y in pts]
        if self.gira:
            xs = [p[0] for p in pts]
            if min(xs) < 0:
                yield [((x + self.w) * K, y * K) for x, y in pts]
            if max(xs) > self.w:
                yield [((x - self.w) * K, y * K) for x, y in pts]

    def cheio(self, pts, a=1.0):
        for p in self._voltas(pts):
            if len(p) > 2:
                self.d.polygon(p, fill=round(255 * a))

    def disco(self, c, r, a=1.0):
        self.cheio(arco(c, r), a)

    def traco(self, pts, esp, a=1.0, fecha=False, ponta=True):
        """Linha de largura `esp` (número ou lista, uma por ponto), com a ponta redonda. Sem `ponta` ela acaba reta."""
        pts = [tuple(p) for p in pts]
        if fecha:
            pts = pts + [pts[0], pts[1]]
        n = len(pts)
        e = [esp] * n if np.isscalar(esp) else list(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(esp)), esp))
        for i in range(n - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            dx, dy = x1 - x0, y1 - y0
            c = math.hypot(dx, dy)
            if c < 1e-6:
                continue
            nx, ny = -dy / c / 2, dx / c / 2
            self.cheio([(x0 + nx * e[i], y0 + ny * e[i]), (x1 + nx * e[i + 1], y1 + ny * e[i + 1]), (x1 - nx * e[i + 1], y1 - ny * e[i + 1]), (x0 - nx * e[i], y0 - ny * e[i])], a)
            for j, (x, y), r in ((i, (x0, y0), e[i] / 2), (i + 1, (x1, y1), e[i + 1] / 2)):
                if r * K > 1 and (ponta or 0 < j < n - 1):
                    self.disco((x, y), r, a)

    def contorno(self, pts, esp, dentro=0.0):
        """Forma que tapa o que está atrás: preenche com `dentro` e passa a linha em volta."""
        self.cheio(pts, dentro)
        self.traco(pts, esp, fecha=True)

    def pontos(self, mapa, passo=3.0, raio=(.42, 1.05), seed=1, apaga=False):
        """Pontilhismo: um ponto por casa de uma grade torta, mais frequente e maior onde `mapa` (0 a 1) é maior."""
        r = np.random.default_rng(seed)
        ny, nx = int(self.h / passo / .866), int(self.w / passo)
        passo_x = self.w / max(1, nx)
        for j in range(ny):
            for i in range(nx):
                x = (i + .5 * (j % 2) + r.uniform(-.26, .26)) * passo_x
                y = (j + .5 + r.uniform(-.26, .26)) * passo * .866
                v = float(mapa(x, y)) if callable(mapa) else float(mapa[min(self.h - 1, int(y)), int(x) % self.w])
                if v > .02 and r.random() < min(1., v * 1.5):
                    self.disco((x, y), raio[0] + (raio[1] - raio[0]) * v, 0.0 if apaga else 1.0)

    def mapa(self):
        a = np.asarray(self.im).astype(np.float32) / 255
        a = a.reshape(round(self.h), K, round(self.w), K).mean((1, 3))
        return np.clip(a, 0, 1)


def arco(c, r, de=0., ate=360., n=None, achata=1., gira=0.):
    n = n or max(10, int(abs(ate - de) / 360 * (14 + 3.2 * math.sqrt(max(0., r) * K))))
    g = math.radians(gira)
    out = []
    for i in range(n + (abs(ate - de) < 359.9)):
        a = math.radians(de + (ate - de) * i / n)
        x, y = math.cos(a) * r, math.sin(a) * r * achata
        out.append((c[0] + x * math.cos(g) - y * math.sin(g), c[1] + x * math.sin(g) + y * math.cos(g)))
    return out


def bez(*p, n=18):
    """Curva de Bézier de qualquer grau."""
    p = np.array(p, float)
    t = np.linspace(0, 1, n + 1)[:, None]
    q = [np.repeat(x[None], n + 1, 0) for x in p]
    while len(q) > 1:
        q = [q[i] * (1 - t) + q[i + 1] * t for i in range(len(q) - 1)]
    return [tuple(v) for v in q[0]]


def liso(pts, n=10, fecha=False):
    """Curva que passa pelos pontos (Catmull-Rom)."""
    p = [np.array(v, float) for v in pts]
    m = len(p)
    out = []
    for i in range(m if fecha else m - 1):
        a, b, c, d = (p[(i - 1) % m], p[i], p[(i + 1) % m], p[(i + 2) % m]) if fecha else (p[max(0, i - 1)], p[i], p[i + 1], p[min(m - 1, i + 2)])
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    if not fecha:
        out.append(tuple(p[-1]))
    return out


def leva(pts, c=(0, 0), gira=0., k=1., espelha=False):
    g = math.radians(gira)
    return [(c[0] + k * ((-x if espelha else x) * math.cos(g) - y * math.sin(g)), c[1] + k * ((-x if espelha else x) * math.sin(g) + y * math.cos(g))) for x, y in pts]


def fumo(d, forca=.5, seed=2, sigma=9, longe=26):
    """Sombra de agulha em volta do desenho, mais forte perto dele."""
    h, w = d.shape
    cheio = nd.binary_fill_holes(nd.binary_closing(np.pad(d, 8) > .2, iterations=4))[8:-8, 8:-8]
    fora = nd.distance_transform_edt(~cheio)
    r = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((h, w)), sigma)
    r = np.clip(.5 + r / r.std() * .33, 0, 1)
    return np.maximum(d, np.where(cheio, 0, np.exp(-fora / longe) * r * forca))


# --- Faixas que dão a volta -------------------------------------------------------------------------------------------
# A largura da chapa é a volta inteira do braço (34 cm em 640 pixels: 18,8 pixels por centímetro).
VOLTA = 640
CM = VOLTA / 34


def faixa(alto_cm, pinta):
    def faz():
        f = Folha(VOLTA, round(alto_cm * CM) + 6, True)
        pinta(f, f.h)
        return f.mapa()
    return faz


def barra(f, y0, y1, a=1.0):
    f.cheio([(0, y0), (f.w, y0), (f.w, y1), (0, y1)], a)


def _simples(f, h): barra(f, 3, h - 3)


def _dupla(f, h):
    barra(f, 3, h * .62)
    barra(f, h * .78, h - 3)


def _tripla(f, h):
    for k in range(3):
        barra(f, 3 + k * (h - 10) / 2, 7 + k * (h - 10) / 2)


def _degrade(f, h):
    barra(f, 3, h * .30)
    f.pontos(lambda x, y: np.clip((1 - y / h) * 1.42 - .05, 0, 1) ** 1.25 if y > h * .28 else 0, 3.1, (.5, 1.7), 4)


def _grega(f, h):
    barra(f, 3, 8); barra(f, h - 8, h - 3)
    n = 16; c = f.w / n; a = h - 24; u = a / 5
    for i in range(n):
        x, y = i * c, 12
        # Meandro: uma linha só que entra, enrola e sai.
        p = [(0, 5), (0, 0), (4.4, 0), (4.4, 4), (1.7, 4), (1.7, 2), (3.1, 2)]
        k = c / 6.1
        f.traco([(x + px * k + k * .6, y + py * u + 0) for px, py in p], 4.6)
        f.traco([(x + k * .6, y + 5 * u), (x + c + k * .6, y + 5 * u)], 4.6)


def _arame(f, h):
    m = h / 2
    for s in (0, math.pi):
        pts = [(x, m + math.sin(x / f.w * math.pi * 2 * 14 + s) * 3.6) for x in np.linspace(-8, f.w + 8, 420)]
        f.traco(pts, 4.4, 0.0); f.traco(pts, 3.0)
    for i in range(7):
        x = (i + .5) * f.w / 7
        for k in (-1, 0, 1):
            f.traco(arco((x + k * 4.2, m), 7.5, -100, 100, achata=1.0, gira=0 if k % 2 else 180), 3.2)
        for a in (-58, -128, 52, 122):
            g = math.radians(a)
            f.traco([(x, m), (x + math.cos(g) * h * .55, m + math.sin(g) * h * .55)], [4.2, 3.2, .4])


def _corda(f, h):
    n = 22; c = f.w / n
    def fio(x, k=0.): return [(x + c * (1.9 * (t * t * (3 - 2 * t)) + k * math.sin(t * math.pi)), h * (.93 - .86 * t)) for t in np.linspace(0, 1, 15)]
    for i in range(-1, n + 1):
        x = i * c
        f.contorno(fio(x) + fio(x + c)[::-1], 2.8)
        for k in (.28, .50, .72):
            f.traco(fio(x + c * k)[3:-3], [.4, 1.5, .4])
        f.traco(arco((x + c * .5, h * .93), c * .5, 0, 180, achata=.34), 2.8); f.traco(arco((x + c * 2.4, h * .07), c * .5, 180, 360, achata=.34), 2.8)


def _corrente(f, h):
    n = 11; c = f.w / n; m = h / 2
    for i in range(n):
        x = (i + .5) * c
        f.cheio(elo(x, m, c * .64, h * .40)); f.cheio(elo(x, m, c * .64 - 9, h * .40 - 9), 0.0)
        f.traco(arco((x - c * .36, m), h * .26, 120, 240, achata=1.0), 1.6, 0.0)
    for i in range(n):
        x = (i + 1) * c
        f.cheio(elo(x, m, c * .36 + 2, 8.2), 0.0); f.cheio(elo(x, m, c * .36, 5.6))
        f.traco([(x - c * .22, m - 1.4), (x + c * .22, m - 1.4)], [.2, 1.6, .2], 0.0)


def elo(x, y, a, b):
    """Contorno de um retângulo de pontas redondas, `a` e `b` meias medidas."""
    r = min(a, b)
    return arco((x + a - r, y), r, -90, 90) + arco((x - a + r, y), r, 90, 270) if a > b else arco((x, y - b + r), r, 180, 360) + arco((x, y + b - r), r, 0, 180)


def folha_louro(c, k, gira, veio=True):
    p = bez((0, 0), (.36, -.30), (.30, -.74), (0, -1)) + bez((0, -1), (-.30, -.74), (-.36, -.30), (0, 0))
    return leva(p, c, gira, k), leva([(0, -.08), (0, -.80)], c, gira, k)


def _louro(f, h):
    m = h / 2; n = 20
    f.traco([(0, m), (f.w, m)], 2.6)
    for i in range(n):
        x = (i + .5) * f.w / n
        for s in (-1, 1):
            p, v = folha_louro((x - f.w / n * .25 * (s > 0), m), h * .56, 62 if s < 0 else 118)
            f.cheio(p); f.traco(v, [1.9, .3], 0.0)


def _tribos(f, h):
    """Faixa de motivo do Pacífico: dente de tubarão, ponta de lança, onda e casco."""
    barra(f, 3, h * .07); barra(f, h * .93, h - 3)
    n = 24; c = f.w / n
    for i in range(n):
        x = i * c
        f.cheio([(x + 1, h * .28), (x + c / 2, h * .10), (x + c - 1, h * .28)])
        f.cheio([(x + 1, h * .72), (x + c / 2, h * .90), (x + c - 1, h * .72)])
    barra(f, h * .30, h * .33); barra(f, h * .67, h * .70)
    n = 10; c = f.w / n; m = h / 2
    for i in range(n):
        x = (i + .5) * c
        f.cheio([(x - c * .46, m), (x, m - h * .145), (x + c * .46, m), (x, m + h * .145)])
        f.cheio([(x - c * .30, m), (x, m - h * .09), (x + c * .30, m), (x, m + h * .09)], 0.0)
        f.cheio([(x - c * .15, m), (x, m - h * .045), (x + c * .15, m), (x, m + h * .045)])
        for s in (-1, 1):
            f.cheio([(x + c * .5 - c * .18, m + s * h * .15), (x + c * .5, m + s * h * .035), (x + c * .5 + c * .18, m + s * h * .15)])


def _celta(f, h):
    """Trança de três cordas: a que vem da beira passa por cima da do meio."""
    n = 5; m = h / 2; A = h * .27; L = h * .17; volta = f.w / n
    def y(x, k): return m - A * math.sin(2 * math.pi * (x / volta + k / 3))
    def corda(k, x0, x1, abre=False):
        p = [(x, y(x, k)) for x in np.linspace(x0, x1, max(5, int((x1 - x0) / 2)))]
        for e, a in ((L + 7.5, 0.0),) * abre + ((L, 1.0), (L - 6.2, 0.0), (2.2, 1.0)):
            f.traco(p, e, a, ponta=False)
    for k in range(3):
        corda(k, 0, f.w)
    for i in range(n * 6):
        # Cruzamento de duas cordas vizinhas: no alto e embaixo, seis por volta da onda.
        x = (i + .5) * volta / 6
        pares = [(abs(y(x, a) - y(x, b)), a, b) for a, b in ((0, 1), (0, 2), (1, 2))]
        _, a, b = min(pares)
        ya, d = y(x, a) - m, volta * .01
        vem = lambda k: abs(y(x - d, k) - m) > abs(y(x + d, k) - m)
        corda(a if vem(a) else b, x - volta * .088, x + volta * .088, True)
    barra(f, 3, 7); barra(f, h - 7, h - 3)


def pinheiro(f, x, y, k, a=1.0, seed=0):
    r = np.random.default_rng(seed)
    n = 7
    f.cheio([(x - k * .03, y), (x + k * .03, y), (x + k * .03, y - k * .2), (x - k * .03, y - k * .2)], a)
    for i in range(n):
        t = i / n
        w = k * .30 * (1 - t * .88) * r.uniform(.86, 1.14); b = y - k * (.10 + .76 * t); alt = k * .24
        f.cheio([(x, b - alt), (x + w * .5, b - alt * .28), (x + w, b + r.uniform(0, k * .03)), (x + w * .4, b - k * .03), (x, b + k * .01), (x - w * .4, b - k * .03), (x - w, b + r.uniform(0, k * .03)), (x - w * .5, b - alt * .28)], a)


def _pinhal(f, h):
    r = np.random.default_rng(6)
    for i in range(34):
        pinheiro(f, (i + r.uniform(.2, .8)) * f.w / 34, h * .74, h * r.uniform(.30, .46), .55, i)
    for i in range(22):
        pinheiro(f, (i + r.uniform(.2, .8)) * f.w / 22, h * .84, h * r.uniform(.46, .78), 1.0, 90 + i)
    barra(f, h * .82, h * .92)
    f.pontos(lambda x, y: np.clip(1 - (y / h - .92) / .08, 0, 1) if y > h * .91 else 0, 2.6, (.5, 1.2), 3)


def serra(seed, n, lo, hi):
    """Linha de montanha que fecha a volta: picos alternados e cristas quebradas."""
    r = np.random.default_rng(seed)
    x = (np.arange(n) + r.uniform(-.28, .28, n)) / n
    y = np.where(np.arange(n) % 2 == 0, r.uniform(hi * .55, hi, n), r.uniform(lo, lo + (hi - lo) * .38, n))
    return x, y


def _montanhas(f, h):
    base = h - 5
    for seed, n, lo, hi, frente in ((3, 14, .34, .95, 0), (21, 18, .10, .46, 1)):
        x, y = serra(seed, n, lo, hi)
        pts = [(a * f.w, base - b * (h - 10)) for a, b in zip(x, y)]
        fecha = [(pts[-1][0] - f.w, pts[-1][1])] + pts + [(pts[0][0] + f.w, pts[0][1])]
        q = []
        r = np.random.default_rng(seed + 50)
        for a, b in zip(fecha, fecha[1:]):
            for s in np.linspace(0, 1, 6)[:-1]:
                q.append((a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * s + (r.uniform(-2.2, 2.2) if 0 < s else 0)))
        q.append(fecha[-1])
        f.cheio(q + [(fecha[-1][0], base), (fecha[0][0], base)], 1.0 if frente else 0.0)
        if frente:
            continue
        f.traco(q, 2.8)
        for i in range(0, n, 2):
            px, py = pts[i]; qx, qy = fecha[i + 2]; alto = base - py
            # O lado da sombra: fios que descem do pico pela encosta direita, cada vez mais curtos.
            for k in np.linspace(.03, .96, 11):
                sx, sy = px + (qx - px) * k, py + (qy - py) * k
                f.traco([(sx, sy), (sx - alto * .05, sy + alto * .16), (sx + alto * .03 - alto * .10 * k, min(base, sy + alto * (.60 - .25 * k) * r.uniform(.7, 1.1)))], [3.4, 2.4, .3])
            f.traco([(px, py), (px - alto * .03, py + alto * .22), (px + alto * .03, py + alto * .36), (px - alto * .02, py + alto * .62)], [2.4, 1.8, .4])
    for i in range(30):
        pinheiro(f, (i + .5) * f.w / 30 + 5 * math.sin(i * 2.4), base - h * (.10 + .05 * math.sin(i * 1.7)), h * (.17 + .05 * math.sin(i * 3.1)), 1.0, 300 + i)
    barra(f, base - 2, base + 2)


def _seigaiha(f, h, n=13, seed=0):
    r = f.w / n / 2; passo = r * .5
    linhas = int(h / passo) + 3
    for j in range(linhas):
        for i in range(-1, n + 1):
            c = (i * 2 * r + (r if j % 2 else 0), j * passo + r * .2)
            for k, a in ((1.0, 1.0), (.90, 0.0), (.74, 1.0), (.62, 0.0), (.47, 1.0), (.34, 0.0), (.20, 1.0)):
                f.disco(c, r * k, a)


def _ondas(f, h):
    _seigaiha(f, h)
    barra(f, 0, 6, 0.0); barra(f, h - 6, h, 0.0); barra(f, 3, 7); barra(f, h - 7, h - 3)


def _asteca(f, h):
    """Grega escalonada: degrau que termina em gancho."""
    barra(f, 3, h * .09); barra(f, h * .91, h - 3)
    n = 8; c = f.w / n; u = c / 10; v = (h * .78) / 10; t = h * .11
    for i in range(n):
        x = i * c
        esc = [(0, 10), (0, 9), (1, 9), (1, 7.4), (2, 7.4), (2, 5.8), (3, 5.8), (3, 4.2), (4, 4.2), (4, 10)]
        f.cheio([(x + a * u, t + b * v) for a, b in esc])
        gancho = [(4, 10), (4, 0), (9.6, 0), (9.6, 7.6), (6.1, 7.6), (6.1, 3.0), (7.9, 3.0), (7.9, 5.6), (7.2, 5.6), (7.2, 4.6), (7.0, 4.6), (7.0, 6.4), (8.7, 6.4), (8.7, 1.4), (5.0, 1.4), (5.0, 10)]
        f.cheio([(x + a * u, t + b * v) for a, b in gancho])


def _marajo(f, h):
    """Labirinto em espiral quadrada, como na cerâmica da ilha de Marajó: uma sobe, a outra desce."""
    barra(f, 3, 9); barra(f, h - 9, h - 3)
    n = 12; c = f.w / n; t0, t1 = 15, h - 15; a = t1 - t0; e = a / 11.5
    for i in range(n):
        x = (i + .5) * c; s = 1 if i % 2 else -1; m = h / 2
        p = [(-.50, .5), (-.50, -.43), (.36, -.43), (.36, .30), (-.24, .30), (-.24, -.18), (.12, -.18), (.12, .06), (-.02, .06)]
        f.traco([(x + u * c, m + s * v * a) for u, v in p], e)
        f.cheio([(x + u * c, m + s * v * a) for u, v in ((-.36, .5), (.36, .5), (.0, .40))])


def _triangulos(f, h):
    n = 18; c = f.w / n
    barra(f, 3, 6); barra(f, h - 6, h - 3)
    for i in range(n):
        x = i * c
        f.cheio([(x, h * .46), (x + c / 2, h * .13), (x + c, h * .46)])
        f.cheio([(x + c * .5, h * .54), (x + c, h * .87), (x + c * 1.5, h * .54)])
        f.traco([(x + c * .28, h * .58), (x + c * .0, h * .80), (x - c * .28, h * .58)], 1.7)
        f.cheio(arco((x + c, h * .24), 2.3))
        f.cheio([(x + c * .30, h * .42), (x + c / 2, h * .27), (x + c * .70, h * .42)], 0.0)


def _pontinhos(f, h):
    barra(f, h * .47, h * .53)
    for j, (n, r) in enumerate(((52, 3.1), (52, 2.2), (52, 1.5), (52, 1.0))):
        for i in range(n):
            x = (i + .5 * (j % 2)) * f.w / n
            d = h * (.10 + .105 * j)
            f.disco((x, h / 2 - d), r); f.disco((x, h / 2 + d), r)


def _escama(f, h, n=17, seed=2, some=True):
    r = f.w / n / 2; passo = r * .92
    for j in range(int(h / passo) + 2, -2, -1):
        for i in range(-1, n + 1):
            x, y = i * 2 * r + (r if j % 2 else 0), j * passo
            p = bez((x - r, y - r * .5), (x - r * 1.02, y + r * .45), (x - r * .3, y + r * .9), (x, y + r * 1.12)) + bez((x, y + r * 1.12), (x + r * .3, y + r * .9), (x + r * 1.02, y + r * .45), (x + r, y - r * .5))
            f.cheio(p, 0.0)
            f.traco(p, 2.5)
            for k in range(-3, 4):
                f.traco([(x + k * r * .24, y - r * .62), (x + k * r * .17, y + r * (.34 - .05 * abs(k)))], [3.3, 2.4, .2])


def _escamas(f, h):
    _escama(f, h)
    barra(f, 0, 5, 0.0); barra(f, h - 5, h, 0.0); barra(f, 2, 6); barra(f, h - 6, h - 2)


def hexa(c, r, gira=0): return arco(c, r, 0, 360, 6, gira=gira)


def _colmeia(f, h, n=17):
    r = f.w / n / math.sqrt(3); rng = np.random.default_rng(12)
    for j in range(-1, int(h / (1.5 * r)) + 2):
        for i in range(-1, n + 1):
            c = ((i + .5 * (j % 2)) * r * math.sqrt(3), j * 1.5 * r)
            t = abs(c[1] / h - .5) * 2
            if t + rng.uniform(-.24, .24) > .98:
                continue
            p = hexa(c, r * .90, 30)
            if rng.random() > .25 + t * .7:
                f.cheio(p)
                if rng.random() < .4:
                    f.cheio(hexa(c, r * .5, 30), 0.0); f.cheio(hexa(c, r * .28, 30))
            else:
                f.traco(p, 2.2, fecha=True)


def _xadrez(f, h):
    n = 36; c = f.w / n; m = round((h - 8) / c)
    for j in range(m):
        for i in range(n):
            if (i + j) % 2:
                f.cheio([(i * c, 4 + j * c), (i * c + c, 4 + j * c), (i * c + c, 4 + j * c + c), (i * c, 4 + j * c + c)])
    barra(f, 1, 4); barra(f, 4 + m * c, 7 + m * c)


def _espinhos(f, h):
    m = h / 2
    ramos = [[(x, m + math.sin(x / f.w * math.pi * 2 * 5 + s) * h * .20) for x in np.linspace(-10, f.w + 10, 340)] for s in (0, math.pi)]
    for k, p in enumerate(ramos):
        f.traco(p, 8.4, 0.0); f.traco(p, 5.0)
        for i in range(8, len(p) - 2, 11):
            (x0, y0), (x1, y1) = p[i], p[i + 1]
            a = math.atan2(y1 - y0, x1 - x0); s = 1 if (i // 11 + k) % 2 else -1
            g = a + s * 1.15
            f.cheio([(x0 - math.cos(a) * 4, y0 - math.sin(a) * 4), (x0 + math.cos(g) * h * .24, y0 + math.sin(g) * h * .24), (x0 + math.cos(a) * 5, y0 + math.sin(a) * 5)])


def _pulso(f, h):
    m = h * .55; p = []
    for i in range(4):
        x = i * f.w / 4; c = f.w / 4
        p += [(x, m), (x + c * .26, m), (x + c * .31, m - h * .09), (x + c * .36, m), (x + c * .42, m), (x + c * .455, m + h * .10), (x + c * .50, m - h * .46), (x + c * .56, m + h * .34), (x + c * .60, m), (x + c * .68, m), (x + c * .75, m - h * .13), (x + c * .82, m)]
    f.traco(p + [(f.w, m)], 3.2)


def _calcadao(f, h):
    """Onda larga do calçamento português: preto e branco da mesma largura."""
    barra(f, 3, 7); barra(f, h - 7, h - 3)
    def onda(x, y0): a = x / f.w * 2 * math.pi * 6; return y0 + h * .085 * (math.sin(a) + .22 * math.sin(2 * a + 1.2))
    xs = np.linspace(-6, f.w + 6, 300)
    for k in range(4):
        y0 = h * (.175 + .195 * k)
        f.cheio([(x, onda(x, y0)) for x in xs] + [(x, onda(x, y0 + h * .098)) for x in xs[::-1]])


def _renda(f, h):
    """Liga de renda: barra com fita, flores e bico de leque."""
    n = 16; c = f.w / n
    barra(f, 3, 6); barra(f, h * .15, h * .17)
    for i in range(n * 2):
        f.disco(((i + .5) * c / 2, h * .11), 2.4)
    for i in range(n):
        x = (i + .5) * c; y = h * .17
        R = c * .56
        for k, e in ((1.0, 2.6), (.84, 1.5)):
            f.traco(arco((x, h * .52), R * k, 0, 180, achata=1.5 * h / c / 2.6), e)
        for a in range(15, 180, 25):
            g = math.radians(a)
            q = (x + math.cos(g) * R * .92, h * .52 + math.sin(g) * R * .92 * 1.5 * h / c / 2.6)
            f.disco(q, 2.1)
            f.traco([(x, h * .50), q], .9)
        for a in range(0, 360, 60):
            f.cheio(leva(bez((0, 0), (4.5, -5), (3.5, -11), (0, -13)) + bez((0, -13), (-3.5, -11), (-4.5, -5), (0, 0)), (x, h * .36), a, h / 130))
        f.disco((x, h * .36), 3.0, 0.0); f.disco((x, h * .36), 1.7)
        f.traco([(i * c, y), (i * c + c / 2, h * .5), (i * c + c, y)], 1.0); f.traco([(i * c, h * .5), (i * c + c / 2, y), (i * c + c, h * .5)], 1.0)
    barra(f, h * .505, h * .525)


def _flores(f, h):
    """Ramo corrido com flores de cinco pétalas."""
    m = h / 2
    p = [(x, m + math.sin(x / f.w * math.pi * 2 * 4) * h * .17) for x in np.linspace(-8, f.w + 8, 260)]
    f.traco(p, 2.4)
    for i in range(24):
        x = (i + .5) * f.w / 24; y = m + math.sin(x / f.w * math.pi * 2 * 4) * h * .17
        q, v = folha_louro((x, y), h * .30, (35 if i % 2 else 145) + 10 * math.sin(i * 2.1))
        f.contorno(q, 1.8); f.traco(v, [1.3, .3])
    for i in range(8):
        x = (i + .5) * f.w / 8; y = m + math.sin(x / f.w * math.pi * 2 * 4) * h * .17
        flor(f, (x, y), h * .27, i * 17)


def flor(f, c, r, gira=0, n=5, cheia=False):
    for i in range(n):
        g = gira + i * 360 / n
        p = bez((0, 0), (-.52, -.34), (-.52, -.96), (-.07, -1.0)) + bez((-.07, -1.0), (0, -.90), (.07, -1.0)) + bez((.07, -1.0), (.52, -.96), (.52, -.34), (0, 0))
        f.contorno(leva(p, c, g, r), max(1.5, r * .075))
        for s in (-.16, 0, .16):
            f.traco(leva([(s * .4, -.24), (s, -.62)], c, g, r), [r * .07, .3])
    f.disco(c, r * .19, 0.0); f.disco(c, r * .13)
    for i in range(n * 2):
        g = math.radians(gira + i * 180 / n + 9)
        q = (c[0] + math.cos(g) * r * .34, c[1] + math.sin(g) * r * .34)
        f.traco([c, q], 1.0); f.disco(q, max(1.2, r * .045))


def _fogo(f, h):
    """Labareda de linha com ponto na base."""
    g = Folha(f.w, f.h, True); r = np.random.default_rng(5); n = 9; c = f.w / n
    for i in range(n):
        k = h * r.uniform(.70, .94); s = -1 if i % 3 == 1 else 1; x = (i + .5) * c
        q = [(-.62, .06), (-.60, -.20), (-.34, -.44), (-.26, -.62), (.10, -1.0)], [(.10, -1.0), (.04, -.76), (.16, -.58), (.30, -.50), (.48, -.72)], [(.48, -.72), (.47, -.50), (.62, -.24), (.62, .06)]
        g.cheio([(x + s * u * c, h * .90 + v * k) for parte in q for u, v in liso(parte, 8)])
    barra(g, h * .78, h)
    d = g.mapa() > .5
    e = nd.distance_transform_edt(np.tile(d, 3))[:, f.w:2 * f.w]
    m = np.where(d, np.clip(4.6 - e, 0, 1), 0)
    f.im = Image.fromarray((np.kron(m, np.ones((K, K))) * 255).astype(np.uint8)); f.d = ImageDraw.Draw(f.im)
    f.pontos(lambda x, y: np.clip((y / h - .34) * 1.55, 0, 1) if e[min(h - 1, int(y)), int(x) % f.w] > 7 else 0, 2.9, (.5, 1.75), 8)
    barra(f, h * .93, h - 2)


for ident, nome, tema, alto, pinta, partes, estilo in [
    ("faixa_simples", "Faixa preta", "ornamento", 2.4, _simples, "ablt", "preto"), ("faixa_dupla", "Duas faixas", "ornamento", 4.6, _dupla, "ablt", "preto"),
    ("faixa_tripla", "Três linhas", "ornamento", 2.2, _tripla, "ablt", "fina"), ("faixa_larga", "Faixa larga fechada", "ornamento", 8.5, _simples, "ablt", "preto"),
    ("faixa_degrade", "Faixa que vira ponto", "ornamento", 9.0, _degrade, "ablt", "pont"), ("faixa_grega", "Faixa grega", "grego", 4.4, _grega, "ablt", "preto"),
    ("faixa_arame", "Arame farpado", "clássico", 3.6, _arame, "abltn", "trad"), ("faixa_corda", "Corda", "mar", 2.6, _corda, "ablt", "trad"),
    ("faixa_corrente", "Corrente", "clássico", 3.4, _corrente, "ablt", "trad"), ("faixa_louro", "Louro em volta", "grego", 3.8, _louro, "ablt", "preto"),
    ("faixa_pacifico", "Faixa do Pacífico", "polinésio", 8.0, _tribos, "ablt", "trib"), ("faixa_celta", "Trança celta", "nórdico", 5.0, _celta, "ablt", "preto"),
    ("faixa_pinhal", "Pinheiros em volta", "natureza", 7.2, _pinhal, "ablt", "preto"), ("faixa_serra", "Serra em volta", "natureza", 5.6, _montanhas, "ablt", "grav"),
    ("faixa_ondas", "Ondas japonesas", "japão", 6.4, _ondas, "ablt", "jap"), ("faixa_asteca", "Grega asteca", "mexicano", 5.4, _asteca, "ablt", "preto"),
    ("faixa_marajo", "Labirinto marajoara", "brasil", 6.6, _marajo, "ablt", "preto"), ("faixa_triangulos", "Triângulos", "geométrico", 4.6, _triangulos, "ablt", "geo"),
    ("faixa_pontos", "Linha de pontos", "ornamento", 3.6, _pontinhos, "abltn", "pont"), ("faixa_escamas", "Escamas", "japão", 7.5, _escamas, "ablt", "jap"),
    ("faixa_colmeia", "Colmeia", "geométrico", 9.0, _colmeia, "ablt", "geo"), ("faixa_xadrez", "Xadrez", "clássico", 3.9, _xadrez, "ablt", "trad"),
    ("faixa_espinhos", "Ramo de espinhos", "natureza", 4.2, _espinhos, "ablt", "trad"), ("faixa_pulso", "Batimento", "símbolo", 3.2, _pulso, "ablt", "fina"),
    ("faixa_calcadao", "Calçadão", "brasil", 6.2, _calcadao, "ablt", "preto"), ("faixa_renda", "Liga de renda", "ornamento", 7.4, _renda, "tbl", "fina"),
    ("faixa_flores", "Ramo de flores em volta", "flor", 6.0, _flores, "abltn", "fina"), ("faixa_fogo", "Chamas em volta", "clássico", 8.0, _fogo, "ablt", "trad"),
]:
    D(ident, nome, tema, partes, 34, estilo, faixa(alto, pinta), True)


# --- Fechadas de padrão: cobrem o braço inteiro -----------------------------------------------------------------------

def tecido(alto_cm, pinta, some=(.0, .0)):
    """Manga de padrão. `some`: quanto a borda de cima e a de baixo se desmancham."""
    def faz():
        f = Folha(VOLTA, round(alto_cm * CM), True)
        pinta(f, f.h)
        d = f.mapa()
        y = np.linspace(0, 1, d.shape[0])[:, None]
        r = nd.gaussian_filter(np.random.default_rng(9).standard_normal(d.shape), (10, 10), mode="wrap"); r = r / np.abs(r).max() * .05
        for s, q in ((some[0], y), (some[1], 1 - y)):
            if s:
                d = d * np.clip((q + r) / s, 0, 1)
        return d
    return faz


def _noite(f, h): barra(f, 2, h - 2)


def _ponto_manga(f, h):
    barra(f, h * .0, h * .16)
    f.pontos(lambda x, y: np.clip(1.25 - y / h * 1.25, 0, 1) ** 1.1 if y > h * .14 else 0, 3.5, (.5, 1.95), 21)


def _cubos(f, h, n=12):
    a = f.w / n; r = a / math.sqrt(3)
    for j in range(-1, int(h / (1.5 * r)) + 2):
        for i in range(-1, n + 1):
            c = ((i + .5 * (j % 2)) * a, j * 1.5 * r)
            v = arco(c, r, -90, 270, 6)
            f.contorno(v, 2.2)
            f.cheio([v[3], v[4], c, v[2]])
            for t in np.linspace(.16, .84, 5):
                f.traco([(c[0] + (v[1][0] - c[0]) * t, c[1] + (v[1][1] - c[1]) * t), (c[0] + (v[1][0] - c[0]) * t, c[1] + (v[1][1] - c[1]) * t + r)], 1.5)


def _malha_hexa(f, h, n=9):
    """Estrela de seis pontas em malha, como azulejo mourisco."""
    a = f.w / n; r = a / math.sqrt(3)
    for j in range(-1, int(h / (1.5 * r)) + 2):
        for i in range(-1, n + 1):
            c = ((i + .5 * (j % 2)) * a, j * 1.5 * r)
            f.contorno(arco(c, r, -90, 270, 6), 3.0)
            p = []
            for k in range(12):
                g = math.radians(-90 + k * 30); q = r * (.86 if k % 2 == 0 else .46)
                p.append((c[0] + math.cos(g) * q, c[1] + math.sin(g) * q))
            f.cheio(p); f.cheio(leva([((x - c[0]) * .66, (y - c[1]) * .66) for x, y in p], c), 0.0)
            f.traco(arco(c, r * .22), 2.0, fecha=False); f.disco(c, r * .10)


def _pacifico(f, h):
    """Manga do Pacífico: painéis de dente de tubarão, onda, casco, lança e trama, com fio de pele entre eles."""
    r = np.random.default_rng(17); y = 6
    def dentes(y0, y1, n, vira):
        c = f.w / n
        for i in range(n):
            a, b = (y1, y0) if vira else (y0, y1)
            f.cheio([(i * c + 1, a), ((i + .5) * c, b), ((i + 1) * c - 1, a)])
    def espiral(x, y0, R, s):
        p = [(x + s * math.cos(a) * R * (1 - a / 14.2), y0 + math.sin(a) * R * (1 - a / 14.2)) for a in np.linspace(0, 11.4, 70)]
        f.traco(p, [R * .30, R * .22, R * .12])
    def cruz(y0, y1, n):
        c = f.w / n; m = (y0 + y1) / 2; a = (y1 - y0) / 2
        for i in range(n):
            x = (i + .5) * c
            f.cheio([(x - c * .5, y0), (x + c * .5, y0), (x, m - a * .08)]); f.cheio([(x - c * .5, y1), (x + c * .5, y1), (x, m + a * .08)])
            f.cheio([(x - c * .30, y0 + a * .14), (x + c * .30, y0 + a * .14), (x, m - a * .34)], 0.0); f.cheio([(x - c * .30, y1 - a * .14), (x + c * .30, y1 - a * .14), (x, m + a * .34)], 0.0)
            f.disco((x + c * .5, m), a * .17)
    def trama(y0, y1, n):
        c = f.w / n; m = round((y1 - y0) / c)
        for j in range(m):
            for i in range(n):
                x, yy = i * c, y0 + j * (y1 - y0) / m; a = (y1 - y0) / m
                for k in range(3):
                    if (i + j) % 2: f.traco([(x + 2, yy + (k + .5) * a / 3), (x + c - 2, yy + (k + .5) * a / 3)], a * .18, ponta=False)
                    else: f.traco([(x + (k + .5) * c / 3, yy + 2), (x + (k + .5) * c / 3, yy + a - 2)], c * .18, ponta=False)
    def ondas(y0, y1, n):
        c = f.w / n; R = min((y1 - y0) * .44, c * .46)
        for i in range(n): espiral((i + .5) * c, (y0 + y1) / 2, R, 1 if i % 2 else -1)
    def lancas(y0, y1, n):
        c = f.w / n; a = y1 - y0
        for i in range(n):
            x = (i + .5) * c
            f.cheio([(x, y0), (x + c * .42, y0 + a * .55), (x + c * .12, y0 + a * .48), (x + c * .12, y1), (x - c * .12, y1), (x - c * .12, y0 + a * .48), (x - c * .42, y0 + a * .55)])
    for alto, feito in ((.055, lambda a, b: dentes(a, b, 30, False)), (.15, lambda a, b: ondas(a, b, 8)), (.055, lambda a, b: dentes(a, b, 30, True)), (.15, lambda a, b: cruz(a, b, 7)), (.11, lambda a, b: trama(a, b, 18)),
                        (.055, lambda a, b: dentes(a, b, 24, False)), (.16, lambda a, b: lancas(a, b, 11)), (.14, lambda a, b: ondas(a, b, 9))):
        y1 = y + alto * h
        feito(y + 1, y1); barra(f, y1 + 3, y1 + 8); y = y1 + 12


def _tribal_manga(f, h):
    """Lâminas curvas encaixadas, duas mãos para cada lado."""
    for k in range(5):
        x = (k + .5) * f.w / 5
        for i, (y0, s, t) in enumerate(((.06, 1, 1.0), (.26, -1, 1.1), (.47, 1, 1.05), (.68, -1, 1.0))):
            lamina(f, (x + s * f.w * .01, h * y0), (x + s * f.w * .115, h * (y0 + .17)), (x - s * f.w * .03, h * (y0 + .36)), 17 * t, .5)
            lamina(f, (x + s * f.w * .085, h * (y0 + .02)), (x + s * f.w * .10, h * (y0 + .12)), (x + s * f.w * .015, h * (y0 + .21)), 8 * t, .35)
            lamina(f, (x - s * f.w * .045, h * (y0 + .10)), (x - s * f.w * .01, h * (y0 + .20)), (x - s * f.w * .085, h * (y0 + .29)), 9 * t, .5)


def lamina(f, a, b, c, esp, pico=.4, a_=1.0):
    """Lâmina tribal: curva de A a C puxada por B, grossa no `pico` e afiada nas pontas."""
    p = bez(a, b, c, n=36)
    t = np.linspace(0, 1, len(p))
    w = np.where(t < pico, np.sin(t / pico * math.pi / 2), np.cos((t - pico) / (1 - pico) * math.pi / 2)) ** .85 * esp
    f.cheio([(x + nx, y + ny) for (x, y), (nx, ny) in zip(p, normal(p, w / 2))] + [(x - nx, y - ny) for (x, y), (nx, ny) in list(zip(p, normal(p, w / 2)))[::-1]], a_)


def normal(p, w):
    q = np.gradient(np.array(p), axis=0)
    n = np.stack([-q[:, 1], q[:, 0]], 1) / (np.hypot(q[:, 0], q[:, 1])[:, None] + 1e-9)
    return n * np.asarray(w)[:, None]


def _discos(f, h):
    """Mandalas encostadas, com ponto no vão."""
    f.pontos(lambda x, y: .75, 3.0, (.5, 1.5), 31)
    for x, y, r, s in ((.0, .30, .30, 3), (.25, .68, .26, 4), (.5, .28, .29, 5), (.75, .70, .28, 6), (.25, .12, .16, 7), (.75, .16, .18, 8), (.5, .86, .17, 9), (.0, .86, .18, 10)):
        mandala(f, (x * f.w, y * h), r * h, s)


def anel(f, c, r0, r1, n, forma, esp=2.0, cheio=0.0, fase=0., veio=True, largo=1.):
    """Uma volta da mandala: `n` formas entre os raios r0 e r1."""
    a = r1 - r0; w = math.pi * (r0 + r1) / n * .98 * largo
    for i in range(n):
        g = fase + i * 360 / n
        o = (c[0] + math.sin(math.radians(g)) * r0, c[1] - math.cos(math.radians(g)) * r0)
        def leve(p): return leva([(x * w, -y * a) for x, y in p], o, g)
        if forma == "petala":
            p = bez((0, 0), (-.62, .12), (-.62, .62), (0, 1)) + bez((0, 1), (.62, .62), (.62, .12), (0, 0))
            f.contorno(leve(p), esp, cheio)
            if veio:
                f.cheio(leve(bez((0, .08), (-.24, .2), (-.24, .5), (0, .74)) + bez((0, .74), (.24, .5), (.24, .2), (0, .08))), 1.0 - cheio)
        elif forma == "lotus":
            p = bez((-.5, 0), (-.62, .46), (-.26, .74), (0, 1)) + bez((0, 1), (.26, .74), (.62, .46), (.5, 0))
            f.contorno(leve(p), esp, cheio)
            if veio:
                f.traco(leve(bez((-.30, 0), (-.38, .36), (-.16, .60), (0, .78)) + bez((0, .78), (.16, .60), (.38, .36), (.30, 0))), esp * .7)
                f.cheio(leve(bez((-.14, 0), (-.20, .26), (-.06, .44), (0, .54)) + bez((0, .54), (.06, .44), (.20, .26), (.14, 0))))
        elif forma == "gota":
            p = bez((0, 0), (-.20, .32), (-.44, .58), (-.36, .80)) + bez((-.36, .80), (-.26, 1.03), (.26, 1.03), (.36, .80)) + bez((.36, .80), (.44, .58), (.20, .32), (0, 0))
            f.contorno(leve(p), esp, cheio)
            if veio: f.disco(leve([(0, .72)])[0], min(a * .11, w * .13), 1.0 - cheio)
        elif forma == "ponta":
            f.cheio(leve([(-.5, 0), (0, 1), (.5, 0)]), 1.0)
            if veio: f.cheio(leve([(-.26, .08), (0, .62), (.26, .08)]), 0.0)
        elif forma == "arcos":
            p = [(math.cos(t) * .5, math.sin(t)) for t in np.linspace(0, math.pi, 18)]
            f.contorno(leve(p), esp, cheio)
            if veio:
                f.traco(leve([(x * .70, y * .68) for x, y in p]), esp * .6); f.disco(leve([(0, .26)])[0], min(a, w) * .15)
        elif forma == "bola":
            f.disco(leve([(0, .5)])[0], min(a, w) * .40)
            if veio: f.disco(leve([(0, .5)])[0], min(a, w) * .20, 0.0)
        elif forma == "risco":
            f.traco(leve([(0, 0), (0, 1)]), [esp, esp, .3])


def volta(f, c, r, esp): f.traco(arco(c, r, n=int(40 + r)), esp, fecha=True)


def sombra_ponto(f, c, r0, r1, n, seed, forca=.9):
    """Pontilhado que escurece para dentro de cada anel."""
    def m(x, y):
        r = math.hypot(x - c[0], y - c[1])
        return np.clip((r1 - r) / (r1 - r0), 0, 1) ** 1.4 * forca if r0 < r < r1 else 0
    x0, y0 = c[0] - r1, c[1] - r1
    g = np.random.default_rng(seed); p = 2.9
    for j in range(int(2 * r1 / (p * .866))):
        for i in range(int(2 * r1 / p)):
            x, y = x0 + (i + .5 * (j % 2) + g.uniform(-.25, .25)) * p, y0 + (j + g.uniform(-.25, .25)) * p * .866
            v = m(x, y)
            if v > .03 and g.random() < v * 1.3: f.disco((x, y), .5 + v * .75)


def mandala(f, c, R, seed, aberto=False):
    """Mandala sorteada: anéis de fora para dentro, cada um tapando o pé do outro."""
    r = np.random.default_rng(seed); n = int(r.choice([8, 10, 12, 16]))
    f.disco(c, R * .99, 0.0) if not aberto else None
    e = max(1.2, R * .013)
    formas = ["lotus", "petala", "arcos", "gota", "ponta", "petala", "lotus"]; r.shuffle(formas)
    raios = np.array([1.0, .80, .63, .48, .35, .23]) * R
    for k in range(5):
        a, b = raios[k + 1] * .93, raios[k]
        m = n * (2 if k < 1 and n < 16 else 1)
        anel(f, c, a, b, m, formas[k], e * 1.25, 0.0 if r.random() < .72 else 1.0, 180 / m if k % 2 else 0, True)
        if k in (1, 3): anel(f, c, a * 1.0, a + (b - a) * .55, m, "risco", e, fase=0 if k % 2 else 180 / m)
        f.disco(c, raios[k + 1] * .96, 0.0); volta(f, c, raios[k + 1] * .95, e * 1.3)
        if k % 2 == 0: anel(f, c, raios[k + 1] * .84, raios[k + 1] * .93, m * 2, "bola", veio=False); volta(f, c, raios[k + 1] * .82, e)
    anel(f, c, raios[5] * .25, raios[5] * .80, n, "petala", e, 0.0); f.disco(c, raios[5] * .22)
    f.disco(c, raios[5] * .09, 0.0)


for ident, nome, tema, alto, pinta, some, estilo in [
    ("fechada_preta", "Braço preto", "ornamento", 24, _noite, (0, 0), "preto"), ("fechada_ponto", "Fechada pontilhada", "ornamento", 24, _ponto_manga, (0, .0), "pont"),
    ("fechada_cubos", "Fechada de cubos", "geométrico", 24, _cubos, (.05, .05), "geo"), ("fechada_azulejo", "Fechada de azulejo", "geométrico", 24, _malha_hexa, (.05, .05), "geo"),
    ("fechada_pacifico", "Fechada do Pacífico", "polinésio", 25, _pacifico, (0, 0), "trib"), ("fechada_tribal", "Fechada tribal", "ornamento", 26, _tribal_manga, (0, 0), "trib"),
    ("fechada_mandala", "Fechada de mandalas", "ornamento", 24, _discos, (.06, .06), "pont"), ("fechada_escama", "Fechada de escamas", "japão", 24, lambda f, h: _escama(f, h, 15), (.07, .07), "jap"),
    ("fechada_seigaiha", "Fechada de ondas", "japão", 24, lambda f, h: _seigaiha(f, h, 9), (.07, .07), "jap"),
]:
    D(ident, nome, tema, "balt", 34, estilo, tecido(alto, pinta, some), True)


# --- Mandala e geometria ----------------------------------------------------------------------------------------------

def solta(w, h, pinta):
    def faz():
        f = Folha(w, h)
        pinta(f, w, h)
        d = f.mapa(); y, x = np.where(d > .08)
        return np.pad(d[y.min():y.max() + 1, x.min():x.max() + 1], 3)
    return faz


def _mandala(seed, pontos=False):
    def p(f, w, h):
        c = (w / 2, h / 2)
        if pontos: sombra_ponto(f, c, w * .36, w * .495, 0, seed)
        mandala(f, c, w * (.42 if pontos else .49), seed)
    return p


def _flor_vida(f, w, h):
    c = (w / 2, h / 2); r = w * .155
    for q in range(-2, 3):
        for s in range(-2, 3):
            if abs(q + s) <= 2:
                volta(f, (c[0] + (q + s / 2) * r, c[1] + s * r * .866), r, 2.2)
    volta(f, c, w * .472, 3.2); volta(f, c, w * .488, 1.4)


def _metatron(f, w, h):
    c = (w / 2, h / 2); r = w * .195; p = [c] + arco(c, r, -90, 270, 6) + arco(c, r * 2, -90, 270, 6)
    for i in range(13):
        for j in range(i): f.traco([p[i], p[j]], 1.15)
    for q in p: f.disco(q, r * .42, 0.0); volta(f, q, r * .42, 2.2); f.disco(q, r * .10)


def _triangulo(f, w, h):
    c = (w / 2, h * .58); R = w * .5
    for k, e in ((1., 3.4), (.88, 1.4), (.62, 2.2)): f.traco(arco(c, R * k, -90, 270, 3), e, fecha=True)
    f.pontos(lambda x, y: np.clip((y - h * .25) / (h * .6), 0, 1) * .9 if dentro((x, y), arco(c, R * .86, -90, 270, 3)) and not dentro((x, y), arco(c, R * .64, -90, 270, 3)) else 0, 3.0, (.5, 1.3), 4)
    f.disco(c, R * .2, 0.0); volta(f, c, R * .24, 2.2); f.disco(c, R * .11)
    for g in range(0, 360, 30): f.traco([(c[0] + math.cos(math.radians(g)) * R * .15, c[1] + math.sin(math.radians(g)) * R * .15), (c[0] + math.cos(math.radians(g)) * R * .21, c[1] + math.sin(math.radians(g)) * R * .21)], 1.6)


def dentro(p, pol):
    s = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for a, b in zip(pol, pol[1:] + pol[:1])]
    return min(s) >= 0 or max(s) <= 0


def _fases(f, w, h):
    n = 7; R = h * .40
    for i in range(n):
        c = ((i + .5) * w / n, h / 2); t = (i - 3) / 3.0
        volta(f, c, R, 2.4)
        if i == 3:
            f.pontos(lambda x, y: .0 if math.hypot(x - c[0], y - c[1]) > R * .94 else .25 + .6 * np.clip((x - c[0] + y - c[1]) / R / 2 + .3, 0, 1), 2.6, (.45, 1.1), 3)
            continue
        # Parte escura: semicírculo mais ou menos uma elipse.
        s = -1 if t > 0 else 1; k = 1 - 2 * abs(t)
        lado = arco(c, R, -90, 90) if s > 0 else arco(c, R, 90, 270)
        y = np.linspace(-1, 1, 24)
        elipse = [(c[0] + s * k * R * math.sqrt(max(0, 1 - v * v)), c[1] + (v if s < 0 else -v) * R) for v in y][:: 1 if s < 0 else 1]
        f.cheio(lado + (elipse if s > 0 else elipse[::-1]))
        f.disco((c[0] + w / n / 2, h / 2), 1.6) if i not in (2, 3, 6) else None


def _coluna(f, w, h):
    """Peça comprida para a linha da coluna: losangos, meias-luas e gotas."""
    x = w / 2
    f.traco([(x, 6), (x, h - 6)], 1.4)
    for i, (y, r) in enumerate(((.08, .20), (.22, .34), (.40, .46), (.60, .46), (.78, .34), (.92, .20))):
        c = (x, y * h); R = r * w
        f.contorno([(x, c[1] - R * 1.25), (x + R, c[1]), (x, c[1] + R * 1.25), (x - R, c[1])], 2.4)
        f.traco([(x, c[1] - R * .88), (x + R * .70, c[1]), (x, c[1] + R * .88), (x - R * .70, c[1])], 1.2, fecha=True)
        anel(f, c, R * .12, R * .50, 8, "petala", 1.5); f.disco(c, R * .12)
        for s in (-1, 1): f.disco((x + s * R * 1.14, c[1]), 2.6); f.disco((x + s * R * 1.30, c[1]), 1.6)
    for y in (.15, .31, .50, .69, .85): f.contorno(arco((x, y * h), w * .055), 2.0); f.disco((x, y * h), 2.2)


def _hexas(f, w, h):
    """Painel de hexágonos que se desmancha em ponto."""
    R = w * .105; g = np.random.default_rng(4); c0 = (w / 2, h / 2)
    f.pontos(lambda x, y: np.clip(1 - math.hypot((x - c0[0]) / (w * .5), (y - c0[1]) / (h * .5)), 0, 1) * .8, 3.2, (.5, 1.5), 6)
    for j in range(-4, 5):
        for i in range(-5, 6):
            c = (c0[0] + (i + .5 * (j % 2)) * R * 1.732, c0[1] + j * 1.5 * R); d = math.hypot((c[0] - c0[0]) / (w * .5), (c[1] - c0[1]) / (h * .5))
            if d > .86 or g.random() < d * .55: continue
            f.contorno(hexa(c, R * .92, 30), 2.6); k = g.integers(0, 4)
            if k == 0: f.cheio(hexa(c, R * .78, 30))
            elif k == 1: [f.traco(hexa(c, R * q, 30), 1.8, fecha=True) for q in (.70, .48, .26)]
            elif k == 2: anel(f, c, R * .1, R * .70, 6, "petala", 1.4)
            else: [f.traco([c, v], 1.8) for v in arco(c, R * .9, 30, 390, 6)[::2]]


def _sol(f, w, h):
    c = (w / 2, h / 2)
    for i in range(24):
        g = math.radians(i * 15); r = w * (.48 if i % 2 == 0 else .36); q = (c[0] + math.cos(g) * r, c[1] + math.sin(g) * r)
        a = [(c[0] + math.cos(g + s * .085) * w * .22, c[1] + math.sin(g + s * .085) * w * .22) for s in (-1, 1)]
        f.cheio([a[0], q, a[1]]) if i % 2 else f.contorno([a[0], q, a[1]], 1.8)
    f.disco(c, w * .225, 0.0); volta(f, c, w * .215, 3.2); volta(f, c, w * .19, 1.3)
    f.pontos(lambda x, y: np.clip((x - c[0] + y - c[1]) / (w * .3) + .45, 0, 1) if math.hypot(x - c[0], y - c[1]) < w * .18 else 0, 2.7, (.45, 1.3), 5)


def _meia(f, w, h):
    """Meia mandala que pende, para a nuca, o esterno e debaixo do busto."""
    c = (w / 2, 4)
    for r, n, forma in ((.49, 18, "lotus"), (.38, 18, "petala"), (.28, 12, "gota"), (.18, 12, "arcos")):
        for i in range(1, n // 2):
            g = math.pi * i / (n / 2); o = (c[0] + math.cos(g) * r * w * .74, c[1] + math.sin(g) * r * w * .74)
        anel(f, c, r * w * .72, r * w, n, forma, 2.0, 0.0, 180 / n); f.disco(c, r * w * .71, 0.0); volta(f, c, r * w * .70, 2.0)
    f.disco(c, w * .05)
    for i in range(7):
        x = w * (.20 + .10 * i); y = math.sqrt(max(0, (.49 * w) ** 2 - (x - c[0]) ** 2)) + c[1]; L = h * (.10 + .16 * (1 - abs(i - 3) / 3))
        y = min(y, h - L - 10)
        f.traco([(x, y), (x, y + L)], 1.2); f.contorno(leva(bez((0, 0), (-4, 5), (-5, 11), (0, 13)) + bez((0, 13), (5, 11), (4, 5), (0, 0)), (x, y + L - 4)), 1.5); f.disco((x, y + L * .45), 2.2)
    f.cheio([(0, 0), (w, 0), (w, 4), (0, 4)], 0.0)


for ident, nome, tema, cm, partes, w, h, pinta, estilo in [
    ("mandala_lotus", "Mandala de lótus", "ornamento", 16, "octlgaump", 520, 520, _mandala(41), "pont"), ("mandala_ponto", "Mandala pontilhada", "ornamento", 18, "octlgam", 560, 560, _mandala(23, True), "pont"),
    ("mandala_sol", "Mandala de sol", "ornamento", 14, "octlamu", 520, 520, _mandala(58), "pont"), ("mandala_estrela", "Mandala estrela", "ornamento", 20, "ctogl", 560, 560, _mandala(77, True), "pont"),
    ("mandala_coroa", "Mandala da coroa", "ornamento", 15, "hou", 520, 520, _mandala(12), "pont"), ("mandala_mao", "Mandala de mão", "ornamento", 7, "xd", 420, 420, _mandala(95), "fina"),
    ("flor_da_vida", "Flor da vida", "geométrico", 12, "octlaum", 480, 480, _flor_vida, "geo"), ("cubo_metatron", "Cubo sagrado", "geométrico", 14, "octlam", 520, 600, _metatron, "geo"),
    ("triangulo_olho", "Triângulo sagrado", "geométrico", 11, "oacelu", 440, 440, _triangulo, "geo"), ("fases_lua", "Fases da lua", "espaço", 20, "kcaeu", 640, 110, _fases, "pont"),
    ("linha_coluna", "Linha da coluna", "ornamento", 38, "c", 130, 640, _coluna, "fina"), ("painel_hexa", "Painel de hexágonos", "geométrico", 30, "ctpgf", 600, 520, _hexas, "geo"),
    ("sol_ponto", "Sol pontilhado", "símbolo", 11, "ocaumhlk", 460, 460, _sol, "pont"), ("meia_mandala", "Meia mandala", "ornamento", 15, "euch", 520, 360, _meia, "fina"),
]:
    D(ident, nome, tema, partes, cm, estilo, _chamas_solta if ident == "chamas_lado" else solta(w, h, pinta))


# --- Tribal e sigilo --------------------------------------------------------------------------------------------------

def _ramo(f, r, a, ang, L, esp, s, niveis, c0=None):
    """Lâmina que sai de A no ângulo dado, torce e solta outras menores perto da base."""
    vira = s * r.uniform(.55, 1.25)
    b = (a[0] + math.cos(ang) * L * .55, a[1] + math.sin(ang) * L * .55)
    c = (b[0] + math.cos(ang + vira) * L * .62, b[1] + math.sin(ang + vira) * L * .62)
    lamina(f, a, b, c, esp, r.uniform(.28, .42))
    if niveis:
        for t, k in ((.34, .62), (.58, .46)):
            p = bez(a, b, c, n=20)[int(20 * t)]
            _ramo(f, r, p, ang + vira * t * 1.3 - s * r.uniform(.55, .95), L * k, esp * .62, -s, niveis - 1)


def sigilo(seed, eixo, lados=1, torto=False):
    """Peça espelhada de lâminas finas em volta de um eixo. `eixo`: (y, comprimento, grossura, ângulo) de cada par, em partes da largura."""
    def p(f, w, h):
        for s in ((-1, 1) if not torto else (1,)):
            r = np.random.default_rng(seed)
            g = Folha(w, h); x0 = w / 2 if not torto else w * .30
            for y, L, e, ang in eixo:
                _ramo(g, r, (x0 - 1, y * h), math.radians(ang), L * w, e * w, 1 if r.random() < .5 else -1, 2)
            im = g.im if s > 0 else g.im.transpose(Image.FLIP_LEFT_RIGHT)
            f.im.paste(255, (0, 0), im)
        x0 = w / 2 if not torto else w * .30
        lamina(f, (x0, h * .02), (x0 + (w * .10 if torto else 0), h * .5), (x0, h * .98), w * .035, .45)
    return p


for ident, nome, cm, partes, w, h, pinta in [
    ("tribal_costas", "Tribal das costas", 36, "cp", 640, 420, sigilo(21, ((.18, .30, .070, -28), (.34, .36, .085, 8), (.52, .30, .070, 32), (.70, .20, .050, 58)))),
    ("sigilo_peito", "Sigilo do peito", 34, "pc", 640, 420, sigilo(33, ((.14, .30, .030, -38), (.28, .38, .038, -8), (.44, .34, .034, 14), (.62, .24, .028, 42), (.80, .14, .020, 64)))),
    ("sigilo_esterno", "Sigilo do esterno", 22, "ecu", 360, 600, sigilo(45, ((.10, .34, .060, -46), (.26, .44, .070, -14), (.44, .40, .064, 16), (.62, .30, .050, 44), (.80, .20, .036, 66)))),
    ("sigilo_nuca", "Sigilo da nuca", 11, "uche", 420, 460, sigilo(52, ((.16, .34, .050, -40), (.34, .42, .060, -4), (.54, .32, .050, 28), (.74, .18, .034, 56)))),
    ("sigilo_estrela", "Estrela de lâminas", 8, "xdnuhao", 420, 420, lambda f, w, h: [lamina(f, (w / 2, h / 2), (w / 2 + math.cos(math.radians(g)) * w * .22 - math.sin(math.radians(g)) * w * .03, h / 2 + math.sin(math.radians(g)) * w * .22 + math.cos(math.radians(g)) * w * .03),
        (w / 2 + math.cos(math.radians(g)) * w * (.49 if g % 90 == 0 else .27), h / 2 + math.sin(math.radians(g)) * w * (.49 if g % 90 == 0 else .27)), w * .055, .22) for g in range(0, 360, 45)]),
]:
    D(ident, nome, "ornamento", partes, cm, "trib", solta(w, h, pinta))


# --- Letra ------------------------------------------------------------------------------------------------------------

def texto(txt, fonte, lado=620, curva=0., peso=0, fio=False, em_pe=False, adorno=None):
    """Palavra em densidade. `curva` arqueia, `fio` deixa só o contorno, `em_pe` escreve de cima para baixo."""
    def faz():
        f = ImageFont.truetype(os.path.join(FONTES, fonte + ".ttf"), 260)
        if fonte in ("Cinzel", "Grenze"):
            f.set_variation_by_axes([700])
        if em_pe:
            caixas = [f.getbbox(c) for c in txt]; L = max(c[2] - c[0] for c in caixas) + 60; A = sum(c[3] - c[1] + 34 for c in caixas) + 40
            im = Image.new("L", (L, A), 0); y = 20
            for c, b in zip(txt, caixas):
                ImageDraw.Draw(im).text(((L - b[2] + b[0]) / 2 - b[0], y - b[1]), c, font=f, fill=255); y += b[3] - b[1] + 34
        else:
            linhas = txt.split("\n"); caixas = [f.getbbox(x) for x in linhas]; L = max(c[2] - c[0] for c in caixas) + 120; passo = max(c[3] - c[1] for c in caixas) + 46
            im = Image.new("L", (L, passo * len(linhas) + 90), 0)
            for i, (x, b) in enumerate(zip(linhas, caixas)):
                ImageDraw.Draw(im).text(((L - b[2] + b[0]) / 2 - b[0], 45 + i * passo - min(c[1] for c in caixas)), x, font=f, fill=255)
        d = np.asarray(im).astype(np.float32) / 255
        if peso: d = np.clip(nd.gaussian_filter(nd.grey_dilation(d, (peso, peso)), 1.), 0, 1)
        if fio: d = np.clip(nd.grey_dilation(d, (9, 9)) - nd.grey_erosion(d, (5, 5)), 0, 1)
        if curva:
            h, w = d.shape; dy = (np.linspace(-1, 1, w) ** 2 - (curva < 0)) * curva * h; o = np.zeros((int(h * (1 + abs(curva))) + 4, w), np.float32)
            for x in range(w):
                s = int(dy[x]); o[s:s + h, x] = d[:, x]
            d = o
        y, x = np.where(d > .1); d = d[y.min():y.max() + 1, x.min():x.max() + 1]; k = lado / max(d.shape)
        d = np.asarray(Image.fromarray((np.clip(d, 0, 1) * 255).astype(np.uint8)).resize((max(2, round(d.shape[1] * k)), max(2, round(d.shape[0] * k))), Image.LANCZOS)).astype(np.float32) / 255
        if adorno:
            h, w = d.shape; g = Folha(w, round(h * 1.9)); g.im.paste(Image.fromarray((np.kron(d, np.ones((K, K))) * 255).astype(np.uint8)), (0, round(h * .45) * K)); adorno(g, w, h * .45, h); d = g.mapa()
        return np.pad(d, 3)
    return faz


def _floreio(f, w, y, h):
    """Arabesco de caneta embaixo e em cima da palavra."""
    for s, yy in ((1, y + h * 1.13), (-1, y - h * .13)):
        for m in (-1, 1):
            p = bez((w / 2, yy), (w / 2 + m * w * .20, yy + s * h * .30), (w / 2 + m * w * .34, yy - s * h * .16), (w / 2 + m * w * .46, yy + s * h * .05))
            f.traco(p, [5.5, 3.0, 1.0]); q = p[-1]
            f.traco([(q[0] - m * math.cos(a) * h * .10 * (1 - a / 9) + m * h * .10, q[1] + s * math.sin(a) * h * .10 * (1 - a / 9)) for a in np.linspace(0, 7, 40)], [1.0, 2.6, .6])
        f.contorno([(w / 2, yy - 7), (w / 2 + 7, yy), (w / 2, yy + 7), (w / 2 - 7, yy)], 2.0, 1.0)


PALAVRAS = [
    # id, nome, tema, partes, cm, fonte, texto, opções
    ("letra_familia", "Família", "família", "akpfnc", 13, "GreatVibes", "Família", {}), ("letra_gratidao", "Gratidão", "fé", "akfn", 12, "Pinyon", "Gratidão", dict(peso=5)),
    ("letra_fe", "Fé", "fé", "rnkaxu", 4, "GreatVibes", "Fé", {}), ("letra_resiliencia", "Resiliência", "força", "akfc", 15, "Italianno", "Resiliência", dict(peso=5)),
    ("letra_guerreiro", "Guerreiro", "luta", "agcpf", 22, "Maguntia", "Guerreiro", {}), ("letra_guerreira", "Guerreira", "luta", "akfc", 14, "MeaCulpa", "Guerreira", dict(peso=5)),
    ("letra_mae", "Mãe", "família", "akmnx", 8, "AlexBrush", "Mãe", {}), ("letra_pai", "Pai", "família", "akmnx", 7, "AlexBrush", "Pai", {}), ("letra_amor_mae", "Amor de mãe", "família", "aobm", 13, "Fraktur", "Amor\nde mãe", {}),
    ("letra_nunca_desista", "Nunca desista", "força", "akfcg", 20, "Kaushan", "Nunca desista", {}), ("letra_so_os_fortes", "Só os fortes", "força", "gcpa", 30, "Maguntia", "Só os fortes", dict(curva=.35)),
    ("letra_deus_fiel", "Deus é fiel", "fé", "akcfg", 18, "GreatVibes", "Deus é fiel", dict(peso=3)), ("letra_coragem", "Coragem", "força", "akfln", 13, "Grenze", "Coragem", {}),
    ("letra_abencoado", "Abençoado", "fé", "rnkah", 9, "Monsieur", "Abençoado", dict(peso=7)), ("letra_sem_medo", "Sem medo", "força", "akgcl", 18, "Pirata", "SEM MEDO", {}), ("letra_liberdade", "Liberdade", "força", "akfn", 13, "MeaCulpa", "Liberdade", dict(peso=5)),
    ("letra_saudade", "Saudade", "família", "akfn", 11, "Pinyon", "Saudade", dict(peso=5)), ("letra_raca", "Raça", "luta", "aoncl", 11, "Rocker", "Raça", {}), ("letra_vida_longa", "Vida longa", "força", "akng", 14, "Sedgwick", "Vida longa", {}),
    ("letra_brasil", "Brasil", "brasil", "acgnl", 16, "Maguntia", "Brasil", {}), ("letra_favela", "Favela", "brasil", "acgnl", 15, "Sedgwick", "Favela", {}), ("letra_filho_da_luta", "Filho da luta", "luta", "cgfa", 28, "Fraktur", "Filho da luta", dict(curva=-.25)),
    ("letra_blessed", "Blessed", "fé", "rnkah", 8, "Monsieur", "Blessed", dict(peso=7)), ("letra_loyalty", "Loyalty", "força", "akfng", 14, "GreatVibes", "Loyalty", {}), ("letra_only_strong", "Only the strong", "força", "gcpf", 31, "Maguntia", "Only the strong", dict(curva=.32)),
    ("letra_fearless", "Fearless", "força", "aknfl", 13, "Kaushan", "Fearless", {}), ("letra_self_made", "Self made", "força", "gcpa", 27, "Pirata", "SELF MADE", dict(curva=.35)), ("letra_no_mercy", "No mercy", "luta", "akncl", 15, "Rocker", "NO MERCY", {}),
    ("letra_born_fight", "Born to fight", "luta", "cgpf", 30, "Fraktur", "Born to fight", dict(curva=-.25)), ("letra_family_first", "Family first", "família", "akpf", 17, "Pinyon", "Family first", dict(peso=5)), ("letra_patience", "Patience", "força", "aknf", 12, "Italianno", "Patience", dict(peso=5)),
    ("letra_legacy", "Legacy", "força", "aknpg", 17, "Grenze", "LEGACY", {}), ("letra_lucky", "Lucky", "jogo", "rxank", 6, "AlexBrush", "Lucky", {}), ("letra_outlaw", "Outlaw", "clássico", "gcal", 24, "Rye", "OUTLAW", dict(curva=.35)),
    ("letra_guerrero", "Guerrero", "mexicano", "gcaf", 27, "Maguntia", "Guerrero", dict(curva=.30)), ("letra_mi_vida", "Mi vida", "família", "aknr", 9, "GreatVibes", "Mi vida", {}), ("letra_sin_miedo", "Sin miedo", "força", "akgl", 18, "Pirata", "Sin miedo", {}),
    ("letra_hasta_final", "Hasta el final", "força", "akcf", 20, "Kaushan", "Hasta el final", {}), ("letra_corazon", "Corazón", "mexicano", "aknp", 13, "Monsieur", "Corazón", dict(peso=7)), ("letra_la_familia", "La familia", "família", "gcp", 30, "Fraktur", "La familia", dict(curva=.30)),
    ("letra_invictus", "Invictus", "força", "hgcpa", 24, "Cinzel", "INVICTUS", {}), ("letra_invictus_gotica", "Invictus gótica", "força", "gcp", 31, "Maguntia", "Invictus", dict(curva=.35, adorno=_floreio)),
    ("letra_veni_vidi", "Veni vidi vici", "força", "akcfh", 19, "Cinzel", "VENI VIDI VICI", {}), ("letra_memento", "Memento mori", "caveira", "akcfh", 19, "Fraktur", "Memento mori", {}), ("letra_carpe", "Carpe diem", "força", "akfn", 14, "MeaCulpa", "Carpe diem", dict(peso=5)),
    ("letra_ad_astra", "Per aspera ad astra", "espaço", "akcf", 22, "Cinzel", "PER ASPERA\nAD ASTRA", {}), ("letra_amor_fati", "Amor fati", "força", "aknfl", 13, "Fell", "amor fati", {}), ("letra_fortis", "Fortis fortuna adiuvat", "força", "pcf", 32, "Maguntia", "Fortis fortuna adiuvat", dict(curva=.9)),
    ("letra_fe_esperanca", "Fé, esperança e amor", "fé", "afc", 17, "AlexBrush", "fé, esperança\ne amor", {}), ("letra_xxvi", "Data em romano", "tempo", "kafnp", 15, "Cinzel", "XII · IV · MCMXCVI", {}), ("letra_xvii", "Ano em romano", "tempo", "knrafx", 9, "Cinzel", "MMXXVI", {}),
    ("letra_777", "Três setes", "jogo", "xnral", 5, "Rye", "777", {}), ("letra_maquina", "Um dia de cada vez", "força", "akfl", 15, "Typewriter", "um dia de cada vez", {}), ("letra_ate_o_fim", "Até o fim", "luta", "akncg", 15, "RockSalt", "até o fim", {}),
    ("kanji_guerreiro", "Guerreiro em japonês", "japão", "nacfl", 13, "YujiBoku", "武士", dict(em_pe=True)), ("kanji_forca", "Força em japonês", "japão", "xnuaol", 6, "YujiBoku", "力", {}), ("kanji_coragem", "Coragem em japonês", "japão", "nuaol", 8, "YujiBoku", "勇", {}), ("kanji_dragao", "Dragão em japonês", "japão", "oacfl", 12, "YujiBoku", "龍", {}),
    ("kanji_paciencia", "Paciência em japonês", "japão", "nacfl", 13, "YujiBoku", "忍耐", dict(em_pe=True)), ("kanji_encontro", "Um encontro, uma vida", "japão", "cafl", 22, "YujiBoku", "一期一会", dict(em_pe=True)), ("kanji_espirito", "Espírito em chinês", "oriental", "nacfl", 12, "ZhiMang", "精神", dict(em_pe=True)),
    ("letra_sila", "Força em russo", "força", "agcnl", 18, "Ruslan", "СИЛА", {}), ("letra_chest", "Honra em russo", "força", "akncf", 14, "Marck", "Честь", dict(peso=5)), ("letra_semya", "Família em russo", "família", "akcf", 14, "Marck", "Семья", dict(peso=5)), ("letra_volya", "Vontade em russo", "força", "agcl", 20, "Ruslan", "ВОЛЯ", {}),
    ("letra_sabr", "Paciência em árabe", "oriental", "naklf", 9, "Aref", "صبر", {}), ("letra_him", "Força em coreano", "oriental", "nacl", 8, "Nanum", "힘", dict(peso=7)),
]
for ident, nome, tema, partes, cm, fonte, txt, op in PALAVRAS:
    D(ident, nome, {"fé": "religioso", "força": "letra"}.get(tema, tema), partes, cm, "letra", texto(txt, fonte, int(np.clip(300 + cm * 14, 320, 620)), **op))


# --- Símbolo pequeno: mão, dedo, pulso, pescoço, rosto ----------------------------------------------------------------

def _cruz(f, w, h, e=.13, serifa=False):
    x, y = w / 2, h * .34; a = w * e
    f.cheio([(x - a, 4), (x + a, 4), (x + a, y - a), (w - 4, y - a), (w - 4, y + a), (x + a, y + a), (x + a, h - 4), (x - a, h - 4), (x - a, y + a), (4, y + a), (4, y - a), (x - a, y - a)])
    if serifa:
        for c, g in (((x, 4), 0), ((w - 4, y), 90), ((x, h - 4), 180), ((4, y), 270)):
            f.cheio(leva([(-a * 2.0, -2), (a * 2.0, -2), (a * 1.0, a * 1.6), (-a * 1.0, a * 1.6)], c, g))


def _cruz_linha(f, w, h): f.traco([(w / 2, 6), (w / 2, h - 6)], 7); f.traco([(w * .10, h * .32), (w * .90, h * .32)], 7)


def _raio(f, w, h): f.cheio([(w * .62, 4), (w * .08, h * .56), (w * .44, h * .56), (w * .30, h - 4), (w * .94, h * .38), (w * .56, h * .38), (w * .86, 4)])


def estrela(c, r, n=5, dentro_=.40, gira=-90): return [(c[0] + math.cos(math.radians(gira + k * 180 / n)) * r * (1 if k % 2 == 0 else dentro_), c[1] + math.sin(math.radians(gira + k * 180 / n)) * r * (1 if k % 2 == 0 else dentro_)) for k in range(n * 2)]


def _estrela(f, w, h): f.cheio(estrela((w / 2, h * .53), w * .48))


def _estrela_nautica(f, w, h):
    c = (w / 2, h * .53); p = estrela(c, w * .48)
    f.contorno(p, 4.0)
    for k in range(0, 10, 2): f.cheio([c, p[k], p[k + 1]])


def _tres_estrelas(f, w, h):
    for x, y, r in ((.20, .62, .17), (.53, .30, .22), (.84, .70, .13)): f.cheio(estrela((w * x, h * y), w * r, gira=-90 + x * 40))


def _constelacao(f, w, h):
    p = [(.06, .30), (.26, .14), (.44, .38), (.62, .30), (.72, .62), (.94, .80), (.50, .84)]
    q = [(x * w, y * h) for x, y in p]
    f.traco(q[:6], 2.0); f.traco([q[4], q[6], q[2]], 2.0)
    for k, c in enumerate(q):
        f.cheio(estrela(c, w * (.055 if k % 2 else .040), 4, .30))


def coracao(c, r): return [(c[0] + r * .0625 * 16 * math.sin(a) ** 3, c[1] - r * .0625 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a))) for a in np.linspace(0, 2 * math.pi, 80)[:-1]]


def _coracao(f, w, h): f.cheio(coracao((w / 2, h * .46), w * .47))


def _coracao_linha(f, w, h): f.traco(coracao((w / 2, h * .46), w * .44), 6, fecha=True)


def _coracao_partido(f, w, h):
    f.cheio(coracao((w / 2, h * .46), w * .47))
    f.traco([(w * .52, h * .12), (w * .42, h * .34), (w * .58, h * .48), (w * .44, h * .66), (w * .50, h * .96)], [12, 10, 9, 7, 3], 0.0)


def _infinito(f, w, h):
    p = [(w / 2 + w * .46 * math.cos(a) / (1 + math.sin(a) ** 2), h / 2 + w * .46 * 1.1 * math.sin(a) * math.cos(a) / (1 + math.sin(a) ** 2)) for a in np.linspace(0, 2 * math.pi, 160)]
    f.traco(p[:-1], [9, 4, 9, 4, 9], fecha=False)


def _flecha(f, w, h):
    m = h / 2
    f.traco([(w * .10, m), (w * .95, m)], 3.4); f.cheio([(w * .99, m), (w * .89, m - h * .30), (w * .92, m), (w * .89, m + h * .30)])
    for k in range(6):
        for s in (-1, 1): f.traco([(w * (.07 + .028 * k), m), (w * (.02 + .028 * k), m + s * h * .38)], [3.0, 1.0])


def _coroa(f, w, h):
    p = [(.05, .90), (.02, .30), (.26, .56), (.50, .08), (.74, .56), (.98, .30), (.95, .90)]
    f.contorno([(x * w, y * h) for x, y in p], 6.0); f.traco([(w * .07, h * .76), (w * .93, h * .76)], 4.0)
    for x, y in ((.02, .24), (.50, .07), (.98, .24)): f.disco((w * x if 0 < x < 1 else w * x, h * y), w * .04)
    for x in (.25, .5, .75): f.cheio([(w * x, h * .78), (w * (x + .035), h * .835), (w * x, h * .89), (w * (x - .035), h * .835)])


def _coroa_torta(f, w, h):
    p = [(.08, .88), (.03, .22), (.30, .52), (.47, .08), (.68, .50), (.97, .18), (.90, .86)]
    f.traco([(x * w, y * h) for x, y in p], [6, 8, 5, 8, 5, 8, 6], fecha=False); f.traco([(w * .06, h * .90), (w * .5, h * .84), (w * .92, h * .88)], [5, 9, 4])


def _lua(f, w, h):
    c = (w * .55, h / 2); f.disco(c, h * .47); f.disco((c[0] + h * .24, c[1] - h * .04), h * .40, 0.0)


def _sol_linha(f, w, h):
    c = (w / 2, h / 2); f.traco(arco(c, w * .22), 5, fecha=True)
    for g in range(0, 360, 30): f.traco([(c[0] + math.cos(math.radians(g)) * w * r, c[1] + math.sin(math.radians(g)) * w * r) for r in (.30, .46 if g % 60 == 0 else .39)], [5, 3])


def _onda_linha(f, w, h):
    for k in range(3): f.traco([(x, h * (.26 + .24 * k) + math.sin(x / w * math.pi * 4 + k * .7) * h * .11) for x in np.linspace(w * (.04 + .06 * k), w * (.96 - .06 * k), 60)], [1.0, 6, 6, 1.0])


def _serra_linha(f, w, h):
    f.traco([(w * x, h * y) for x, y in ((.02, .92), (.20, .52), (.29, .66), (.52, .08), (.70, .58), (.79, .42), (.98, .92))], 5.5)
    f.traco([(w * x, h * y) for x, y in ((.40, .38), (.46, .46), (.52, .36), (.58, .46), (.63, .38))], 3.2)


def _pulso_linha(f, w, h):
    f.traco([(w * x, h * y) for x, y in ((.01, .55), (.22, .55), (.27, .44), (.32, .55), (.38, .55), (.42, .70), (.48, .05), (.54, .95), (.59, .55), (.68, .55), (.74, .38), (.80, .55), (.99, .55))], 5.0)


def _yin(f, w, h):
    c = (w / 2, h / 2); R = w * .46
    f.cheio(arco(c, R, 90, 270)); f.disco((c[0], c[1] - R / 2), R / 2); f.disco((c[0], c[1] + R / 2), R / 2, 0.0)
    f.disco((c[0], c[1] - R / 2), R * .15, 0.0); f.disco((c[0], c[1] + R / 2), R * .15); f.traco(arco(c, R), 4.5, fecha=True)


def _paz(f, w, h):
    c = (w / 2, h / 2); R = w * .44; f.traco(arco(c, R), 8, fecha=True); f.traco([(c[0], c[1] - R), (c[0], c[1] + R)], 8)
    for s in (-1, 1): f.traco([c, (c[0] + s * R * .707, c[1] + R * .707)], 8)


def _ankh(f, w, h):
    f.traco(liso([(w / 2, h * .46), (w * .20, h * .24), (w * .5, h * .04), (w * .80, h * .24)], 14, True), 11)
    f.cheio([(w * .42, h * .44), (w * .58, h * .44), (w * .64, h * .97), (w * .36, h * .97)]); f.cheio([(w * .5, h * .46), (w * .04, h * .41), (w * .04, h * .57), (w * .5, h * .52), (w * .96, h * .57), (w * .96, h * .41)])


def _diamante(f, w, h):
    p = [(.24, .06), (.76, .06), (.98, .34), (.50, .96), (.02, .34)]; q = [(x * w, y * h) for x, y in p]; f.contorno(q, 5)
    f.traco([q[4], q[2]], 3.5)
    for a, b in (((.24, .06), (.34, .34)), ((.50, .06), (.34, .34)), ((.50, .06), (.66, .34)), ((.76, .06), (.66, .34)), ((.34, .34), (.50, .96)), ((.66, .34), (.50, .96))): f.traco([(a[0] * w, a[1] * h), (b[0] * w, b[1] * h)], 3.0)
    f.cheio([(.66 * w, .34 * h), (.98 * w, .34 * h), (.50 * w, .96 * h)])


def naipe(f, k, c, r):
    if k == 0: f.cheio(coracao((c[0], c[1] - r * .08), r * .95))
    elif k == 1: f.cheio([(c[0], c[1] - r), (c[0] + r * .72, c[1]), (c[0], c[1] + r), (c[0] - r * .72, c[1])])
    else:
        if k == 2: f.cheio([(x, 2 * c[1] - y - r * .16) for x, y in coracao((c[0], c[1]), r * .92)])
        else: [f.disco((c[0] + x * r, c[1] + y * r), r * .40) for x, y in ((0, -.52), (-.44, .14), (.44, .14))]; f.disco((c[0], c[1]), r * .24)
        f.cheio(bez((c[0] - r * .34, c[1] + r), (c[0], c[1] + r * .8), (c[0] - r * .04, c[1] + r * .1)) + bez((c[0] + r * .04, c[1] + r * .1), (c[0], c[1] + r * .8), (c[0] + r * .34, c[1] + r)))


def _naipes(f, w, h): [naipe(f, k, (w * (.125 + .25 * i), h / 2), h * .40) for i, k in enumerate((2, 0, 3, 1))]
def _espada_naipe(f, w, h): naipe(f, 2, (w / 2, h / 2), w * .46)


def teia(f, c, R, n, voltas, de=0., ate=360., esp=3.0, seed=1):
    r = np.random.default_rng(seed); ang = np.radians(np.linspace(de, ate, n + 1))
    if ate - de >= 359: ang = ang[:-1]
    L = [R * r.uniform(.90, 1.0) for _ in ang]
    for a, l in zip(ang, L): f.traco([c, (c[0] + math.cos(a) * l, c[1] + math.sin(a) * l)], [esp, esp * .8])
    for k in range(1, voltas + 1):
        q = (k / (voltas + .15)) ** .9
        for i in range(len(ang) - (0 if ate - de >= 359 else 1)):
            a, b = ang[i], ang[(i + 1) % len(ang)]; la, lb = L[i] * q, L[(i + 1) % len(ang)] * q
            p, s = (c[0] + math.cos(a) * la, c[1] + math.sin(a) * la), (c[0] + math.cos(b) * lb, c[1] + math.sin(b) * lb); m = ((p[0] + s[0]) / 2 * .82 + c[0] * .18, (p[1] + s[1]) / 2 * .82 + c[1] * .18)
            f.traco(bez(p, m, s, n=10), esp * .8)


def _teia(f, w, h): teia(f, (w / 2, h / 2), w * .49, 10, 6)
def _teia_canto(f, w, h): teia(f, (6, 6), w * .97, 5, 6, 0, 90, 3.2)


def _pespontos(f, w, h):
    """Costura: um corte com pontos."""
    f.traco(bez((4, h * .58), (w * .5, h * .40), (w - 4, h * .56)), [1.5, 4, 1.5])
    for i in range(7):
        x = w * (.09 + .137 * i); f.traco([(x - 5, h * .12), (x + 5, h * .88)], 4.0); f.disco((x - 5, h * .12), 3.2); f.disco((x + 5, h * .88), 3.2)


def _tracejado(f, w, h):
    for i in range(15): f.traco([(w * (.03 + .066 * i), h / 2), (w * (.03 + .066 * i) + w * .036, h / 2)], h * .22, ponta=False)


def _barras(f, w, h):
    r = np.random.default_rng(26); x = 4
    while x < w - 10:
        e = r.choice([3, 3, 6, 9]); longo = h * (.98 if x < 20 or x > w - 30 else .82); f.cheio([(x, 4), (x + e, 4), (x + e, longo), (x, longo)]); x += e + r.choice([3, 4, 7])


def _nota(f, w, h):
    for x in (.24, .80): f.cheio(arco((w * (x - .06), h * .84), w * .17, achata=.72, gira=-20)); f.traco([(w * (x + .085), h * .80), (w * (x + .085), h * (.20 if x < .5 else .12))], 7)
    f.cheio([(w * .30, h * .12), (w * .91, h * .04), (w * .91, h * .22), (w * .30, h * .30)])


def _ponto_virgula(f, w, h): f.disco((w / 2, h * .22), w * .22); f.cheio(arco((w / 2, h * .66), w * .22, 180, 380) + bez((w * .71, h * .72), (w * .70, h * .90), (w * .32, h * .97)) + [(w * .48, h * .80)])


def _bussola_mini(f, w, h):
    c = (w / 2, h / 2); f.traco(arco(c, w * .34), 3.4, fecha=True); p = estrela(c, w * .48, 4, .22)
    f.contorno(p, 3.2); [f.cheio([c, p[k], p[k + 1]]) for k in range(0, 8, 2)]


def _triangulo_mini(f, w, h): f.traco(arco((w / 2, h * .62), w * .50, -90, 270, 3), 7, fecha=True)
def _pontos_mini(f, w, h): [f.disco((w * (.07 + .172 * i), h / 2), h * (.44 - .066 * abs(i - 2.5))) for i in range(6)]


def _asa_mini(f, w, h):
    """Asa de lado: três fileiras de pena."""
    for fil, (n, L, y0) in enumerate(((7, .92, .30), (6, .64, .27), (5, .36, .24))):
        for i in range(n):
            t = i / (n - 1); a = (w * (.06 + .20 * t), h * (y0 + .02 * i)); ang = math.radians(-24 + 74 * t); l = w * L * (1 - .42 * t)
            b = (a[0] + math.cos(ang) * l, a[1] + math.sin(ang) * l); m = (a[0] + math.cos(ang - .42) * l * .62, a[1] + math.sin(ang - .42) * l * .62); k = (a[0] + math.cos(ang + .10) * l * .62, a[1] + math.sin(ang + .10) * l * .62 + h * .09)
            f.contorno(bez(a, m, b) + bez(b, k, a), 3.0); f.traco(bez(a, ((m[0] + k[0]) / 2, (m[1] + k[1]) / 2), b)[2:-4], [2.0, .5])


def _chamas_lado(f, w, h):
    """Labaredas deitadas, para a lateral da cabeça."""
    for i, (y, L, e) in enumerate(((.16, .70, .15), (.34, .96, .18), (.53, .84, .18), (.71, .98, .17), (.88, .62, .14))):
        s = -1 if i % 2 else 1
        f.cheio(bez((w * .02, h * (y - e * .62)), (w * L * .45, h * (y - e * 1.3)), (w * L * .55, h * (y + s * e * .9)), (w * L, h * (y - s * e * .5))) + bez((w * L, h * (y - s * e * .5)), (w * L * .62, h * (y + s * e * 1.5)), (w * L * .34, h * (y + e * .2)), (w * .02, h * (y + e * .62))))


def _chamas_solta():
    """A labareda nasce da pele aos poucos, em pontos de agulha, sem começo reto."""
    d = solta(520, 420, _chamas_lado)()
    h, w = d.shape
    r = np.random.default_rng(8).random((h // 4 + 1, w // 4 + 1)).repeat(4, 0).repeat(4, 1)[:h, :w]
    y, x = np.mgrid[0:h, 0:w]
    ponto = np.clip(2.6 - np.hypot(x % 4 - 1.5, y % 4 - 1.5), 0, 1)
    sobe = np.maximum((x / w - .02) / .42, 0)
    return d * np.where(sobe > 1, 1, (r < sobe ** 1.3) * ponto)


def _louros_cabeca(f, w, h):
    p = bez((w * .03, h * .92), (w * .30, h * .50), (w * .97, h * .22), n=40); f.traco(p, [4, 3, 1])
    for i in range(3, 39, 4):
        x, y = p[i]; a = math.degrees(math.atan2(p[i + 1][1] - y, p[i + 1][0] - x)) + 90
        for s in (-1, 1): q, v = folha_louro((x, y), h * .34 * (1.05 - i / 80), a + s * 38); f.cheio(q); f.traco(v, [2.4, .4], 0.0)
    q, v = folha_louro(p[-1], h * .22, 68); f.cheio(q)


def _terceiro_olho(f, w, h):
    m = h / 2; f.contorno(bez((4, m), (w * .5, -h * .28), (w - 4, m)) + bez((w - 4, m), (w * .5, h * 1.28), (4, m)), 5); f.disco((w / 2, m), h * .25); f.disco((w / 2, m), h * .15, 0.0); f.disco((w / 2, m), h * .09)
    for i in range(9): g = math.radians(-160 + 17.5 * i); f.traco([(w / 2 + math.cos(g) * w * .34, m + math.sin(g) * h * .52), (w / 2 + math.cos(g) * w * .44, m + math.sin(g) * h * .72)], [3.5, 1.0])


def _marca_mao(f, w, h):
    [f.traco(bez((w * (.10 + .2 * k), h * .04), (w * (.02 + .2 * k), h * .5), (w * (.16 + .2 * k), h * .96)), [1, 11, 13, 1]) for k in range(4)]


SIMBOLOS = [
    ("cruz_cheia", "Cruz", "religioso", 4, "rxnahukcd", 220, 320, _cruz, "preto"), ("cruz_gotica", "Cruz gótica", "religioso", 7, "xnauocrm", 260, 380, lambda f, w, h: _cruz(f, w, h, .09, True), "preto"), ("cruz_linha", "Cruz de linha", "religioso", 3, "rxnakud", 200, 300, _cruz_linha, "fina"),
    ("raio", "Raio", "símbolo", 5, "rxnahod", 220, 340, _raio, "preto"), ("estrela_cheia", "Estrela", "símbolo", 3, "rxnkdhau", 260, 260, _estrela, "preto"), ("estrela_nautica", "Estrela náutica", "mar", 9, "knoaxlh", 340, 340, _estrela_nautica, "trad"), ("tres_estrelas", "Três estrelas", "símbolo", 6, "rnkhdx", 340, 260, _tres_estrelas, "preto"),
    ("constelacao", "Constelação", "espaço", 9, "rkanuhc", 420, 280, _constelacao, "fina"), ("coracao_cheio", "Coração", "símbolo", 2.5, "rxkand", 240, 240, _coracao, "preto"), ("coracao_linha", "Coração de linha", "símbolo", 3, "rxkandu", 240, 240, _coracao_linha, "fina"), ("coracao_partido", "Coração partido", "símbolo", 3, "rxnak", 260, 260, _coracao_partido, "preto"),
    ("infinito", "Infinito", "símbolo", 6, "kaxnud", 380, 200, _infinito, "fina"), ("flecha", "Flecha", "símbolo", 13, "akfnxl", 480, 70, _flecha, "fina"), ("coroa_linha", "Coroa de linha", "símbolo", 4, "rxnkahu", 320, 240, _coroa, "fina"), ("coroa_torta", "Coroa torta", "símbolo", 4, "rxnah", 320, 240, _coroa_torta, "preto"),
    ("lua_cheia", "Meia-lua", "espaço", 4, "rxnkahdu", 240, 300, _lua, "preto"), ("sol_linha", "Sol de linha", "símbolo", 5, "xnkahud", 300, 300, _sol_linha, "fina"), ("onda_linha", "Ondas de linha", "mar", 6, "xakdnf", 360, 240, _onda_linha, "fina"), ("serra_linha", "Montanha de linha", "natureza", 10, "akfxnl", 440, 200, _serra_linha, "fina"),
    ("pulso_linha", "Batimento de linha", "símbolo", 12, "aknfx", 460, 160, _pulso_linha, "fina"), ("yin_yang", "Equilíbrio", "oriental", 6, "oxnalh", 300, 300, _yin, "preto"), ("paz", "Paz", "símbolo", 4, "xanrhk", 280, 280, _paz, "trad"), ("ankh", "Chave da vida", "mito", 7, "nxarhu", 240, 360, _ankh, "preto"), ("diamante_linha", "Diamante de linha", "jogo", 4, "xnrak", 300, 260, _diamante, "fina"),
    ("naipes", "Quatro naipes", "jogo", 8, "xanlk", 460, 130, _naipes, "preto"), ("espada_naipe", "Ás de espada", "jogo", 3, "rxnah", 240, 240, _espada_naipe, "preto"), ("teia_cheia", "Teia de aranha", "clássico", 13, "obahlnxt", 480, 480, _teia, "trad"), ("teia_canto", "Canto de teia", "clássico", 9, "nhoxur", 420, 420, _teia_canto, "trad"),
    ("costura", "Costura", "clássico", 6, "rhna", 360, 110, _pespontos, "trad"), ("tracejado", "Corte aqui", "clássico", 13, "nax", 520, 30, _tracejado, "fina"), ("codigo_barras", "Código de barras", "símbolo", 6, "unax", 360, 200, _barras, "preto"), ("nota_musical", "Nota musical", "música", 3, "xnarkd", 260, 280, _nota, "preto"),
    ("ponto_virgula", "Ponto e vírgula", "símbolo", 2, "xanr", 140, 260, _ponto_virgula, "fina"), ("rosa_ventos_mini", "Rosa dos ventos pequena", "viagem", 6, "xnauk", 340, 340, _bussola_mini, "fina"), ("triangulo_mini", "Triângulo", "geométrico", 3, "xnarku", 260, 260, _triangulo_mini, "fina"), ("pontos_linha", "Linha de pontinhos", "ornamento", 5, "rxnkd", 360, 46, _pontos_mini, "pont"),
    ("asa_lado", "Asa", "religioso", 12, "dhrnol", 480, 360, _asa_mini, "grav"), ("chamas_lado", "Chamas na lateral", "clássico", 17, "hnl", 520, 420, _chamas_lado, "trad"), ("louro_lado", "Louro na lateral", "grego", 17, "hrn", 560, 340, _louros_cabeca, "preto"), ("terceiro_olho", "Terceiro olho", "símbolo", 6, "hrxuna", 380, 260, _terceiro_olho, "preto"), ("garras", "Marca de garra", "bicho", 12, "hnofglr", 340, 380, _marca_mao, "preto"),
]
for ident, nome, tema, cm, partes, w, h, pinta, estilo in SIMBOLOS:
    D(ident, nome, tema, partes, cm, estilo, _chamas_solta if ident == "chamas_lado" else solta(w, h, pinta))


# --- Mão e dedos ------------------------------------------------------------------------------------------------------
# Medidas do molde da mão esquerda, em centímetros a partir do centro do dorso, com o punho em cima: cada dedo do nó à ponta.
DEDOS = [[(-3.5, -2.8), (-5.9, -.2), (-7.9, 3.6), (-9.0, 5.9)], [(-2.7, 4.7), (-3.0, 7.2), (-3.3, 9.4), (-3.5, 11.3)], [(-.1, 4.8), (.3, 7.8), (.4, 10.4), (.55, 12.6)],
         [(2.0, 4.1), (2.7, 6.7), (3.2, 9.1), (3.7, 11.1)], [(3.9, 3.1), (4.6, 5.2), (5.1, 6.6), (5.7, 8.2)]]
PUNHO = [(-1.3, -4.6), (-.9, -4.9), (-.1, -5.0), (.7, -4.9), (1.4, -4.5)]
LADO_MAO, ESC_MAO = 26.0, 24.0  # a chapa da mão inteira tem 26 cm


def mao(pinta, direita=False):
    def faz():
        f = Folha(round(LADO_MAO * ESC_MAO), round(LADO_MAO * ESC_MAO))
        pinta(f, lambda p: ((LADO_MAO / 2 + p[0] * (-1 if direita else 1)) * ESC_MAO, (LADO_MAO / 2 + p[1]) * ESC_MAO))
        d = f.mapa()
        return d
    return faz


def osso(f, a, b, e, ponta=False):
    """Osso: haste fina com as cabeças largas, contorno escuro e sombra de um lado."""
    ang = math.atan2(b[1] - a[1], b[0] - a[0]); L = math.hypot(b[0] - a[0], b[1] - a[1])
    p = [(0, -.62), (.10, -1.0), (.22, -.72), (.5, -.50), (.78, -.66), (.90, -.92), (1.0, -.55), (1.0, .55), (.90, .92), (.78, .66), (.5, .50), (.22, .72), (.10, 1.0), (0, .62)]
    if ponta: p = [(0, -.72), (.12, -.95), (.4, -.46), (.72, -.48), (1.0, -.12), (1.0, .12), (.72, .48), (.4, .46), (.12, .95), (0, .72)]
    q = leva(liso([(x * L, y * e) for x, y in p], 5, True), a, math.degrees(ang)); f.contorno(q, 3.4)
    for k in (.18, .42, .62): f.traco(leva([(L * .16, e * k), (L * .5, e * (k * .62)), (L * .84, e * k)], a, math.degrees(ang)), [.4, 2.6, .4])


def _esqueleto(f, m):
    for i, d in enumerate(DEDOS):
        e = ESC_MAO * (.62 if i in (0, 2) else .56 if i != 4 else .48); j = [m(p) for p in d]
        for k, (a, b) in enumerate(zip(j, j[1:])):
            dx, dy = b[0] - a[0], b[1] - a[1]; osso(f, (a[0] + dx * .05, a[1] + dy * .05), (b[0] - dx * .05, b[1] - dy * .05), e * (1 - .17 * k), k == 2)
        a, b = m(PUNHO[i]), j[0]; dx, dy = b[0] - a[0], b[1] - a[1]; osso(f, (a[0] + dx * .14, a[1] + dy * .14), (b[0] - dx * .04, b[1] - dy * .04), e * .92)
    for i, (x, y, r) in enumerate(((-1.9, -5.0, .62), (-.8, -5.5, .70), (.4, -5.6, .66), (1.5, -5.2, .58), (-1.2, -6.5, .66), (.1, -6.7, .68), (1.2, -6.3, .55))):
        f.contorno(liso([(m((x, y))[0] + math.cos(a) * r * ESC_MAO * (1 + .14 * math.sin(3 * a + i)), m((x, y))[1] + math.sin(a) * r * ESC_MAO) for a in np.linspace(0, 2 * math.pi, 9)[:-1]], 5, True), 3.2)


def _dedos(txt, fonte="Maguntia"):
    def p(f, m):
        g = ImageFont.truetype(os.path.join(FONTES, fonte + ".ttf"), round(1.75 * ESC_MAO * K))
        # Quem olha o punho de frente lê da esquerda para a direita: na mão direita a palavra começa no mindinho.
        for c, d in zip(txt if m((1, 0))[0] > m((0, 0))[0] else txt[::-1], DEDOS[1:]):
            if c == " ": continue
            x, y = m(((d[0][0] + d[1][0]) / 2, (d[0][1] + d[1][1]) / 2 + .1)); b = g.getbbox(c)
            f.d.text((x * K - (b[0] + b[2]) / 2, y * K - (b[1] + b[3]) / 2), c, font=g, fill=255)
    return p


def _dedos_naipe(f, m): [naipe(f, k, m(((d[0][0] + d[1][0]) / 2, (d[0][1] + d[1][1]) / 2)), ESC_MAO * .62) for k, d in zip((2, 0, 3, 1), DEDOS[1:])]


def _dedos_anel(f, m):
    for d in DEDOS[1:]:
        a, b = d[0], d[1]
        for t, e in ((.42, 4), (.52, 9), (.62, 4)):
            c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t); f.traco([m((c[0] - .95, c[1] + .10)), m((c[0] + .95, c[1] - .02))], e, ponta=False)


def _dedos_ponto(f, m):
    for d in DEDOS[1:]:
        for a, b in zip(d, d[1:]): f.disco(m(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)), ESC_MAO * .16)
        c = m(d[0]); f.contorno(leva(estrela((0, 0), ESC_MAO * .48, 4, .30), c), 2.2, 1.0)


def _mao_renda(f, m):
    """Renda de mão: mandala no dorso e fio de ponto até cada dedo."""
    c = m((.4, 0)); mandala(f, c, ESC_MAO * 2.7, 95)
    for d in DEDOS[1:]:
        a = d[0]
        for k in range(5): f.disco(m((a[0] + (d[1][0] - a[0]) * (-.25 + .11 * k), a[1] + (d[1][1] - a[1]) * (-.25 + .11 * k))), ESC_MAO * (.07 + .015 * k))
        q = ((a[0] + d[1][0]) / 2, (a[1] + d[1][1]) / 2 + .25); anel(f, m(q), 3, ESC_MAO * .78, 8, "petala", 1.9); f.disco(m(q), 4)


for ident, nome, tema, pinta, estilo in [
    ("mao_esqueleto", "Mão de esqueleto", "caveira", _esqueleto, "trad"), ("mao_renda", "Renda na mão", "ornamento", _mao_renda, "fina"), ("dedos_luta", "LUTA nos dedos", "luta", _dedos("LUTA"), "letra"), ("dedos_amor", "AMOR nos dedos", "letra", _dedos("AMOR"), "letra"),
    ("dedos_fe", "FÉ nos dedos", "religioso", _dedos(" FÉ "), "letra"), ("dedos_game", "GAME nos dedos", "letra", _dedos("GAME", "Pirata"), "letra"), ("dedos_over", "OVER nos dedos", "letra", _dedos("OVER", "Pirata"), "letra"), ("dedos_hold", "HOLD nos dedos", "mar", _dedos("HOLD"), "letra"), ("dedos_fast", "FAST nos dedos", "mar", _dedos("FAST"), "letra"),
    ("dedos_naipes", "Naipes nos dedos", "jogo", _dedos_naipe, "preto"), ("dedos_aneis", "Anéis nos dedos", "ornamento", _dedos_anel, "fina"), ("dedos_pontos", "Pontos e estrelas nos dedos", "ornamento", _dedos_ponto, "fina"),
]:
    D(ident, nome, tema, "x", LADO_MAO, estilo, mao(pinta))
    LISTA[-1]["par"] = mao(pinta, True)
