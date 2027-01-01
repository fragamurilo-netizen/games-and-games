"""Peças que se repetem entre os desenhos: aros, fitas com letra, medalhões, coroas, asas e estrelas."""
import math
import numpy as np
import cv2
import forja as f
from forja import Campo

LARGA = "Michroma-Regular.ttf"
ROMANA = ("Cinzel_wght_.ttf", 900)
CHEIA = ("Saira-Variable.ttf", 800)


def letras(c, texto, fonte, cx, cy, alt, larg=None, espaco=0.06, arco=None, engorda=0.0):
    nome, peso = fonte if isinstance(fonte, tuple) else (fonte, None)
    return f.letras(c, texto, nome, cx, cy, alt, larg, espaco, arco, peso) + engorda


def grava_letras(c, d, h=1.2, w=0.8, m2=0.0, fosco=0.02):
    """Letra de metal em relevo, limpa por cima."""
    k = c.cob(d)
    c.velho *= 1 - k
    c.soma(d, h, w, "boleado")
    c.pinta(d, esm=0.0, m2=m2, fosco=fosco)


def funda_letras(c, d, h=0.7):
    """Letra funda com esmalte dentro."""
    c.soma(d, -h, 0.5, "suave")
    c.pinta(d, esm=1.0, fosco=0.0)


def polar(r, n=720, giro=0.0):
    """Contorno a partir de um raio por ângulo: r(t) em mm."""
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    q = np.array([r(a) for a in t])
    return np.stack([q * np.cos(t + giro), q * np.sin(t + giro)], 1)


def contorno_de(c, d, passo=1.0):
    """Contorno fechado (mm) de uma distância, o maior pedaço."""
    m = (d > 0).astype(np.uint8)
    cs, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    p = max(cs, key=cv2.contourArea)[:, 0, :].astype(float)
    q = np.stack([(p[:, 0] + 0.5) / c.k - c.w / 2, c.h / 2 - (p[:, 1] + 0.5) / c.k], 1)
    k = max(3, int(c.k * 0.6)) | 1
    pad = np.vstack([q[-k:], q, q[:k]])
    nuc = np.ones(2 * k + 1) / (2 * k + 1)
    q = np.stack([np.convolve(pad[:, i], nuc, "valid") for i in (0, 1)], 1)
    return f.reamostra(q, passo)[0]


def assenta(c, d, h, w=1.6, perfil="redondo", z=None, **mat):
    """Peça por cima do que houver: limpa o fundo, sobe `h` e ganha material."""
    k = c.cob(d)
    if z is None:
        # Peça rebitada por cima: o desenho de baixo não pode aparecer através dela.
        z = cv2.GaussianBlur(c.alt, (0, 0), 3.5 * c.k)
    c.alt = c.alt * (1 - k) + z * k
    c.soma(d, h, w, perfil)
    c.velho *= 1 - k
    c.pinta(d, esm=mat.get("esm", 0.0), m2=mat.get("m2", 0.0), fosco=mat.get("fosco", 0.0))


def rebaixa(c, d, h, w=0.9, esm=1.0, fosco=0.0, perfil="suave"):
    """Recesso com parede macia, preenchido de esmalte (ou jateado, com esm=0)."""
    c.soma(d, -h, w, perfil)
    c.pinta(d - 0.15, esm=esm, fosco=fosco)


def aro(c, d, em, tipo, tam, h=1.0, m2=None, giro=1.0):
    """Um enfeite correndo paralelo ao contorno, com o meio a `em` mm da beirada."""
    pts = contorno_de(c, d - em, 0.5)
    if tipo == "corda":
        a = f.corda(c, pts, tam, torcao=giro)
    elif tipo == "perolas":
        a = f.perolas(c, pts, tam)
    elif tipo == "moeda":
        a = -f.moeda(c, pts, tam * 0.42, tam * 0.95, tam * 1.25, h)
        c.alt += a
        return pts
    elif tipo == "ovos":
        a = f.perolas(c, pts, tam, passo=tam * 3.1)
        b = f.perolas(c, f.reamostra(pts, 0.5)[0], tam * 0.42, passo=tam * 3.1)
        a = np.maximum(a, np.roll(b, 0))
    elif tipo == "fio":
        a = np.sqrt(np.maximum(0, 1 - ((d - em) / tam) ** 2)) * tam
    else:
        raise KeyError(tipo)
    k = np.clip(a / (tam * 0.25), 0, 1)
    c.alt += a * h
    c.velho *= 1 - k
    c.esm *= 1 - k
    c.fosco *= 1 - k
    if m2 is not None:
        c.m2 = c.m2 * (1 - k) + m2 * k
    return pts


