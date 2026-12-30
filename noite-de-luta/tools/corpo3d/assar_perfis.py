#!/usr/bin/env python3
"""Gera três relevos 3D por sexo a partir dos deltas do próprio humano.bin.
R magro, G musculoso, B pesado. Alturas em dm, ponto neutro 128.
Reproduzir com python3 tools/corpo3d/assar_perfis.py (numpy, scipy e Pillow).
"""
import gzip
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage, sparse

ROOT = Path(__file__).resolve().parents[2]
SIZE = 512
raw = gzip.decompress((ROOT / 'data/corpo3d/humano.bin').read_bytes())
assert raw[:4] == b'NLH1'
size = struct.unpack_from('<I', raw, 4)[0]
info = json.loads(raw[8:8 + size])
blob = raw[(8 + size + 3) & ~3:]


def array(key, dtype='<f4', dim=1):
    start, length = info['toc'][key]
    return np.frombuffer(blob[start:start + length], dtype).reshape(-1, dim).squeeze()


pos = array('pos', dim=3)
draw = array('tri_body', '<i4', 3)
tris = array('rpos', '<i4')[draw]
uv = array('uv', dim=2)[draw] * SIZE - 0.5
# Vizinhança em 3D antes de separar os vértices duplicados nas costuras.
edges = np.stack([tris.ravel(), np.roll(tris, 1, axis=1).ravel()])
adj = sparse.csr_matrix((np.ones(edges.shape[1]), edges), shape=(len(pos), len(pos)))
adj = adj.maximum(adj.T)
avg = sparse.diags(1. / np.maximum(1., adj.sum(axis=1).A1)) @ adj


def relief(sex, profile):
    mesh = pos.astype(float)

    def apply(tag, strength):
        mesh[array(tag + '.i', '<i4')] += strength * array(tag + '.d', dim=3)

    for base in ['caucasian', 'african', 'asian']:
        apply(f'm:{sex}-{base}', 1 / 3)
    apply(f'm:{sex}-' + ['average-min', 'max-average', 'average-max'][profile], 1.)
    if profile != 2:
        apply('+stomach-tone', [.25, .74][profile])
        for area in ['torso-muscle-dorsi', 'torso-muscle-pectoral', 'upperarm-shoulder-muscle',
                     'upperarm-muscle', 'lowerarm-muscle', 'upperleg-muscle', 'lowerleg-muscle']:
            apply('+' + area, [.08, .64][profile])
    else:
        apply('-stomach-tone', .7)
        apply('+hip-waist', .38)
    a, b, c = mesh[tris].transpose(1, 0, 2)
    area = np.cross(c - a, b - a)
    normals = np.zeros_like(mesh)
    for ids in tris.T:
        np.add.at(normals, ids, area)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-7)
    # Ondas intermediárias de curvatura. Filtrar a tendência de baixa
    # frequência evita duplicar o volume geral ou acentuar cada triângulo.
    smooth = mesh
    for _ in range(6):
        smooth = .48 * smooth + .52 * (avg @ smooth)
    height = np.sum((mesh - smooth) * normals, axis=1)
    for _ in range(2):
        height = .28 * height + .72 * (avg @ height)
    broad = height
    for _ in range(10):
        broad = avg @ broad
    height = (height - broad) * [.65, .94, .32][profile]
    return np.clip(height, -.085, .085)


def bake():
    fields = np.stack([relief(s, p) for s in ('male', 'female') for p in range(3)], 1)
    atlas = np.zeros((SIZE, SIZE, 6))
    mask = np.zeros((SIZE, SIZE), bool)
    for (a, b, c), ids in zip(uv, tris):
        u, v = b - a, c - a
        det = u[0] * v[1] - u[1] * v[0]
        if abs(det) < 1e-6:
            continue
        x0, y0 = np.maximum(0, np.ceil(np.minimum(np.minimum(a, b), c)).astype(int))
        x1, y1 = np.minimum(SIZE - 1, np.floor(np.maximum(np.maximum(a, b), c)).astype(int))
        if x1 < x0 or y1 < y0:
            continue
        yy, xx = np.mgrid[y0:y1+1, x0:x1+1]
        i = ((xx - a[0]) * v[1] - (yy - a[1]) * v[0]) / det
        j = ((yy - a[1]) * u[0] - (xx - a[0]) * u[1]) / det
        keep = (i >= 0) & (j >= 0) & (i+j <= 1)
        weights = np.stack([1-i[keep]-j[keep], i[keep], j[keep]], 1)
        mask[yy[keep], xx[keep]] = True
        atlas[yy[keep], xx[keep]] = weights @ fields[ids]
    dist, near = ndimage.distance_transform_edt(~mask, return_indices=True)
    atlas = atlas[near[0], near[1]]
    atlas[dist > 8] = 0.
    for start, sex in [(0, 'male'), (3, 'female')]:
        data = ndimage.gaussian_filter(atlas[:, :, start:start+3], (.68, .68, 0.))
        print(sex, 'desvio do relevo em mm', data[mask].std(0) * 100)
        Image.fromarray(np.rint(128 + data * 1400).astype('uint8')).save(
            ROOT / f'assets/corpo3d/perfis_{sex}.png')


if __name__ == '__main__':
    bake()
