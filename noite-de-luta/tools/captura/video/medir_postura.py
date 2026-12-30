"""Mede a postura de quem luta em quadros parados: inclinação do tronco, altura do punho, base e joelho.

Serve para comparar o jogo filmado com uma transmissão, com o mesmo detector nos dois lados. Só lê números:
nenhum quadro de vídeo de terceiros entra no repositório.

  pip install onnxruntime opencv-python-headless numpy
  python3 medir_postura.py --modelo rtmo/end2end.onnx PASTA [PASTA...]

O modelo é o RTMO-m do OpenMMLab (rtmo-m_16xb16-600e_body7-640x640), que fica fora do repositório.
Para filmar o jogo: tools/luta3d_filme.gd -- --dir=PASTA --semente=11 --par=boxe,muay_thai --de=2 --ate=50 --cada=15
As medidas de altura e distância saem em troncos (do meio dos ombros ao meio dos quadris).
"""
import argparse
import glob
import os

import cv2
import numpy as np
import onnxruntime as ort

# COCO: 5/6 ombros, 9/10 punhos, 11/12 quadris, 13/14 joelhos, 15/16 tornozelos
SURE = 0.4


def poses(sess, img):
    h, w = img.shape[:2]
    r = min(640 / h, 640 / w)
    nh, nw = int(h * r), int(w * r)
    pad = np.full((640, 640, 3), 114, np.uint8)
    pad[:nh, :nw] = cv2.resize(img, (nw, nh), interpolation=cv2.INTER_CUBIC if r > 1 else cv2.INTER_AREA)
    out = sess.run(None, {sess.get_inputs()[0].name: pad.transpose(2, 0, 1)[None].astype(np.float32)})
    dets, kps = out[0][0], out[1][0]
    kps = kps[dets[:, 4] > 0.3].copy()
    kps[:, :, :2] /= r
    return kps


def measure(k):
    c = k[:, 2]
    if min(c[5], c[6], c[11], c[12]) < SURE:
        return None
    sh, hp = (k[5, :2] + k[6, :2]) / 2, (k[11, :2] + k[12, :2]) / 2
    trunk = float(np.linalg.norm(sh - hp))
    if trunk < 8:
        return None
    m = {"tronco": trunk, "inclina": [float(np.degrees(np.arctan2(abs(sh[0] - hp[0]), hp[1] - sh[1])))], "punho": [], "base": [], "joelho": []}
    m["punho"] = [float((sh[1] - k[i, 1]) / trunk) for i in (9, 10) if c[i] > SURE]
    if min(c[15], c[16]) > SURE:
        m["base"] = [float(abs(k[15, 0] - k[16, 0]) / trunk)]
        for a, b, q in ((11, 13, 15), (12, 14, 16)):
            if min(c[a], c[b], c[q]) > SURE:
                u, v = k[a, :2] - k[b, :2], k[q, :2] - k[b, :2]
                cos = np.clip(u @ v / np.linalg.norm(u) / np.linalg.norm(v), -1, 1)
                m["joelho"].append(float(180 - np.degrees(np.arccos(cos))))
    return m


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--modelo", required=True)
    ap.add_argument("--em-pe", type=float, default=25.0, help="só conta quadros em que os dois troncos inclinam menos que isto, em graus")
    ap.add_argument("pastas", nargs="+")
    a = ap.parse_args()
    sess = ort.InferenceSession(a.modelo, providers=["CPUExecutionProvider"])
    names = {"inclina": "tronco inclinado (graus)", "punho": "punho em relação ao ombro (troncos, negativo = abaixo)",
             "base": "tornozelo a tornozelo (troncos)", "joelho": "joelho dobrado (graus)"}
    for folder in a.pastas:
        found = []
        for f in sorted(glob.glob(os.path.join(folder, "*.png")) + glob.glob(os.path.join(folder, "*.jpg"))):
            people = [m for m in (measure(k) for k in poses(sess, cv2.imread(f))) if m]
            # Os dois maiores são os lutadores: o árbitro e a torcida ficam de fora.
            pair = sorted(people, key=lambda m: -m["tronco"])[:2]
            if len(pair) == 2 and max(m["inclina"][0] for m in pair) < a.em_pe:
                found += pair
        print(f"== {folder}: {len(found)} corpos")
        for key, label in names.items():
            xs = [x for m in found for x in m[key]]
            if xs:
                p = np.percentile(xs, [25, 50, 75])
                print(f"  {label}: mediana {p[1]:.2f}  (25% {p[0]:.2f}, 75% {p[2]:.2f}, n={len(xs)})")


if __name__ == "__main__":
    main()
