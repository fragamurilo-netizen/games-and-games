#!/usr/bin/env python3
"""Junta cor e normais assadas (testes/assa_folhas.gd) e sangra a cor para fora do alfa. Saída: assets/flora/folhas.png, folhas_n.png"""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
out = sys.argv[1]
def um(k, nome, corta=0):
    c = np.asarray(Image.open(f'/tmp/folhas_{k}.png').convert('RGBA')); n = np.asarray(Image.open(f'/tmp/folhas_{k + 1}.png').convert('RGBA'))
    al = c[..., 3]; i = distance_transform_edt(al < 200, return_distances=False, return_indices=True)
    Image.fromarray(np.dstack([c[i[0], i[1], :3], al])).save(f'{out}/{nome}.png')
    Image.fromarray(n[i[0], i[1], :3]).save(f'{out}/{nome}_n.png'); print(nome)
um(0, 'folhas'); um(2, 'palma')
