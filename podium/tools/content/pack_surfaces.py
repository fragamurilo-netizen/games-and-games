"""Empacota mapas 1K da Poly Haven para o shader do Podium.
python3 tools/content/pack_surfaces.py PASTA
Na pasta: {concrete_floor_01,wooden_floor_02}_{diff,nor_gl,rough}_1k.jpg.
Não há conversão para sRGB no shader. Todos os quatro canais são dados.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

root = Path(sys.argv[1])
out = Path(__file__).resolve().parents[2] / "assets" / "texturas"
for name, target in (("concrete_floor_01", "concreto"), ("wooden_floor_02", "taco")):
    def load(channel):
        im = Image.open(root / f"{name}_{channel}_1k.jpg")
        if im.size != (1024, 1024):
            raise ValueError("Esperado um mapa de 1024 por 1024")
        return np.asarray(im, dtype=np.float32) / 255

    rg = load("nor_gl")[:, :, :2]
    b = load("rough")
    y = load("diff") @ np.array([0.2126, 0.7152, 0.0722])
    # A cor da tinta vem da quadra. Retemos o detalhe de luminância
    # linear sem transferir a dominante da foto para o verniz.
    y = np.power(y, 2.2)
    a = 0.5 + (y - y.mean()) * (0.14 / max(0.001, y.std()))
    data = np.dstack([rg, b, a])
    Image.fromarray(np.uint8(np.clip(data * 255 + 0.5, 0, 255))).save(out / f"foto_{target}.png")
