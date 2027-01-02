"""Assa a luta agarrada (quedas, passagens, raspagens, levantadas e as posições entre elas) em data/corpo3d/agarre.bin.

    python tools/captura/agarre.py GrappleMap.txt data/corpo3d/agarre.bin [--lista]

A fonte é o GrappleMap de Eelis van der Weegen (https://eel.is/GrappleMap), em domínio público: 601 posições e 1.485
transições de dois corpos em 3D, escritas por quem treina. O arquivo guarda um grafo: as posições são os nós e cada
transição liga duas delas, a menos de giro, espelho e troca de atleta. As quedas são caminhos prontos nesse grafo, com
quem ataca no corpo 0. O jogo emenda os caminhos e aplica as poses no corpo de cada lutador
(`scripts/ui/fight2d/grapple_clips.gd`).
"""
import functools, gzip, hashlib, json, os, struct, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from agarre_clipes import CLIPES, NOS, PEGAS, DE_ONDE, FORA, EXTRAS
from agarre_ponte import cruza, elastico, folga, fundo, miudo, reta

B62 = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
VALOR = {c: i for i, c in enumerate(B62)}
JUNTAS = ("LeftToe RightToe LeftHeel RightHeel LeftAnkle RightAnkle LeftKnee RightKnee LeftHip RightHip LeftShoulder "
          "RightShoulder LeftElbow RightElbow LeftWrist RightWrist LeftHand RightHand LeftFingers RightFingers Core Neck Head").split()
J = {n: i for i, n in enumerate(JUNTAS)}
TROCA = [J[n.replace("Left", "#").replace("Right", "Left").replace("#", "Right")] for n in JUNTAS]
# A ordem em que o jogo lê: direita antes da esquerda, como nos pontos do corpo dele.
GUARDA = [J[n] for n in ("RightToe LeftToe RightHeel LeftHeel RightAnkle LeftAnkle RightKnee LeftKnee RightHip LeftHip "
                         "RightShoulder LeftShoulder RightElbow LeftElbow RightWrist LeftWrist Core Neck Head").split()]
LARGO = 2 * 23 * 3 * 2
ESCALA = 8192.0
TRONCO = [J[n] for n in ("LeftHip", "RightHip", "LeftShoulder", "RightShoulder", "Core", "Neck")]
PONTAS = [J[n] for n in ("LeftAnkle", "RightAnkle", "LeftWrist", "RightWrist", "LeftKnee", "RightKnee", "LeftElbow", "RightElbow")]


def ler(caminho):
    """Linha em que a entrada começa -> (nome, etiquetas, propriedades, quadros[n, 2, 23, 3])."""
    fora, nome, bloco, linha0, dados = {}, [], [], 0, False

    def fecha():
        if not bloco:
            return
        txt = "".join(bloco)
        n = len(txt) // LARGO
        a = np.array([VALOR[c] for c in txt], float).reshape(n, 2, 23, 3, 2)
        x = (a[..., 0] * 62 + a[..., 1]) / 1000.0
        x[..., 0] -= 2
        x[..., 2] -= 2
        eti, prop, tit = [], [], []
        for s in nome:
            if s.startswith("tags:"):
                eti = s[5:].split()
            elif s.startswith("properties:"):
                prop = s[11:].split()
            elif not s.startswith("ref:"):
                tit.append(s)
        fora[linha0] = (" ".join(tit).replace("\\n", " "), eti, prop, x)

    for n, s in enumerate(open(caminho, encoding="utf-8").read().split("\n")):
        if s.startswith("    "):
            dados = True
            bloco.append(s.strip())
            continue
        if dados:
            fecha()
            nome, bloco, dados = [], [], False
        if s.strip():
            if not nome:
                linha0 = n + 1
            nome.append(s)
    fecha()
    return fora


def espelho(x):
    y = x[..., TROCA, :].copy()
    y[..., 0] *= -1
    return y


def virada(x, m, w):
    y = espelho(x) if m else x
    return y[..., ::-1, :, :] if w else y


