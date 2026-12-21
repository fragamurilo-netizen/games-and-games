#!/usr/bin/env python3
"""Assa a malha humana da luta 3D em data/corpo3d/humano.bin.

Fonte: malha base, alvos de forma e pesos do MakeHuman/MPFB (os dados são CC0; o código do
MPFB, que é GPL, não entra). Baixe o zip do MPFB em extensions.blender.org, abra numa pasta e rode:
    python3 tools/corpo3d/assar_corpo.py PASTA_DO_MPFB/data
Precisa de numpy e scipy. O leitor é scripts/ui/fight2d/human_data.gd.

Eixos do jogo: +X à frente, +Y para cima, +Z o lado direito do atleta. Unidade: decímetro.
"""
import gzip, json, os, struct, sys
import numpy as np
from scipy import sparse

D = sys.argv[1].rstrip('/') + '/'
OUT = os.path.join(os.path.dirname(__file__), '../../data/corpo3d/humano.bin')

# --- Malha base -----------------------------------------------------------------------------
V, VT, F, FT, G = [], [], [], [], []
grp = ''
for l in open(D + '3dobjs/base.obj'):
    p = l.split()
    if not p:
        continue
    if p[0] == 'v':
        V.append([float(x) for x in p[1:4]])
    elif p[0] == 'vt':
        VT.append([float(x) for x in p[1:3]])
    elif p[0] == 'g':
        grp = p[1]
    elif p[0] == 'f':
        q = [x.split('/') for x in p[1:]]
        F.append([int(x[0]) - 1 for x in q]); FT.append([int(x[1]) - 1 for x in q]); G.append(grp)
V = np.array(V); VT = np.array(VT); G = np.array(G)
NV = len(V)
groups = json.load(open(D + 'mesh_metadata/basemesh_vertex_groups.json'))


def target(path):
    ids, ds = [], []
    with gzip.open(D + 'targets/' + path + '.target.gz', 'rt') as fh:
        for l in fh:
            a = l.split()
            if len(a) == 4 and a[0][0] != '#':
                ids.append(int(a[0])); ds.append([float(x) for x in a[1:4]])
    d = np.zeros((NV, 3))
    if ids:
        d[ids] = ds
    return d


# --- Pesos nos ossos do jogo -----------------------------------------------------------------
BONES = ['pelvis', 'chest', 'head', 'uarm_l', 'farm_l', 'thigh_l', 'shin_l', 'foot_l',
         'uarm_r', 'farm_r', 'thigh_r', 'shin_r', 'foot_r', 'waist', 'spine', 'neck',
         'clav_l', 'clav_r', 'ftw_l', 'ftw_r', 'hand_l', 'hand_r', 'ball_l', 'ball_r']
FING = ['thumb', 'index', 'middle', 'ring', 'pinky']
for s in 'lr':
    for f in FING:
        for k in (1, 2, 3):
            BONES.append(f'{f}{k}_{s}')
BONES += ['eye_l', 'eye_r', 'utw_l', 'utw_r']
BI = {b: i for i, b in enumerate(BONES)}
# O lado 0 do jogo (+Z) é o direito do atleta: "_l" do jogo é o "_r" do MakeHuman.
OTHER = {'l': 'r', 'r': 'l'}
w = json.load(open(D + 'rigs/standard/weights.game_engine.json'))['weights']
W = np.zeros((NV, len(BONES)))
names = {'pelvis': 'pelvis', 'spine_01': 'waist', 'spine_02': 'spine', 'spine_03': 'chest', 'neck_01': 'neck', 'head': 'head'}
part = {'clavicle': 'clav', 'upperarm': 'uarm', 'lowerarm': 'farm', 'hand': 'hand', 'thigh': 'thigh', 'calf': 'shin', 'foot': 'foot', 'ball': 'ball'}
for k, lst in w.items():
    if not lst:
        continue
    if k in names:
        b = names[k]
    else:
        s = OTHER[k[-1]]; base = k[:-2]
        b = part[base] + '_' + s if base in part else base.split('_')[0] + str(int(base[-2:])) + '_' + s
    for i, x in lst:
        W[i, BI[b]] += x


