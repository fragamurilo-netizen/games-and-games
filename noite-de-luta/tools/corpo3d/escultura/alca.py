"""Prende o alto do top (alças e gola) à pele: grava em humano.bin, para cada vértice do pano, o triângulo do
corpo mais próximo no molde e o ponto dentro dele. Rode depois de gravar.py; repetir troca a tabela antiga."""
import numpy as np, gzip, json, struct, io, sys
from scipy.spatial import cKDTree
from hm import HM, P
OUT = sys.argv[1] if len(sys.argv) > 1 else P
h = HM(OUT)
cl = np.unique(h.rpos[h.tri['cloth']])
q = cl[(h.cloth[cl, 0] < .5) & (h.cloth[cl, 1] < -.78)]
T = h.rpos[np.concatenate([h.tri['body'], h.tri['head']])]
c = h.pos[T].mean(1); near = (c[:, 1] > 3.6) & (c[:, 1] < 6.6)
T = T[near]; tree = cKDTree(c[near])
A, B, C = (h.pos[T[:, k]] for k in range(3))
_, cand = tree.query(h.pos[q], k=40)
def closest(p, a, b, c):
    """Ponto mais próximo no triângulo, em coordenadas baricêntricas (Ericson, Real-Time Collision Detection)."""
    ab, ac, ap = b-a, c-a, p-a; d1, d2 = ab@ap, ac@ap
    if d1 <= 0 and d2 <= 0: return 1., 0., 0.
    bp = p-b; d3, d4 = ab@bp, ac@bp
    if d3 >= 0 and d4 <= d3: return 0., 1., 0.
    vc = d1*d4-d3*d2
    if vc <= 0 and d1 >= 0 and d3 <= 0: v = d1/(d1-d3); return 1-v, v, 0.
    cp = p-c; d5, d6 = ab@cp, ac@cp
    if d6 >= 0 and d5 <= d6: return 0., 0., 1.
    vb = d5*d2-d1*d6
    if vb <= 0 and d2 >= 0 and d6 <= 0: w = d2/(d2-d6); return 1-w, 0., w
    va = d3*d6-d5*d4
    if va <= 0 and d4-d3 >= 0 and d5-d6 >= 0: w = (d4-d3)/((d4-d3)+(d5-d6)); return 0., 1-w, w
    s = 1/(va+vb+vc); return 1-vb*s-vc*s, vb*s, vc*s
tri = np.zeros((len(q), 3), '<i4'); bar = np.zeros((len(q), 3), '<f4'); gap = np.zeros(len(q))
for i, k in enumerate(q):
    p = h.pos[k]; best = 1e9
    for t in cand[i]:
        w = closest(p, A[t], B[t], C[t]); x = w[0]*A[t]+w[1]*B[t]+w[2]*C[t]; d = np.linalg.norm(p-x)
        if d < best:
            best = d; n = np.cross(B[t]-A[t], C[t]-A[t]); out = n@(p-x) >= 0
            # O jogo tira a normal da ordem dos vértices: ela sempre aponta para fora do corpo.
            tri[i] = T[t] if out else T[t][[0, 2, 1]]; bar[i] = w if out else (w[0], w[2], w[1]); gap[i] = d
print('presos', len(q), 'folga no molde: média %.3f máx %.3f dm' % (gap.mean(), gap.max()))
raw = gzip.decompress(open(OUT, 'rb').read()); n = struct.unpack('<I', raw[4:8])[0]
info = json.loads(raw[8:8+n]); blob = bytearray(raw[(8+n+3) & ~3:])
for name, a in (('alca.q', q.astype('<i4')), ('alca.t', tri), ('alca.b', bar)):
    b = a.tobytes(); old = info['toc'].get(name)
    if old and old[1] == len(b): blob[old[0]:old[0]+old[1]] = b
    else:
        while len(blob) % 4: blob.append(0)
        info['toc'][name] = [len(blob), len(b)]; blob.extend(b)
js = json.dumps(info, separators=(',', ':'), ensure_ascii=False).encode()
body = b'NLH1'+struct.pack('<I', len(js))+js; body += b'\0'*((-len(body)) % 4)+bytes(blob)
f = io.BytesIO(); g = gzip.GzipFile(fileobj=f, mode='wb', compresslevel=9, mtime=0); g.write(body); g.close()
open(OUT, 'wb').write(f.getvalue()); print('humano.bin', len(f.getvalue()))
