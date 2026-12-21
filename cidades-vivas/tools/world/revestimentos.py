"""Assa as influências do ambiente nas superfícies da Costa Verde.

Uma amostra a cada 40 m. Na metade de cima ficam poeira, umidade, maresia
e fuligem. Na de baixo ficam a tinta e o tipo de paginação dos passeios.
O índice do bairro vem diretamente do relevo no disco, inclusive nas ilhas.
"""
import argparse
import json
import struct
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, maximum_filter, minimum_filter

WORLD = Path(__file__).resolve().parents[2] / 'data/world'
OUT = WORLD / 'revestimentos.dat'


def read(path):
    return json.loads((WORLD / path).read_text(encoding='utf8'))


def profiles(meta):
    rules = read('revestimentos.json')
    cities = {c['nome']: c['id'] for c in meta['cidades'] if not c['vila']}
    villages = read('cidades/vilas.json')['perfis']
    districts = {key: read('cidades/' + key + '.json')['bairros'] for key in cities.values()}
    palettes = np.zeros((256, 4), np.float32)
    climate = np.zeros_like(palettes)
    for index, district in enumerate(meta['bairros'], 1):
        city, name, style = district['cidade'], district['nome'], district['estilo']
        if city in villages:
            key, _, color = villages[city][:3]
        else:
            key = cities[city]
            data = districts[key][name]
            if isinstance(data, list):
                color = data[1]
            elif 'esmalte' in data:
                color = data['esmalte']
            elif 'detalhes' in data:
                color = data['detalhes'][0]
            else:
                color = data['cor'][0]
        area = rules['regioes'][key]
        pattern = area['estilos'].get(style, rules['estilos'].get(style, area['padrao']))
        rgb = np.array(list(bytes.fromhex(color.removeprefix('#'))), np.float32)
        # O máximo dos canais carrega o peso do ornamento na transição.
        palettes[index, :3] = rgb / max(1, rgb.max())
        palettes[index, 3] = rules['padroes'].index(pattern)
        climate[index] = np.array(area['intensidade']) + rules['acrescimos'].get(style, 0.0)
    return climate, palettes


def build():
    meta = read('mundo.json')
    raster = np.asarray(Image.open(WORLD / 'relevo.dat'))[::2, ::2]
    bio, dist = raster[:, :, 2] & 31, raster[:, :, 3]
    climates, palettes = profiles(meta)
    step = meta['res'] * 2
    assert set(np.unique(dist)) == set(range(len(meta['bairros']) + 1))
    # Terra exposta, mata fechada, mangue e margem do rio continuam influindo
    # no caminho rural, mesmo onde acaba o cadastro dos bairros.
    dry = np.isin(bio, [4, 5, 6, 15])
    forest = np.isin(bio, [3, 8, 11, 16, 17])
    bank = (raster[:, :, 2] & 64) != 0
    beach = np.isin(bio, [0, 1])
    marine = np.exp(-distance_transform_edt(~beach) * step / 680.0)
    river = np.exp(-distance_transform_edt(~bank) * step / 180.0)
    weather = climates[dist]
    weather[:, :, 0] += dry * 0.78
    weather[:, :, 1] += forest * 0.72 + river * 0.32
    weather[:, :, 2] += marine * 0.62
    weather = gaussian_filter(np.clip(weather, 0, 1), (1.6, 1.6, 0), mode='nearest')
    upper = np.rint(weather * 255).astype(np.uint8)
    patina = palettes[dist]
    # Os dois lados de cada troca de paginação voltam ao concreto de fundo.
    # Nenhuma amostra bilinear mistura índices de duas estampas visíveis.
    ids = patina[:, :, 3]
    seam = maximum_filter(ids, 3) != minimum_filter(ids, 3)
    fade = np.minimum(1, distance_transform_edt(~seam) * 0.88)
    patina[:, :, :3] *= (fade * 255)[:, :, None]
    lower = np.rint(patina).astype(np.uint8)
    assert lower[:, :, :3][seam].max() == 0
    for i in range(1, len(meta['bairros']) + 1):
        assert lower[:, :, :3][dist == i].max() > 0, meta['bairros'][i-1]['nome']
    height, width = dist.shape
    header = struct.pack('<4sIIfff', b'COL1', width, height, meta['x0'], meta['z0'], step)
    print(f'{len(meta["bairros"])} bairros, {len(np.unique(ids))} paginações, '
          f'{np.count_nonzero(seam)} amostras protegidas na borda, {width} × {height} por camada.')
    return header + zlib.compress(upper.tobytes() + lower.tobytes())


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--verificar', action='store_true')
    args = parser.parse_args()
    raw = build()
    if args.verificar:
        if OUT.read_bytes() != raw:
            raise SystemExit('Revestimentos desatualizados.')
    else:
        OUT.write_bytes(raw)
