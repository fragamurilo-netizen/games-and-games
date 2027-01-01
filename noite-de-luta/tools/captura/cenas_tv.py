"""Assa em data/corpo3d/cenas_tv.bin as cenas da transmissão feitas por gente de verdade: comemoração, entrevista,
córner no banco, árbitro, passarela.

    python tools/captura/cenas_tv.py PASTA_DOS_GLB data/corpo3d/cenas_tv.bin

Os GLB são o esqueleto puro da base da Carnegie Mellon (mocap.cs.cmu.edu, de uso livre inclusive em produto comercial;
cópia em huggingface.co/datasets/codepawl/cmu-mocap-glb, pasta skeleton), com o nome do ensaio: 79_69.glb.

Cada tomada guarda o lugar de verdade do corpo num eixo parado, em comprimentos de perna, a 30 quadros por segundo e
no formato de `assar.CAMPOS`. Assim o pé que pisou fica onde pisou, a corrida anda e o salto sai do chão:
  frente   o eixo x é a frente média do peito e a origem é o meio do lugar por onde a bacia passou;
  rumo     o eixo x vai de onde a bacia começa para onde ela termina;
  par      dois ensaios gravados juntos, no eixo do primeiro: a mão de um cai no ombro do outro;
  ciclo    passada que se repete, no formato de `cenas.ciclo`.
"""
import gzip, json, struct, sys
import numpy as np
import assar
import cenas
from assar import CAMPOS, Clip, unit

FPS = 30
ESCALA = 6000  # quem corre de um lado ao outro do octógono passa de quatro pernas
# nome: (arquivo, de, até, eixo, volta ao começo?)
TOMADAS = {
    "festa_bracos": ("79_69", 1.7, 10.9, "frente", False),
    "festa_plateia": ("13_26", 3.5, 11.9, "frente", False),
    "festa_corre": ("104_14", 2.3, 6.2, "rumo", False),
    "festa_pula": ("104_11", 0.05, 4.4, "rumo", False),
    "festa_salta": ("104_12", 0.05, 3.45, "rumo", False),
    "festa_marra": ("105_33", 2.2, 10.0, "rumo", False),
    "festa_danca": ("111_05", 0.2, 7.6, "frente", False),
    "festa_ginga": ("141_12", 0.2, 4.6, "frente", False),
    "festa_estrela": ("49_06", 0.8, 3.7, "rumo", False),
    "festa_mortal": ("87_03", 1.6, 4.3, "rumo", False),
    "festa_lateral": ("90_08", 1.1, 2.7, "rumo", False),
    "festa_curva": ("111_02", 0.1, 3.4, "frente", False),
    "fala_calma": ("26_02", 1.6, 12.6, "frente", True),
    "fala_solta": ("19_08", 0.6, 11.0, "frente", True),
    "fala_outro": ("18_08", 0.6, 11.0, "frente", True),
    "bebe": ("14_04", 0.1, 6.2, "frente", False),
    "aceno": ("143_25", 0.5, 5.3, "frente", False),
    "festa_asas": ("49_04", 0.0, 2.08, "rumo", False),
    "festa_voa": ("49_05", 0.0, 1.35, "rumo", False),
    "festa_freia": ("127_05", 0.0, 2.9, "rumo", False),
    "festa_muque": ("79_94", 3.3, 13.9, "frente", False),
    "festa_chora": ("79_72", 0.5, 14.6, "frente", False),
    "festa_ri": ("14_17", 0.2, 9.4, "frente", False),
    "dispara": ("104_53", 0.8, 2.48, "rumo", False),
    "chega_correndo": ("104_57", 0.0, 3.1, "rumo", False),
    "chega_trote": ("16_57", 0.0, 2.2, "rumo", False),
    "senta_levanta": ("143_19", 0.2, 5.8, "frente", False),
}
PARES = {
    # quem está sentado primeiro: é dele o eixo
    ("banco_sentado", "banco_ajoelhado"): ("22_03", "23_03", 0.9, 6.6),
    ("mao_a", "mao_b"): ("18_01", "19_01", 0.3, 5.0),
    ("nuca_sentado", "nuca_atras"): ("23_09", "22_09", 0.1, 4.4),
    ("garrafa_bebe", "garrafa_da"): ("23_13", "22_13", 1.2, 7.4),
    ("ergue_sentado", "ergue_puxa"): ("23_01", "22_01", 0.4, 6.0),
    ("banco_fala", "banco_ouve"): ("22_21", "23_21", 0.0, 3.2),
}
CICLOS = {"passarela": ("137_04", 3.0, 8.0, 1), "passarela_b": ("105_30", 6.0, 12.0, 1)}


