"""Transfere a malha HM08 CC0 para o esqueleto e o molde de roupas de Cidades Vivas.

Usa NumPy, SciPy e fast-simplification. Recebe o JSON de referência exportado por
check_makehuman, a pasta de fontes HM08 e o caminho de destino (ver docs/ESTILO.md).
A ordem dos vértices e os quadriláteros do grupo body do OBJ são preservados, só
triangulados no sentido horário do Godot. Os LODs só fazem colapsos de aresta.
"""
from pathlib import Path
import json
import sys

import fast_simplification
import numpy as np
from scipy import sparse
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

from makehuman import frame

ref = json.loads(Path(sys.argv[1]).read_text())
folder = Path(sys.argv[2])
out = Path(sys.argv[3])
verts, groups = [], {}
for line in (folder / "base.obj").read_text().splitlines():
    if line.startswith("v "):
        verts.append([float(x) for x in line.split()[1:]])
    elif line.startswith("g "):
        group = groups.setdefault(line[2:], [])
    elif line.startswith("f "):
        group.extend(int(x.split("/")[0]) - 1 for x in line.split()[1:])
v = np.asarray(verts)
for origin in ("african", "asian", "caucasian"):
    t = np.loadtxt(folder / f"{origin}-male-young.target")
    v[t[:, 0].astype(int)] += t[:, 1:] / 3
src = {k[6:]: v[np.unique(ids)].mean(axis=0)
       for k, ids in groups.items() if k.startswith("joint-")}
quad = np.array(groups["body"]).reshape(-1, 4)
v = v[:quad.max() + 1]
assert len(v) == 13380 and len(quad) == 13378
faces = quad[:, [0, 2, 1, 0, 3, 2]].reshape(-1, 3)
rig = json.loads((folder / "default_weights.mhw").read_text())
assert rig["license"] == "CC0"
count = len(v)
xyz = np.array(ref["xyz"])
joints = np.array(ref["joints"])
nbody = ref["torso"]
hh = ref["hh"]
chin = ref["chin"]
weights = np.zeros((count, 60))
for name, data in rig["weights"].items():
    side = int(name.endswith(".R"))
    tag = name.split(".")[0]
    delta = side * 4
    if tag.startswith("finger"):
        digit, part = map(int, tag[6:].split("-"))
        bone = 30 + 15 * side + 3 * (digit - 1) + part - 1
    else:
        bone = next((i for key, i in [
            ("neck", 3), ("spine01", 2), ("spine02", 2), ("spine", 1), ("breast", 2),
            ("pelvis", 0), ("root", 0), ("jaw", 19), ("clavicle", 5 + delta),
            ("shoulder", 5 + delta), ("upperarm", 6 + delta), ("lowerarm", 7 + delta),
            ("wrist", 8 + delta), ("metacarpal", 8 + delta), ("upperleg", 13 + 3 * side),
            ("lowerleg", 14 + 3 * side), ("foot", 15 + 3 * side), ("toe", 28 + side)
        ] if tag.startswith(key)), 4)
    pairs = np.array(data)
    if not pairs.size:
        continue
    pairs = pairs[pairs[:, 0] < count]
    ids = pairs[:, 0].astype(int)
    weights[ids, bone] += pairs[:, 1]
weights /= np.maximum(weights.sum(axis=1, keepdims=True), .00001)


def segment(a, b, c, d):
    """Repouso do osso no HM08 e no jogo. Preserva o raio no plano perpendicular."""
    t = (v - a) @ (b - a) / np.dot(b - a, b - a)
    return c + (v - a) @ frame(a, b).T @ frame(c, d) * .098 + t[:, None] * (d - c)


# Repouso original de braços abertos para braços baixos. Mantém os detalhes do rosto,
# das mãos e dos pés do modelo original, inclusive o lado interno das pálpebras.
core = v * .098
core[:, 1] = joints[13, 1] + (v[:, 1] - src["l-upper-leg"][1]) * .101
core[:, 2] -= .018
shape = np.zeros_like(v)
shape += core * weights[:, [0, 1, 2, 3, 5, 9]].sum(axis=1)[:, None]
head = np.copy(v)
key = [*v[[747, 523, 5072, 5054], 1], src["l-eye"][1], v[:, 1].max()]
head[:, 0] *= joints[20, 0] / src["l-eye"][0]
head[:, 1] = chin + np.interp(v[:, 1], key, [0, .212, .3, .355, .498, 1]) * hh
head[:, 1] += np.minimum(v[:, 1] - key[0], 0) * .1
head[:, 2] = (v[:, 2] - src["l-eye"][2]) * .099 + joints[20, 2]
shape += head * (weights[:, 4] + weights[:, 19])[:, None]
for side, mark in enumerate(["l-", "r-"]):
    for base, names in [(6 + 4 * side, ("shoulder", "elbow", "hand")),
                        (13 + 3 * side, ("upper-leg", "knee", "ankle"))]:
        for k in range(2):
            a, b = src[mark + names[k]], src[mark + names[k + 1]]
            i = base + k
            shape += segment(a, b, joints[i], joints[i+1]) * weights[:, i, None]
    wrist, finger = 8 + side * 4, 30 + side * 15
    a = [src[mark + "hand"]]
    b = [joints[wrist]]
    for j in range(5):
        for k in range(4):
            a.append(src[f"{mark}finger-{j+1}-{k+1}"])
            index = finger + 3*j + min(k, 2)
            pt = joints[index]
            if k == 3:
                pt = pt + .76 * (pt - joints[index-1])
            b.append(pt)
    hand = RBFInterpolator(np.array(a), np.array(b), smoothing=.016)(v)
    shape += hand * (weights[:, wrist] + weights[:, finger:finger+15].sum(axis=1))[:, None]
    ankle = 15 + 3*side
    foot = (v - src[mark+"ankle"]) * [.076, .091, .088] + joints[ankle]
    foot[:, 1] = np.maximum(foot[:, 1], .002)
    shape += foot * (weights[:, ankle] + weights[:, 28+side])[:, None]

