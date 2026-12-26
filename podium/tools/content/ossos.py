#!/usr/bin/env python3
"""Desenha em sequência o que tools/ossos_test.gd gravou: cada atleta vira um boneco de cápsulas, lado esquerdo mais claro.
python3 tools/content/ossos.py x.json saida.png [--col 8] [--w 240] [--lado cam|graus] [--raio 1.6] [--junto]
--raio: meia largura do quadro em metros. --lado: de onde se olha (graus em volta do eixo vertical; cam = a câmera do jogo).
--junto: todos os instantes num quadro só, para ver a trajetória."""
import json, math, sys
from PIL import Image, ImageDraw
a = {}; pos = []
i = 1
while i < len(sys.argv):
    v = sys.argv[i]
    if v == '--junto': a['junto'] = 1
    elif v.startswith('--'): a[v[2:]] = sys.argv[i + 1]; i += 1
    else: pos.append(v)
    i += 1
Q = json.load(open(pos[0]))
W = int(a.get('w', 240)); H = int(W * 1.15); col = int(a.get('col', 8)); R = float(a.get('raio', 1.6)); SS = 3
L = [(0,1,.125,0),(1,2,.13,0),(2,4,.055,0),(6,7,.05,1),(7,8,.038,1),(10,11,.05,2),(11,12,.038,2),(13,14,.078,1),(14,15,.048,1),(15,28,.036,1),(16,17,.078,2),(17,18,.048,2),(18,29,.036,2),(6,10,.055,0),(13,16,.09,0)]
COR = [(240,190,60),(80,150,255),(120,220,130),(240,110,110),(200,140,240),(90,220,220),(240,150,80),(200,200,200)]
def centro(q):
    P = [x['P'][0] for x in q['a']]
    n = max(1, len(P)); return [sum(p[k] for p in P) / n for k in range(3)]
def desenha(d, q, c, ang, fade=1.0):
    ca, sa = math.cos(ang), math.sin(ang)
    s = W * SS / (2 * R); ox = W * SS / 2; oy = H * SS * 0.88; chao = float(a.get('chao', q.get('chao', 0)))
    def pr(p):
        x, z = p[0] - c[0], p[2] - c[2]
        dep = x * sa + z * ca                      # perto da câmera = maior
        return ox + (x * ca - z * sa) * s, oy - (p[1] - chao + dep * 0.14) * s, dep
    S = []
    for x in q['a']:
        cor = COR[x['i'] % len(COR)]
        for u, v, r, lado in L:
            A, B = pr(x['P'][u]), pr(x['P'][v])
            k = {0: .82, 1: 1.0, 2: .58}[lado]
            S.append(((A[2] + B[2]) / 2 + (0.02 if lado == 0 else 0), A, B, r, tuple(int(q2 * k * fade + 24 * (1 - fade)) for q2 in cor)))
        h = pr(x['P'][4]); S.append((h[2], (h[0], h[1] - .09 * s), (h[0], h[1] - .09 * s), .115, tuple(int(q2 * .9 * fade + 24 * (1 - fade)) for q2 in cor)))
        for t in (8, 12):
            m = pr(x['P'][t]); S.append((m[2] + .02, m, m, .045, tuple(int(min(255, q2 * 1.1) * fade) for q2 in cor)))
    for _, A, B, r, cor in sorted(S, key=lambda e: e[0]):
        w = r * s; esc = tuple(int(z * .45) for z in cor)
        for e, cc in ((w * 1.18, esc), (w, cor)):
            d.line([A[0], A[1], B[0], B[1]], fill=cc, width=int(e * 2))
            for p in (A, B): d.ellipse([p[0] - e, p[1] - e, p[0] + e, p[1] + e], fill=cc)
    if 'b' in q:
        b = pr(q['b']); e = .10 * s; d.ellipse([b[0] - e, b[1] - e, b[0] + e, b[1] + e], fill=(255, 90, 40))
chao = min(min(p[1] for p in x['P']) for q in Q for x in q['a']) - .05
for q in Q: q['chao'] = max(chao, -1)
n = 1 if 'junto' in a else len(Q)
G = Image.new('RGB', (W * min(col, n), H * ((n + col - 1) // col)), (24, 28, 26))
fixo = centro(Q[len(Q) // 2])
for k, q in enumerate(Q):
    c = fixo if 'junto' in a or 'fixo' in a else centro(q)
    if a.get('lado', 'cam') == 'cam':
        c0 = fixo; cam = Q[len(Q) // 2]['cam']; ang = math.atan2(cam[0] - c0[0], cam[2] - c0[2])
    else: ang = math.radians(float(a['lado']))
    if 'junto' not in a or k == 0:
        im = Image.new('RGB', (W * SS, H * SS), (24, 28, 26)); d = ImageDraw.Draw(im)
        y = H * SS * .88; d.line([0, y, W * SS, y], fill=(70, 84, 76), width=2)
    desenha(d, q, c, ang, 0.35 + 0.65 * k / max(1, len(Q) - 1) if 'junto' in a else 1.0)
    if 'junto' not in a or k == len(Q) - 1:
        im = im.resize((W, H), Image.LANCZOS); dd = ImageDraw.Draw(im); dd.rectangle([0, 0, W - 1, H - 1], outline=(60, 72, 66))
        dd.text((5, 4), '%.2f s  %s' % (q['t'], q['st']), fill=(230, 230, 220))
        G.paste(im, ((0 if 'junto' in a else k % col) * W, (0 if 'junto' in a else k // col) * H))
G.save(pos[1])
