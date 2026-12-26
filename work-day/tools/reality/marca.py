"""Gera a marca do jogo em arquivo: a imagem de abertura e o ícone. Uso: python3 tools/reality/marca.py
Mesmo desenho de scripts/reality/ui/logo.gd (o "O" é um olho de câmera); mudou lá, rode aqui."""
import math
import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parents[2]
FONTE = str(RAIZ / "assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
FUNDO, ROSA, CIANO, BRANCO = (6, 9, 22), (255, 46, 126), (25, 227, 255), (245, 247, 255)
VINHO, IRIS = (138, 15, 69), (125, 11, 62)


def olho(d: ImageDraw.ImageDraw, x: float, y: float, r: float) -> None:
    def disco(cx, cy, raio, cor):
        d.ellipse([cx - raio, cy - raio, cx + raio, cy + raio], fill=cor)

    disco(x, y, r, CIANO)
    disco(x, y, r * 0.87, FUNDO)
    for i in range(24):
        a = i * math.tau / 24
        f = 0.8 if i % 6 else 0.86
        d.line([x + math.cos(a) * r * 0.69, y + math.sin(a) * r * 0.69, x + math.cos(a) * r * f, y + math.sin(a) * r * f],
               fill=(18, 160, 184), width=max(1, round(r * 0.025)))
    disco(x, y, r * 0.52, ROSA)
    disco(x, y, r * 0.43, IRIS)
    for i in range(7):
        a = i * math.tau / 7
        d.line([x + math.cos(a) * r * 0.43, y + math.sin(a) * r * 0.43, x + math.cos(a + 1) * r * 0.2, y + math.sin(a + 1) * r * 0.2],
               fill=(222, 40, 110), width=max(1, round(r * 0.03)))
    disco(x, y, r * 0.2, FUNDO)
    disco(x - r * 0.17, y - r * 0.2, r * 0.09, BRANCO)


def abertura(w=1920, h=1080, px=300, ss=2) -> Image.Image:
    w, h, px = w * ss, h * ss, px * ss
    f = ImageFont.truetype(FONTE, px)
    a, b = f.getlength("VIGIAD"), f.getlength("S")
    x0 = (w - (a + px * 0.60 + b)) / 2
    base = h / 2 + px * 0.33
    partes = [("VIGIAD", x0), ("S", x0 + a + px * 0.60)]
    brilho = Image.new("RGB", (w // 8, h // 8), FUNDO)
    g = ImageDraw.Draw(brilho)
    fp = ImageFont.truetype(FONTE, px // 8)
    for t, x in partes:
        g.text((x / 8, base / 8), t, font=fp, fill=(150, 30, 80), anchor="ls")
    img = brilho.filter(ImageFilter.GaussianBlur(px / 8 * 0.13)).resize((w, h), Image.BICUBIC)
    d = ImageDraw.Draw(img)
    for t, x in partes:
        d.text((x + px * 0.022, base + px * 0.022), t, font=f, fill=VINHO, anchor="ls")
        d.text((x, base), t, font=f, fill=BRANCO, anchor="ls")
    olho(d, x0 + a + px * 0.29, base - px * 0.315, px * 0.31)
    return img.resize((w // ss, h // ss), Image.LANCZOS)


def icone(n=256, ss=4) -> Image.Image:
    m = n * ss
    img = Image.new("RGBA", (m, m), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, m - 1, m - 1], m * 0.2, fill=FUNDO)
    olho(d, m / 2, m / 2, m * 0.4)
    return img.resize((n, n), Image.LANCZOS)


if __name__ == "__main__":
    pasta = RAIZ / "assets/reality/marca"
    pasta.mkdir(parents=True, exist_ok=True)
    abertura().save(pasta / "abertura.png")
    icone().save(pasta / "icone.png")
    icone().save(pasta / "icone.ico", sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])
    print("abertura.png, icone.png e icone.ico em", pasta)
