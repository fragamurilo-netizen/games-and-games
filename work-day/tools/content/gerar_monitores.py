"""Gera as quatro texturas originais dos monitores com as fontes do jogo (Pillow)."""
import json
import math
import textwrap
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/displays"
DATA = json.loads((ROOT / "data/monitor_art.json").read_text(encoding="utf-8"))
REGULAR, BOLD, MONO = "Barlow-SemiBold", "BarlowCondensed-Bold", "IBMPlexMono-Medium"
LIGHT, GRAY, DARK = "#ecf1f4", "#95a6b8", "#172439"
TEAL, GOLD, RED, BLUE = "#25c2ae", "#ffbb46", "#f06754", "#497be0"


@lru_cache(maxsize=None)
def font(name, size):
    return ImageFont.truetype(str(ROOT / "assets/fonts" / f"{name}.ttf"), size)


def text(x, y, s, size=16, color=LIGHT, face=REGULAR):
    draw.text((x, y), s, font=font(face, size), fill=color, anchor="lt")


def block(x, y, w, h, color, radius=0):
    draw.rounded_rectangle((x, y, x+w, y+h), radius, fill=color)


def dot(x, y, r, color):
    draw.ellipse((x-r, y-r, x+r, y+r), fill=color)


def studio(d):
    block(0, 38, 896, 466, "#303744")
    for x, tool in enumerate(d["tools"]):
        text(24 + x*94, 50, tool)
    block(0, 76, 54, 428, "#202635")
    for i, icon in enumerate(["A", "T", "+", "#", "/", "O", "L", "X"]):
        if i == 1:
            block(7, 130, 40, 39, BLUE, 6)
        text(20, 94+i*45, icon, 21, face=MONO)
    block(663, 76, 233, 428, "#1d2633")
    text(689, 103, d["panel"][0])
    text(689, 161, d["panel"][1])
    palette = (DARK, TEAL, "#075963", RED, "#f5dbb0")
    for i, layer in enumerate(d["layers"]):
        block(687, 193+i*40, 30, 24, palette[i], 3)
        text(738, 197+i*40, layer, 16, GRAY)
    text(689, 409, d["panel"][2])
    for i, color in enumerate(palette):
        block(686+i*39, 441, 34, 32, color, 4)
    # Mapa de criação e duas provas em escala reduzida.
    for x, y, w, bg, sun, sea, foam in [(103, 94, 295, "#f5dbb0", RED, "#075963", TEAL),
                                         (454, 94, 126, "#acdeda", GOLD, DARK, BLUE),
                                         (454, 289, 126, "#f8926f", "#fee8ac", DARK, RED)]:
        h = int(w*1.32)
        block(x+5, y+5, w, h, "#101621")
        block(x, y, w, h, bg)
        text(x+w*.09, y+w*.06, d["title"], int(w*.39), DARK, BOLD)
        dot(x+w*.66, y+w*.66, w*.243, sun)
        for level, col in [(.71, sea), (.91, foam)]:
            edge = [(x+w*i/60, y+w*(level + .085*math.sin(.108*i + level*7))) for i in range(61)]
            draw.polygon([(x, y+h)] + edge + [(x+w, y+h)], col)
        text(x+w*.07, y+h-w*.106, d["caption"], int(w*.053), DARK)
    draw.rectangle((100, 91, 402, 487), outline="#42afff", width=2)
    for x in (100, 402):
        for y in (91, 487):
            block(x-3, y-3, 6, 6, LIGHT)


def contract(d):
    block(0, 38, 896, 465, "#bec8d1")
    block(0, 38, 896, 60, "#eff2f6")
    for i, word in enumerate(d["tools"]):
        text(25 + i*126, 54, word, 18, DARK)
    block(145, 85, 65, 4, BLUE)
    for i in range(52):
        block(95+i*10, 102, 1, 10 if i % 5 == 0 else 4, "#677582")
    block(97, 125, 527, 360, "#9cabb8")
    block(93, 121, 527, 360, "#fffdf9")
    text(135, 152, d["title"], 32, DARK, BOLD)
    text(135, 193, d["preamble"], 15, "#627290")
    block(135, 222, 436, 2, "#bd9359")
    for i, (title, paragraph) in enumerate(d["sections"]):
        y = 239 + i*85
        text(135, y, title, 17, "#2e5193")
        for j, line in enumerate(textwrap.wrap(paragraph, 63)):
            text(135, y+24+j*17, line, 14, DARK)
    text(656, 142, d["notes"][0], 22, DARK)
    for i, note in enumerate(d["notes"][1:]):
        block(656, 192+i*98, 208, 78, LIGHT, 7)
        block(656, 192+i*98, 4, 78, RED if i else GOLD)
        text(675, 224+i*98, note, 17, DARK)
    block(0, 473, 896, 31, "#294b83")
    text(19, 482, d["foot"], 14)


