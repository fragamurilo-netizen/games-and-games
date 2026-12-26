"""Cartões da escolha de modo, montados com fotos do próprio jogo.
Uso: python3 tools/reality/cartoes.py PASTA   (precisa de participante.jpg, sandbox.jpg, espectador.jpg e cam1.jpg .. cam6.jpg)
As fotos saem de house_shot e game_shot na nuvem."""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "assets/reality/menu"
W, H = 760, 860
FONTE = str(RAIZ / "assets/fonts/BarlowCondensed-Bold.ttf")


def cobre(img: Image.Image, w: int, h: int, cx=0.5, cy=0.5) -> Image.Image:
    img = img.convert("RGB")
    k = max(w / img.width, h / img.height)
    img = img.resize((round(img.width * k) + 1, round(img.height * k) + 1), Image.LANCZOS)
    x, y = round((img.width - w) * cx), round((img.height - h) * cy)
    return img.crop((x, y, x + w, y + h))


def mesa(cams: list) -> Image.Image:
    """Parede de monitores da sala de corte: seis câmeras, uma no ar."""
    out = Image.new("RGB", (W, H), (7, 9, 16))
    d = ImageDraw.Draw(out)
    f = ImageFont.truetype(FONTE, 22)
    m, vao = 26, 18
    cw, ch = (W - 2 * m - vao) // 2, (H - 2 * m - 2 * vao) // 3
    for i, c in enumerate(cams):
        x, y = m + (i % 2) * (cw + vao), m + (i // 2) * (ch + vao)
        no_ar = i == 2
        d.rectangle([x - 7, y - 7, x + cw + 6, y + ch + 6], fill=(214, 34, 48) if no_ar else (24, 27, 38))
        tela = ImageEnhance.Brightness(cobre(c, cw, ch)).enhance(1.08 if no_ar else 0.82)
        out.paste(tela, (x, y))
        d.rectangle([x, y + ch - 32, x + cw, y + ch], fill=(8, 10, 18))
        d.text((x + 10, y + ch - 29), "CÂM %d" % (i + 1), font=f, fill=(214, 220, 240))
        if no_ar:
            d.rounded_rectangle([x + cw - 82, y + ch - 28, x + cw - 8, y + ch - 4], 5, fill=(214, 34, 48))
            d.text((x + cw - 74, y + ch - 29), "NO AR", font=f, fill=(255, 255, 255))
    luz = out.resize((W // 8, H // 8)).filter(ImageFilter.GaussianBlur(5)).resize((W, H), Image.BICUBIC)
    return Image.blend(out, Image.eval(luz, lambda v: min(255, v * 2)), 0.10)


if __name__ == "__main__":
    pasta = pathlib.Path(sys.argv[1])
    SAIDA.mkdir(parents=True, exist_ok=True)
    abre = lambda n: Image.open(pasta / (n + ".jpg"))
    for nome, cx, cy in [("participante", 0.5, 0.3), ("espectador", 0.5, 0.5), ("sandbox", 0.5, 0.5)]:
        cobre(abre(nome), W, H, cx, cy).save(SAIDA / (nome + ".webp"), quality=88, method=6)
    mesa([abre("cam%d" % (i + 1)) for i in range(6)]).save(SAIDA / "diretor.webp", quality=88, method=6)
    print("cartões em", SAIDA)
