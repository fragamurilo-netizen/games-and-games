#!/usr/bin/env python3
"""Fundos das faixas pretas do CagePulse (3.36): tela de alambrado da jaula, luz de cima e brilho
vermelho no canto. Sai uma camada transparente que vai por cima da cor da faixa, então serve no tema
claro e no escuro. Nada de marca: só a grade, a luz e o vermelho da casa.

python3 tools/fundos.py  (grava assets/ui/fundo_jaula.png e assets/ui/fundo_arena.png)
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
W, H = 900, 1100
SS = 2  # desenha no dobro e reduz, para a linha sair lisa


def _mesh(w, h, step, width, alpha):
    """Grade em losango, como o alambrado do octógono."""
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    for k in range(-h, w + h, step):
        d.line([(k, 0), (k + h, h)], fill=alpha, width=width)
        d.line([(k, 0), (k - h, h)], fill=alpha, width=width)
    return img


def _radial(w, h, cx, cy, r, power=1.6):
    img = Image.new("L", (w, h), 0)
    px = img.load()
    for y in range(0, h):
        for x in range(0, w):
            dd = math.hypot(x - cx, y - cy) / r
            px[x, y] = int(255 * max(0.0, 1.0 - dd) ** power)
    return img


def jaula():
    w, h = W, H
    mesh = _mesh(w * SS, h * SS, 46 * SS, 3 * SS, 255).resize((w, h), Image.LANCZOS)
    mesh = mesh.filter(ImageFilter.GaussianBlur(0.6))
    # A grade some para baixo e para a esquerda: forte perto da luz, quase nada no texto.
    fade = _radial(w // 4, h // 4, w * 0.95 / 4, h * 0.05 / 4, w * 0.95 / 4, 1.2).resize((w, h), Image.BILINEAR)
    a_mesh = Image.composite(mesh, Image.new("L", (w, h), 0), fade).point(lambda v: int(v * 0.16))
    light = _radial(w // 4, h // 4, w * 0.8 / 4, -h * 0.05 / 4, w * 0.75 / 4, 2.2).resize((w, h), Image.BILINEAR).point(lambda v: int(v * 0.10))
    glow = _radial(w // 4, h // 4, w * 1.0 / 4, h * 1.0 / 4, w * 0.7 / 4, 2.0).resize((w, h), Image.BILINEAR).point(lambda v: int(v * 0.30))
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    white = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    white.putalpha(_max(a_mesh, light))
    red = Image.new("RGBA", (w, h), (210, 10, 10, 0))
    red.putalpha(glow)
    base = Image.alpha_composite(base, red)
    base = Image.alpha_composite(base, white)
    base.save(os.path.join(OUT, "fundo_jaula.png"), optimize=True)


def arena():
    """Para a faixa do cinturão e das capas: holofote no meio e piso de lona com a grade ao fundo."""
    w, h = W, H // 2
    spot = _radial(w // 4, h // 4, w / 8, -h * 0.2 / 4, w * 0.45 / 4, 1.8).resize((w, h), Image.BILINEAR).point(lambda v: int(v * 0.22))
    mesh = _mesh(w * SS, h * SS, 38 * SS, 2 * SS, 255).resize((w, h), Image.LANCZOS)
    band = _radial(w // 4, h // 4, w / 8, h * 0.35 / 4, w * 0.6 / 4, 1.0).resize((w, h), Image.BILINEAR)
    a_mesh = Image.composite(mesh, Image.new("L", (w, h), 0), band).point(lambda v: int(v * 0.10))
    glow = _radial(w // 4, h // 4, w / 8, h * 1.1 / 4, w * 0.55 / 4, 2.0).resize((w, h), Image.BILINEAR).point(lambda v: int(v * 0.22))
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    red = Image.new("RGBA", (w, h), (210, 10, 10, 0))
    red.putalpha(glow)
    white = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    white.putalpha(_max(a_mesh, spot))
    base = Image.alpha_composite(base, red)
    base = Image.alpha_composite(base, white)
    base.save(os.path.join(OUT, "fundo_arena.png"), optimize=True)


def _max(a, b):
    from PIL import ImageChops
    return ImageChops.lighter(a, b)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jaula()
    arena()
    print("ok")