def grange(name):
    return np.concatenate([np.arange(a, b + 1) for a, b in groups[name]])


for s in 'lr':
    e = grange('helper-' + s + '-eye')
    W[e] = 0; W[e, BI['eye_' + OTHER[s]]] = 1.0
for n in ['helper-upper-teeth', 'helper-lower-teeth', 'helper-tongue']:
    e = grange(n); W[e] = 0; W[e, BI['head']] = 1
# Rotação do antebraço: a parte junto ao punho segue a mão, a do cotovelo o úmero.
def jnt(P, n):
    a, b = groups['joint-' + n][0]
    return P[a:b + 1].mean(0)


for s in 'lr':
    g = OTHER[s]
    a, b = jnt(V, s + '-elbow'), jnt(V, s + '-hand')
    t = np.clip((V - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    k = np.clip((t - 0.25) / 0.6, 0, 1); k = k * k * (3 - 2 * k)
    x = W[:, BI['farm_' + g]].copy()
    W[:, BI['ftw_' + g]] = x * k; W[:, BI['farm_' + g]] = x * (1 - k)
    # O deltoide não roda com o úmero inteiro.
    a, b = jnt(V, s + '-shoulder'), jnt(V, s + '-elbow')
    t = np.clip((V - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    k = 1 - np.clip(t / 0.55, 0, 1); k = k * k * (3 - 2 * k)
    x = W[:, BI['uarm_' + g]].copy()
    W[:, BI['utw_' + g]] = x * k; W[:, BI['uarm_' + g]] = x * (1 - k)
W /= np.maximum(W.sum(1, keepdims=True), 1e-9)

# --- Alvos: pares com sinal, os dois lados juntos ----------------------------------------------
morphs = {}   # nome -> (negativo, positivo)
SIGN = [('-decr', '-incr'), ('-down', '-up'), ('-in', '-out'), ('-backward', '-forward'), ('-concave', '-convex'),
        ('-compress', '-uncompress')]
SKIP = ('measure-', 'torso-trans', 'hip-trans', 'head-trans', 'neck-trans', 'legs-height', 'lowerlegs', 'upperlegs',
        'l-hand-trans', 'r-hand-trans', 'foot-trans', 'nose-trans-in', 'nose-trans-out', 'mouth-trans-in', 'mouth-trans-out')
for d in ['arms', 'torso', 'stomach', 'legs', 'hip', 'buttocks', 'neck', 'head', 'chin', 'cheek', 'nose', 'mouth', 'eyes', 'ears', 'forehead', 'eyebrows', 'hands', 'feet']:
    for f in sorted(os.listdir(D + 'targets/' + d)):
        if not f.endswith('.target.gz'):
            continue
        n = f[:-10]
        core = n[2:] if n[:2] in ('l-', 'r-') else n
        if n.startswith('r-') or any(n.startswith(x) or core.startswith(x) for x in SKIP) and n not in ('measure-wrist-circ-decr', 'measure-wrist-circ-incr', 'measure-ankle-circ-decr', 'measure-ankle-circ-incr', 'measure-neck-circ-decr', 'measure-neck-circ-incr', 'measure-shoulder-dist-decr', 'measure-shoulder-dist-incr', 'measure-waist-circ-decr', 'measure-waist-circ-incr'):
            continue
        dt = target(d + '/' + n)
        if n.startswith('l-'):
            dt = dt + target(d + '/r-' + n[2:])
        sgn, name = 1, core
        for lo, hi in SIGN:
            if core.endswith(lo):
                sgn, name = -1, core[:-len(lo)]; break
            if core.endswith(hi):
                name = core[:-len(hi)]; break
        name = name.replace('measure-', '')
        morphs.setdefault(name, [None, None])[0 if sgn < 0 else 1] = dt
M = 'macrodetails/'
macro = {}
for sx in ('male', 'female'):
    for e in ('caucasian', 'african', 'asian'):
        macro[f'{sx}-{e}'] = target(M + f'{e}-{sx}-young')
        if e == 'caucasian':
            macro[f'{sx}-old'] = target(M + f'{e}-{sx}-old') - macro[f'{sx}-{e}']
    for m in ('average', 'max'):
        for x in ('min', 'average', 'max'):
            macro[f'{sx}-{m}-{x}'] = target(M + f'universal-{sx}-young-{m}muscle-{x}weight')
EXP = {'blink': ['eye-left-closure', 'eye-right-closure'], 'open': ['mouth-open'], 'grit': ['mouth-retraction', 'mouth-parling'],
       'frown': ['eyebrows-left-down', 'eyebrows-right-down', 'nose-compression'], 'slit': ['eye-left-slit', 'eye-right-slit'],
       'smile': ['mouth-corner-puller'], 'browup': ['eyebrows-left-up', 'eyebrows-right-up']}
expr = {k: sum(target('expression/units/caucasian/' + x) for x in v) for k, v in EXP.items()}

# --- Peças ------------------------------------------------------------------------------------
# A roupa sai da malha justa ("tights"), com uma subdivisão para as dobras do pano.
P2 = [sparse.identity(NV, format='csr')]
extra = NV
def subdiv(faces, uvs):
    """Catmull-Clark numa parte da malha: devolve faces novas e as linhas da matriz de mistura."""
    global extra
    nv = extra
    faces = np.array(faces)
    edge, ef = {}, {}
    for fi, f in enumerate(faces):
        for k in range(4):
            e = tuple(sorted((f[k], f[(k + 1) % 4])))
            edge.setdefault(e, len(edge)); ef.setdefault(e, []).append(fi)
    used = np.unique(faces); vi = {v: i for i, v in enumerate(used)}
    ne, nf, nu = len(edge), len(faces), len(used)
    R, C, S = [], [], []
    fp = lambda fi: [(v, .25) for v in faces[fi]]
    def add(r, items, k=1.0):
        for v, x in items:
            R.append(r); C.append(v); S.append(x * k)
    valf = {v: [] for v in used}; vale = {v: [] for v in used}
    for fi, f in enumerate(faces):
        for v in f: valf[v].append(fi)
    for e in edge:
        vale[e[0]].append(e); vale[e[1]].append(e)
    for v in used:
        r = vi[v]; n = len(vale[v]); border = [e for e in vale[v] if len(ef[e]) == 1]
        if border:
            add(r, [(v, .75)]); [add(r, [(e[0] if e[1] == v else e[1], .125)]) for e in border[:2]]
        else:
            [add(r, fp(fi), 1 / (n * n)) for fi in valf[v]]
            [add(r, [(e[0], .5), (e[1], .5)], 2 / (n * n)) for e in vale[v]]
            add(r, [(v, (n - 3) / n)])
    for e, i in edge.items():
        r = nu + i
        if len(ef[e]) == 1:
            add(r, [(e[0], .5), (e[1], .5)])
        else:
            add(r, [(e[0], .25), (e[1], .25)]); [add(r, fp(fi), .25) for fi in ef[e]]
    for fi in range(nf):
        add(nu + ne + fi, fp(fi))
    mat = sparse.csr_matrix((S, (R, C)), shape=(nu + ne + nf, NV))
    out = []
    for fi, f in enumerate(faces):
        es = [nv + nu + edge[tuple(sorted((f[k], f[(k + 1) % 4])))] for k in range(4)]
        for k in range(4):
            out.append([nv + vi[f[k]], es[k], nv + nu + ne + fi, es[k - 1]])
    extra += nu + ne + nf
    return out, mat


parts = {}
idx = lambda g: [i for i in range(len(F)) if G[i] == g]
headw = W[:, BI['head']] + W[:, BI['neck']] * 0.0
body = idx('body')
parts['head'] = [i for i in body if min(headw[F[i]]) > 0.35]
hs = set(parts['head'])
parts['body'] = [i for i in body if i not in hs]
parts['eyes'] = idx('helper-l-eye') + idx('helper-r-eye')
parts['teeth'] = idx('helper-upper-teeth') + idx('helper-lower-teeth')
parts['tongue'] = idx('helper-tongue')
parts['lash'] = sum((idx(f'helper-{s}-eyelashes-{k}') for s in 'lr' for k in (1, 2)), [])
tf = [F[i] for i in idx('helper-tights')]
new, mat = subdiv(tf, None)
P2.append(mat)
P2 = sparse.vstack(P2).tocsr()
ALL = lambda X: P2 @ X
VA, WA = ALL(V), ALL(W)

# Lista final de vértices de desenho (posição, uv)
R_pos, R_uv, key, pr = [], [], {}, {}
def rv(p, uv):
    k = (p, round(uv[0], 5), round(uv[1], 5))
    if k not in key:
        key[k] = len(R_pos); R_pos.append(p); R_uv.append(uv)
    return key[k]
for n, faces in parts.items():
    tri = []
    key = {}
    start = len(R_pos)
    for i in faces:
        q = [rv(F[i][k], VT[FT[i][k]]) for k in range(len(F[i]))]
        tri += [q[0], q[1], q[2]] + ([q[0], q[2], q[3]] if len(q) == 4 else [])
    pr[n] = [start, len(R_pos), tri]

# Tecido: coordenadas da roupa em vez da textura. x = volta em torno do eixo, y = altura na perna
# (0 no quadril, 1 no joelho), no tronco (0 no quadril, -1 na base do pescoço) ou no braço.
key = {}; start = len(R_pos); tri = []
hipL, kneL, ankL = jnt(V, 'l-upper-leg'), jnt(V, 'l-knee'), jnt(V, 'l-ankle')
neck = jnt(V, 'neck')
for f in new:
    q = [rv(int(v), (0.0, 0.0)) for v in f]
    tri += [q[0], q[1], q[2], q[0], q[2], q[3]]
pr['cloth'] = [start, len(R_pos), tri]

# Só os vértices usados
used = np.unique(np.array(R_pos)); remap = -np.ones(P2.shape[0], int); remap[used] = np.arange(len(used))
R_pos = remap[np.array(R_pos)]
AX = lambda X: np.stack([X[:, 2], X[:, 1], -X[:, 0]], 1)
Pb = AX(VA)[used]
Wb = WA[used]
top = np.argsort(-Wb, 1)[:, :4]
tw = np.take_along_axis(Wb, top, 1); tw[tw < 0.004] = 0; tw /= tw.sum(1, keepdims=True)

# Coordenada de roupa por vértice: [parte (0 tronco, 1 perna, 2 braço), altura, ângulo, lado]
cl = np.zeros((len(used), 4))
for i in range(len(used)):
    p = Pb[i]; s = 1 if p[2] > 0 else -1
    big = Wb[i]
    arm = sum(big[BI[b + x]] for b in ('uarm_', 'farm_', 'ftw_', 'utw_', 'hand_') for x in 'lr')
    leg = sum(big[BI[b + x]] for b in ('thigh_', 'shin_', 'foot_', 'ball_') for x in 'lr')
    hz, ky, kz = -abs(hipL[0]) , kneL[1], abs(kneL[0])
    y = p[1]
    a = AX(np.array([jnt(V, 'l-shoulder'), jnt(V, 'l-elbow'), jnt(V, 'l-hand')])); a[:, 2] *= -s * 1.0 if s > 0 else 1.0
    a[:, 2] = np.abs(a[:, 2]) * s
    if arm > 0.5:
        u = a[1] - a[0]; t = (p - a[0]) @ u / (u @ u)
        if t > 1:
            u2 = a[2] - a[1]; t = 1 + max(0, (p - a[1]) @ u2 / (u2 @ u2))
        cl[i] = [2, t, 0, s]
    else:
        t = (hipL[1] - y) / (hipL[1] - kneL[1])
        if t < 0:
            t = -(y - hipL[1]) / (neck[1] - hipL[1])
        elif t > 1:
            t = 1 + (kneL[1] - y) / (kneL[1] - ankL[1])
        f = np.clip(t, 0, 1); cx = hipL[2] + (kneL[2] - hipL[2]) * f; cz = (abs(hipL[0]) + (kz - abs(hipL[0])) * f) * s
        cl[i] = [1 if leg > 0.5 else 0, t, np.arctan2((p[2] - cz) * s, p[0] - cx), s]

JN = ['pelvis', 'neck', 'head', 'head-2', 'jaw', 'spine-1', 'spine-2', 'spine-3', 'spine-4', 'mouth']
for s in 'lr':
    JN += [f'{s}-{x}' for x in ('clavicle', 'scapula', 'shoulder', 'elbow', 'hand', 'hand-2', 'hand-3', 'upper-leg', 'knee', 'ankle', 'foot-1', 'foot-2', 'eye')]
    JN += [f'{s}-finger-{a}-{b}' for a in range(1, 6) for b in range(1, 5)]
Jm = np.zeros((len(JN), NV))
for i, n in enumerate(JN):
    a, b = groups['joint-' + n][0]; Jm[i, a:b + 1] = 1 / (b - a + 1)
rename = lambda n: (OTHER[n[0]] + n[1:]) if n[:2] in ('l-', 'r-') else n

# --- Gravação ---------------------------------------------------------------------------------
blob = bytearray(); toc = {}
def trim(a):
    """Zera os bits finais do float: o arquivo comprime mais e a malha não muda."""
    x = np.asarray(a, np.float32).copy(); v = x.view(np.uint32); v &= 0xFFFFF000
    return x
def put(name, arr):
    arr = np.ascontiguousarray(arr); toc[name] = [len(blob), arr.nbytes]; blob.extend(arr.tobytes())
put('pos', trim(Pb)); put('bones', top.astype(np.int32)); put('weights', trim(tw))
put('rpos', R_pos.astype(np.int32)); put('uv', np.array([[u, 1 - v] for u, v in R_uv], np.float32))
put('cloth', trim(cl))
for n, (a, b, tri) in pr.items():
    t = np.array(tri).reshape(-1, 3)
    # O eixo X/Z trocado mantém a orientação; o Godot desenha a face no sentido horário.
    put('tri_' + n, t[:, [0, 2, 1]].astype(np.int32))
put('joints', trim(AX(Jm @ V)))
info = {'bones': BONES, 'joints': [rename(n) for n in JN], 'parts': {n: [a, b] for n, (a, b, _) in pr.items()}, 'morphs': {}, 'macros': [], 'expr': []}
tot = 0
def put_delta(tag, dt, eps=0.0012):
    global tot
    d = AX(ALL(dt))[used]; ids = np.where(np.abs(d).max(1) > eps)[0]
    put(tag + '.i', ids.astype(np.int32)); put(tag + '.d', trim(d[ids]))
    j = AX(Jm @ dt); put(tag + '.j', trim(j)); tot += len(ids)
    return len(ids)
for n, d in macro.items():
    put_delta('m:' + n, d); info['macros'].append(n)
for n, (a, b) in sorted(morphs.items()):
    c = [0, 0]
    if a is not None: c[0] = put_delta('-' + n, a)
    if b is not None: c[1] = put_delta('+' + n, b)
    info['morphs'][n] = c
for n, d in expr.items():
    put_delta('e:' + n, d, 0.0006); info['expr'].append(n)
info['toc'] = toc
h = json.dumps(info).encode()
raw = struct.pack('<4sI', b'NLH1', len(h)) + h
raw += b'\0' * (-len(raw) % 4) + bytes(blob)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
z = gzip.compress(raw, 9, mtime=0)
open(OUT, 'wb').write(z)
print('vértices', len(used), 'desenho', len(R_pos), {n: len(t) // 3 for n, (_, _, t) in pr.items()}, 'formas', len(morphs), 'deltas', tot, 'arquivo %.1f MB' % (len(z) / 1e6))
print(sorted(info['morphs']))
