"""Modela a luva de boxe do jogo e grava a forma e o relevo dela.

    python3 tools/modelagem/boxe/luva.py [assets/corpo3d]

A forma nasce de volumes somados (enchimento dos nós, dorso, rolo dos dedos, calcanhar da palma e dedão), em centímetros, no osso
da mão esquerda: +x o dorso, +y a ponta dos dedos, +z o lado do dedão, origem no punho. Raios saem de um eixo interno e dão uma
grade por peça, que já é a malha e a folha de relevo. Saídas:
  data/world/luva_boxe.bin  por peça: linhas, colunas, posição, normal, tangente e UV (float16), lido por boxing_kit_3d.gd
  luva_boxe.webp  1024: normal em x e y, sombra de vão, aspereza
  luva_boxe_cor.webp  512: vivo, branco, cor do córner, painel da palma
Precisa de numpy, scipy e Pillow.
"""
import os, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

CM = 26.0  # centímetros por unidade do jogo


def liga(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def ovo(p, c, r, n=2.0):
    q = np.abs((p - np.array(c)) / np.array(r)) ** n
    s = q.sum(-1) ** (1 / n)
    return (s - 1) * min(r)


def cone(p, a, b, ra, rb, achata=(1, 1, 1)):
    a, b, e = np.array(a, float), np.array(b, float), np.array(achata, float)
    p, a, b = p / e, a / e, b / e
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1) - (ra + (rb - ra) * t)


def corpo(p):
    """Mitene sem o dedão."""
    dorso = cone(p, (.5, -2, 0), (1.5, 8.2, -.1), 4.9, 5.5, (1, 1, 1.12))
    nos = ovo(p, (1.7, 9.9, -.15), (5.9, 6.4, 7.3), 2.25)
    dedos = cone(p, (-2.6, 10.6, -3.9), (-2.6, 10.9, 3.3), 3.9, 3.9)
    calco = ovo(p, (-2.5, 2.4, -.9), (3.5, 4.1, 4.9), 2.1)
    d = liga(dorso, nos, 2.2)
    d = liga(d, calco, .9)
    return liga(d, dedos, .8)


DEDAO = [((-1.2, 1.6, 4.0), 2.3), ((-2.0, 5.0, 6.5), 2.75), ((-2.7, 8.6, 7.5), 2.65), ((-3.1, 11.8, 6.5), 2.35), ((-3.3, 13.2, 5.6), 1.9)]


def dedao(p):
    d = None
    for (a, ra), (b, rb) in zip(DEDAO, DEDAO[1:]):
        e = cone(p, a, b, ra, rb)
        d = e if d is None else liga(d, e, .7)
    return d


def punho(p):
    """Cano: abre um pouco para o antebraço."""
    y = p[..., 1]
    r = np.interp(y, [-9.8, -8.9, -6, -2.5, -.6, 1.5], [5.85, 6.0, 5.85, 5.7, 5.45, 5.1])
    return np.hypot(p[..., 0] - .25, p[..., 2] / 1.05) - r


def raio(sdf, o, u, longe):
    """Última casca ao longo do raio, por bisseção a partir de fora."""
    t = np.full(o.shape[:-1], longe, float)
    for _ in range(90):
        d = sdf(o + u * t[..., None])
        t = np.maximum(t - np.clip(d * .7, -.5, 1.0), 0)
    return t


def grade(sdf, eixo, fim, polo, linhas, leque, col, longe):
    """Linhas paralelas ao longo do eixo e depois um leque que fecha no polo. Devolve pontos [linhas+leque, col+1, 3]."""
    eixo = np.array(eixo, float)
    s = np.linspace(0, 1, linhas)
    o = np.stack([np.interp(s, np.linspace(0, 1, len(eixo)), eixo[:, k]) for k in range(3)], -1)
    dirs = np.gradient(o, axis=0); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    polo = np.array(polo, float) / np.linalg.norm(polo)
    passos = [(o[i], dirs[i], 0.) for i in range(linhas)]
    for k in range(1, leque + 1):
        passos.append((o[-1], None, k / leque))
    ang = np.linspace(-np.pi, np.pi, col + 1)
    sai = []
    for c, t, w in passos:
        t = dirs[-1] * (1 - w) + polo * w if t is None else t
        t = t / np.linalg.norm(t)
        x = np.array([1., 0, 0]) - t * t[0]; x /= np.linalg.norm(x); z = np.cross(x, t)
        roda = np.cos(ang)[:, None] * x + np.sin(ang)[:, None] * z
        g = w * np.pi / 2
        u = roda * np.cos(g) + t * np.sin(g)
        cc = np.broadcast_to(c, u.shape)
        sai.append(cc + u * raio(sdf, cc, u, longe)[:, None])
    return np.array(sai)