def giro(t):
    c, s = np.cos(t), np.sin(t)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def casa(a, b):
    """Giro em Y e translação que levam a pose `a` para cima da `b`, e o maior erro entre as juntas."""
    p, q = a.reshape(-1, 3), b.reshape(-1, 3)
    ca, cb = p.mean(0), q.mean(0)
    u, v = p - ca, q - cb
    t = np.arctan2((u[:, 2] * v[:, 0] - u[:, 0] * v[:, 2]).sum(), (u[:, 0] * v[:, 0] + u[:, 2] * v[:, 2]).sum())
    r = giro(t)
    return r, cb - r @ ca, np.linalg.norm(u @ r.T - v, axis=1).max()


def emenda(fim, x, folga):
    """Como a transição `x` começa na pose `fim`: (espelhada, com os atletas trocados) e os quadros já no lugar."""
    melhor = None
    for m in (0, 1):
        for w in (0, 1):
            y = virada(x, m, w)
            r, d, e = casa(y[0], fim)
            if melhor is None or e < melhor[0]:
                melhor = (e, m, w, y @ r.T + d)
    if melhor[0] > folga:
        raise SystemExit("emenda ruim: %.3f m" % melhor[0])
    y = melhor[3].copy()
    sobra = fim - y[0]
    for k in range(len(y)):
        y[k] += sobra * max(0.0, 1.0 - k / 2.0)
    return melhor[1], melhor[2], y


def sequencia(base, passos, folga=0.09):
    """Os quadros do caminho e, de cada passo, a linha, o sentido, o espelho e a troca em relação ao primeiro."""
    x, feito = None, []
    for passo in passos:
        linha, volta = passo if isinstance(passo, tuple) else (passo, False)
        y = base[linha][3]
        if volta:
            y = y[::-1]
        if x is None:
            x, m, w = y.copy(), 0, 0
        else:
            m, w, z = emenda(x[-1], y, folga)
            x = np.concatenate([x, z[1:]])
        feito.append((linha, volta, m, w))
    return x, feito


def tempos(x, passo=1.9):
    """Tempo entre as poses: o tronco anda a `passo` metros por segundo e nenhuma mão ou pé passa do que um corpo faz."""
    t = [0.0]
    for a, b in zip(x[:-1], x[1:]):
        d = np.linalg.norm(b - a, axis=-1)
        tronco = np.sqrt((d[:, TRONCO] ** 2).mean(1)).max()
        ponta = np.sort(d[:, PONTAS].ravel())[-3:].mean()
        t.append(t[-1] + max(0.05, tronco / passo, ponta / (passo * 2.9)))
    return np.array(t)


def sem_pressa(x, passo=2.3):
    """O tempo de uma passagem direta: ninguém tem pressa, e o pé ou a mão que mais anda não passa de `passo` metros por segundo."""
    d = np.linalg.norm(np.diff(x, axis=0), axis=-1)[..., PONTAS + TRONCO].reshape(len(x) - 1, -1).max(1)
    t = d / passo
    return np.concatenate([[0.0], np.cumsum(np.maximum(t * max(1.0, 0.4 / max(t.sum(), 1e-6)), 0.03))])


def queda_em(x):
    """Quadro em que as costas ou o flanco do outro encostam na lona."""
    alt = np.minimum(x[:, 1][:, [J["LeftShoulder"], J["RightShoulder"], J["Neck"]], 1].min(1),
                     x[:, 1][:, [J["LeftHip"], J["RightHip"], J["Core"]], 1].min(1))
    baixo = np.nonzero(alt < 0.19)[0]
    return int(baixo[0]) if len(baixo) else len(x) - 1