def service(d):
    block(0, 38, 896, 466, "#e1eef0")
    block(0, 38, 311, 466, "#213450")
    for i, tool in enumerate(d["tools"]):
        text(18 + i*95, 60, tool, 15, LIGHT if i == 0 else GRAY)
    block(16, 84, 50, 3, TEAL)
    block(6, 98, 299, 64, "#355579", 6)
    for i, (name, subject) in enumerate(d["contacts"]):
        y = 113 + i*67
        dot(39, y+18, 20, [TEAL, BLUE, GOLD, RED][i % 4])
        text(33, y+10, name[0], 19, DARK, BOLD)
        text(78, y, name, 18)
        text(78, y+24, subject, 14, "#bcd2e3")
    block(312, 38, 584, 68, "#fffefe")
    text(339, 59, d["contacts"][0][1], 21, DARK)
    dot(725, 70, 6, "#07ac87")
    text(742, 62, d["status"], 16, "#067c6e")
    for i, line in enumerate(d["chat"]):
        x = 473 if i in (1, 2) else 338
        block(x, 141 + i*71, 392, 49, "#166a74" if x == 473 else "#ffffff", 15)
        text(x+20, 157 + i*71, line, 17, LIGHT if x == 473 else DARK)
    block(334, 437, 532, 49, "#fffefe", 19)
    text(360, 454, d["prompt"], 17, "#687b8c")
    dot(835, 462, 17, TEAL)
    draw.polygon([(829, 455), (845, 462), (829, 469)], DARK)


def analytics(d):
    panel = "#263b53"
    block(0, 38, 171, 466, "#132035")
    for i, tool in enumerate(d["tools"]):
        if i == 0:
            block(9, 68, 150, 40, "#285565", 8)
        text(26, 78 + i*59, tool, 17, LIGHT if i == 0 else GRAY)
    for i, (label, value) in enumerate(d["metrics"]):
        x = 192 + i*233
        block(x, 60, 212, 93, panel, 9)
        text(x+16, 74, label)
        text(x+16, 100, value, 38, [TEAL, GOLD, LIGHT][i], BOLD)
    block(192, 171, 444, 214, panel, 9)
    text(212, 190, d["titles"][0], 19)
    for i in range(5):
        block(213, 228 + i*32, 398, 1, "#42566d")
    for h, col in [([6, 12, 20, 14, 22, 18, 33, 26, 31, 31, 41, 56, 62, 53, 79, 66, 83, 101], TEAL),
                   ([4, 6, 12, 9, 18, 17, 16, 18, 27, 21, 27, 36, 39, 28, 41, 48, 47, 63], GOLD)]:
        points = [(214 + 23*i, 354-v) for i, v in enumerate(h)]
        draw.line(points, col, 4, joint="curve")
        for x, y in points[::3]:
            dot(x, y, 4, col)
    block(658, 171, 212, 214, panel, 9)
    text(679, 190, d["titles"][1], 19)
    for a, b, col in [(-90, 42, TEAL), (45, 117, GOLD), (120, 163, RED), (166, 267, BLUE)]:
        draw.arc((696, 227, 832, 363), a, b, col, 26)
    block(192, 403, 678, 79, panel, 9)
    text(213, 418, d["titles"][2], 17)
    for i, t in enumerate(d["teams"]):
        x = 220 + i*164
        dot(x, 458, 6, [TEAL, GOLD, RED, BLUE][i])
        text(x+16, 450, t, 16)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for paint in (studio, contract, service, analytics):
        data = DATA[paint.__name__]
        canvas = Image.new("RGB", (896, 504), DARK)
        draw = ImageDraw.Draw(canvas)
        block(0, 0, 896, 38, "#111a2a")
        for i, color in enumerate((RED, GOLD, TEAL)):
            dot(18+i*18, 19, 5, color)
        text(93, 12, data["file"], 16)
        text(809, 11, "−   +   x", 16, GRAY, MONO)
        paint(data)
        canvas.save(OUT / f"{paint.__name__}.png", optimize=True)
