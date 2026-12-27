#!/usr/bin/env python3
"""Vozes de mando dos árbitros (hajime, matte, sijak, kalyeo, allez e a contagem do boxe), com o Kokoro-82M. python3 juiz.py"""
import locucao as L
from locucao import *
VOZES = np.fromfile(K + "voices.bin", "<f4").reshape(-1, 510, 256)
F = {"juiz_hajime": ("Rájimê!", "pt-br", 43, .95), "juiz_matte": ("Matê!", "pt-br", 43, .95), "juiz_sijak": ("Chijáque!", "pt-br", 43, .9), "juiz_kalyeo": ("Caliô!", "pt-br", 43, .95), "juiz_allez": ("Alê!", "pt-br", 43, .95)}
for i, n in enumerate("one two three four five six seven eight nine ten".split(), 1): F["juiz_n%d" % i] = (n.capitalize() + "!", "en-us", 16, .95)
def voz(txt, lingua, quem, ritmo):
    s = unicodedata.normalize("NFD", " ".join("".join(x) for x in FON.phonemize(lingua, txt))).replace("c\u0327", "ç")
    for a, b in DITONGO: s = s.replace(a, b)
    k = [SIMBOLO[c] for c in s if c in SIMBOLO]
    x = MODELO.run(None, {"tokens": np.array([[0] + k + [0]], dtype=np.int64), "style": VOZES[quem][len(k)][None], "speed": np.array([1 / ritmo], dtype=np.float32)})[0].reshape(-1)
    x = signal.resample_poly(x / np.abs(x).max(), SR, 24000); i = np.flatnonzero(np.abs(x) > .02); x = x[max(0, i[0] - 900):i[-1] + 2600]
    x[:300] *= np.linspace(0, 1, 300); x[-1500:] *= np.linspace(1, 0, 1500)
    # voz projetada no meio do salão: menos grave, peito em 700 Hz e um pouco de saturação de quem grita
    x = sino(sino(filtro(x, 170), 750, 4, .9), 2800, 4, .8); return satura(x / nivel(x) * .30, 1.9) * .85
if __name__ == "__main__":
    for n, a in F.items(): grava(n, voz(*a), 3)
    ficha({n: 1 for n in F})
    print(len(F), "vozes de árbitro")