def normais(sdf, p, e=.05):
    g = np.stack([sdf(p + np.eye(3)[k] * e) - sdf(p - np.eye(3)[k] * e) for k in range(3)], -1)
    return g / np.linalg.norm(g, axis=-1, keepdims=True)


# --- Relevo -------------------------------------------------------------------------------------------------------------

def ruido(p, f, seed):
    """Ruído suave em três dimensões, sem emenda na volta da luva."""
    r = np.random.default_rng(seed); q = p * f + 64.
    i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t)
    tab = r.random((128, 128, 128)).astype(np.float32)
    v = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (t[..., 0] if a else 1 - t[..., 0]) * (t[..., 1] if b else 1 - t[..., 1]) * (t[..., 2] if c else 1 - t[..., 2])
                v = v + w * tab[(i[..., 0] + a) % 128, (i[..., 1] + b) % 128, (i[..., 2] + c) % 128]
    return v * 2 - 1


def sino(d, larg): return np.exp(-(d / larg) ** 2)
def rampa(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def grao(p):
    """Couro: placas pequenas separadas por sulcos."""
    a, b = ruido(p, 3.3, 1), ruido(p, 6.1, 2)
    return -.012 * sino(a + .4 * b, .16) - .008 * sino(b, .2)


def costura(d, corre, passo=.42, larg=.055):
    """Ponto de linha grossa: saltinhos ao longo da costura, com o furo entre eles. Devolve altura e tinta."""
    f = np.abs(((corre / passo) % 1) - .5)
    ponto = sino(d, larg) * rampa(.44 - f, 0, .12)
    furo = sino(d, larg * 1.3) * rampa(f - .40, 0, .08)
    return .05 * ponto - .05 * furo, ponto


def folha(pts, h, w):
    """Posição de cada pixel da folha, da grade fina da malha."""
    a, b = pts.shape[:2]
    y, x = np.meshgrid(np.linspace(0, a - 1, h), np.linspace(0, b - 1, w), indexing="ij")
    return np.stack([nd.map_coordinates(pts[..., k], [y, x], order=1) for k in range(3)], -1)


def medida(P):
    du = np.linalg.norm(np.gradient(P, axis=1), axis=-1); dv = np.linalg.norm(np.gradient(P, axis=0), axis=-1)
    return np.maximum(du, 1e-3), np.maximum(dv, 1e-3)


def relevo(alt, P):
    """Normal no espaço da malha: x segue a volta, y o comprimento."""
    du, dv = medida(P)
    gx = np.gradient(alt, axis=1) / du; gy = np.gradient(alt, axis=0) / dv
    n = np.stack([-gx, -gy, np.ones_like(alt)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    vao = np.clip(1 - 2.2 * np.maximum(nd.gaussian_filter(alt, 5) - alt, 0) / .10, .25, 1)
    return n, vao


def perto_curva(a, alvo, P):
    """Distância em centímetros, com sinal, até a linha |ângulo| = alvo."""
    du, _ = medida(P)
    passo = 2 * np.pi / (P.shape[1] - 1)
    return (np.abs(a) - alvo) * du / passo


def pinta_mitene(P):
    h, w = P.shape[:2]
    a = np.linspace(-np.pi, np.pi, w)[None].repeat(h, 0); t = np.linspace(0, 1, h)[:, None].repeat(w, 1); y = P[..., 1]
    corre = np.cumsum(medida(P)[1], 0)
    alt = grao(P); cor = np.zeros((h, w, 4)); asp = np.full((h, w), .40)
    # Painel do dorso encontra a palma numa costura com vivo, que passa por cima dos nós e morre embaixo dos dedos.
    alvo = 1.62 + .30 * rampa(t, .30, .62) + .55 * rampa(t, .70, .96)
    d = perto_curva(a, alvo, P)
    alt += -.13 * sino(d, .10) + .15 * sino(d - .22, .13)
    vivo = rampa(.17 - np.abs(d - .22), 0, .05)
    for lado in (-.42, .68):
        s, tinta = costura(d - lado, corre)
        alt += s; cor[..., 1] = np.maximum(cor[..., 1], tinta * .75)
    # O couro franze puxado pela costura, e o enchimento marca uma onda larga no dorso.
    pux = ruido(P, .9, 3)
    alt += .055 * np.sin(corre * 4.6 + 3 * pux) * np.exp(-np.abs(d + .5) / .9) * (d < .05)
    alt += .05 * np.sin(corre * 3.7 + 2 * pux) * np.exp(-np.abs(d - 1.1) / 1.0) * (d > .3)
    dorso = rampa(1.5 - np.abs(a), 0, .7)
    dobra = y - 1.7 - .5 * np.cos(a * 1.6) + .7 * ruido(P, .22, 4)
    alt += dorso * (.11 * np.sin(dobra * 3.3) * sino(dobra, 1.9) - .10 * sino(dobra - .2, .32))
    alt += dorso * .035 * ruido(P, .55, 5) + .018 * ruido(P, 1.3, 6)
    # Nervuras finas do couro gasto no alto dos nós.
    nos = rampa(y, 7, 10) * rampa(1.3 - np.abs(a), 0, .5)
    alt -= .007 * sino(ruido(P, 1.7, 7), .07) * nos
    asp += -.07 * nos + .10 * np.abs(ruido(P, .5, 8)) * dorso
    # Palma: forro mais fosco, barra de pegada e ilhoses de ventilação.
    palma = d > .4
    asp = np.where(palma, asp + .10, asp)
    for c0 in range(3):
        for c1 in range(5):
            r = np.hypot(P[..., 2] - (-2.2 + 1.0 * c1), y - (6.9 + .75 * c0)); ok = palma & (P[..., 0] < 1)
            alt += np.where(ok, .05 * sino(r - .17, .05) - .14 * (r < .11), 0)
            cor[..., 1] = np.maximum(cor[..., 1], np.where(ok, rampa(.24 - r, 0, .05) * (r > .11) * .8, 0))
    # Marca: dois ângulos no dorso, tinta grossa.
    z, yy = P[..., 2], y - 8.3
    forma = np.maximum(np.abs(z) - 2.5, np.abs(np.abs(yy - .62 * np.abs(z) + .7) - .62) - .30)
    marca = np.where(np.abs(a) < 1.2, rampa(-forma, -.02, .06), 0)
    alt += .022 * marca; cor[..., 1] = np.maximum(cor[..., 1], marca); asp += .07 * marca
    cor[..., 0] = vivo; cor[..., 3] = rampa(d, .0, .06)
    return alt, asp, cor


def pinta_dedao(P):
    h, w = P.shape[:2]
    a = np.linspace(-np.pi, np.pi, w)[None].repeat(h, 0); corre = np.cumsum(medida(P)[1], 0)
    alt = grao(P) + .03 * ruido(P, .8, 11); cor = np.zeros((h, w, 4)); asp = np.full((h, w), .42)
    d = perto_curva(a - .1, 1.75, P)
    alt += -.12 * sino(d, .09) + .12 * sino(d - .2, .12)
    s, tinta = costura(d + .36, corre); alt += s; cor[..., 1] = tinta * .75
    alt += .05 * np.sin(corre * 4.9 + 2 * ruido(P, .9, 12)) * np.exp(-np.abs(d) / .8)
    junta = corre - 7.0
    alt += .06 * np.sin(junta * 4.1) * sino(junta, 1.1) * rampa(1.4 - np.abs(a), 0, .6)
    cor[..., 0] = rampa(.15 - np.abs(d - .2), 0, .05); cor[..., 3] = rampa(d, .0, .06)
    return alt, asp, cor


def faixa_y(y, a, b, borda=.05): return rampa(y, a, a + borda) * rampa(b - y, 0, borda)


def pinta_punho(P, fita):
    """Luva de luta: cadarço por baixo e fita do córner por cima. Luva de treino: tira larga de velcro."""
    h, w = P.shape[:2]
    a = np.linspace(-np.pi, np.pi, w)[None].repeat(h, 0); y = P[..., 1]; du, _ = medida(P)
    corre = np.cumsum(du, 1)
    alt = grao(P) + .03 * ruido(P, .6, 21); cor = np.zeros((h, w, 4)); asp = np.full((h, w), .42)
    # Bainha da boca e viés.
    for c in (-8.75, .2):
        s, tinta = costura(y - c, corre); alt += s; cor[..., 1] = np.maximum(cor[..., 1], tinta * .75)
    cor[..., 0] = np.maximum(cor[..., 0], rampa(-9.05 - y, 0, .08)); alt += .10 * rampa(-9.0 - y, 0, .15)
    if fita:
        # Abertura na palma, com ilhoses e cadarço cruzado que aparecem acima e abaixo da fita.
        q = np.where(a > 0, a - np.pi, a + np.pi) * 5.7
        alt -= .25 * rampa(.42 - np.abs(q), 0, .25)
        for k in range(8):
            yk = -8.2 + 1.15 * k
            for s in (-1, 1):
                r = np.hypot(q - s * 1.15, y - yk); alt += .07 * sino(r - .2, .07); cor[..., 1] = np.maximum(cor[..., 1], rampa(.28 - r, 0, .06) * .7)
                dd = np.abs((y - yk) - s * q * .5) / np.hypot(1, .5); cabo = rampa(.20 - dd, 0, .07) * (np.abs(q) < 1.2)
                alt += .16 * np.sqrt(np.clip(1 - (dd / .2) ** 2, 0, 1)) * (np.abs(q) < 1.2); cor[..., 1] = np.maximum(cor[..., 1], cabo)
        # Três voltas de fita, cada uma torta e por cima da anterior.
        for k, (c, torto, larg) in enumerate(((-6.0, .35, 1.25), (-4.0, -.30, 1.25), (-5.0, .12, 1.3))):
            b = y - c - torto * np.sin(a + k) - .05 * ruido(P, 1.1, 30 + k)
            m = rampa(larg - np.abs(b), 0, .04)
            alt = alt * (1 - .72 * m) + .055 * m
            alt += m * (.022 * sino(ruido(P * np.array([1, .35, 1]), 1.6, 33 + k), .12) + .006 * np.sin(corre * 22))
            cor[..., 1] *= 1 - m; cor[..., 0] *= 1 - m; cor[..., 2] = np.maximum(cor[..., 2], m); asp = np.where(m > .5, .72, asp)
        # Ponta rasgada à mão.
        r = corre - 9.0 - .12 * ruido(P, 5, 40)
        alt += .04 * sino(r, .06) * faixa_y(y, -6.25, -3.75)
    else:
        tira = faixa_y(y, -7.4, -1.9, .10); alt += .22 * tira
        for c in (-7.1, -2.2):
            s, tinta = costura(y - c, corre); alt += s; cor[..., 1] = np.maximum(cor[..., 1], tinta)
        ponta = corre - corre[:, -1:] * .30
        alt += -.12 * sino(ponta, .09) * tira
        s, tinta = costura(ponta + .35, y, .42); alt += s * tira; cor[..., 1] = np.maximum(cor[..., 1], tinta * tira)
        # Tira lisa com a marca gravada no dorso.
        z, yy = P[..., 2], y + 4.65
        forma = np.maximum(np.abs(z) - 2.2, np.abs(np.abs(yy - .5 * np.abs(z) + .5) - .5) - .22)
        marca = np.where(np.abs(a) < 1.2, rampa(-forma, -.02, .06), 0); alt += .03 * marca; cor[..., 1] = np.maximum(cor[..., 1], marca)
        cor[..., 2] = tira * (1 - np.clip(cor[..., 1], 0, 1)); asp = np.where(tira > .5, .48, asp)
    return alt, asp, cor


PECAS = [  # nome, caixa na folha (x, y, w, h) em 1024
    ("mitene", (0, 0, 1024, 512)), ("dedao", (0, 768, 512, 256)), ("punho_fita", (0, 512, 1024, 256)), ("punho_tira", (512, 768, 512, 256))]


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "assets/corpo3d"
    mit = grade(corpo, [(.4, -1.5, 0), (.5, 3, 0), (.3, 8.6, -.2)], None, (-.62, .78, 0), 29, 13, 48, 14.)
    def ded(p): return dedao(p)
    eix = [d[0] for d in DEDAO[:-1]]
    de = grade(ded, eix, None, (-.1, .8, -.6), 11, 6, 22, 6.)
    ys = np.array([1.5, .9, .3, -.6, -1.9, -3.2, -4.5, -5.8, -7.1, -8.3, -9.0, -9.45, -9.75, -9.8])
    ang = np.linspace(-np.pi, np.pi, 45)
    def tubo(y, r): return np.stack([.25 + np.cos(ang) * r, np.full_like(ang, y), np.sin(ang) * r * 1.05], -1)
    raios = np.interp(ys, [-9.8, -9.75, -9.45, -8.9, -6, -2.5, -.6, 1.5], [5.45, 5.75, 5.95, 6.0, 5.85, 5.7, 5.45, 5.1])
    pu = np.array([tubo(y, r) for y, r in zip(ys, raios)] + [tubo(-9.3, 5.15), tubo(-7.5, 5.0)])[::-1]
    relevos = np.zeros((1024, 1024, 4), np.float32); cores = np.zeros((1024, 1024, 4), np.float32); relevos[..., :2] = .5; relevos[..., 2] = 1
    blob = bytearray(); print_ = []
    for (nome, (x0, y0, w, h)), pts in zip(PECAS, (mit, de, pu, pu)):
        P = folha(pts, h - 8, w - 8)
        alt, asp, cor = {"mitene": pinta_mitene, "dedao": pinta_dedao, "punho_fita": lambda q: pinta_punho(q, True), "punho_tira": lambda q: pinta_punho(q, False)}[nome](P)
        # Peça que acaba num polo perde o relevo nele.
        n, vao = relevo(alt, P)
        bloco = np.concatenate([n[..., :2] * .5 + .5, vao[..., None], np.clip(asp, 0, 1)[..., None]], -1)
        relevos[y0:y0 + h, x0:x0 + w] = np.pad(bloco, ((4, 4), (4, 4), (0, 0)), "edge"); cores[y0:y0 + h, x0:x0 + w] = np.pad(np.clip(cor, 0, 1), ((4, 4), (4, 4), (0, 0)), "edge")
        # Malha: normal do volume, tangente na volta.
        du = np.gradient(pts, axis=1); du[:, 0] = du[:, -1] = pts[:, 1] - pts[:, -2]
        dv = np.gradient(pts, axis=0); nn = np.cross(du, dv); nn /= np.maximum(np.linalg.norm(nn, axis=-1, keepdims=True), 1e-6)
        if nome in ("mitene", "dedao"):
            g = normais(corpo if nome == "mitene" else dedao, pts); nn = np.where((np.abs((g * nn).sum(-1)) > .2)[..., None], g, nn * np.sign((g * nn).sum(-1, keepdims=True) + 1e-9)); nn[-1] = nn[-1].mean(0) / np.linalg.norm(nn[-1].mean(0))
        elif nn[9, pts.shape[1] // 2, 0] < 0:
            nn = -nn
        tt = du - nn * (du * nn).sum(-1, keepdims=True); tt /= np.maximum(np.linalg.norm(tt, axis=-1, keepdims=True), 1e-6)
        r, c = pts.shape[:2]
        uu, vv = np.meshgrid((x0 + 4.5 + np.linspace(0, 1, c) * (w - 9)) / 1024, (y0 + 4.5 + np.linspace(0, 1, r) * (h - 9)) / 1024)
        dados = np.concatenate([pts / CM, nn, tt, uu[..., None], vv[..., None]], -1).astype("<f2")
        blob += struct.pack("<HH", r, c) + dados.tobytes(); print_.append((nome, r, c, (r - 1) * (c - 1) * 2, pts.min((0, 1)).round(1).tolist(), pts.max((0, 1)).round(1).tolist()))
    os.makedirs(saida, exist_ok=True)
    with open(os.path.join(saida, "../../data/world/luva_boxe.bin"), "wb") as f: f.write(b"LVB1" + struct.pack("<H", len(PECAS)) + bytes(blob))
    Image.fromarray((relevos * 255).round().clip(0, 255).astype(np.uint8), "RGBA").save(os.path.join(saida, "luva_boxe.webp"), lossless=True, exact=True, method=6)
    # Um canal de cada vez: o Pillow apaga a cor onde a transparência é zero.
    menor = Image.merge("RGBA", [Image.fromarray((cores[..., k] * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS) for k in range(4)])
    menor.save(os.path.join(saida, "luva_boxe_cor.webp"), lossless=True, exact=True, method=6)
    for p in print_: print(*p)
    print(len(blob))


if __name__ == "__main__":
    main()