def engaste(c, x, y, r, tipo=0):
    """Assento da pedra: aro de metal; a pedra em si é malha."""
    jn = c.janela(x, y, r * 1.7)
    q = np.hypot(c.X[jn] - x, c.Y[jn] - y)
    base = float(np.median(c.alt[jn][np.abs(q - r * 1.3) < r * 0.3])) if (np.abs(q - r * 1.3) < r * 0.3).any() else 0.0
    k = np.clip((r * 1.34 - q) * c.k + 0.5, 0, 1)
    aro_ = np.sqrt(np.maximum(0, 1 - ((q - r * 1.14) / (r * 0.22)) ** 2)) * r * 0.34
    c.alt[jn] = c.alt[jn] * (1 - k) + (base + aro_ - np.clip((r * 1.0 - q) / (r * 0.3), 0, 1) * r * 0.25) * k
    for m in (c.esm, c.fosco, c.velho):
        m[jn] *= 1 - k
    c.pedras.append((x, y, r, tipo))


def pedras_em(c, pts, n, r, fase=0.0, tipo=0):
    L = f.reamostra(pts, 0.5)[2][-1]
    q, _, t = f.reamostra(pts, 0.25)
    for i in range(n):
        j = int((((i + fase) / n) % 1.0) * (len(q) - 1))
        engaste(c, q[j][0], q[j][1], r, tipo)


def medalhao(c, cx, cy, r, h=3.0, aro_=5.0, fundo=1.6, esm=1.0, borda="liso", ex=1.0, ey=1.0, fosco=0.0, m2=0.0):
    """Disco levantado com moldura e o miolo rebaixado. Devolve a distância do miolo."""
    d = c.circulo(r, cx, cy, ex, ey)
    assenta(c, d, h, 1.8, m2=m2)
    if borda == "moeda":
        aro(c, d, aro_ * 0.5, "moeda", aro_ * 0.62, 0.8)
    elif borda != "liso":
        aro(c, d, aro_ * 0.5, borda, aro_ * 0.30, 0.9)
    dm = d - aro_
    rebaixa(c, dm, fundo, 1.0, esm, fosco)
    return dm


def fita(c, texto, cy, larg, alt, arco=None, fonte=LARGA, h=3.2, letra=0.56, pontas=True, esm=1.0, m2=0.0, cx=0.0, espaco=0.08, engorda=0.25, sobra=False):
    """Fita de metal com a letra em relevo sobre esmalte. `arco` = raio (positivo curva para cima).
    Com `sobra` a fita passa da silhueta da placa e vira contorno também."""
    if arco is None:
        u = c.X - cx; v = c.Y - cy
    else:
        R = abs(arco); sg = 1 if arco > 0 else -1
        yc = cy - sg * R
        u = np.arctan2(c.X - cx, sg * (c.Y - yc)) * R
        v = (np.hypot(c.X - cx, c.Y - yc) - R) * sg
    if pontas:
        # Rabos dobrados: um degrau abaixo, com o corte em V.
        for lado in (-1, 1):
            uu = (u * lado - larg / 2)
            d = np.minimum(np.minimum(uu + 9, 13 - uu - 0) , alt / 2 - 0.6 - np.abs(v + alt * 0.22))
            d = np.minimum(d, 13 - uu - (alt * 0.5 - np.abs(v + alt * 0.22)) * 0.55)
            assenta(c, d, h * 0.55, 0.9, m2=m2, fosco=0.18)
            if sobra:
                c.sil = np.maximum(c.sil, c.cob(d))
    d = np.minimum(larg / 2 - np.abs(u), alt / 2 - np.abs(v))
    assenta(c, d, h, 1.1, m2=m2)
    if sobra:
        c.sil = np.maximum(c.sil, c.cob(d))
    rebaixa(c, d - 1.3, 0.75, 0.5, esm)
    if texto:
        t = letras(c, texto, fonte, cx, cy if arco is None else yc, alt * letra, larg - 7, espaco, None if arco is None else arco, engorda)
        grava_letras(c, t, 0.95, 0.7)
    return d


