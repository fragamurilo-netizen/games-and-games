"""Gera o relevo periódico das palmas, solas e polpas digitais.

Executar com python tools/content/gerar_extremidades.py. Requer NumPy e
Pillow apenas para a geração. O jogo usa a textura pronta, sem estas bibliotecas.
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIDE = 4096
OUT = Path(__file__).resolve().parents[2] / "assets/texturas/extremidades_4k.png"


def relief():
    # A escala de amostragem da malha põe cerca de 18 cm no lado do mapa.
    # Frequências inteiras fazem os quatro lados casarem. A deformação do
    # domínio muda a curvatura das cristas e as separa junto aos vincos.
    angle = (np.arange(SIDE, dtype=np.float64) + 0.5) * (2 * np.pi / SIDE)
    x = angle[None, :]
    data = np.empty((SIDE, SIDE), dtype=np.uint8)
    for start in range(0, SIDE, 64):
        y = angle[start:start + 64, None]
        u = x + 0.022 * np.sin(4*x - 5*y) + 0.0061 * np.cos(13*x + 8*y)
        v = y + 0.031 * np.sin(7*x + 3*y) + 0.012 * np.cos(16*x - 7*y)
        v += 0.0027 * np.sin(39*u + 27*v) + 0.0011 * np.cos(58*u - 42*v)
        # Uma segunda fase atravessa a primeira de forma localizada.
        # As descontinuidades de fase geram bifurcações em vez de listras.
        split = np.sin(11*u + 19*v) * np.sin(7*v - 22*u)
        primary = np.cos(393*v + 44*u)
        secondary = np.cos(397*v + 36*u)
        ridges = np.tanh(1.45 * (primary + 1.6 * split * secondary))
        # Poros ao longo das cristas e vincos finos oblíquos.
        pits = np.maximum(0, np.cos(524*u - 62*v) * 0.5 + 0.5) ** 8
        creases = np.maximum(0, np.cos(31*u - 53*v + np.sin(12*u))) ** 34
        fine = np.cos(710*v - 266*u) * np.sin(383*u + 408*v)
        depth = 0.51 + 0.28 * ridges - 0.20 * pits * np.maximum(0, ridges)
        depth += 0.033 * fine - 0.24 * creases + 0.048 * np.sin(22*v + 31*u)
        data[start:start + 64] = np.rint(np.clip(depth, 0, 1) * 255)
    return data


if __name__ == "__main__":
    Image.fromarray(relief()).save(OUT, compress_level=7)
