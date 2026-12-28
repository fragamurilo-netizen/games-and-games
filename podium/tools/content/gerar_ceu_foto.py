#!/usr/bin/env python3
"""Céus fotográficos das provas ao ar livre, a partir de fotos em alta faixa dinâmica do Poly Haven (CC0).

    python3 -I tools/content/gerar_ceu_foto.py PASTA_DOS_HDR [nome ...]

PASTA_DOS_HDR tem os arquivos <nome>.hdr de 8192 x 4096 (versões "puresky", sem chão), baixados de
https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/<nome>_puresky_8k.hdr

Grava em assets/ceu, com u = azimute a partir do sol e v = altura (o alto é o zênite):
- foto_<nome>.exr, 512 x 128: a luz suave do céu, em meia precisão, sem degraus no azul.
- foto_<nome>.webp, 8192 x 2048: o detalhe da foto, em pontos de diafragma sobre a luz suave (0,5 = igual; de -3 a +3).
O disco do sol sai da foto: quem desenha o sol é o sky.gdshader, no lugar exato da luz da cena.
O brilho de cada céu é acertado pela luz que ele derrama no chão, para a exposição das provas não mudar de um céu para outro.
Copie a linha que o programa imprime para Stage.CEUS.
"""
import os
import sys

import cv2
import numpy as np
import OpenEXR

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ceu")
# nome: luz que o céu inteiro derrama no chão (sem o sol)
LUZ = {
    "kloofendal_48d_partly_cloudy": 0.31, "sunflowers": 0.31, "kloofendal_38d_partly_cloudy": 0.31, "kloofendal_43d_clear": 0.34,
    "aristea_wreck": 0.38, "farm_field": 0.40,
    "rustig_koppie": 0.26, "kloofendal_28d_misty": 0.36, "qwantani_morning": 0.27,
    "qwantani_late_afternoon": 0.27, "syferfontein_18d_clear": 0.30, "evening_road_01": 0.34,
    "overcast_soil": 0.40, "kloofendal_overcast": 0.40, "mud_road": 0.34,
}
W = np.array([0.0722, 0.7152, 0.2126], np.float32)      # o OpenCV lê azul, verde, vermelho


def faz(pasta, nome):
    im = cv2.imread(os.path.join(pasta, nome + ".hdr"), cv2.IMREAD_UNCHANGED)
    alto = im.shape[0] // 2
    im = im[:alto].astype(np.float32)
    lum = im @ W
    # o centro do sol: média dos pontos mais fortes de uma versão borrada
    p = cv2.GaussianBlur(np.minimum(lum, np.percentile(lum, 99.995)), (0, 0), 9.0)
    y, x = np.unravel_index(int(p.argmax()), p.shape)
    el = (1.0 - (y + 0.5) / alto) * np.pi / 2.0
    im = np.roll(im, -int(x), axis=1)
    lum = np.roll(lum, -int(x), axis=1)
    teto = float(np.median(lum)) * 8.0
    seno = np.sin((1.0 - (np.arange(alto) + 0.5) / alto) * np.pi / 2.0)
    peso = seno * np.sqrt(1.0 - seno ** 2)
    irr = float((np.minimum(lum, teto).mean(1) * peso).sum() / peso.sum())
    k = LUZ[nome] / irr
    im *= k
    lum *= k
    # acima de 1,6 a luz se comprime até 3: sobra o clarão em volta do sol, sem o disco
    lim = np.where(lum > 1.6, 1.6 + 1.4 * (1.0 - np.exp(-(lum - 1.6) / 1.4)), lum)
    im *= (lim / np.maximum(lum, 1e-6))[..., None]
    volta = np.concatenate([im[:, -512:], im, im[:, :512]], axis=1)
    suave = cv2.resize(volta, (576, 128), interpolation=cv2.INTER_AREA)
    grande = cv2.resize(suave, (volta.shape[1], alto), interpolation=cv2.INTER_LINEAR)[:, 512:-512]
    suave = suave[:, 32:-32]
    det = np.log2(np.maximum(im, 1e-5) / np.maximum(grande, 1e-5)) / 6.0 + 0.5
    destino = os.path.join(OUT, "foto_%s.webp" % nome)
    cv2.imwrite(destino, np.clip(np.round(det * 255.0), 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])
    OpenEXR.File({"compression": OpenEXR.ZIP_COMPRESSION, "type": OpenEXR.scanlineimage},
        {"RGB": suave[..., ::-1].astype(np.float16).copy()}).write(os.path.join(OUT, "foto_%s.exr" % nome))
    faixa = suave[-5:-1].mean(0)
    print('"%s": sol a %.1f graus, %.1f MB, horizonte %s' % (nome, np.degrees(el), os.path.getsize(destino) / 1e6, np.round(faixa.mean(0)[::-1], 2)), flush=True)


if __name__ == "__main__":
    for nome in (sys.argv[2:] or LUZ):
        faz(sys.argv[1], nome)