def contato_em(x):
    """Quadro em que quem ataca fecha a primeira pegada (o punho ou o ombro dele encosta no corpo do outro)."""
    a = x[:, 0][:, [J[n] for n in ("LeftWrist", "RightWrist", "LeftShoulder", "RightShoulder", "Head")]]
    b = x[:, 1]
    ossos = [("LeftHip", "LeftKnee"), ("RightHip", "RightKnee"), ("LeftKnee", "LeftAnkle"), ("RightKnee", "RightAnkle"), ("Core", "Neck"),
             ("LeftHip", "RightHip"), ("LeftShoulder", "RightShoulder"), ("LeftShoulder", "LeftElbow"), ("RightShoulder", "RightElbow"), ("Neck", "Head")]
    perto = np.full(len(x), 9.0)
    for p, q in ossos:
        o, d = b[:, None, J[p]], b[:, None, J[q]] - b[:, None, J[p]]
        u = np.clip(((a - o) * d).sum(-1) / (d * d).sum(-1), 0, 1)[..., None]
        perto = np.minimum(perto, np.linalg.norm(a - o - d * u, axis=-1).min(1))
    junto = np.nonzero(perto < 0.14)[0]
    return int(junto[0]) if len(junto) else 0


def sinal(x):
    """O que não muda com giro nem translação: as distâncias entre os dois corpos e as alturas."""
    i = [J[n] for n in ("LeftAnkle", "RightAnkle", "LeftKnee", "RightKnee", "LeftHip", "RightHip", "LeftShoulder", "RightShoulder",
                        "LeftWrist", "RightWrist", "Core", "Head")]
    a, b = x[0][i], x[1][i]
    return np.concatenate([np.linalg.norm(a[:, None] - b[None], axis=-1).ravel(), a[:, 1], b[:, 1]])


def grafo(base):
    """Cada ponta de transição com a posição em que ela encosta: (linha da posição, espelho, troca)."""
    pos = [l for l, e in base.items() if len(e[3]) == 1]
    quem = [(l, m, w) for l in pos for m in (0, 1) for w in (0, 1)]
    chave = np.array([sinal(virada(base[l][3][0], m, w)) for l, m, w in quem])
    fim = {}
    for l, e in base.items():
        if len(e[3]) < 2:
            continue
        for lado, f in ((0, e[3][0]), (1, e[3][-1])):
            d = np.abs(chave - sinal(f)).max(1)
            melhor = None
            for k in np.argsort(d)[:6]:
                if d[k] > 0.12:
                    break
                p, m, w = quem[k]
                erro = casa(virada(base[p][3][0], m, w), f)[2]
                if erro < 0.06 and (melhor is None or erro < melhor[1]):
                    melhor = ((p, m, w), erro)
            fim[(l, lado)] = melhor[0] if melhor else None
    return fim


def guardada(f):
    """Com AGARRE_GUARDA=pasta, o que já foi calculado uma vez volta do disco, e refazer o arquivo só calcula o que mudou."""
    @functools.wraps(f)
    def nova(par):
        pasta = os.environ.get("AGARRE_GUARDA")
        if not pasta:
            return f(par)
        nome = "%s/%s_%s.npy" % (pasta, f.__name__, hashlib.sha1(b"".join(np.round(np.asarray(v), 6).tobytes() for v in par)).hexdigest())
        if not os.path.exists(nome):
            np.save(nome, f(par))
        return np.load(nome)
    return nova


@guardada
def solta(par):
    """Uma transição da fonte com os dois corpos só encostados: `pontas` são as poses soltas do começo e do fim. Entre duas
    poses em que alguém ainda passaria por dentro do outro entra mais uma."""
    x, pontas = par
    u = np.linspace(0, 1, len(x))
    for vez in range(4):
        w = u[:, None, None, None]
        z = elastico(x + (pontas[0] - x[0]) * (1 - w) + (pontas[1] - x[-1]) * w, False)
        pior = fundo(miudo(z, 4)).reshape(4 * len(z) - 3, -1).max(1)
        corte = [k for k in range(len(z) - 1) if pior[4 * k + 1:4 * k + 4].max() > 0.06]
        if vez == 3 or not corte or len(x) > 40:
            return z
        x = np.insert(x, np.array(corte) + 1, miudo(x, 2)[1::2][corte], axis=0)
        u = np.insert(u, np.array(corte) + 1, (u[1:] + u[:-1])[corte] * 0.5)


