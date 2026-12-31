"""Junta ao data/corpo3d/captura.bin as cenas de corpo inteiro da noite: caminhada, escada, aquecimento e espera.

    python tools/captura/cenas.py PASTA_DOS_GLB data/corpo3d/captura.bin

O que `assar.py` gravou fica como está; só as cenas são refeitas. Os GLB são o esqueleto puro da base da Carnegie
Mellon (huggingface.co/datasets/codepawl/cmu-mocap-glb, pasta skeleton), com o nome do ensaio: 14_21.glb.

Cena: bacia e tornozelos em comprimentos de perna, num eixo parado (a frente média do peito), com a origem no meio
dos pés. Caminhada: o mesmo formato de `assar.PASSO`, com mais de uma passada no ciclo. Escada: ver `escada`.
"""
import gzip, json, struct, sys
import numpy as np
import assar
from assar import CAMPOS, Clip, unit
from glb import load

assar.load = lambda caminho, passo: load(caminho.replace(".bvh", ".glb"))
FPS = 30
# nome: (arquivo, início, fim) em segundos; fecha em ciclo
CENAS = {
    "sombra_a": ("13_18", 1.0, 7.5), "sombra_b": ("13_17", 32.0, 39.6), "sombra_c": ("15_13", 60.0, 68.0),
    "aquece_corre": ("13_29", 23.7, 31.2), "aquece_ombros": ("42_01", 1.0, 8.6), "aquece_giro": ("13_29", 9.5, 13.9),
    "aquece_alonga": ("14_06", 19.4, 25.8),
    "espera_a": ("137_41", 6.8, 15.8), "espera_b": ("137_41", 28.4, 36.0), "espera_c": ("137_28", 17.2, 26.6),
    "espera_d": ("40_10", 15.0, 26.4),
}
# nome: (arquivo, janela onde procurar o ciclo, em segundos, passadas)
PASSOS = {
    "gingado": ("132_42", 1.9, 4.9, 1), "solto": ("142_04", 3.6, 7.6, 2), "frio": ("105_23", 4.2, 9.0, 2),
    "confiante": ("82_09", 7.0, 10.6, 1),
    "mola": ("132_29", 2.3, 5.6, 1), "ombrudo": ("132_44", 2.0, 5.2, 1),
}
# Escada gravada com três degraus: (de, até) de cada pedaço. O do meio repete os degraus 1 a 3 e a casa ganha os
# cinco dela mais a plataforma. Em cada pedaço o esquerdo sai do degrau 1 para o 3 e o direito do piso para o 2.
ESCADA = "14_21"
PEDACOS = [(0.55, 3.20), (1.36, 3.20), (1.36, 3.20)]


def cena(c, a, b):
    """Quadros a..b (60 fps) num eixo só. Campos como em `assar.erguer`."""
    x = np.array(c.R[a:b, c.N.index("Spine1"), :, 2])
    F = unit((x * [1, 0, 1]).mean(0))
    M = np.stack([F, [0, 1.0, 0], np.cross(F, [0, 1.0, 0])])
    g = c.g
    chao = np.percentile(np.minimum(g("LeftToeBase"), g("RightToeBase"))[a:b, 1], 5) - 0.03 * c.leg
    meio = ((g("LeftFoot") + g("RightFoot")) * 0.5)[a:b].mean(0) * [1, 0, 1] + [0, chao, 0]
    return campos(c, a, b, M, meio)


def campos(c, a, b, M, origem):
    g, R, N = c.g, c.R, c.N
    L = lambda v: v[a:b] @ M.T
    lugar = lambda k: L(g(k) - origem) / c.leg
    cols = [lugar("Hips")]
    for k in ("Hips", "Spine1", "Head"):
        q = R[:, N.index(k)]
        cols += [L(q[:, :, 2]), L(q[:, :, 1])]
    cols.append(L(unit(g("Neck1") - g("Hips"))))
    for lado in ("Right", "Left"):
        sh, el, wr = g(lado + "Arm"), g(lado + "ForeArm"), g(lado + "Hand")
        cols += [lugar(lado + "Hand"), L(unit(el - sh)), L(unit(wr - el)), L(unit(g(lado + "HandIndex1") - wr + 1e-6))]
    for lado in ("Right", "Left"):
        hi, kn, an, to = g(lado + "UpLeg"), g(lado + "Leg"), g(lado + "Foot"), g(lado + "ToeBase")
        cols += [L(unit(kn - hi)), L(unit(an - kn)), L(unit(to - an)), lugar(lado + "Foot")]
    return np.concatenate(cols + [np.zeros((b - a, 1))], 1)


