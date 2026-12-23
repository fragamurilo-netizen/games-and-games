"""Assa a base de passos da luta 3D em data/corpo3d/passada.bin.

    python tools/captura/passada.py PASTA_DOS_BVH data/corpo3d/passada.bin

São os treinos de boxe inteiros da Carnegie Mellon, sem cortar em ciclos: a luta procura neles, a
cada passo, o instante em que a pessoa gravada andava como o lutador precisa andar e estava com os
pés onde os dele estão (motion matching). Tudo é relativo à raiz, a projeção amaciada do quadril.
Quem lutava com a direita na frente entra espelhado, e o miolo de cada golpe gravado entra à parte.
"""
import json, struct, sys, gzip
import numpy as np
from scipy.ndimage import gaussian_filter1d, binary_dilation, binary_erosion
from assar import Clip, GOLPES, ANTES, DEPOIS, FPS, unit, espelhar

CLIPES = ["13_17", "13_18", "14_01", "14_02", "14_03", "15_13", "17_10"]
PASSO = 2          # guarda um quadro sim, um não: 30 por segundo
CAMPOS = 74
RAIZ = 0.20        # segundos do amaciamento da raiz


def contato(toe, chao):
    """Fase do balanço de cada quadro: 0 com o pé na lona, de 0 a 1 do despregar ao pousar."""
    v = np.linalg.norm(np.gradient(gaussian_filter1d(toe, 1.5, axis=0), axis=0)[:, [0, 2]], axis=1) * FPS
    preso = (v < 0.42) & (toe[:, 1] - chao < 0.055)
    # Um tremor de poucos quadros não é passo, e um roçar não é apoio.
    preso = binary_erosion(binary_dilation(preso, iterations=2), iterations=2)
    preso = binary_dilation(binary_erosion(preso, iterations=2), iterations=2)
    fase = np.zeros(len(toe))
    i = 0
    while i < len(toe):
        if preso[i]:
            i += 1
            continue
        j = i
        while j < len(toe) and not preso[j]:
            j += 1
        fase[i:j] = (np.arange(i, j) - i + 1) / (j - i + 1)
        i = j
    return fase


def quadros(c, face, mira=None):
    """O treino inteiro: CAMPOS números por quadro de 60 fps, no eixo do atleta."""
    # Tronco, cabeça e braços saem do mesmo lugar que os da guarda e dos golpes.
    n = len(c.P)
    alto = c.quadros(0, n, face, mira)[:, :48]
    leg, g = c.leg, c.g
    if face == "golpe":
        alvo = unit(((g(mira[1] + "Hand") - g("Neck"))[mira[0]] * [1, 0, 1])[None])[0]
        F = np.tile(alvo, (n, 1))
    else:
        F = unit(gaussian_filter1d(unit(c.R[:, c.N.index("Head"), :, 2] * [1, 0, 1]), 40, axis=0))
    U = np.tile([0, 1.0, 0], (n, 1)); S = np.cross(F, U)
    M = np.stack([F, U, S], 1)
    L = lambda x: np.einsum("nij,nj->ni", M, x)
    hip = (g("LeftUpLeg") + g("RightUpLeg")) * 0.5 / leg
    raiz = gaussian_filter1d(hip * [1, 0, 1], RAIZ * FPS, axis=0)
    vel = L(np.gradient(raiz, axis=0) * FPS)
    toes = [g(l + "ToeBase") / leg for l in ("Right", "Left")]
    ans = [g(l + "Foot") / leg for l in ("Right", "Left")]
    chao = [np.percentile(t[:, 1], 8) for t in toes]
    sola = [np.percentile(a[:, 1], 12) for a in ans]
    alto[:, 0:3] = L(hip - raiz)
    alto[:, 1] = hip[:, 1] - (sola[0] + sola[1]) / 2
    cols = [alto]
    for k, l in enumerate(("Right", "Left")):
        t = L(toes[k] - raiz); t[:, 1] = toes[k][:, 1] - chao[k]
        a = L(ans[k] - toes[k])
        a[:, 1] = (ans[k][:, 1] - sola[k]) - t[:, 1]
        cols += [t, a, L(unit(g(l + "Leg") - g(l + "UpLeg")))]
    fases = [contato(toes[k], chao[k]) for k in (0, 1)]
    cols += [vel[:, [0, 2]], np.stack(fases, 1)]
    y = np.concatenate(cols, 1)
    # 48 do alto, 18 das pernas, 2 da velocidade, 2 das fases: faltam as marcas.
    return y


def virar(y):
    """Canhoto vira destro: espelha o lado e troca as pernas e os braços."""
    x = np.zeros((len(y), 73)); x[:, :48] = y[:, :48]
    z = y.copy()
    z[:, :48] = espelhar(x)[:, :48]
    z[:, 48:57], z[:, 57:66] = y[:, 57:66], y[:, 48:57]
    z[:, [50, 53, 56, 59, 62, 65, 67]] *= -1
    z[:, 68], z[:, 69] = y[:, 69], y[:, 68]
    return z


