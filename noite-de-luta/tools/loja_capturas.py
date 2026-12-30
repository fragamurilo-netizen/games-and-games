# Põe a legenda nas capturas da loja (tools/loja_shots_runner.gd). Uso: python3 loja_capturas.py PASTA_DAS_TELAS SAIDA
# O roteiro diz qual imagem vai em cada posição. Em pé sai 1080x1920; deitada, para tablet, 1920x1080.
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RED = (225, 29, 46); TXT = (244, 243, 239)


def font(size):
    f = ImageFont.truetype(os.path.join(HERE, "../assets/fonts/Saira-Variable.ttf"), size)
    f.set_variation_by_axes([850, 100])
    return f


def compose(src, text, out):
    shot = Image.open(src).convert("RGB")
    wide = shot.width > shot.height
    W, H = (1920, 1080) if wide else (1080, 1920)
    band = 190 if wide else 320
    glow = Image.new("RGB", (W, H), (10, 12, 17))
    ImageDraw.Draw(glow).ellipse([W * 0.15, -H * 0.12, W * 0.85, band * 1.5], fill=(92, 16, 26))
    img = glow.filter(ImageFilter.GaussianBlur(140))
    d = ImageDraw.Draw(img)
    lines = text.upper().split("\n")
    size = 84 if wide else 78
    f = font(size)
    y = band / 2 + 8 - (len(lines) - 1) * size * 0.56
    for ln in lines:
        d.text((W / 2, y), ln, font=f, fill=TXT, anchor="mm")
        y += size * 1.12
    d.rectangle([W / 2 - 60, band - 26, W / 2 + 60, band - 18], fill=RED)
    h = H - band - 30
    w = round(h * shot.width / shot.height)
    shot = shot.resize((w, h), Image.LANCZOS)
    mask = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w * 2 - 1, h * 2 - 1], radius=64, fill=255)
    x = (W - w) // 2
    d.rounded_rectangle([x - 5, band - 5, x + w + 4, band + h + 4], radius=36, fill=(62, 68, 80))
    img.paste(shot, (x, band), mask.resize((w, h), Image.LANCZOS))
    img.save(out)


os.makedirs(sys.argv[2], exist_ok=True)
for i, (name, text) in enumerate(json.load(open(os.path.join(sys.argv[1], "roteiro.json"))), 1):
    out = "%s/%02d_%s.png" % (sys.argv[2], i, os.path.splitext(os.path.basename(name))[0])
    compose(os.path.join(sys.argv[1], name), text, out)
    print(out)