def afrouxa(base, fim, linhas):
    """Afasta os corpos em todas as posições e nas transições `linhas`, no lugar. Cada transição começa e termina na pose
    solta da posição em que ela encosta."""
    pos = [l for l, e in base.items() if len(e[3]) == 1]
    dura = {l: base[l][3][0] for l in pos}
    for l, y in zip(pos, folga(np.array([dura[l] for l in pos]))):
        base[l] = (*base[l][:3], y[None])
    avulsas = folga(np.array([base[l][3][k] for l in linhas for k in (0, -1)]))
    tarefas = []
    for n, l in enumerate(linhas):
        x, pontas = base[l][3], []
        for lado in (0, 1):
            f = fim[(l, lado)]
            if f:
                r, d, _ = casa(virada(dura[f[0]], f[1], f[2]), x[-lado])
                pontas.append(virada(base[f[0]][3][0], f[1], f[2]) @ r.T + d)
            else:
                pontas.append(avulsas[2 * n + lado])
        tarefas.append((x, pontas))
    with ProcessPoolExecutor() as grupo:
        for l, x in zip(linhas, grupo.map(solta, tarefas, chunksize=8)):
            base[l] = (*base[l][:3], x)


def aperto(x):
    """Quanto pesa, na escolha do caminho, um corpo ainda entrar no outro no meio de duas poses."""
    return 10 * max(0.0, fundo(miudo(x, 4)).max() - 0.07)


class Banco:
    def __init__(self, base, fim):
        self.base, self.blocos, self.n, self.nos, self.num, self.arestas, self.qual = base, [], 0, [], {}, [], {}
        self.fim = fim

    def quadros(self, x):
        x = x - np.array([1, 0, 1]) * x.reshape(-1, 3).mean(0)
        q = np.clip(np.round(x[:, :, GUARDA] * ESCALA), -32768, 32767).astype("<i2")
        self.blocos.append(q.tobytes())
        em = self.n
        self.n += len(x)
        return em

    def no(self, linha):
        if linha not in self.num:
            self.num[linha] = len(self.nos)
            classe, jeito, bate = onde(self.base[linha], linha)
            self.nos.append([linha, self.quadros(self.base[linha][3]), classe, jeito, bate])
        return self.num[linha]

    def aresta(self, linha):
        if linha not in self.qual:
            x = self.base[linha][3]
            a, b = self.fim[(linha, 0)], self.fim[(linha, 1)]
            liga = lambda f: [self.no(f[0]), f[1], f[2]] if f else [-1, 0, 0]
            self.qual[linha] = len(self.arestas)
            de, para = liga(a), liga(b)
            self.transicao(linha, x, [*de, *para], int("bidirectional" in self.base[linha][2]), tempos(x), 4 * max(0.0, cruza(x) - 0.03) + aperto(x))
        return self.qual[linha]

    def direta(self, p, q, m, w, x):
        """Uma passagem direta vira uma transição como as outras, só que sem linha na fonte."""
        self.transicao(0, x, [self.no(p), 0, 0, self.no(q), m, w], 1, sem_pressa(x), 0.35 + 8 * max(0.0, cruza(x) - 0.01) + aperto(x))

    def transicao(self, linha, x, pontas, volta, t, custo):
        self.arestas.append([linha, self.quadros(x), len(x), *pontas, volta, [round(float(v), 3) for v in t], round(custo, 2)])


def mais_perto(b, p, q, trocas=(0,)):
    """A distância entre duas posições depois de encaixadas: (média, maior, espelho, troca)."""
    x = b.base[p][3][0][:, GUARDA]
    melhor = None
    for m in (0, 1):
        for w in trocas:
            y = virada(b.base[q][3][0], m, w)[:, GUARDA]
            r, d, _ = casa(y, x)
            longe = np.linalg.norm(y @ r.T + d - x, axis=-1)
            if melhor is None or longe.mean() < melhor[0]:
                melhor = (longe.mean(), np.sort(longe.ravel())[-3:].mean(), m, w)
    return melhor


@guardada
def reto(par):
    x, y = par
    r, d, _ = casa(y, x)
    return elastico(reta(x, y @ r.T + d), True)