def assentar(y, altura, cada=False):
    """O tornozelo no apoio fica a `altura` pernas do piso, seja qual for o tênis de quem gravou. Com `cada`, cada pé
    é assentado sozinho: numa das passadas o marcador de um pé estava mais alto que o do outro."""
    if cada:
        falta = []
        for col in (58, 70):
            falta.append(altura - np.percentile(y[:, col], 12))
            y[:, col] += falta[-1]
        y[:, 1] += np.mean(falta)
        return y
    baixo = np.percentile(np.minimum(y[:, 58], y[:, 70]), 12)
    for col in (1, 58, 70):
        y[:, col] += altura - baixo
    return y


def prender(alto, W, volta, piso, freio):
    """Correção que deixa o pé parado enquanto ele pisa. `W` (n, 2) é o lugar do tornozelo no mundo, `volta` o que ele
    avança de um ciclo para o outro; `piso` a altura até onde conta como apoio e `freio` a velocidade máxima, por quadro."""
    n = len(W)
    # O gravado tremula: a velocidade é a de uma janela de cinco quadros.
    U = np.concatenate([W - volta, W, W + volta])
    v = np.linalg.norm(U[n + 2:2 * n + 2] - U[n - 2:2 * n - 2], axis=1) / 4
    apoio = (alto < piso) & (v < freio)
    if not apoio.any() or apoio.all():
        c = (np.median(W, 0) - W) if apoio.all() else np.zeros_like(W)
        return c, apoio
    k0 = int(np.argmin(apoio))
    idx = [(k0 + i) for i in range(n)]
    trechos, i = [], 0
    while i < n:
        if apoio[idx[i] % n]:
            j = i
            while j < n and apoio[idx[j] % n]:
                j += 1
            trechos.append((idx[i], idx[j - 1])); i = j
        i += 1
    trechos = [t for t in trechos if t[1] - t[0] >= 3]
    lugar = lambda t: W[t % n] + (t // n) * volta
    xs, ys = [], []
    for a, b in trechos:
        alvo = np.median([lugar(t) for t in range(a, b + 1)], 0)
        for t in range(a, b + 1):
            xs.append(t); ys.append(alvo - lugar(t))
    if not xs:
        return np.zeros_like(W), apoio
    xs = np.array(xs); ys = np.array(ys)
    X = np.concatenate([xs - n, xs, xs + n]); Y = np.concatenate([ys, ys, ys])
    t = np.arange(n)
    # No ar a correção passa de um apoio ao outro em curva suave.
    out = np.zeros_like(W)
    for d in range(2):
        out[:, d] = np.interp(t, X, Y[:, d]) if len(xs) else 0
    for i in t:
        a = np.searchsorted(X, i, "right") - 1
        if a + 1 < len(X) and X[a] < i < X[a + 1]:
            f = (i - X[a]) / (X[a + 1] - X[a]); f = f * f * (3 - 2 * f)
            out[i] = Y[a] * (1 - f) + Y[a + 1] * f
    return out, apoio


def firmar(y, passo):
    """Assenta e prende os pés de uma passada em ciclo, que avança `passo` pernas."""
    y = assentar(y, 0.052, True)
    for col in (57, 69):
        W = np.stack([y[:, 72] - y[:, 0] + y[:, col], y[:, col + 2]], 1)
        c2, apoio = prender(y[:, col + 1], W, np.array([passo, 0]), 0.085, passo / len(y) * 0.45)
        y[:, col] += c2[:, 0]; y[:, col + 2] += c2[:, 1]
        # Fora do apoio o pé não encosta: quanto mais longe de onde pisa, mais folga (até uns 2 cm).
        W += c2
        U = np.concatenate([W - [passo, 0], W, W + [passo, 0]])
        P = U[np.tile(apoio, 3)]
        longe = np.array([np.linalg.norm(P - w, axis=1).min() for w in W])
        y[:, col + 1] = np.maximum(y[:, col + 1], 0.052 + np.minimum(0.022, longe * 0.5))
        print("  apoio %d%%, corrige até %.3f pernas" % (apoio.mean() * 100, np.abs(c2).max()))
    return y


def ciclo(c, a, b, passadas):
    """O melhor ciclo dentro da janela: onde a pose do fim é a do começo."""
    x = c.quadros(a, b, "passo")[:, :72]
    k = x[:, [48, 49, 60, 61, 57, 58, 69, 70, 27, 28, 39, 40, 21, 23]]
    v = np.gradient(k, axis=0) * 8
    k = np.concatenate([k, v], 1)
    # Uma passada: distância em que o pé direito volta ao mesmo lugar.
    pe = x[:, 57] - x[:, 57].mean()
    ac = np.correlate(pe, pe, "full")[len(pe) - 1:] / np.arange(len(pe), 0, -1)
    uma = 45 + int(np.argmax(ac[45:min(110, len(ac) - 8)]))
    best = (9e9, 0, 0)
    for n in range(int(uma * passadas * 0.93), int(uma * passadas * 1.07) + 1):
        for i in range(0, b - a - n - 10):
            e = float(np.linalg.norm(k[i] - k[i + n]))
            if e < best[0]:
                best = (e, i, n)
    e, i, n = best
    print("  ciclo %.2f s, começa em %.2f s, erro %.2f" % (n / 60, (a + i) / 60, e))
    y = assar.fechar(c.quadros(a + i, a + i + n + 10, "passo"), 10, True)
    z = c.quadros(a + i, a + i + n + 1, "passo")
    passo = float(z[-1, -1])
    return firmar(y, passo), passo


def pisadas(c, lado, limite=0.28):
    """[(pousa, sai, x, y)] do pé, em quadros de 60 fps; x ao longo da subida, y do tornozelo no apoio."""
    p = c.g(lado + "ToeBase")
    v = np.linalg.norm(np.gradient(p, axis=0), axis=1) * 60
    out, i = [], 0
    while i < len(p):
        if v[i] < limite:
            j = i
            while j < len(p) and v[j] < limite:
                j += 1
            if j - i > 8:
                out.append((i, j))
            i = j
        i += 1
    return out


def escada(pasta):
    """A subida inteira num trecho só. Os tornozelos não guardam o lugar e sim metade do degrau (0 o piso, 3 a
    plataforma, fracionado no ar) e a sobra de altura sobre a linha dos degraus, para caber em escada de qualquer medida. A
    bacia guarda a distância até o meio dos dois pés."""
    c = Clip(pasta, ESCADA)
    g = c.g
    i0, i1 = [int(t * 60) for t in (1.0, 4.2)]
    d = unit(((g("Hips")[i1] - g("Hips")[i0]) * [1, 0, 1]))
    M = np.stack([d, [0, 1.0, 0], np.cross(d, [0, 1.0, 0])])
    x = campos(c, 0, len(c.P), M, np.zeros(3))
    pe = {}
    for lado, col in (("Right", 57), ("Left", 69)):
        A = x[:, col:col + 3]
        ap = [p for p in pisadas(c, lado) if p[0] < 5.0 * 60]
        alt = [float(np.median(A[p[0]:p[1], 1])) for p in ap]
        base = alt[0]
        espelho = 0.262
        deg = [int(round((h - base) / espelho)) for h in alt]
        X = np.zeros(len(A)); Y = np.zeros(len(A))
        for q, (p, h) in enumerate(zip(ap, deg)):
            X[p[0]:p[1]] = h
            if q + 1 < len(ap):
                s, n = p[1], ap[q + 1][0]
                x0, x1 = A[s - 1, 0], A[n, 0]
                fr = np.clip((A[s:n, 0] - x0) / (x1 - x0), 0, 1) if abs(x1 - x0) > 0.05 else np.linspace(0, 1, n - s)
                X[s:n] = h + (deg[q + 1] - h) * np.maximum.accumulate(fr)
        X[ap[-1][1]:] = deg[-1]
        alturas = {h: a for h, a in zip(deg, alt)}
        ks = sorted(alturas)
        Y = A[:, 1] - np.interp(X, ks, [alturas[k] for k in ks])
        print("  pé", lado, [(round(p[0] / 60, 2), round(p[1] / 60, 2), h) for p, h in zip(ap, deg)])
        pe[lado] = (X, Y)
    meio = (x[:, 57:60] + x[:, 69:72]) * 0.5
    x[:, 0:3] -= meio
    lateral = np.median((x[:, 59] + x[:, 71]) * 0.5)
    for lado, col in (("Right", 57), ("Left", 69)):
        x[:, col], x[:, col + 1] = pe[lado]
        x[:, col + 2] -= lateral
    x[:, 24:27] = x[:, 36:39] = 0
    # Emenda dos pedaços: cada repetição sobe dois degraus.
    K = 9
    sai, soma, antes = None, 0, None
    for a, b in PEDACOS:
        a, b = int(a * 60), int(b * 60)
        y = x[a:b + K].copy()
        if sai is not None:
            # O degrau de cada pé tem de ser o mesmo dos dois lados da emenda.
            soma = int(round((sai[-K:, 57] + sai[-K:, 69]).mean() / 2 - (y[:K, 57] + y[:K, 69]).mean() / 2))
        y[:, 57] += soma; y[:, 69] += soma
        if sai is None:
            sai = y
        else:
            w = np.linspace(0, 1, K)[:, None]; w = w * w * (3 - 2 * w)
            sai[-K:] = sai[-K:] * (1 - w) + y[:K] * w
            sai = np.concatenate([sai, y[K:]])
    # Na plataforma o esquerdo não passa adiante: para ao lado do direito.
    alto = sai[:, 69] > 5
    sai[alto, 69] = 5 + (sai[alto, 69] - 5) * 0.5
    sai[:, 57] *= 0.5; sai[:, 69] *= 0.5
    pousa = {k: round(float(np.argmax(np.maximum(sai[:, 57], sai[:, 69]) * 2 > k - 0.02)) / 60, 3) for k in range(1, 7)}
    print("  sobe em %.2f s, pisa" % (len(sai) / 60), pousa)
    return sai


def main():
    pasta, arq = sys.argv[1:3]
    b = gzip.decompress(open(arq, "rb").read())
    n = struct.unpack("<I", b[4:8])[0]
    h = json.loads(b[8:8 + n]); at = 8 + n; at += (4 - at % 4) % 4
    velhos = [i for v in h["clipes"].values() for i in v if not i.get("cena")]
    pos = max(i["at"] + i["n"] for i in velhos)
    meta = {k: v for k, v in h["clipes"].items() if not v[0].get("cena")}
    blocos = [b[at:at + pos * CAMPOS * 2]]

    def por(nome, x, **info):
        nonlocal pos
        if np.abs(x).max() > 3.99:
            raise SystemExit("%s passa da escala: %.2f" % (nome, np.abs(x).max()))
        meta[nome] = [dict(at=pos, n=len(x), cena=1, **info)]
        blocos.append(np.round(x * 8192).astype("<i2").tobytes()); pos += len(x)
        print(nome, len(x), info)

    for nome, (f, a, z) in CENAS.items():
        c = Clip(pasta, f)
        y = assar.fechar(cena(c, int(a * 60), int(z * 60)), 36, False)[::60 // FPS]
        y = assentar(y, 0.075)
        maior = 0
        for col in (57, 69):
            c2, apoio = prender(y[:, col + 1], y[:, [col, col + 2]], np.zeros(2), 0.105, 0.012)
            y[:, col] += c2[:, 0]; y[:, col + 2] += c2[:, 1]; maior = max(maior, np.abs(c2).max())
        print("  corrige até %.3f pernas" % maior)
        por(nome, y, fps=FPS)
    for nome, (f, a, z, q) in PASSOS.items():
        print(nome)
        y, anda = ciclo(Clip(pasta, f), int(a * 60), int(z * 60), q)
        por(nome, y, stride=anda)
    # As passadas mais antigas do arquivo ganham uma cópia com o pé no piso; as originais ficam como estão.
    for nome in ("comum", "calmo"):
        i = meta[nome][0]
        y = np.frombuffer(b, "<i2", i["n"] * CAMPOS, at + i["at"] * CAMPOS * 2).reshape(-1, CAMPOS) / 8192.0
        print(nome)
        por(nome + "_firme", firmar(y.copy(), i["stride"]), stride=i["stride"])
    por("escada", escada(pasta), fps=60)
    head = json.dumps(dict(h, clipes=meta), separators=(",", ":")).encode()
    body = b"NLM1" + struct.pack("<I", len(head)) + head
    body += b"\0" * ((4 - len(body) % 4) % 4) + b"".join(blocos)
    open(arq, "wb").write(gzip.compress(body, 9, mtime=0))
    print(pos, "quadros,", len(open(arq, "rb").read()) // 1024, "KB no arquivo")


if __name__ == "__main__":
    main()
