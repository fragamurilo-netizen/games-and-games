"""Junta os desenhos do catálogo no pacote do jogo: data/tinta/desenhos.bin (chapas) e data/tinta/catalogo.json (ficha).

    python3 tools/tinta/monta.py PASTA_DOS_DESENHOS [data/tinta]

A pasta tem um PNG por desenho com figura (saída de desenha.py); os de traço saem da conta de traco.py. Cada chapa é RGBA em
WebP: branco, com a transparência no lugar da densidade da tinta (0 pele, 255 tinta cheia). Formato em ink_plate.gd.
Precisa de numpy, scipy e Pillow com WebP.
"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import catalogo
try:
    import traco
except ImportError:
    traco = None


def densidade(caminho):
    a = np.asarray(Image.open(caminho).convert("L")).astype(np.float32) / 255
    fundo = np.percentile(np.concatenate([a[:6].ravel(), a[-6:].ravel(), a[:, :6].ravel(), a[:, -6:].ravel()]), 60)
    return np.clip((fundo - .035 - a) / (fundo - .035 - .07), 0, 1)


def mural(caminho):
    """Folha cheia, de fundo escuro: sai a moldura, e o preto chapado vira sombra de agulha, com a pele respirando por baixo."""
    a = np.asarray(Image.open(caminho).convert("L")).astype(np.float32) / 255
    h, w = a.shape
    a = a[round(h * .05):round(h * .95), round(w * .05):round(w * .95)]
    return np.clip((.94 - a) / .88, 0, 1) ** 1.25 * .93


def limpa(d):
    """Tira cisco solto e encosta a folha no desenho. Devolve o desenho e as bordas em que ele foi cortado."""
    marca, n = nd.label(nd.binary_dilation(d > .12, iterations=3))
    if n > 1:
        peso = nd.sum(d, marca, range(1, n + 1))
        for i in np.where(peso < max(6., peso.max() * .0012))[0]:
            d = np.where(marca == i + 1, 0, d)
    ys, xs = np.where(d > .12)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    h, w = d.shape
    corte = [nome for nome, toca, faixa in (("alto", y0 == 0, d[0]), ("baixo", y1 == h, d[-1]), ("esquerda", x0 == 0, d[:, 0]), ("direita", x1 == w, d[:, -1]))
             if toca and (faixa > .3).mean() > .04]
    return np.pad(d[y0:y1, x0:x1], 3), corte


def esmaece(d, lados):
    """Desenho que a folha cortou some aos poucos naquela borda, como sombreado de agulha."""
    h, w = d.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    r = nd.gaussian_filter(np.random.default_rng(5).standard_normal((h, w)), max(h, w) * .02)
    r = r / np.abs(r).max() * .03
    for lado in lados:
        longe = {"alto": y / h, "baixo": 1 - y / h, "esquerda": x / w, "direita": 1 - x / w}[lado]
        d = d * np.clip((longe + r) / .10, 0, 1)
    return d


def fecha(d, alto=.05, emenda=.14):
    """Manga fechada: a borda direita se dissolve na esquerda e o alto e o baixo se desmancham em sombra."""
    h, w = d.shape
    n = round(w * emenda)
    t = np.linspace(0, 1, n)[None]
    d = np.concatenate([d[:, w - n:] * (1 - t) + d[:, :n] * t, d[:, n:w - n]], 1)
    return esmaece(d, ["alto", "baixo"]) if alto else d


def chapa(d, lado):
    k = min(1., lado / max(d.shape))
    im = Image.fromarray((np.clip(d, 0, 1) * 255).astype(np.uint8))
    if k < 1:
        im = im.resize((max(1, round(d.shape[1] * k)), max(1, round(d.shape[0] * k))), Image.LANCZOS)
    out = io.BytesIO()
    branco = Image.new("L", im.size, 255)
    Image.merge("RGBA", [branco, branco, branco, im]).save(out, "WEBP", quality=1, alpha_quality=30, method=6)
    return out.getvalue()


def main():
    pasta, saida = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "data/tinta"
    toc, blob, fichas, cortes, falta = {}, bytearray(), [], [], []
    lista = list(catalogo.DESENHOS) + (traco.desenhos() if traco else [])
    for d in lista:
        if "chapa" in d:
            mapa, corte = d["chapa"](), []
        else:
            caminho = os.path.join(pasta, d["id"] + ".png")
            if not os.path.exists(caminho):
                falta.append(d["id"])
                continue
            mapa, corte = (fecha(mural(caminho)), []) if d["volta"] else limpa(densidade(caminho))
            if corte:
                cortes.append("%s (%s)" % (d["id"], " ".join(corte)))
                mapa = esmaece(mapa, corte)
        # A maior peça enche uns 600 pixels; a pequena não precisa disso.
        lado = int(np.clip(260 + 16 * d["cm"], 300, 640)) if not d["volta"] else 640
        for nome, folha in ((d["id"], mapa), (d["id"] + "_d", d["par"]() if "par" in d else None)):
            if folha is not None:
                dado = chapa(folha, lado)
                toc[nome] = [[len(blob), len(dado)]]
                blob += dado
        ficha = {k: d[k] for k in ("id", "nome", "tema", "partes", "cm", "estilo")}
        if "sleeve" not in ficha["partes"] and d["cm"] <= 16 and "par" not in d and {"delt", "forearm"} & set(ficha["partes"]):
            # O que serve no ombro ou no antebraço serve no meio do braço.
            ficha["partes"] = ficha["partes"] + ["sleeve"]
        if "par" in d:
            # Peça presa aos dedos: a mão direita tem chapa própria. `foco` é onde está o desenho, para a miniatura.
            y, x = np.where(mapa > .1)
            ficha["par"] = True
            ficha["foco"] = [round(float(v), 3) for v in (x.min() / mapa.shape[1], y.min() / mapa.shape[0], x.max() / mapa.shape[1], y.max() / mapa.shape[0])]
        if d["volta"]:
            ficha["volta"] = True
        fichas.append(ficha)
    assert len({f["id"] for f in fichas}) == len(fichas), "id repetido"
    t = json.dumps(toc, separators=(",", ":")).encode()
    with open(os.path.join(saida, "desenhos.bin"), "wb") as f:
        f.write(b"NLT1" + struct.pack("<I", len(t)) + t + bytes(blob))
    with open(os.path.join(saida, "catalogo.json"), "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in fichas) + "\n]\n")
    print("%d desenhos, %.2f MB" % (len(fichas), len(blob) / 1e6))
    if falta:
        print("sem imagem:", " ".join(falta))
    if cortes:
        print("cortados na borda:", "; ".join(cortes))


if __name__ == "__main__":
    main()
