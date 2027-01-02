"""Luta agarrada sem um corpo dentro do outro.

Os bonecos do GrappleMap são finos: nas posições dele a coxa de um fica no meio da barriga do outro, e em algumas transições um
braço ou uma perna passa por dentro. Aqui os dois corpos têm a grossura dos atletas do jogo. `folga` afasta uma pose parada até
os dois só se encostarem, e `elastico` faz o mesmo com um caminho inteiro: quem cruzaria dá a volta pelo lado de fora, os ossos
guardam o comprimento, ninguém entra na lona e o caminho fica liso. `cruza` mede o quanto um caminho entra no outro corpo além
do que as próprias pontas dele já encostam.
"""
import numpy as np

NOMES = ("LeftToe RightToe LeftHeel RightHeel LeftAnkle RightAnkle LeftKnee RightKnee LeftHip RightHip LeftShoulder "
         "RightShoulder LeftElbow RightElbow LeftWrist RightWrist LeftHand RightHand LeftFingers RightFingers Core Neck Head").split()
J = {n: i for i, n in enumerate(NOMES)}
# Quanto vale em metros da fonte a unidade do corpo do jogo. Os ossos da fonte são mais compridos: sem isso os atletas
# ficariam mais grossos do que os bonecos que estas poses afastam.
U = 0.2645
# Meia largura do quadril e dos ombros na fonte, em metros.
QUADRIL, OMBRO = 0.101, 0.171


def ponto(**pesos):
    """Um ponto do corpo como mistura de juntas."""
    w = np.zeros(len(NOMES))
    for nome, p in pesos.items():
        w[J[nome]] += p
    return w


def lado(s, junta):
    return ponto(**{s + junta: 1.0})


def tronco(s, altura, para_fora, junta, meia):
    """Um lado do tronco, `para_fora` metros do meio, entre o meio do quadril (0) e o pescoço (1)."""
    o = "Right" if s == "Left" else "Left"
    meio = ponto(LeftHip=0.5, RightHip=0.5)
    eixo = meio * (1 - altura) + ponto(Neck=1.0) * altura
    if altura == 0.5:
        eixo = ponto(Core=1.0)
    k = para_fora / meia * 0.5
    return eixo + ponto(**{s + junta: k, o + junta: -k})


# As cápsulas de `solid_bodies_3d.gd`: começo, fim e os dois raios.
CAPS = []
for S in ("Left", "Right"):
    baixo, cintura, alto = tronco(S, 0.0, 0.18 * U, "Hip", QUADRIL), tronco(S, 0.5, 0.28 * U, "Shoulder", OMBRO), tronco(S, 0.8, 0.28 * U, "Shoulder", OMBRO)
    CAPS += [(baixo, cintura, .45, .50), (cintura, alto, .50, .46), (lado(S, "Hip"), lado(S, "Knee"), .43, .25), (lado(S, "Knee"), lado(S, "Ankle"), .29, .19),
             (lado(S, "Heel"), lado(S, "Toe"), .22, .16), (lado(S, "Shoulder"), lado(S, "Elbow"), .26, .18), (lado(S, "Elbow"), lado(S, "Wrist"), .19, .16),
             (lado(S, "Wrist"), ponto(**{S + "Wrist": 1.255, S + "Elbow": -0.255}), .19, .20)]
CAPS += [(ponto(Core=1.0), ponto(Neck=1.0), .52, .32), (ponto(LeftShoulder=1.0), ponto(RightShoulder=1.0), .30, .30),
         (ponto(Neck=1.0), ponto(Head=1.0), .27, .36)]
P = np.array([c[0] for c in CAPS])
Q = np.array([c[1] for c in CAPS])
R0 = np.array([c[2] for c in CAPS]) * U
R1 = np.array([c[3] for c in CAPS]) * U
N = len(CAPS)
OSSOS = [(J[a], J[b]) for a, b in [("LeftHip", "RightHip"), ("LeftHip", "Core"), ("RightHip", "Core"), ("Core", "Neck"), ("Core", "LeftShoulder"),
         ("Core", "RightShoulder"), ("Neck", "LeftShoulder"), ("Neck", "RightShoulder"), ("LeftShoulder", "RightShoulder"), ("Neck", "Head"),
         ("LeftHip", "LeftShoulder"), ("RightHip", "RightShoulder"), ("LeftHip", "RightShoulder"), ("RightHip", "LeftShoulder"), ("Core", "Head")]
         + [(s + a, s + b) for s in ("Left", "Right") for a, b in (("Hip", "Knee"), ("Knee", "Ankle"), ("Ankle", "Heel"), ("Ankle", "Toe"), ("Heel", "Toe"),
            ("Shoulder", "Elbow"), ("Elbow", "Wrist"), ("Wrist", "Hand"), ("Hand", "Fingers"), ("Wrist", "Fingers"))]]
