"""Forma cordões de dunas na areia seca do mapa já gerado.

Rode python3 tools/world/dunas.py após assar um mapa novo. A grade é a mesma da
colisão do jogo, com amostras de 5 em 5 m. Cada célula costeira inclui uma cópia
da borda, para interpolar em qualquer direção sem depender do vizinho carregado.
"""
import argparse
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

from ligar_pontas import load_buildings, load_roads, HW

WORLD = Path(__file__).resolve().parents[2] / 'data/world'
STEP, CELL = 5, 250
SIDE = CELL // STEP + 1


def ramp(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def blockers(meta):
    # Evita até pistas estreitas demais para aparecerem no raster de biomas.
    roads = load_roads()
    links = json.loads((WORLD / 'ligacoes.json').read_text())
    for a, _, b, _, path in links['ligacoes']:
        roads.append((max((roads[a][0], roads[b][0]), key=HW.__getitem__),
                      list(zip(path[::3], path[2::3]))))
    edges = []
    for cls, pts in roads:
        for a, b in zip(pts, pts[1:]):
            dx, dz = b[0]-a[0], b[1]-a[1]
            n = max(1, int(np.hypot(dx, dz)/8)+1)
            edges.extend((a[0]+dx*i/n, a[1]+dz*i/n, HW[cls]+13) for i in range(n+1))
    edges.extend((x, z, 0.5*np.hypot(w, d)+10) for x, z, w, d, _, _ in load_buildings())
    for beach in meta['praias']:
        for x, z, nx, nz, w, urban in beach['pts']:
            if urban:
                # A faixa de comércio, cadeiras e o calçadão precisam ficar planos.
                edges.append((x+nx*w*0.55, z+nz*w*0.55, w*0.65+16))
    # Lotes grandes, prédios e rodovias usam raios conservadores distintos.
    pts = np.asarray(edges)
    lo = 0
    for radius in (18, 26, 45, 75, 120, max(121, np.ceil(pts[:, 2].max()))):
        group = pts[(pts[:, 2] > lo) & (pts[:, 2] <= radius)]
        if len(group):
            yield cKDTree(group[:, :2]), radius
        lo = radius


def bake(seed):
    meta = json.loads((WORLD / 'mundo.json').read_text())
    raster = np.asarray(Image.open(WORLD / 'relevo.dat'))
    low, high = meta['h_min'], meta['h_max']
    elev = low+(256.0*raster[:, :, 0]+raster[:, :, 1])*(high-low)/65535.0
    eligible = np.isin(raster[:, :, 2], [1, 12])  # areia ou restinga sem via, água e área urbana
    x0, z0, res = meta['x0'], meta['z0'], meta['res']
    assert meta['celula'] == CELL
    half = res*0.5 + 1          # meia amostra do raster (11 m na grade de 20 m)
    # Corredor de areia livre entre a água e a primeira crista.
    clearance = distance_transform_edt(eligible)*res
    rows, cols = np.nonzero(eligible)
    tiles = set()
    for dx in (-half, half):
        for dz in (-half, half):
            tiles.update(zip(((x0+cols*res+dx)//CELL).astype(int),
                             ((z0+rows*res+dz)//CELL).astype(int)))
    guards = list(blockers(meta))
    xmin, zmin, xmax, zmax = meta['fatia_porto_aurora']
    phase = np.random.default_rng(seed).uniform(-np.pi, np.pi, 4)
    result = []
    peaks = []
    # A margem contém todo o raio do filtro e da limitação de declive. Pontos
    # iguais de ladrilhos diferentes são avaliados nas mesmas coordenadas globais.
    pad = 9
    span = np.arange(-pad, SIDE+pad)*STEP
    sx, sz = np.meshgrid(span, span)
    for cx, cz in sorted(tiles):
        x, z = sx + cx*CELL, sz + cz*CELL
        uv = ((z-z0)/res, (x-x0)/res)
        valid = map_coordinates(eligible, uv, order=0)
        if not valid.any():
            continue
        water = map_coordinates(elev, uv, order=1)-meta['nivel_mar']
        room = map_coordinates(clearance, uv, order=1)
        w = ramp(11, 52, room)*ramp(0.64, 2.25, water)*(1-ramp(5, 8, water))
        w[(x > xmin-100) & (x < xmax+100) & (z > zmin-100) & (z < zmax+100)] = 0
        w[~valid] = 0
        active = w > 0
        pos = np.stack((x[active], z[active]), axis=1)
        for tree, radius in guards:
            d, _ = tree.query(pos, distance_upper_bound=radius+21)
            w[active] *= ramp(radius, radius+20, d)
        # Faces longas a barlavento, escarpa curta a sotavento e depressões
        # irregulares entre cristas. O eixo dominante muda devagar ao longo da costa.
        u = x*0.81 + z*0.58643
        v = z*0.81 - x*0.58643
        bend = 12*np.sin(v/42+phase[0])+5*np.sin((u+v)/29+phase[1])
        q = (u+ bend)/10.8 + 0.58*np.cos(v/14+phase[2])
        ridge = 0.5+0.5*np.sin(q-0.44*np.cos(q))
        bank = 0.74+0.26*np.sin(v/63+u/44+phase[3])
        rise = (0.48+6.8*ridge*bank+0.63*np.cos(v/8+u/6)**2)*w
        terrain = gaussian_filter(rise, 0.85, radius=3)*ramp(0, 0.22, w)
        # Limita a subida por amostra a 1,6 m. A menor vizinhança relevante
        # cabe em cinco passos mesmo no pico mais alto.
        for _ in range(5):
            bound = np.minimum.reduce([np.roll(terrain, d, axis) for d in (-1, 1) for axis in (0, 1)])
            terrain = np.minimum(terrain, bound+1.60)
        tile = np.rint(terrain[pad:-pad, pad:-pad]*100).astype('<u2')
        if tile.max() > 0:
            j, i = np.unravel_index(tile.argmax(), tile.shape)
            peaks.append((int(tile[j, i]), int(cx*CELL+i*STEP), int(cz*CELL+j*STEP)))
            result.append((cx, cz, tile))
    assert result
    by_cell = {(x,z): t for x,z,t in result}
    edges = 0
    empty = np.zeros((SIDE, SIDE), dtype='<u2')
    for x,z,t in result:
        for dx,dz in ((1,0), (-1,0), (0,1), (0,-1)):
            other = by_cell.get((x+dx,z+dz), empty)
            a, b = (t, other) if dx else (t.T, other.T)
            if dx+dz == -1:
                a,b = b,a
            assert np.array_equal(a[:, -1], b[:, 0]), (x,z,dx,dz)
            edges += int(a[:, -1].any())
    print('Células', len(result), 'emendas com relevo', edges//2, 'picos (cm, x, z)', sorted(peaks, reverse=True)[:8])
    out = bytearray(struct.pack('<4sII', b'DUN1', SIDE, len(result)))
    for x, z, tile in result:
        out += struct.pack('<hh', x, z) + tile.tobytes()
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--semente', type=int, default=2026)
    parser.add_argument('--verificar', action='store_true')
    args = parser.parse_args()
    buf = bake(args.semente)
    if not args.verificar:
        (WORLD / 'dunas.dat').write_bytes(buf)
