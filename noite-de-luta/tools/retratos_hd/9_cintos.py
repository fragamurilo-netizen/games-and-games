"""Passo 9: recorta os cinturões gerados sobre fundo liso. Grava obra/cintos/{id}_a.png; quem empacota é o passo 8."""
import glob
import cv2
import numpy as np
from pymatting import estimate_alpha_cf, estimate_foreground_ml
import fontes

for f in sorted(glob.glob(f"{fontes.OBRA}/cintos/cinto?.png")):
    im = cv2.imread(f)
    k = lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * n + 1,) * 2)
    # Couro escuro ou metal colorido; a sombra no chão é cinza e fina.
    hsv = cv2.cvtColor(cv2.GaussianBlur(im, (0, 0), 1), cv2.COLOR_BGR2HSV)
    fundo = np.median(np.concatenate([hsv[:12].reshape(-1, 3), hsv[-12:].reshape(-1, 3)]), 0)
    m = ((hsv[..., 2] < 58) | (hsv[..., 1] > fundo[1] + 52)).astype(np.uint8)
    m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, k(11)), cv2.MORPH_OPEN, k(26))
    cs, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    m = cv2.drawContours(np.zeros_like(m), [max(cs, key=cv2.contourArea)], -1, 1, -1)
    # As peças são simétricas: o lado bem recortado completa o outro, e o
    # couro entre a borda de cima e a de baixo é sempre cheio.
    m |= m[:, ::-1]
    x, y, w, h = cv2.boundingRect(m)
    for c in range(x, x + w):
        q = np.nonzero(m[:, c])[0]
        if len(q):
            m[q[0]:q[-1] + 1, c] = 1
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, k(60), borderType=cv2.BORDER_CONSTANT, borderValue=0)
    tri = np.full(m.shape, .5)
    tri[cv2.erode(m, k(4)) > 0], tri[cv2.dilate(m, k(5)) == 0] = 1, 0
    a = estimate_alpha_cf(im / 255., tri)
    g = estimate_foreground_ml(im / 255., a)
    x, y, w, h = cv2.boundingRect((a > .5).astype(np.uint8))
    out = np.dstack([g * 255, a * 255]).clip(0, 255).astype(np.uint8)[y:y + h, x:x + w]
    cv2.imwrite(f[:-4] + "_a.png", cv2.resize(out, (640, round(h * 640 / w)), interpolation=cv2.INTER_AREA))
    print(f, w, h)