# O tronco pesa mais: cede pouco quando um braço encosta nele.
LEVE = np.ones(len(NOMES))
for nome in ("LeftHip", "RightHip", "Core", "Neck", "LeftShoulder", "RightShoulder", "Head"):
    LEVE[J[nome]] = 0.22
# A carne cede isto antes de o corpo sair do lugar.
CARNE = 0.022


def perto(x):
    """De cada par de cápsulas (corpo 0, corpo 1) em cada pose [n, 2, 23, 3]: o vetor do segundo para o primeiro, a distância que
    falta para não encostar e onde em cada osso."""
    pt = np.einsum("mj,fbjc->fbmc", P, x)
    qt = np.einsum("mj,fbjc->fbmc", Q, x)
    p1, d1 = pt[:, 0][:, :, None], (qt - pt)[:, 0][:, :, None]
    p2, d2 = pt[:, 1][:, None], (qt - pt)[:, 1][:, None]
    r = p1 - p2
    aa, ee = (d1 * d1).sum(-1), (d2 * d2).sum(-1)
    f, c, bb = (d2 * r).sum(-1), (d1 * r).sum(-1), (d1 * d2).sum(-1)
    den = aa * ee - bb * bb
    s = np.where(den > 1e-9, np.clip((bb * f - c * ee) / np.where(den > 1e-9, den, 1), 0, 1), 0.)
    t = (bb * s + f) / ee
    s = np.where(t < 0, np.clip(-c / aa, 0, 1), np.where(t > 1, np.clip((bb - c) / aa, 0, 1), s))
    t = np.clip(t, 0, 1)
    v = r + d1 * s[..., None] - d2 * t[..., None]
    raio = R0[None, :, None] * (1 - s) + R1[None, :, None] * s + R0[None, None] * (1 - t) + R1[None, None] * t
    return v, raio, s, t


def fundo(x):
    v, raio, _, _ = perto(x)
    return raio - np.linalg.norm(v, axis=-1)


def miudo(x, partes=3):
    """O mesmo caminho com mais poses entre as que ele tem."""
    fora = [x[0]]
    for k in range(len(x) - 1):
        for n in range(1, partes + 1):
            fora.append(x[k] + (x[k + 1] - x[k]) * (n / partes))
    return np.array(fora)


def cruza(x):
    """Quanto o caminho entra no outro corpo além do que as pontas dele já entram, em metros."""
    f = fundo(miudo(x))
    return float((f.max(0) - np.maximum(np.maximum(f[0], f[-1]), CARNE)).max())