def passagem(par):
    """As poses de uma posição até outra parecida, sem um corpo atravessar o outro, e quanto ainda cruza."""
    z = reto(par)
    z = solta((z, (z[0], z[-1])))
    return z, cruza(z)


def diretas(b, pares):
    """Calcula as passagens diretas [(de, para, espelho, troca)] em paralelo."""
    with ProcessPoolExecutor() as grupo:
        return list(grupo.map(passagem, [(b.base[p][3][0], virada(b.base[q][3][0], m, w)) for p, q, m, w in pares], chunksize=8))


def entradas(b):
    """Cada finalização também se alcança direto das posições mais parecidas da classe de onde ela sai, e por dentro das
    gravações que terminam nela: dali a passagem vai só até onde a gravação começa."""
    chega = {}
    for l, (_, _, prop, x) in b.base.items():
        if l in b.qual and len(x) > 1:
            (p, q) = b.fim[(l, 0)], b.fim[(l, 1)]
            if p and q:
                chega.setdefault(q[0], []).append((p[0], p[2] ^ q[2]))
    pares = []
    for cena, lista in PEGAS.items():
        for alvo, lado in lista:
            for p, cima, n in [(alvo, lado, 6)] + [(l, lado ^ w, 3) for l, w in sorted(set(chega.get(alvo, [])))]:
                perto = []
                for (classe, _), linhas in NOS.items():
                    for q in linhas if classe in (DE_ONDE[cena], "guarda" if cena.startswith("knee") else "") else []:
                        if q != p:
                            media, _, m, w = mais_perto(b, q, p, (cima,))
                            perto.append((media, q, p, m, w))
                pares += [x[1:] for x in sorted(perto)[:n]]
    pares = sorted(set(pares))
    boas = {}
    for (q, p, m, w), (z, risco) in zip(pares, diretas(b, pares)):
        boas.setdefault((p, w), []).append((risco + 0.25 * mais_perto(b, q, p, (w,))[0], q, m, z))
    for (p, w), lista in boas.items():
        for _, q, m, z in sorted(lista, key=lambda v: v[0])[:3]:
            b.direta(q, p, m, w, z)


def pontes(b):
    """Entre posições da mesma classe e variação que só mudam a pegada ou o apoio, uma passagem direta de uma pose à outra.
    As muito parecidas se ligam quando ninguém cruza; as outras, só o bastante para ninguém ficar isolado."""
    for linhas in NOS.values():
        pares = []
        for i, p in enumerate(linhas):
            for q in linhas[i + 1:]:
                media, longe, m, _ = mais_perto(b, p, q)
                if media < 0.34:
                    pares.append((p, q, m, 0, media, longe))
        feitas = diretas(b, [x[:4] for x in pares])
        grupo = {p: p for p in linhas}

        def raiz(p):
            while grupo[p] != p:
                p = grupo[p]
            return p
        for (p, q, m, w, media, longe), (z, risco) in sorted(zip(pares, feitas), key=lambda v: v[0][4] + v[1][1]):
            junta = raiz(p) != raiz(q)
            if media < 0.20 and longe < 0.60 and risco < 0.05 or junta:
                grupo[raiz(p)] = raiz(q)
                b.direta(p, q, m, w, z)


ETIQUETAS = (("montada", {"mount", "three_quarter_mount"}), ("meia", {"half_guard", "z_guard", "quarter_guard", "deep_half"}))


PRESAS = {l for ls in PEGAS.values() for l, _ in ls}


def onde(e, linha):
    """(classe do motor, variação, serve para bater) de uma posição."""
    for (classe, jeito), linhas in NOS.items():
        if linha in linhas:
            return classe, jeito, int(linha in EXTRAS["bate"])
    if linha in PRESAS:
        return "pega", "-", 0
    nome, t, x = e[0].lower(), set(e[1]), e[3][0]
    alto = x[:, J["Core"], 1]
    if alto.max() > 0.75 and alto.min() > 0.6:
        return "pe", "", 0
    if t & {"mount", "three_quarter_mount"}:
        return "montada", "-", 0
    if t & {"half_guard", "z_guard", "quarter_guard", "deep_half"}:
        return "meia", "-", 0
    if "turtle" in t:
        return "costas", "-", 0
    if "back" in t:
        return "costas", "-", 0
    if t & {"side_control", "judo_side", "knee_on_belly", "north_south", "twister_side"}:
        return "lateral", "-", 0
    if t & {"full_guard", "closed_guard", "open_guard", "butterfly", "spider_guard", "guard"} or "guard" in nome:
        return "guarda", "-", 0
    return "", "-", 0