def main():
    pasta, saida = sys.argv[1:3]
    blocos, faixas, golpes, pos = [], [], {}, 0
    for nome in CLIPES:
        c = Clip(pasta, nome)
        y = quadros(c, "olhar")
        n = len(y)
        frente = gaussian_filter1d(y[:, 57] - y[:, 48], 0.25 * FPS)  # ponta do pé esquerdo menos a do direito
        maos = []
        for i in (24, 36):
            maos.append(y[:, i + 3] * 0.42 + y[:, i + 6] * 0.42)      # quanto o punho está à frente do ombro
        soco = binary_dilation(np.maximum(*maos) > 0.40, iterations=int(0.12 * FPS))
        yaw = np.linalg.norm(np.gradient(y[:, 15:18], axis=0), axis=1) * FPS
        for lado in (1, -1):
            z = y if lado > 0 else virar(y)
            base = frente * lado
            ok = (base > 0.26) & (base < 1.05)
            i = 0
            while i < n:
                if not ok[i]:
                    i += 1
                    continue
                j = i
                while j < n and ok[j]:
                    j += 1
                if j - i > 0.8 * FPS and i >= 30 and j <= n:
                    q = z[i:j:PASSO]
                    livre = ~soco[i:j:PASSO]
                    marca = np.zeros((len(q), 4)); marca[:, 0] = livre
                    faixas.append([pos, len(q)])
                    blocos.append(np.concatenate([q, marca], 1)); pos += len(q)
                i = j
    base_n = pos
    for nome, lista in GOLPES.items():
        for arq, contato30, lado in lista:
            c = Clip(pasta, arq)
            t = contato30 * 2 + 3
            mao = "Left" if lado == "L" else "Right"
            # O mesmo acerto de quadro do assar.py.
            a, b = int(t - ANTES * FPS), int(t + DEPOIS * FPS)
            x = c.quadros(a, b, "golpe", (t, mao))
            k = 24 if lado == "R" else 36
            f = x[:, 21] * 0.75 + x[:, k + 3] * 0.4 + x[:, k + 6] * 0.35
            m = t - a
            t += int(np.argmax(f[m - 5:m + 8])) - 5 - 1
            a, b = int(t - ANTES * FPS), int(t + DEPOIS * FPS)
            y = quadros(c, "golpe", (t, mao))
            tras = nome.startswith(("direto", "overhand")) or nome.endswith("_tras")
            if lado != ("R" if tras else "L"):
                y = virar(y)
            q = y[a:b:PASSO]
            golpes.setdefault(nome, []).append(dict(at=pos, n=len(q), hit=round((t - a) / PASSO, 2)))
            blocos.append(np.concatenate([q, np.zeros((len(q), 4))], 1)); pos += len(q)
    x = np.concatenate(blocos)
    assert x.shape[1] == CAMPOS, x.shape
    raw = np.clip(np.round(x * 8192), -32767, 32767).astype("<i2").tobytes()
    head = json.dumps(dict(fps=FPS // PASSO, campos=CAMPOS, escala=8192, faixas=faixas, base=base_n, golpes=golpes), separators=(",", ":")).encode()
    body = b"NLP1" + struct.pack("<I", len(head)) + head
    body += b"\0" * ((4 - len(body) % 4) % 4) + raw
    open(saida, "wb").write(gzip.compress(body, 9, mtime=0))
    print(pos, "quadros,", len(faixas), "faixas,", len(raw) // 1024, "KB,", len(open(saida, "rb").read()) // 1024, "KB no arquivo")
    y = x[:base_n]; livre = y[:, 70] > 0.5
    print("livres %.0f s de %.0f s" % (livre.sum() / 30, base_n / 30))
    print("altura do quadril", np.round(np.percentile(y[:, 1], [5, 50, 95]), 3), "balanço", np.round(y[:, [0, 2]].std(0), 3))
    print("apoio dir %.2f esq %.2f, os dois %.2f" % ((y[:, 68] == 0).mean(), (y[:, 69] == 0).mean(), ((y[:, 68] == 0) & (y[:, 69] == 0)).mean()))
    print("altura do pé no balanço", np.round(np.percentile(y[y[:, 68] > 0][:, 49], [10, 50, 90]), 3), "calcanhar no apoio", np.round(np.percentile(y[y[:, 68] == 0][:, 52], [10, 50, 90]), 3))
    h, _, _ = np.histogram2d(y[livre, 66], y[livre, 67], bins=[np.arange(-1.1, 1.2, 0.2), np.arange(-0.9, 1.0, 0.2)])
    print("quadros por velocidade (linhas: frente -1.0..1.0, colunas: lado -0.8..0.8)"); print(h.astype(int))


if __name__ == "__main__":
    main()