def unido(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def gira(a, b, u):
    """Direção entre `a` e `b`, por arco."""
    c = np.clip((a * b).sum(-1, keepdims=True), -1, 1)
    w = np.arccos(c)
    s = np.sin(w)
    direto = unido(a * (1 - u) + b * u + 1e-9)
    return np.where(s < 1e-3, direto, (np.sin((1 - u) * w) * a + np.sin(u * w) * b) / np.maximum(s, 1e-3))


def reta(x, y, meio=4):
    """De uma pose à outra em linha reta, com `meio` poses no caminho."""
    u = np.linspace(0, 1, meio + 2)[:, None, None, None]
    return x[None] * (1 - u) + y[None] * u


def empurra(z, pode, guia, rumo, forca):
    """Afasta no lugar quem está dentro do outro. Devolve o pior que sobrou."""
    v, raio, s, t = perto(z)
    d = np.linalg.norm(v, axis=-1)
    dir_ = unido(v) if guia is None else np.where(guia[None, ..., None], rumo, unido(v))
    longe = d if guia is None else np.where(guia[None], (v * dir_).sum(-1), d)
    falta = np.clip(raio - pode - longe, 0.0, 0.25)
    k, m, n = np.nonzero(falta > 1e-4)
    if not len(k):
        return 0.0
    sm, tn = s[k, m, n][:, None], t[k, m, n][:, None]
    wa = ((1 - sm) * P[m] + sm * Q[m])
    wb = ((1 - tn) * P[n] + tn * Q[n])
    tudo = (LEVE * wa * wa).sum(1) + (LEVE * wb * wb).sum(1)
    p = dir_[k, m, n] * (falta[k, m, n] * forca / np.maximum(tudo, 1e-6))[:, None]
    mexe, conta = np.zeros_like(z), np.zeros(z.shape[:3])
    np.add.at(mexe, (k, 0), (LEVE * wa)[..., None] * p[:, None])
    np.add.at(mexe, (k, 1), -(LEVE * wb)[..., None] * p[:, None])
    np.add.at(conta, (k, 0), np.abs(wa))
    np.add.at(conta, (k, 1), np.abs(wb))
    z += mexe / np.maximum(conta, 1.0)[..., None]
    return float(falta.max())


def ossos(z, tam, chao):
    """Os ossos de volta ao comprimento, com ninguém abaixo da lona."""
    for _ in range(3):
        for o, (i, j) in enumerate(OSSOS):
            e = z[:, :, j] - z[:, :, i]
            l = np.linalg.norm(e, axis=-1, keepdims=True)
            c = e * (l - tam[:, :, o, None]) / np.maximum(l, 1e-6) / (LEVE[i] + LEVE[j])
            z[:, :, i] += c * LEVE[i]
            z[:, :, j] -= c * LEVE[j]
    z[..., 1] = np.maximum(z[..., 1], chao)


def medidas(x):
    return np.stack([np.linalg.norm(x[:, :, i] - x[:, :, j], axis=-1) for i, j in OSSOS], -1)


def folga(x, voltas=160):
    """Poses paradas [n, 2, 23, 3] com os dois corpos só encostados."""
    z, tam, chao = x.copy(), medidas(x), np.minimum(x[..., 1], 0.10)
    for n in range(voltas):
        sobra = empurra(z, CARNE, None, None, 0.5)
        ossos(z, tam, chao)
        if sobra < 0.004:
            break
    return z


def elastico(caminho, guiado, voltas=130):
    """O caminho [n, 2, 23, 3] com as poses do meio desviadas de quem está na frente. As pontas não mudam. `guiado` é o
    caminho que não veio da fonte: nele a reta pode passar por dentro do outro, e quem cruzaria ganha um lado por onde dar a volta."""
    n = len(caminho)
    u = np.linspace(0, 1, n)
    z = caminho.copy()
    if not guiado:
        z[1:-1] = folga(caminho[1:-1], 80)
    v, raio, _, _ = perto(caminho)
    dist = np.linalg.norm(v, axis=-1)
    fim0, fim1 = np.maximum(raio[0] - dist[0], CARNE), np.maximum(raio[-1] - dist[-1], CARNE)
    pode = fim0[None] * (1 - u[:, None, None]) + fim1[None] * u[:, None, None]
    # Quem cruzaria: dá a volta em vez de entrar por um lado e sair pelo outro.
    fv, fr, _, _ = perto(miudo(caminho))
    sobra = (fr - np.linalg.norm(fv, axis=-1)).max(0) - np.maximum(fim0, fim1)
    n0, n1 = unido(v[0]), unido(v[-1])
    virou = (n0 * n1).sum(-1)
    guia = (sobra > 0.02) & (virou < 0.4) if guiado else None
    cima = np.array([0.0, 1.0, 0.0])
    eixo = unido(np.einsum("mj,fjc->mc", Q - P, caminho[:, 1]))[None]
    de_lado = np.cross(n0, np.broadcast_to(eixo, n0.shape))
    fora = unido(np.where(np.abs((n0 * cima).sum(-1, keepdims=True)) < 0.8, cima - n0 * (n0 * cima).sum(-1, keepdims=True), de_lado))
    rumo = np.zeros((n, N, N, 3))
    for k in range(1, n - 1) if guiado else ():
        volta = gira(n0, fora, 2 * u[k]) if u[k] < 0.5 else gira(fora, n1, 2 * u[k] - 1)
        rumo[k] = np.where(virou[..., None] < -0.35, volta, gira(n0, n1, u[k]))
    tam = medidas(caminho)
    chao = np.minimum(np.minimum(caminho[0, ..., 1], caminho[-1, ..., 1]), 0.10)
    for volta_n in range(voltas):
        meio = z[1:-1]
        if empurra(meio, pode[1:-1], guia, rumo[1:-1], 0.5) < 0.004 and volta_n > 0.6 * voltas:
            break
        # Liso: o desvio de cada pose puxa o das vizinhas, cada vez menos, para no fim ninguém sobrar dentro do outro.
        dz = z - caminho
        dz[1:-1] += (0.25 * (1.0 - volta_n / voltas) ** 2 + 0.01) * (0.5 * (dz[:-2] + dz[2:]) - dz[1:-1])
        z = caminho + dz
        ossos(z[1:-1], tam[1:-1], chao[None])
    return z