def estrela(c, cx, cy, r, n=5, dentro=0.42, h=3.0, giro=math.pi / 2, alvo=None):
    """Estrela facetada: cada ponta tem duas águas que se encontram numa crista."""
    x = c.X - cx; y = c.Y - cy
    a = np.arctan2(y, x) - giro
    q = np.hypot(x, y)
    s = np.pi / n
    t = np.abs(((a / (2 * s) + 0.5) % 1.0 - 0.5) * 2 * s)
    # Reta da ponta (r, 0) até o vale (dentro*r, s).
    px, py = r, 0.0; vx, vy = dentro * r * math.cos(s), dentro * r * math.sin(s)
    nx, ny = vy - py, px - vx
    L = math.hypot(nx, ny); nx /= L; ny /= L
    X_ = q * np.cos(t); Y_ = q * np.sin(t)
    d = -((X_ - px) * nx + (Y_ - py) * ny)
    apot = -((0 - px) * nx + (0 - py) * ny)
    z = h * np.clip(d / apot, 0, 1) ** 0.85
    return d, z


def garra(c, eixo, larg, h=0.95, m2=0.0, sobe=1.2):
    """Garra de duas águas: a crista corre pelo eixo e a largura some até virar ponta."""
    q = f.reamostra(np.asarray(eixo), 1.0, False)[0]
    t = np.linspace(0, 1, len(q))
    r = larg * np.clip(1 - t, 0, 1) ** 0.72 * (0.80 + 0.20 * np.clip(t / 0.18, 0, 1)) + 0.05
    a, k = c.traco(q, r, -h, 1)
    c.alt = c.alt * (1 - k) + (sobe + a) * k
    c.m2 = c.m2 * (1 - k) + m2 * k
    for m in (c.esm, c.velho, c.fosco):
        m *= 1 - k
    return k


def elo(u, v, L, W, r, de_lado=False):
    """Um elo de corrente: de frente é um anel comprido; de lado, só o fio."""
    if de_lado:
        q = np.hypot(np.maximum(np.abs(u) - L / 2 + r, 0), v)
        return np.where(q < r, 0.6 * r + 1.15 * r * np.sqrt(np.maximum(0, 1 - (q / r) ** 2)), 0)
    a = L / 2 - W / 2
    q = np.abs(np.hypot(np.maximum(np.abs(u) - a, 0), v) - (W / 2 - r))
    return np.where(q < r, 1.0 * r * np.sqrt(np.maximum(0, 1 - (q / r) ** 2)) + 0.35 * r, 0)


def corrente(c, pts, W=9.0, r=1.75, L=15.0):
    """Corrente fechada em cima do caminho: um elo de frente, um de lado."""
    q, d, t = f.reamostra(np.asarray(pts), 0.25)
    n = int(round(t[-1] / (L - 2.2 * r) / 1.42)) * 2
    alvo = np.zeros_like(c.alt); cob = np.zeros_like(c.alt)
    for lado in (False, True):
        for i in range(0 if not lado else 1, n, 2):
            j = int((i + 0.5) / n * (len(q) - 1))
            ang = math.atan2(d[j][1], d[j][0])
            LL = L if not lado else L * 0.80
            c.carimbo(q[j][0], q[j][1], ang, L, lambda u, v, e=lado, l=LL: elo(u, v, l, W, r, e), alvo, cob)
    return alvo, cob