def eixo(c, a, b, modo):
    h = c.g("Hips")[a:b]
    if modo == "rumo":
        F = unit((h[-1] - h[0]) * [1, 0, 1])
    else:
        F = unit((np.array(c.R[a:b, c.N.index("Spine1"), :, 2]) * [1, 0, 1]).mean(0))
    M = np.stack([F, [0, 1.0, 0], np.cross(F, [0, 1.0, 0])])
    chao = np.percentile(np.minimum(c.g("LeftToeBase"), c.g("RightToeBase"))[a:b, 1], 5) - 0.03 * c.leg
    meio = (h.min(0) + h.max(0)) * 0.5
    return M, np.array([meio[0], chao, meio[2]])


def assentar(y, altura):
    """O tornozelo apoiado fica sempre à mesma altura, seja qual for o tênis de quem gravou."""
    baixo = np.percentile(np.minimum(y[:, 58], y[:, 70]), 12)
    for col in (1, 25, 37, 58, 70):
        y[:, col] += altura - baixo
    return y


def parar(y):
    """Nas cenas em que ninguém anda o pé que está no chão não escorrega."""
    K = 24
    z = np.concatenate([np.repeat(y[:1], K, 0), y, np.repeat(y[-1:], K, 0)])
    maior = 0
    for col in (57, 69):
        c2, _ = cenas.prender(z[:, col + 1], z[:, [col, col + 2]], np.zeros(2), 0.105, 0.012)
        z[:, col] += c2[:, 0]; z[:, col + 2] += c2[:, 1]; maior = max(maior, np.abs(c2).max())
    return z[K:-K], maior


def main():
    pasta, arq = sys.argv[1:3]
    meta, blocos, pos = {}, [], 0

    def por(nome, x, **info):
        nonlocal pos
        if np.abs(x).max() > 32000 / ESCALA:
            raise SystemExit("%s passa da escala: %.2f" % (nome, np.abs(x).max()))
        meta[nome] = [dict(at=pos, n=len(x), cena=1, **info)]
        blocos.append(np.round(x * ESCALA).astype("<i2").tobytes()); pos += len(x)
        print("%-16s %4d quadros  anda %.2f  %s" % (nome, len(x), np.ptp(x[:, [0, 2]], 0).max(), info))

    for nome, (f, a, z, modo, volta) in TOMADAS.items():
        c = Clip(pasta, f)
        a, z = int(a * 60), min(int(z * 60), len(c.P) - 1)
        y = cenas.campos(c, a, z, *eixo(c, a, z, modo))
        if volta:
            y = assar.fechar(y, 36, False)
        y = assentar(y[::60 // FPS], 0.075)
        if modo == "frente":
            y, maior = parar(y)
        por(nome, y, fps=FPS, volta=int(volta))
    for (na, nb), (fa, fb, a, z) in PARES.items():
        ca, cb = Clip(pasta, fa), Clip(pasta, fb)
        a, z = int(a * 60), min(int(z * 60), len(ca.P) - 1, len(cb.P) - 1)
        M, origem = eixo(ca, a, z, "frente")
        for nome, c in ((na, ca), (nb, cb)):
            y = cenas.campos(c, a, z, M, origem) * 1.0
            # Os dois na escala do primeiro: o que um alcança no outro continua alcançando.
            k = c.leg / ca.leg
            for col in (0, 1, 2, 24, 25, 26, 36, 37, 38, 57, 58, 59, 69, 70, 71):
                y[:, col] *= k
            y = assentar(y[::60 // FPS], 0.075)
            y, maior = parar(y)
            por(nome, y, fps=FPS, volta=0, par=1)
    for nome, (f, a, z, q) in CICLOS.items():
        print(nome)
        y, anda = cenas.ciclo(Clip(pasta, f), int(a * 60), int(z * 60), q)
        por(nome, y, stride=anda)
    head = json.dumps(dict(campos=CAMPOS, escala=ESCALA, clipes=meta), separators=(",", ":")).encode()
    body = b"NLM1" + struct.pack("<I", len(head)) + head
    body += b"\0" * ((4 - len(body) % 4) % 4) + b"".join(blocos)
    open(arq, "wb").write(gzip.compress(body, 9, mtime=0))
    print(pos, "quadros,", len(open(arq, "rb").read()) // 1024, "KB no arquivo")


if __name__ == "__main__":
    main()
