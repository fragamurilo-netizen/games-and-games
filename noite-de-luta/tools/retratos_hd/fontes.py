"""Endereço das 126 bases de estúdio nas pranchas originais.

As pranchas (`m1.png` a `w7.png`) saíram do jogo na 3.86.0 e continuam no
histórico do git (commit 73a9289). `PRANCHAS` diz onde foram extraídas.
"""
import os
import cv2
import numpy as np

PRANCHAS = os.environ.get("PRANCHAS", "/opt/w/pranchas")
OBRA = os.environ.get("OBRA", "/opt/w")
LADO = 418
N = 126


def prancha(i):
    """(nome da prancha, casa de 0 a 8), na numeração de StudioPortrait."""
    if i < 36:
        return ("m" if i < 18 else "w") + str(1 + (i % 18) // 9), i % 9
    k = i - 36
    return ("m" if (k // 9) % 2 == 0 else "w") + str(3 + k // 18), k % 9


def mulher(i):
    return prancha(i)[0][0] == "w"


def recorte(i):
    nome, casa = prancha(i)
    im = cv2.imread(os.path.join(PRANCHAS, nome + ".png"), cv2.IMREAD_UNCHANGED)
    y, x = casa // 3 * LADO, casa % 3 * LADO
    return im[y:y + LADO, x:x + LADO].astype(np.float32) / 255.0

# Camada de barba que é só sombra do rosto, ou com falhas: não serve a ninguém.
SEM_BARBA = {"056", "075", "109", "m305", "m308", "m309", "m310", "m311", "m318", "m319", "m322", "m327"}
# Camada de cabelo em ilhas (cabeça raspada com entradas): o couro sombreado do jogo faz melhor.
SEM_CABELO = {"m301", "m313", "m320", "m326"}