def coroa(c, cx, cy, w, h_=4.0, pontas=5):
    """Coroa de frente: aro com pedras, arcos e bolinhas nas pontas."""
    H = w * 0.52
    pts = [(-0.5, 0.0)]
    topo = []
    for i in range(pontas):
        x = -0.5 + i / (pontas - 1)
        alt = 0.62 + 0.30 * (1 - abs(x) * 1.7)
        topo.append((x * 1.12, alt))
    p = [(-0.43, 0.0)]
    for i, (x, y) in enumerate(topo):
        if i:
            xm = (topo[i - 1][0] + x) / 2
            p.append((xm, 0.36))
        p.append((x, y))
    p += [(0.43, 0.0)]
    poly = [(cx + x * w, cy + y * H) for x, y in p]
    d = c.poligono(poly)
    assenta(c, d, h_, 2.2, "boleado")
    for x, y in topo:
        c.conta(cx + x * w, cy + y * H + w * 0.022, w * 0.045, h_ + w * 0.03)
        k = c.cob(c.circulo(w * 0.045, cx + x * w, cy + y * H + w * 0.022))
        c.esm *= 1 - k; c.velho *= 1 - k
    b = np.minimum(w * 0.45 - np.abs(c.X - cx), w * 0.065 - np.abs(c.Y - cy - w * 0.035))
    assenta(c, b, h_ + 1.2, 1.0)
    for i in range(5):
        x = cx + (i - 2) * w * 0.17
        engaste(c, x, cy + w * 0.035, w * 0.036, 0)
    return np.maximum(d, b)


def asa(c, lado, x0, y0, comp, alt, h=3.0, abre=0.0, fileiras=(9, 8, 6), degrau=0.55):
    """Asa aberta com três fileiras de penas, cada pena por cima da anterior."""
    a = np.zeros_like(c.alt); cob = np.zeros_like(c.alt)
    ordem = 0
    for fi, n in enumerate(fileiras):
        k = fi / max(1, len(fileiras) - 1)
        L0 = comp * (1.0 - 0.33 * k); W = alt * (0.165 - 0.030 * k)
        for i in range(n - 1, -1, -1):
            t = i / (n - 1)
            ang = math.radians((18 if fi == 0 else 21) + abre - (66 if fi == 0 else 60) * t)
            L = L0 * (1.0 - 0.50 * t ** 1.25)
            bx = x0 + comp * 0.10 * t; by = y0 + alt * (0.20 - 0.44 * t)
            dx, dy = math.cos(ang), math.sin(ang)
            cx = bx + dx * L / 2; cy = by + dy * L / 2
            sobe = 0.4 + degrau * ((n - 1 - i) * 0.55 + fi * 2.6)
            jn = c.janela(cx * lado, cy, L / 2 + 3)
            x = c.X[jn] * lado - cx; y = c.Y[jn] - cy
            u = x * dx + y * dy; v = -x * dy + y * dx
            t_ = np.clip((u + L / 2) / L, 0, 1)
            w = W * (0.62 + 0.42 * np.sin(np.pi * np.clip(t_ * 0.85 + 0.10, 0, 1))) * np.sqrt(np.clip((1.0 - t_) / 0.14, 0, 1)) * 0.60
            vv = v + 0.045 * L * t_ ** 2
            d = np.minimum(w - np.abs(vv), L / 2 - np.abs(u))
            q = np.clip(d * c.k + 0.5, 0, 1)
            perfil = f.redondo(d / (W * 0.30)) * h * 0.34
            haste = np.clip(1 - np.abs(vv) / 0.75, 0, 1) * 0.55 * (1 - 0.7 * t_)
            sulco = 0.16 * (np.abs(((u - np.abs(vv) * 1.5) / 3.1) % 1.0 - 0.5) * 2 - 0.5) * f.suave(d / 1.2)
            z = sobe + perfil + haste + sulco
            a[jn] = a[jn] * (1 - q) + z * q
            cob[jn] = np.maximum(cob[jn], q)
    return a, cob


def parafuso(c, x, y, r, h=2.0, tipo="sextavado", m2=1.0):
    jn = c.janela(x, y, r * 1.5)
    u = c.X[jn] - x; v = c.Y[jn] - y
    q = np.hypot(u, v)
    arruela = np.clip((r * 1.28 - q) / 0.5, 0, 1)
    if tipo == "sextavado":
        a = np.arctan2(v, u) + 0.3
        d = r * 0.94 * math.cos(math.pi / 6) - q * np.cos((a % (math.pi / 3)) - math.pi / 6)
        z = h * f.redondo(d / 0.9) + 0.25 * np.clip(d / r, 0, 1) * h
        k2 = np.clip((r * 0.45 - q) / 0.4, 0, 1)
        z -= 0.35 * h * k2
    else:
        z = h * np.sqrt(np.maximum(0, 1 - (q / r) ** 2) + 1e-6) * (q < r)
        z -= np.where((np.abs(u * 0.9 + v * 0.43) < r * 0.13) & (q < r * 0.86), h * 0.5, 0)
    liso = float(np.median(c.alt[jn][q < r * 1.28]))
    c.alt[jn] = c.alt[jn] * (1 - arruela) + (liso + 0.5) * arruela + np.where(q < r * 1.1, z, 0)
    for m in (c.esm, c.velho, c.fosco):
        m[jn] *= 1 - arruela
    c.m2[jn] = c.m2[jn] * (1 - arruela) + m2 * arruela