def serve(e):
    """Fica de fora o que pede quimono, o que ninguém faz no octógono e o que o autor deixou inacabado."""
    nome, t = e[0].lower(), set(e[1])
    return not (t & FORA["etiquetas"]) and not any(w in nome for w in FORA["nomes"])


def do_chao(base, fim):
    """Do chão entram as transições que ligam, em poucos passos, as posições escolhidas em NOS."""
    liga = {}
    for l, e in base.items():
        if len(e[3]) < 2 or l in FORA["linhas"] or not serve(e):
            continue
        p, q = fim[(l, 0)], fim[(l, 1)]
        if p and q and all(n[0] in PRESAS or onde(base[n[0]], n[0])[0] != "pe" and serve(base[n[0]]) for n in (p, q)):
            liga.setdefault(p[0], []).append((l, q[0]))
            if "bidirectional" in e[2]:
                liga.setdefault(q[0], []).append((l, p[0]))
    boas = {l for ls in NOS.values() for l in ls} | PRESAS
    usadas = set()
    for s in boas:
        # Até três passos para sair de uma posição escolhida e chegar em outra.
        fila = [(s, [])]
        for _ in range(3):
            nova = []
            for n, via in fila:
                for l, q in liga.get(n, []):
                    if l in via:
                        continue
                    if q in boas:
                        usadas.update(via + [l])
                    else:
                        nova.append((q, via + [l]))
            fila = nova
    return usadas


def assa(base):
    fim = grafo(base)
    usadas = do_chao(base, fim)
    afrouxa(base, fim, sorted(usadas | {p[0] if isinstance(p, tuple) else p for c in CLIPES.values() for p in c["passos"]}))
    b = Banco(base, fim)
    clipes = []
    for nome, c in CLIPES.items():
        x, feito = sequencia(base, c["passos"])
        x = x[:, ::-1] if c.get("troca") else x
        ficha = {"nome": nome, "passos": [[b.aresta(l), -1 if v else 1, m, w] for l, v, m, w in feito], "troca": int(c.get("troca", False)),
                 "chao": c.get("chao", queda_em(x)), "pega": c.get("pega", contato_em(x))}
        for k in ("tipo", "de", "para", "golpes", "peso", "ritmo", "ganho"):
            if k in c:
                ficha[k] = c[k]
        clipes.append(ficha)
    for l in sorted({l for ls in NOS.values() for l in ls} | PRESAS):
        b.no(l)
    for l in sorted(usadas):
        b.aresta(l)
    pontes(b)
    entradas(b)
    return b, clipes


def main():
    base = ler(sys.argv[1])
    b, clipes = assa(base)
    if "--lista" in sys.argv:
        for m in clipes:
            print(m["nome"], len(m["passos"]), "chao", m["chao"], "pega", m["pega"], m.get("para"))
    cab = json.dumps({"escala": ESCALA, "juntas": len(GUARDA), "nos": b.nos, "arestas": b.arestas, "clipes": clipes,
                      "pegas": {k: [[b.no(l), w] for l, w in v] for k, v in PEGAS.items()}}, ensure_ascii=False, separators=(",", ":")).encode()
    corpo = b"NLG2" + struct.pack("<I", len(cab)) + cab
    corpo += b"\0" * ((4 - len(corpo) % 4) % 4) + b"".join(b.blocos)
    pronto = gzip.compress(corpo, 9, mtime=0)
    with open(sys.argv[2], "wb") as f:
        f.write(pronto)
    print("%d quedas, %d posições, %d transições, %d poses, %d KB" % (len(clipes), len(b.nos), len(b.arestas), b.n, len(pronto) // 1024))


if __name__ == "__main__":
    main()
