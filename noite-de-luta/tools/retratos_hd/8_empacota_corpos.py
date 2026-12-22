"""Passo 8: corpos no formato do jogo (data/retratos/corpos.json e corpos_N.bin)."""
import glob
import importlib
import json
import os
import sys
import cv2
import numpy as np
import fontes

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
e = importlib.import_module("6_empacota")
OBRA = fontes.OBRA


def extensao(folha, d):
    """Largura do corpo no quadro e do tronco na altura do cós, sem os braços."""
    a = folha[..., 3] > 127
    xs = np.nonzero(a[:int(d["cos"]) + 40].any(0))[0]
    q = d["juntas"]
    centro, bacia = (q[6][0] + q[7][0]) / 2, abs(q[6][0] - q[7][0])
    lados = []
    for y in range(int(d["cos"]) - 14, int(d["cos"]) + 15, 4):
        linha = a[min(y, a.shape[0] - 1)]
        x0 = x1 = int(centro)
        while x0 > 0 and linha[x0 - 1]:
            x0 -= 1
        while x1 < a.shape[1] - 1 and linha[x1 + 1]:
            x1 += 1
        lados.append((x0, x1))
    x0, x1 = np.median(lados, 0)
    # Braço encostado no tronco entra na mesma faixa: limitar pela bacia.
    meia = bacia * 1.12
    return [int(xs.min()), int(xs.max())], [round(max(x0, centro - meia), 1), round(min(x1, centro + meia), 1)]


def topo_do_pescoco(folha, d):
    """Onde o pescoço está na última linha inteira da foto: daí para cima o shader continua a pele."""
    eixo, achado = int(sum(d["pescoco"][2:]) / 2), []
    for h in (-.012, .06):
        linha = folha[int(d["queixo"][1] + h * d["un"]), :, 3] > 127
        x0 = x1 = eixo
        while x0 > 0 and linha[x0 - 1]:
            x0 -= 1
        while x1 < len(linha) - 1 and linha[x1 + 1]:
            x1 += 1
        achado.append((x1 - x0, x0, x1))
    largura, x0, x1 = min(achado)
    # Corpo sem pescoço à vista (o queixo encosta no peito): a pele vira pescoço na largura normal.
    meia = .24 * d["un"]
    x0, x1 = max(x0, eixo - meia), min(x1, eixo + meia)
    return [float(x0), float(x1)] if largura > .2 * d["un"] else d["pescoco"][:2]


def perfil(folha, d):
    """Meia largura do contorno a cada 0,02 cabeça abaixo do queixo: diz onde começam os ombros."""
    eixo, saida = int(sum(d["pescoco"][2:]) / 2), []
    for q in range(26):
        linha = folha[int(d["queixo"][1] + q * .02 * d["un"]), :, 3] > 127
        x0 = x1 = eixo
        while x0 > 0 and linha[x0 - 1]:
            x0 -= 1
        while x1 < len(linha) - 1 and linha[x1 + 1]:
            x1 += 1
        saida.append(round((x1 - x0) / 2 / d["un"], 3))
    return saida


def main():
    for f in glob.glob(f"{e.SAIDA}/corpos_*.bin"):
        os.remove(f)
    fora = set(open(f"{OBRA}/corpos_fora.txt").read().split()) if os.path.exists(f"{OBRA}/corpos_fora.txt") else set()
    fichas = json.load(open(f"{OBRA}/corpos_fichas.json"))
    P, lista = e.Pacote("corpos"), []
    for i, d in fichas.items():
        if i in fora or not os.path.exists(f"{OBRA}/corpo/{i}.png"):
            continue
        folha = cv2.imread(f"{OBRA}/corpo/{i}.png", cv2.IMREAD_UNCHANGED)
        busto = cv2.imread(f"{OBRA}/corpo/{i}_b.png", cv2.IMREAD_UNCHANGED)
        m = cv2.imread(f"{OBRA}/corpo/{i}_m.png")
        d = dict(d, id=i)
        d["largura"], d["cintura"] = extensao(folha, d)
        d["pescoco"] = topo_do_pescoco(folha, d) + d["pescoco"][2:]
        d["perfil"] = perfil(folha, d)
        d["folha"] = P.poe(e.webp(folha, 84))
        d["recorte"] = P.poe(e.webp(cv2.resize(busto, None, fx=.857, fy=.857, interpolation=cv2.INTER_AREA), 80))
        # Vermelho top, verde calção, azul pele.
        d["mascara"] = P.poe(e.webp(cv2.resize(m, None, fx=.75, fy=.75, interpolation=cv2.INTER_AREA)[..., ::-1], 90))
        lista.append(d)
    cintos = [P.poe(e.webp(cv2.imread(f, cv2.IMREAD_UNCHANGED), 86)) for f in sorted(glob.glob(f"{OBRA}/cintos/*_a.png"))]
    P.fecha()
    json.dump({"corpos": lista, "cintos": cintos}, open(f"{e.SAIDA}/corpos.json", "w"), separators=(",", ":"))
    print(len(lista), "corpos", sum(os.path.getsize(f) for f in glob.glob(f"{e.SAIDA}/corpos*")) // 1000, "kB")


main()