def fundo(c, d, tipo, h=0.9, velho=0.35, esm=0.0, semente=1, tam=None):
    """Preenche a região `d` com textura de fundo: folhagem, martelado, raios, alambrado, hexágonos..."""
    k = c.cob(d)
    c.velho = np.maximum(c.velho * (1 - k), velho * k)
    if esm:
        c.pinta(d, esm=esm)
    if tipo == "folhagem":
        a, cb = f.arabesco(c, d - 0.6, tam or 15.0, 3.2, h, semente)
        pt = f.martelado(c, 1.9, 0.22)
        c.alt += (np.maximum(a, 0) * 0.9 + pt * (1 - cb) - 0.2) * k
        c.velho = np.where(k > 0, np.maximum(0, c.velho * (1 - 0.95 * cb) + 0.25 * (1 - cb) * k), c.velho)
        c.fosco = np.maximum(c.fosco, 0.55 * k * (1 - cb))
        if esm:
            c.esm = np.where(k > 0, esm * k * (1 - cb), c.esm)
        return cb
    if tipo == "martelado":
        c.alt += f.martelado(c, tam or 3.4, h, semente) * k
    elif tipo == "jateado":
        c.alt += f.jateado(c, 0.05) * k
        c.fosco = np.maximum(c.fosco, 0.85 * k)
    elif tipo == "hex":
        t, _ = f.telhas_hex(c, tam or 6.0, 0.9, h)
        c.alt += t * k
    elif tipo == "grade":
        c.alt += f.malha_grade(c, tam or 9.0, 0.95, h) * k
    elif tipo == "escama":
        r = tam or 10.0
        a = np.zeros_like(c.X)
        linha = np.floor(c.Y / (r * 0.5))
        for kk in (2, 1, 0):
            l = linha + kk
            dx = ((c.X / (2 * r) + 0.5 * (l % 2)) % 1.0 - 0.5) * 2 * r
            q = np.hypot(dx, c.Y - l * r * 0.5) / r
            z = h * (0.45 + 0.55 * (np.cos(q * 2 * np.pi * 2.5) > -0.1)) * f.redondo((1 - q) * r / 1.2)
            a = np.where(q < 1, z, a)
        c.alt += cv2.GaussianBlur(a, (0, 0), 0.12 * c.k) * k
    elif tipo == "guilhoche":
        r = np.hypot(c.X, c.Y); t = np.arctan2(c.Y, c.X)
        a = np.zeros_like(r)
        for sg in (1, -1):
            a += np.cos(t * 24 + sg * (r * 0.30 + 1.6 * np.sin(r * 0.11)))
        c.alt += h * 0.25 * a * k * np.clip((r - 9) / 14, 0, 1)
    elif tipo == "xadrez":
        p = tam or 5.2
        u = ((c.X + c.Y) / p) % 1.0; v = ((c.X - c.Y) / p) % 1.0
        c.alt += h * np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * 2 * k
    elif tipo == "piso":
        # Chapa xadrez de oficina: gomos alternados.
        p = tam or 9.0
        a = np.zeros_like(c.X)
        for o in (0, 1):
            X = c.X / p + 0.5 * o; Y = c.Y / p + 0.5 * o
            u = (X % 1.0 - 0.5) * p; v = (Y % 1.0 - 0.5) * p
            ang = math.pi / 4 if o else -math.pi / 4
            uu = u * math.cos(ang) + v * math.sin(ang); vv = -u * math.sin(ang) + v * math.cos(ang)
            a = np.maximum(a, np.sqrt(np.maximum(0, 1 - (uu / (p * 0.40)) ** 2 - (vv / (p * 0.115)) ** 2)))
        c.alt += h * a * k
    else:
        raise KeyError(tipo)
    return k
