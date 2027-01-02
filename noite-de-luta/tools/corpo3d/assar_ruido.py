#!/usr/bin/env python3
"""Assa o sorteio que a pele, o cabelo e o pano leem (assets/corpo3d/ruido.png, 256 x 256 e sem mipmap).

Ruído suave em três dimensões custava oito sorteios por leitura, e a pele faz umas quarenta por ponto: era mais de um
terço do peso dela na placa do celular. Aqui cada fatia em z é a mesma folha andada 37 x 17, e o verde já guarda a fatia
seguinte: uma leitura só entrega as duas. Azul e alfa são outro sorteio, para quem precisa de dois de uma vez.
    python3 tools/corpo3d/assar_ruido.py
"""
import os
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
sorte = np.random.default_rng(463)
# Cada valor de 0 a 255 aparece o mesmo número de vezes: a média e os limites ficam exatos.
folha = lambda: sorte.permutation(np.repeat(np.arange(256), 256)).reshape(256, 256).astype(np.uint8)
a, b = folha(), folha()
depois = lambda v: np.roll(v, (-17, -37), (0, 1))
alvo = os.path.join(AQUI, "../../assets/corpo3d/ruido.png")
Image.fromarray(np.dstack([a, depois(a), b, depois(b)]), "RGBA").save(alvo, optimize=True)
print(os.path.getsize(alvo) // 1024, "KB")
