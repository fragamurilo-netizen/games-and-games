"""Fotografa a plateia da luta 2D (assets/arena/plateia.png). Precisa de numpy, scipy e Pillow.

python3 tools/bake_crowd.py [--previa /tmp/previa.png]

Oito colunas de pessoas e quatro linhas de poses: sentado, sentado de lado, de pé vibrando e filmando.
Cada peça (tronco, braço, cabeça, cabelo) é inflada a partir do próprio recorte e iluminada como volume:
luz morna que volta do octógono pela frente e refletor frio por cima. O desfoque da lente já vai na imagem,
então a arquibancada parece distante até no perfil Desempenho, que não tem filtro de foco.
O Stands monta as fileiras com estas pessoas; a roupa clara recebe a cor do assento por vértice.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

OUT = Path(__file__).resolve().parents[1] / "assets/arena/plateia.png"
CELL_W, CELL_H, SS = 128, 160, 2
W, H = CELL_W * SS, CELL_H * SS
U = 24.0 * SS                      # raio da cabeça
CX, HEAD_Y = W * 0.5, H * 0.35

SKINS = [(214, 156, 118), (156, 104, 76), (226, 172, 136), (118, 76, 56), (238, 192, 162), (92, 60, 46), (190, 136, 100), (232, 184, 146)]
HAIRS = [(30, 25, 24), (24, 21, 22), (92, 60, 44), (172, 136, 94), (120, 112, 106), (20, 17, 20), (70, 44, 34), (38, 31, 32)]
SHIRTS = [(66, 74, 94), (186, 184, 176), (110, 40, 48), (38, 46, 74), (30, 32, 38), (48, 78, 70), (150, 152, 158), (26, 28, 36)]
KEY = np.array([-0.18, 0.10, 0.98]); KEY /= np.linalg.norm(KEY)
TOP = np.array([0.32, -0.90, 0.30]); TOP /= np.linalg.norm(TOP)


def lit(mask, color, round_px, amb=0.20):
    """Volume a partir do recorte: a normal sai da distância até a borda."""
    d = distance_transform_edt(mask)
    k = np.clip(d / round_px, 0, 1)
    h = np.sqrt(np.maximum(0, 1 - (1 - k) ** 2)) * round_px
    h = gaussian_filter(h, 2.0 * SS)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    key = np.clip(n @ KEY, 0, 1)[..., None] ** 1.3 * np.array([1.0, 0.86, 0.70]) * 0.66
    top = np.clip(n @ TOP, 0, 1)[..., None] * np.array([0.62, 0.80, 1.0]) * 0.62
    return np.array(color, float)[None, None] / 255 * (amb * np.array([0.7, 0.85, 1.15]) + key + top)


def shape(draw):
    img = Image.new("L", (W, H), 0)
    draw(ImageDraw.Draw(img))
    return np.asarray(img) > 0


def person(i, pose, rng):
    rgb, alpha = np.zeros((H, W, 3)), np.zeros((H, W))
    skin, hair, shirt = SKINS[i], HAIRS[(i * 3 + 1) % 8], SHIRTS[(i * 5 + 2) % 8]
    turn = {0: 0.10, 1: 0.42, 2: -0.05, 3: 0.12}[pose] * (1 if i % 2 else -1)
    lean = turn * 0.25 * U
    up = 0.0 if pose < 2 else -0.10 * U
    hx, hy = CX + lean, HEAD_Y + up
    wide = rng.uniform(1.75, 2.15) * U

    def put(mask, col):
        nonlocal rgb, alpha
        a = gaussian_filter(mask.astype(float), 0.8 * SS)
        rgb = rgb * (1 - a[..., None]) + col * a[..., None]
        alpha = np.maximum(alpha, a)

    def limb(a, b, ra, rb, col):
        def f(d):
            for t in np.linspace(0, 1, 26):
                x, y, r = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, ra + (rb - ra) * t
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        m = shape(f)
        put(m, lit(m, col, max(ra, rb)))

    sh_y = hy + 1.72 * U
    if i in (2, 5, 7):               # cabelo comprido por trás
        m = shape(lambda d: d.rounded_rectangle([hx - 1.02 * U, hy - 0.7 * U, hx + 1.02 * U, hy + 1.95 * U], 0.7 * U, fill=255))
        put(m, lit(m, hair, 0.7 * U, 0.12))
    torso = shape(lambda d: (d.polygon([(CX - wide * .42, sh_y - .30 * U), (CX + wide * .42, sh_y - .30 * U), (CX + wide * .92, sh_y + .22 * U),
                                         (CX + wide, sh_y + 1.1 * U), (CX + wide * .82, H + 9), (CX - wide * .82, H + 9), (CX - wide, sh_y + 1.1 * U),
                                         (CX - wide * .92, sh_y + .22 * U)], fill=255)))
    torso = gaussian_filter(torso.astype(float), 3 * SS) > 0.5
    cloth = lit(torso, shirt, 0.95 * U, 0.16)
    # Dobras largas do tecido.
    yy, xx = np.mgrid[0:H, 0:W]
    cloth *= (1 + 0.12 * np.sin(xx / U * 2.6 + 3.1 * np.sin(yy / U * 1.7 + i)) * np.clip((yy - sh_y) / U, 0, 1))[..., None]
    put(torso, cloth)
    limb((hx - 0.03 * U, hy + .7 * U), (CX, sh_y - .02 * U), .46 * U, .56 * U, tuple(int(c * .62) for c in skin))
    head = shape(lambda d: (d.ellipse([hx - .80 * U, hy - 1.02 * U, hx + .80 * U, hy + .62 * U], fill=255),
                            d.ellipse([hx - .62 * U, hy - .35 * U, hx + .62 * U, hy + 1.06 * U], fill=255)))
    face = lit(head, skin, 0.86 * U)
    # Órbitas, nariz, boca e barba: massas de sombra, sem traço.
    fx = (xx - hx - turn * .62 * U) / U
    fy = (yy - hy) / U
    dark = np.zeros((H, W))
    for s in (-1, 1):
        dark += .62 * np.exp(-(((fx - s * .33) / .20) ** 2 + ((fy + .06) / .11) ** 2))
        dark += .30 * np.exp(-(((fx - s * .52) / .16) ** 2 + ((fy - .48) / .32) ** 2))
    dark += .34 * np.exp(-((fx / .16) ** 2 + ((fy - .36) / .06) ** 2))
    if pose == 2:
        dark += .95 * np.exp(-((fx / .23) ** 2 + ((fy - .62) / .16) ** 2))
    else:
        dark += .42 * np.exp(-((fx / .25) ** 2 + ((fy - .60) / .05) ** 2))
    face *= (1 - .85 * np.clip(dark, 0, 1))[..., None]
    face += (.10 * np.exp(-((fx / .09) ** 2 + ((fy - .14) / .24) ** 2)))[..., None] * np.array([1, .85, .7])
    if i in (0, 3, 6):
        b = np.clip(np.exp(-((fx / .62) ** 4 + ((fy - .80) / .34) ** 4)), 0, 1)[..., None]
        face = face * (1 - .72 * b) + np.array(hair) / 255 * .30 * .72 * b
    put(head, face)
    if i == 4:                       # boné
        cap = shape(lambda d: (d.pieslice([hx - .90 * U, hy - 1.22 * U, hx + .90 * U, hy + .42 * U], 180, 360, fill=255),
                               d.ellipse([hx - .86 * U, hy - .58 * U, hx + 1.02 * U, hy - .22 * U], fill=255)))
        put(cap, lit(cap, shirt, .8 * U))
    elif i != 1:
        top = shape(lambda d: d.pieslice([hx - .90 * U, hy - 1.20 * U, hx + .90 * U, hy + .50 * U], 178 + (i % 3) * 5, 362 - (i % 2) * 8, fill=255))
        fringe = fy < -.36 - .10 * np.cos(fx * 2.4 + i)
        top &= fringe | (np.abs(fx + turn * .62) > .66)
        put(top, lit(top, hair, .75 * U, .14))
    arm_c = shirt if i % 3 else skin
    if pose < 2:
        if i % 4 == 1:               # braços cruzados
            for s in (-1, 1):
                limb((CX + s * wide * .82, sh_y + 1.5 * U), (CX - s * .5 * U, sh_y + (1.75 + .16 * s) * U), .34 * U, .24 * U, arm_c)
        elif i % 4 == 2:             # mão no queixo
            limb((CX + wide * .8, sh_y + 1.9 * U), (hx + .38 * U, hy + 1.12 * U), .32 * U, .22 * U, skin)
    elif pose == 2:                  # de pé, punho ou dois braços para o alto
        for s in ((-1, 1) if i % 3 else (1 if i % 2 else -1,)):
            el = (CX + s * wide * (1.06 + .05 * (i % 2)), sh_y - (.15 + .1 * (i % 3)) * U)
            wr = (CX + s * wide * rng.uniform(.72, 1.02), hy - rng.uniform(1.0, 1.36) * U)
            limb((CX + s * wide * .80, sh_y + .40 * U), el, .40 * U, .30 * U, shirt)
            limb(el, wr, .28 * U, .20 * U, skin)
            limb(wr, (wr[0], wr[1] - .22 * U), .27 * U, .22 * U, skin)
    else:                            # celular na altura do rosto
        s = 1 if i % 2 else -1
        wr = (hx + s * 1.28 * U, hy + .10 * U)
        limb((CX + s * wide * .86, sh_y + .9 * U), (CX + s * wide * .98, sh_y + .75 * U), .36 * U, .30 * U, shirt)
        limb((CX + s * wide * .98, sh_y + .75 * U), wr, .28 * U, .21 * U, skin)
        ph = shape(lambda d: d.rounded_rectangle([wr[0] - .30 * U, wr[1] - .92 * U, wr[0] + .30 * U, wr[1] + .16 * U], 4 * SS, fill=255))
        put(ph, np.ones((H, W, 3)) * np.array([.05, .06, .09]))
        lens = np.exp(-(((xx - wr[0] + .1 * U) / (.10 * U)) ** 2 + ((yy - wr[1] + .72 * U) / (.10 * U)) ** 2))[..., None]
        rgb = rgb + lens * np.array([.8, .9, 1.0]) * .8
    # O corpo some no escuro de quem está sentado à frente.
    rgb = rgb * np.clip(1.12 - .74 * np.clip((yy - sh_y) / (1.9 * U), 0, 1), 0, 1)[..., None]
    alpha = alpha * np.clip((H - yy) / (.5 * U), 0, 1)
    return rgb, alpha


if __name__ == "__main__":
    atlas = np.zeros((4 * CELL_H, 8 * CELL_W, 4))
    for pose in range(4):
        for i in range(8):
            c, a = person(i, pose, np.random.default_rng(100 * pose + i))
            pre = np.dstack([c * a[..., None], a])
            pre = np.dstack([gaussian_filter(pre[..., k], 1.9 * SS) for k in range(4)])
            pre = pre.reshape(CELL_H, SS, CELL_W, SS, 4).mean((1, 3))
            # Margem limpa: os mipmaps não trazem o vizinho.
            edge = np.minimum(np.arange(CELL_W), np.arange(CELL_W)[::-1])[None, :, None]
            pre *= np.clip((edge - 2) / 5, 0, 1)
            rgb = pre[..., :3] / np.maximum(pre[..., 3:], 1e-3)
            rgb = np.clip(rgb, 0, 1) ** (1 / 1.55)
            atlas[pose * CELL_H:(pose + 1) * CELL_H, i * CELL_W:(i + 1) * CELL_W] = np.dstack([rgb, pre[..., 3]])
    img = Image.fromarray((np.clip(atlas, 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT)
    print("ok", OUT, img.size)
    if "--previa" in sys.argv:
        bg = Image.new("RGBA", img.size, (18, 24, 38, 255))
        bg.alpha_composite(img)
        bg.convert("RGB").save(sys.argv[sys.argv.index("--previa") + 1])
