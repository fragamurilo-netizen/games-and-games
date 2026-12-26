"""Rótulos dos produtos da casa (despensa, cozinha, banheiro, penteadeira). Só o nome do produto, sem marca nenhuma.
Uso: python3 tools/reality/rotulos.py   -> assets/reality/objetos/rotulos.webp (8 colunas x 5 linhas, 256 px cada)
Linhas: 0 latas, 1 caixas, 2 garrafas, 3 sacos, 4 banho e limpeza. Quem usa: HouseProps._label."""
import pathlib
import random

from PIL import Image, ImageDraw, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "assets/reality/objetos/rotulos.webp"
N = 256
F = str(RAIZ / "assets/fonts/BarlowCondensed-Bold.ttf")
FI = str(RAIZ / "assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
FT = str(RAIZ / "assets/fonts/Barlow-SemiBold.ttf")
# nome, linha miúda, fundo, faixa, letra, desenho
LINHAS = [
    [("MILHO", "verde em conserva", "#f2d048", "#2f6b34", "#fff8e6", "graos"), ("ERVILHA", "em conserva", "#dfe9c8", "#2e7a3c", "#ffffff", "graos"),
     ("TOMATE", "pelado inteiro", "#f7ead6", "#b9281f", "#ffffff", "fruta"), ("ATUM", "sólido em óleo", "#dbe8f1", "#1d4e84", "#ffffff", "onda"),
     ("CREME", "de leite", "#f7f3ea", "#3767a6", "#ffffff", "onda"), ("SARDINHA", "ao molho", "#f4d9b0", "#c0392b", "#fff3d8", "onda"),
     ("FEIJÃO", "pronto", "#efe2cc", "#5b2c1e", "#ffe9c6", "graos"), ("LEITE", "condensado", "#fdf6e3", "#c99a2c", "#fffdf5", "onda")],
    [("CEREAL", "de milho com mel", "#f6b52c", "#a5321c", "#fff4d0", "sol"), ("BISCOITO", "água e sal", "#f3e3c2", "#1f6a5b", "#ffffff", "graos"),
     ("AVEIA", "em flocos finos", "#e6d3ae", "#7a4a22", "#fff3dc", "espiga"), ("MACARRÃO", "sêmola, parafuso", "#214f9a", "#f0c63c", "#1a2f5e", "espiga"),
     ("CHÁ", "de camomila", "#f4efd8", "#5f8a3a", "#ffffff", "folha"), ("GRANOLA", "castanha e passas", "#7a4a2c", "#f2dfb7", "#4a2a16", "graos"),
     ("GELATINA", "sabor morango", "#e8486a", "#ffffff", "#c22347", "fruta"), ("SABÃO", "em pó", "#1f7bc0", "#ffffff", "#125089", "sol")],
    [("AZEITE", "extra virgem", "#f1ead0", "#59702a", "#fbf7e4", "folha"), ("VINAGRE", "de maçã", "#f7ecd8", "#a8572a", "#fff6e6", "fruta"),
     ("SUCO", "de uva integral", "#efe6f2", "#5a2a6b", "#ffffff", "fruta"), ("MOLHO", "de pimenta", "#fbe9c9", "#c22a1c", "#fff1d2", "folha"),
     ("SHOYU", "fermentado", "#f0dcb8", "#3a1d14", "#f6dfb0", "graos"), ("ÁGUA", "mineral sem gás", "#e4f1f8", "#2c84b8", "#ffffff", "onda"),
     ("GROSELHA", "xarope", "#fbe1e4", "#b3203c", "#ffffff", "fruta"), ("MEL", "silvestre", "#f9e3a6", "#b87413", "#fff6da", "sol")],
    [("ARROZ", "tipo 1", "#fbfaf4", "#c62a2a", "#ffffff", "espiga"), ("FEIJÃO", "carioca tipo 1", "#f4e6cd", "#7b3b1f", "#fff1d8", "graos"),
     ("CAFÉ", "torrado e moído", "#3a1f16", "#c8963a", "#2c150d", "graos"), ("AÇÚCAR", "refinado", "#f3f7fb", "#2a62ad", "#ffffff", "onda"),
     ("FARINHA", "de trigo", "#f8efd9", "#2f7a55", "#ffffff", "espiga"), ("SAL", "refinado iodado", "#eef4f8", "#3d79b8", "#ffffff", "onda"),
     ("FUBÁ", "mimoso", "#f6d14a", "#8f2b1a", "#fff3cf", "espiga"), ("AMENDOIM", "torrado", "#e9c88f", "#8b4a1c", "#fff0d2", "graos")],
    [("XAMPU", "cabelo cacheado", "#f4e3ea", "#a43a6a", "#ffffff", "folha"), ("CONDICIONADOR", "uso diário", "#e6f0ea", "#2f7d6b", "#ffffff", "folha"),
     ("CREME", "para as mãos", "#fdf1e2", "#d07a4a", "#ffffff", "folha"), ("PROTETOR", "solar fator 50", "#fff2cf", "#e8862a", "#ffffff", "sol"),
     ("DESINFETANTE", "lavanda", "#ece4f6", "#6a4aa8", "#ffffff", "folha"), ("ÁLCOOL", "70%", "#eaf3fb", "#2f6cb0", "#ffffff", "onda"),
     ("AMACIANTE", "toque suave", "#e3eefa", "#4b86d0", "#ffffff", "onda"), ("PERFUME", "colônia", "#f3ead9", "#9a7a3a", "#fff8e8", "folha")],
]


def letra(d, xy, txt, arq, corpo, cor, larg):
    f = ImageFont.truetype(arq, corpo)
    while d.textlength(txt, font=f) > larg:
        corpo -= 2
        f = ImageFont.truetype(arq, corpo)
    d.text(xy, txt, font=f, fill=cor, anchor="mm")
    return corpo


def desenho(d, tipo, cx, cy, r, cor, cor2, rng):
    if tipo == "graos":
        for _ in range(26):
            x, y = cx + rng.uniform(-1.5, 1.5) * r, cy + rng.uniform(-0.6, 0.6) * r
            d.ellipse([x - r * .17, y - r * .12, x + r * .17, y + r * .12], fill=cor if rng.random() < .7 else cor2)
    elif tipo == "fruta":
        for k in (-1, 0, 1):
            x = cx + k * r * .8
            d.ellipse([x - r * .48, cy - r * .42, x + r * .48, cy + r * .48], fill=cor)
            d.ellipse([x - r * .28, cy - r * .28, x - r * .06, cy - r * .1], fill=cor2)
            d.line([x, cy - r * .4, x + r * .14, cy - r * .68], fill="#3d6b2a", width=5)
    elif tipo == "folha":
        for k in range(-2, 3):
            x = cx + k * r * .55
            d.polygon([(x, cy + r * .5), (x - r * .22, cy), (x, cy - r * .55), (x + r * .22, cy)], fill=cor if k % 2 == 0 else cor2)
    elif tipo == "sol":
        d.ellipse([cx - r * .45, cy - r * .45, cx + r * .45, cy + r * .45], fill=cor)
        for k in range(12):
            d.pieslice([cx - r * .8, cy - r * .8, cx + r * .8, cy + r * .8], k * 30 - 5, k * 30 + 5, fill=cor)
    elif tipo == "espiga":
        for lado in (-1, 1):
            for k in range(6):
                x, y = cx + lado * r * (.25 + k * .18), cy + r * .3 - k * r * .13
                d.ellipse([x - r * .16, y - r * .1, x + r * .16, y + r * .1], fill=cor)
    else:
        for k in range(3):
            y = cy - r * .3 + k * r * .3
            pts = [(cx - r * 1.4 + i * r * .2, y + (r * .1 if i % 2 else -r * .1)) for i in range(15)]
            d.line(pts, fill=cor if k != 1 else cor2, width=7, joint="curve")


def rotulo(nome, miudo, fundo, faixa, cor, tipo, semente):
    e = 2
    im = Image.new("RGB", (N * e, N * e), fundo)
    d = ImageDraw.Draw(im)
    rng = random.Random(semente)
    L = N * e
    d.rectangle([0, 0, L, 22], fill=faixa)
    d.rectangle([0, L - 22, L, L], fill=faixa)
    topo = rng.choice([110, 130, 150])
    d.rectangle([0, topo, L, topo + 128], fill=faixa)
    d.rectangle([0, topo + 136, L, topo + 142], fill=faixa)
    letra(d, (L / 2, topo + 62), nome, rng.choice([F, FI]), 128, cor, L - 60)
    desenho(d, tipo, L / 2, topo + 214, 78, faixa, cor if cor.lower() != fundo.lower() else fundo, rng)
    letra(d, (L / 2, 66), miudo, FT, 38, faixa, L - 60)
    y = L - 62
    x = 26
    while x < 116:          # código de barras
        w = rng.choice([2, 3, 5])
        d.rectangle([x, y, x + w, y + 32], fill="#1b1b1b")
        x += w + rng.choice([2, 4])
    for k in range(3):      # texto miúdo
        d.rectangle([L - 190, y + k * 12, L - 26 - rng.randrange(60), y + k * 12 + 4], fill=faixa)
    return im.resize((N, N), Image.LANCZOS)


def main():
    folha = Image.new("RGB", (N * 8, N * len(LINHAS)))
    for j, linha in enumerate(LINHAS):
        for i, r in enumerate(linha):
            folha.paste(rotulo(*r, semente=j * 8 + i), (i * N, j * N))
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    folha.save(SAIDA, quality=88, method=6)
    print(SAIDA, folha.size, SAIDA.stat().st_size // 1024, "KB")


main()