# Os moldes não são renderizados. Só orientam as variações por idade, genes, roupas e pose.
parts = np.zeros(count, dtype=int)
parts[(weights[:, 4] + weights[:, 19]) > .35] = 1
parts[weights[:, [8,12]].sum(axis=1) + weights[:, 30:].sum(axis=1) > .52] = 2
parts[weights[:, [15,18,28,29]].sum(axis=1) > .45] = 3
controls = np.vstack([xyz, joints])
ids = np.zeros((count, 3), dtype=int)
mix = np.zeros((count, 3))


def bind(sel, pool):
    if not np.any(sel):
        return
    pool = np.array(pool)
    d, idx = cKDTree(controls[pool]).query(shape[sel], k=3)
    ids[sel] = pool[idx]
    w = 1 / (d*d + .00001)
    mix[sel] = w / w.sum(axis=1)[:, None]


# O molde dos braços fica próximo ao tórax. Separa por região anatômica para não
# amarrar o cotovelo à cintura nem uma coxa à outra.
native = np.array(ref["bones"]).reshape(-1, 4)
native_w = np.array(ref["weights"]).reshape(-1, 4)
strongest = native[np.arange(len(native)), native_w.argmax(axis=1)]
labels = np.argmax(weights, axis=1)
for i in range(19):
    sel = (parts == 0) & (labels == i)
    near = [0,1,2,3,5,9,13,16]
    for group in ([6,7,8], [10,11,12], [13,14,15], [16,17,18]):
        if i in group:
            near = group + ([0,1] if group[0] >= 13 else [group[0]-1])
    bind(sel, np.flatnonzero(np.isin(strongest[:nbody], near)))
bind(parts == 1, np.arange(nbody, len(xyz)))
for side in range(2):
    fingers = np.arange(30+side*15, 45+side*15)
    sx = (v[:, 0] > 0) == (side == 0)
    bind((parts == 2) & sx, len(xyz) + np.r_[8+side*4, fingers])
    bind((parts == 3) & sx, len(xyz) + np.array([15+side*3,28+side,14+side*3]))
assert np.allclose(mix.sum(axis=1), 1)

# Ajuste suave ao molde da costura, com as malhas de roupa preservadas por fora.
edges = np.vstack([quad[:, [k, (k+1) % 4]] for k in range(4)])
adj = sparse.csr_matrix((np.ones(len(edges)), edges.T), shape=(count,count))
adj = sparse.diags(1 / np.maximum(np.array(adj.sum(axis=1)).ravel(),1)) @ adj
fitted = np.einsum("ij,ijk->ik",mix, controls[ids])
offset = np.where((parts == 0)[:, None], fitted - shape, 0)
for _ in range(6):
    offset = adj @ offset * .67 + offset * .33
shape += offset
sel = parts == 0
shape[sel] = .55 * fitted[sel] + .45 * shape[sel]
for _ in range(2):
    shape[sel] = .66 * shape[sel] + .34 * (adj @ shape)[sel]
# O vestuário usa os pesos do molde de cada zona. Copiá-los sobre a HM08 evita que
# manga e braço se separem durante a animação. Falanges conservam seus pesos originais.
local = np.zeros((len(controls), 60))
for k in range(4):
    local[np.arange(len(native)), native[:, k]] += native_w[:, k]
transferred = np.einsum("ij,ijk->ik",mix,local[ids])
weights[parts <= 1] = transferred[parts <= 1]
bones = np.argsort(-weights,axis=1)[:, :4]
weights = np.take_along_axis(weights,bones,axis=1)
weights /= weights.sum(axis=1,keepdims=True)
assert np.isfinite(weights).all()

# Para cada colapso do simplificador guardamos o índice sobrevivente original. Assim
# todos os níveis compartilham exatamente os mesmos ossos, atributos e vértices.
def lod(ratio):
    _, _, collapse = fast_simplification.simplify(v,faces,target_reduction=ratio,return_collapses=True)
    remap = np.arange(count)
    for keep, drop in reversed(collapse):
        remap[drop] = remap[keep]
    result = remap[faces]
    return result[(result[:, 0] != result[:, 1]) & (result[:, 0] != result[:, 2]) & (result[:, 1] != result[:, 2])]


lines = ['[gd_resource type="Resource" format=3]', '', '[resource]']
def add(name,kind,data):
    values = ", ".join(str(x) for x in data.astype(np.int32).ravel()) if kind in ("Int32","Byte") else ", ".join(f"{x:.7g}" for x in data.ravel())
    lines.append(f"metadata/{name} = Packed{kind}Array({values})")


add("ids","Int32",ids)
add("mix","Vector3",mix)
add("rest","Vector3",shape - fitted)
add("parts","Byte",parts)
add("bones","Int32",bones)
add("weights","Float32",weights)
for level,indices in enumerate((faces,lod(.56),lod(.84))):
    mask = parts[indices]
    fixed = (mask != 0).all(axis=1)
    feet = (mask == 3).all(axis=1)
    add(f"fixed{level}","Int32",indices[fixed & ~feet])
    add(f"feet{level}","Int32",indices[feet])
    add(f"body{level}","Int32",indices[~fixed])
    print(level, len(indices), np.bincount(parts), shape.min(axis=0), shape.max(axis=0))
out.write_text("\n".join(lines) + "\n")
