"""Prende os cabelos do MakeHuman (CC0) à pele HM08 de Cidades Vivas e prepara os fios do rosto.

    godot --headless --path . -- --tool=check_makehuman --pele=/tmp/pele.json
    python3 tools/content/makehuman_pecas.py /tmp/pele.json /tmp/mh /tmp/mh/pacote

A segunda pasta tem base.obj e os alvos *-male-young.target; a terceira é o pacote
makehuman_system_assets_cc0 aberto (pastas hair, eyebrows, teeth e tongue; ver docs/ESTILO.md).
Requer NumPy, SciPy, Pillow e fast-simplification.

Cada peça do pacote vem presa à malha HM08 original (arquivo .mhclo). Aqui ela é
montada sobre a pessoa neutra, levada para o espaço do jogo e presa de novo aos
quatro vértices de pele mais próximos, com a sobra guardada em `rest`. No jogo,
`scripts/actors/body/hm08_parts.gd` refaz a conta com a pele de cada morador, e
a peça acompanha o formato da cabeça, a idade e a animação.

Sai `assets/characters/hm08_pecas.tres` e uma textura por camada em
`assets/textures/gente/fios/` (luminância e transparência: a cor é a do cabelo de
cada pessoa). Depois dos cabelos vem uma camada com quatro desenhos de sobrancelha
do acervo, que o shader aplica na pele (`brow_boxes` diz onde está cada um), e uma
de cílios desenhada aqui mesmo: de cima na metade superior, de baixo na inferior,
com a raiz no meio. Dentes e língua saem como peças lisas, reduzidas, com a cor da
textura original gravada por vértice.
"""
import json
import re
import sys
from pathlib import Path

import fast_simplification
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/characters/hm08_pecas.tres"
TEXTURES = ROOT / "assets/textures/gente/fios"
SIZE = 1024
BASE = 13380
HEAD_BONE = 4
JAW_BONE = 19
# vértices auxiliares do base.obj a que o acervo prende os dentes de baixo e a língua
LOWER_TEETH = (14992, 15059)
TONGUE = (13380, 13605)
FACE_BONES = range(19, 28)
# vértices de pele em volta da boca que levam cada arcada
ANCHORS = 24

HAIR = ["afro01", "bob01", "bob02", "braid01", "long01", "ponytail01", "short01", "short02", "short03", "short04"]
# da mais fina à mais cheia
BROWS = ["eyebrow005", "eyebrow001", "eyebrow012", "eyebrow009"]


def read_base(folder):
    verts = [[float(x) for x in line.split()[1:4]]
             for line in (folder / "base.obj").read_text().splitlines() if line.startswith("v ")]
    v = np.array(verts)
    for origin in ("african", "asian", "caucasian"):
        t = np.loadtxt(folder / f"{origin}-male-young.target")
        v[t[:, 0].astype(int)] += t[:, 1:] / 3
    return v


def read_proxy(path, base):
    """Vértices da peça sobre a malha `base`, pela regra do .mhclo (três vértices, pesos e sobra)."""
    scale, rows, obj, reading = {}, [], None, False
    for line in path.read_text(errors="replace").splitlines():
        w = line.split()
        if not w or w[0].startswith("#"):
            continue
        if w[0] == "verts":
            reading = True
        elif w[0] in ("x_scale", "y_scale", "z_scale"):
            scale["xyz".index(w[0][0])] = (int(w[1]), int(w[2]), float(w[3]))
        elif w[0] == "obj_file":
            obj = path.parent / w[1]
        elif reading and len(w) == 9 and w[0].isdigit():
            rows.append([float(x) for x in w])
        elif reading and len(w) == 1 and w[0].isdigit():
            rows.append([float(w[0])] * 3 + [1, 0, 0, 0, 0, 0])
    rows = np.array(rows)
    ids = rows[:, :3].astype(int)
    offset = rows[:, 6:9].copy()
    for axis, (a, b, size) in scale.items():
        offset[:, axis] *= abs(base[a, axis] - base[b, axis]) / size
    return np.einsum("ij,ijk->ik", rows[:, 3:6], base[ids]) + offset, obj, ids.max(axis=1) >= BASE, ids[:, 0]


def read_obj(path):
    coords, faces = [], []
    for line in path.read_text(errors="replace").splitlines():
        if line.startswith("vt "):
            coords.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("f "):
            faces.append([[int(i) - 1 for i in c.split("/")[:2]] for c in line.split()[1:]])
    return np.array(coords), faces


def resource_array(text, name, kind=float):
    data = re.search(rf"metadata/{name} = Packed\w+\(([^)]*)\)", text).group(1)
    return np.array([kind(x) for x in data.split(",")])


def texture(source, cell=None):
    """Luminância em volta de 0,5 (a cor vem da pessoa) e transparência."""
    image = Image.open(source).convert("RGBA")
    data = np.asarray(image, dtype=np.float32) / 255
    alpha = data[..., 3]
    light = data[..., :3] @ [.3, .59, .11]
    mean = float(np.average(light, weights=np.maximum(alpha, .001)))
    # Desenho todo preto (sobrancelhas): só o recorte interessa. Nos cabelos, o fio típico
    # (mediana) vale 0,5 e a curva guarda folga para o brilho pintado não estourar em 1.
    if mean > .03:
        typical = float(np.median(light[alpha > .5]))
        light = np.clip(.5 * (light / typical) ** .75, 0, 1)
    else:
        light = np.full_like(light, .5)
    # A luz dos fios vaza para a parte transparente: sem isso o filtro da textura
    # puxa preto para a borda de cada mecha.
    solid = (alpha > .5).astype(np.float32)
    spread = light * solid
    for sigma in (2, 6, 18):
        near = ndimage.gaussian_filter(solid, sigma)
        fill = ndimage.gaussian_filter(light * solid, sigma) / np.maximum(near, 1e-4)
        spread = np.where((solid < .5) & (near > .02) & (spread == 0), fill, spread)
    light = np.where(solid > .5, light, np.where(spread > 0, spread, .5))
    out = Image.fromarray((np.dstack([light, alpha]) * 255 + .5).astype(np.uint8), "LA")
    side = SIZE // (cell[2] if cell else 1)
    return out.resize((side, side), Image.LANCZOS)


def eye(source, side=256):
    """Olho do acervo como detalhe: RGB = branco do olho com as veias, em volta de 0,5 (a cor
    de base é do shader); A = desenho das fibras da íris, em volta de 0,5 (a cor é a da pessoa).
    O centro da imagem é o centro da íris e a borda dela fica a 0,47 do raio."""
    data = np.asarray(Image.open(source).convert("RGB"), dtype=np.float32) / 255
    light = data @ [.3, .59, .11]
    # Dos dois olhos pintados, o de cima: a íris é a mancha escura dessa parte da imagem.
    marks, count = ndimage.label(light < .25)
    spots = [np.nonzero(marks == k + 1) for k in range(count)]
    spots = [s for s in spots if len(s[0]) > light.size // 400]
    rows, cols = min(spots, key=lambda s: s[0].mean())
    center = np.array([cols.mean(), rows.mean()])
    radius = (np.ptp(cols) + np.ptp(rows)) / 4
    reach = radius / .47
    grid = (np.indices((side, side))[::-1].transpose(1, 2, 0) + .5) / side * 2 - 1
    # v cresce para cima no olho do jogo
    grid[..., 1] *= -1
    at = center + grid * reach * [1, -1]
    sample = [ndimage.map_coordinates(data[..., k], [at[..., 1], at[..., 0]], order=1, mode="nearest") for k in range(3)]
    color = np.dstack(sample)
    r = np.linalg.norm(grid, axis=-1)
    white = np.median(color[(r > .6) & (r < .85)], axis=0)
    fibers = color @ [.3, .59, .11]
    fibers = fibers / np.median(fibers[(r > .22) & (r < .4)]) * .5
    out = np.dstack([np.clip(color / white * .5, 0, 1), np.clip(fibers, 0, 1)])
    return Image.fromarray((out * 255 + .5).astype(np.uint8), "RGBA")


def brow_box(image, cell):
    """Onde está uma das duas sobrancelhas do desenho, na camada: [u de dentro, v de cima, u da ponta, v de baixo]."""
    alpha = np.asarray(image, dtype=np.float32)[..., 1] / 255
    marks, count = ndimage.label(ndimage.gaussian_filter(alpha, 3) > .04)
    sizes = ndimage.sum(alpha, marks, range(1, count + 1))
    boxes = ndimage.find_objects(marks)
    first = min(np.argsort(sizes)[-2:], key=lambda k: boxes[k][0].start)
    rows, cols = boxes[first]
    part = alpha[rows, cols]
    third = part.shape[1] // 3
    x0, x1 = cols.start - 3, cols.stop + 3
    if part[:, :third].sum() < part[:, -third:].sum():
        x0, x1 = x1, x0
    side = image.size[0]
    return [(cell[0] + x0 / side) / cell[2], (cell[1] + (rows.start - 3) / side) / cell[2],
            (cell[0] + x1 / side) / cell[2], (cell[1] + (rows.stop + 3) / side) / cell[2]]


def lashes():
    """Cílios desenhados fio a fio (próprios do jogo): raiz na linha do meio, pontas para as bordas."""
    big = SIZE * 2
    image = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(image)
    rng = np.random.default_rng(7)
    for upper, count in ((True, 150), (False, 70)):
        way = -1 if upper else 1
        for k in range(count):
            # tufos de dois ou três fios que se encontram na ponta
            x = (k + rng.uniform(-.3, .3)) / count * big
            lean = (x / big - .35) * .16 * big + rng.normal(0, .012 * big)
            length = big * .5 * rng.uniform(.5, .97) * (1 if upper else .7)
            bend = rng.normal(0, .02 * big)
            points = []
            for t in np.linspace(0, 1, 14):
                points.append((x + lean * t + bend * np.sin(np.pi * t), big / 2 + way * length * t))
            for a, b, t in zip(points, points[1:], np.linspace(0, 1, 13)):
                draw.line([a, b], fill=255, width=max(1, int(round((1 - t) * (9 if upper else 6) + 1.5))))
    draw.rectangle([0, big // 2 - 10, big, big // 2 + 10], fill=255)
    alpha = image.resize((SIZE, SIZE), Image.LANCZOS)
    return Image.merge("LA", [Image.new("L", (SIZE, SIZE), 128), alpha])


def main():
    ref = json.loads(Path(sys.argv[1]).read_text())
    folder, pack = Path(sys.argv[2]), Path(sys.argv[3])
    skin = np.array(ref["xyz"])
    base = read_base(folder)
    saved = (ROOT / "assets/characters/hm08.tres").read_text()
    parts = resource_array(saved, "parts", int)[:BASE]
    bones = resource_array(saved, "bones", int).reshape(-1, 4)[:BASE]
    weights = resource_array(saved, "weights").reshape(-1, 4)[:BASE]
    strongest = bones[np.arange(BASE), weights.argmax(axis=1)]
    # Cabeça, pescoço e tronco: braços e pernas ficam fora, o repouso deles é outro no jogo.
    pool = np.flatnonzero((parts <= 1) & np.isin(strongest, [0, 1, 2, 3, 4, 5, 9, *FACE_BONES]))
    to_game = RBFInterpolator(base[pool[::2]], skin[pool[::2]], neighbors=64, smoothing=1e-4)
    check = np.linalg.norm(to_game(base[pool[1::2]]) - skin[pool[1::2]], axis=1)
    print("erro do mapa para o jogo (mm): médio %.2f, 99%% %.2f, máx. %.2f" % (
        check.mean() * 1000, np.percentile(check, 99) * 1000, check.max() * 1000))
    assert np.percentile(check, 99) < .004
    tree = cKDTree(skin[pool])
    dense = np.zeros((BASE, 60))
    for k in range(4):
        dense[np.arange(BASE), bones[:, k]] += weights[:, k]

    lines = ['[gd_resource type="Resource" format=3]', '', '[resource]']

    def add(name, kind, data):
        if kind in ("Int32", "Byte"):
            values = ", ".join(str(x) for x in np.asarray(data).astype(np.int32).ravel())
        else:
            values = ", ".join(f"{x:.6g}" for x in np.asarray(data).ravel())
        lines.append(f"metadata/{name} = Packed{kind}Array({values})")

    origin, hh = np.array(ref["origin"]), ref["hh"]

    def piece(name, mhclo, layer, drop=False):
        """`drop` tira o que o acervo prende aos vértices auxiliares de cabelo solto (o rabo)."""
        points, obj, loose, _ = read_proxy(mhclo, base)
        coords, faces = read_obj(obj)
        gone = loose if drop else np.zeros(len(points), dtype=bool)
        # um vértice por par (posição, coordenada de textura)
        pair, source, uv, tris = {}, [], [], []
        for face in faces:
            if any(gone[v] for v, _ in face):
                continue
            ids = []
            for v, t in face:
                if (v, t) not in pair:
                    pair[(v, t)] = len(source)
                    source.append(v)
                    uv.append(coords[t])
                ids.append(pair[(v, t)])
            for k in range(1, len(ids) - 1):
                tris.append([ids[0], ids[k + 1], ids[k]])
        source, uv, tris = np.array(source), np.array(uv), np.array(tris)
        if drop:
            used = np.unique(tris)
            source, uv = source[used], uv[used]
            tris = np.searchsorted(used, tris)
        uv = uv * [1, -1] + [0, 1]
        game = to_game(points)[source]
        dist, near = tree.query(game, k=4)
        near = pool[near]
        mix = 1 / (dist * dist + 1e-6)
        mix /= mix.sum(axis=1, keepdims=True)
        rest = game - np.einsum("ij,ijk->ik", mix, skin[near])
        head = (mix * (parts[near] == 1)).sum(axis=1)
        w = np.einsum("ij,ijk->ik", mix, dense[near])
        # Cabelo não acompanha boca, pálpebra nem sobrancelha: tudo isso vira cabeça.
        w[:, HEAD_BONE] += w[:, list(FACE_BONES)].sum(axis=1)
        w[:, list(FACE_BONES)] = 0
        b = np.argsort(-w, axis=1)[:, :4]
        w = np.take_along_axis(w, b, axis=1)
        w /= w.sum(axis=1, keepdims=True)

        def lod(ratio):
            if len(tris) < 400:
                return tris
            _, _, collapse = fast_simplification.simplify(game, tris, target_reduction=ratio, return_collapses=True)
            remap = np.arange(len(game))
            for keep, drop in reversed(collapse):
                remap[drop] = remap[keep]
            out = remap[tris]
            return out[(out[:, 0] != out[:, 1]) & (out[:, 0] != out[:, 2]) & (out[:, 1] != out[:, 2])]

        add(f"{name}_ids", "Int32", near)
        add(f"{name}_mix", "Float32", mix)
        add(f"{name}_rest", "Vector3", rest)
        add(f"{name}_head", "Float32", head)
        add(f"{name}_bones", "Int32", b)
        add(f"{name}_weights", "Float32", w)
        add(f"{name}_uv", "Vector2", uv)
        # Franja: some aos poucos antes de cobrir os olhos (o shader multiplica o recorte por isto).
        local = (game - origin) / hh
        front = np.clip((local[:, 2] - .1) / .1, 0, 1) * (1 - np.clip((np.abs(local[:, 0]) - .2) / .07, 0, 1))
        fade = 1 - front * (1 - np.clip((local[:, 1] - .575) / .07, 0, 1))
        add(f"{name}_fade", "Float32", fade)
        levels = [tris, lod(.5), lod(.8)]
        for k, level in enumerate(levels):
            add(f"{name}_tris{k}", "Int32", level)
        lines.append(f"metadata/{name}_layer = {layer}")
        print(name, len(source), [len(x) for x in levels], "sobra máx.", np.abs(rest).max().round(3))

    mouth = {}

    def solid(name, mhclo, image, reduction, depth=None, drop=0.0, dim=1.0):
        """Peça lisa de dentro da boca: cor por vértice, mandíbula ou cabeça por osso.

        A malha é reduzida com os vértices unidos (um por posição): cortada nas emendas
        da textura, a redução despedaçava os dentes. `depth` descarta o fundo da boca,
        que nunca aparece.
        """
        points, obj, _, anchor = read_proxy(mhclo, base)
        coords, faces = read_obj(obj)
        colors = np.asarray(Image.open(image).convert("RGB"), dtype=np.float32) / 255
        side = colors.shape[0]
        uv, tris = np.zeros((len(points), 2)), []
        for face in faces:
            ids = [v for v, _ in face]
            for v, t in face:
                uv[v] = coords[t]
            for k in range(1, len(ids) - 1):
                tris.append([ids[0], ids[k + 1], ids[k]])
        tris = np.array(tris)
        game = to_game(points)
        if depth is not None:
            front = game[:, 2].max() - depth
            tris = tris[(game[tris][:, :, 2] > front).any(axis=1)]
        source = np.unique(tris)
        tris = np.searchsorted(source, tris)
        uv, game = uv[source], game[source]
        if reduction > 0:
            _, _, collapse = fast_simplification.simplify(game, tris, target_reduction=reduction, return_collapses=True)
            remap = np.arange(len(game))
            for keep, drop in reversed(collapse):
                remap[drop] = remap[keep]
            tris = remap[tris]
            tris = tris[(tris[:, 0] != tris[:, 1]) & (tris[:, 0] != tris[:, 2]) & (tris[:, 1] != tris[:, 2])]
            used = np.unique(tris)
            source, uv, game = source[used], uv[used], game[used]
            tris = np.searchsorted(used, tris)
        lower = ((anchor[source] >= LOWER_TEETH[0]) & (anchor[source] <= LOWER_TEETH[1])) | (
            (anchor[source] >= TONGUE[0]) & (anchor[source] <= TONGUE[1]))
        # Peça rígida: cada arcada segue o meio da boca da pessoa (média dos vértices de pele
        # em volta), sem deformar. Presa vértice a vértice, a arcada entortava com os lábios.
        anchors, rest = np.zeros((2, ANCHORS), dtype=int), np.zeros_like(game)
        for group in (0, 1):
            pick = lower == bool(group)
            if pick.any():
                _, near = tree.query(game[pick].mean(axis=0), k=ANCHORS)
                anchors[group] = pool[near]
                rest[pick] = game[pick] - skin[anchors[group]].mean(axis=0)
        # No acervo o gume dos incisivos de cima fica 1 mm acima da linha dos lábios e some
        # atrás do lábio; um pouco mais baixo, ele aparece quando a pessoa fala.
        rest[~lower, 1] -= drop
        bone = np.where(lower, JAW_BONE, HEAD_BONE)
        pixel = np.clip((uv * [1, -1] + [0, 1]) * side, 0, side - 1).astype(int)
        tint = colors[pixel[:, 1], pixel[:, 0]]
        # Esmalte: a textura do acervo é cinza e, só com a luz do céu, o dente saía azulado.
        light = tint @ [.3, .59, .11]
        enamel = (tint.max(axis=1) - tint.min(axis=1) < .1) & (light > .35)
        tint[enamel] = np.clip(light[enamel, None] * 1.3, 0, 1) * [1, .93, .8]
        # Sombra da boca fechada em volta: escurece da frente para o fundo.
        lips = mouth.setdefault("front", float(game[:, 2].max()))
        tint = tint * np.clip(1 - (lips - game[:, 2]) / .05, .3, 1)[:, None] * dim
        # frente horária: a normal de fora é (c - a) x (b - a)
        normal = np.zeros_like(game)
        face_n = np.cross(game[tris[:, 2]] - game[tris[:, 0]], game[tris[:, 1]] - game[tris[:, 0]])
        for k in range(3):
            np.add.at(normal, tris[:, k], face_n)
        normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
        add(f"{name}_anchors", "Int32", anchors)
        add(f"{name}_rest", "Vector3", rest)
        add(f"{name}_bone", "Int32", bone)
        add(f"{name}_tint", "Vector3", tint)
        add(f"{name}_normal", "Vector3", normal)
        add(f"{name}_tris", "Int32", tris)
        print(name, len(source), len(tris), "mandíbula", int(lower.sum()), "cor média", tint.mean(axis=0).round(2))

    solid("dentes", pack / "teeth/teeth_base/teeth_base.mhclo", pack / "teeth/teeth_base/teeth.png", 0, depth=.03, drop=.0025)
    solid("lingua", pack / "tongue/tongue01/tongue01.mhclo", pack / "tongue/tongue01/tongue01_diffuse.png", .3, dim=.72)

    TEXTURES.mkdir(parents=True, exist_ok=True)
    eye(pack / "eyes/materials/brown_eye.png").save(TEXTURES.parent / "olho.png")
    layer = 0
    for name in HAIR:
        mhclo = pack / "hair" / name / f"{name}.mhclo"
        source = next(p for p in mhclo.parent.glob("*diffuse.png"))
        texture(source).save(TEXTURES / f"fios_{layer}.png")
        piece(name, mhclo, layer)
        if name == "ponytail01":
            # Coque: o mesmo cabelo puxado para trás, sem o rabo (o nó é montado pelo jogo).
            piece("coque01", mhclo, layer, drop=True)
        layer += 1
    sheet = Image.new("LA", (SIZE, SIZE), (128, 0))
    boxes = []
    for k, asset in enumerate(BROWS):
        cell = (k % 2, k // 2, 2)
        drawing = texture(pack / "eyebrows" / asset / f"{asset}.png", cell)
        sheet.paste(drawing, (cell[0] * SIZE // 2, cell[1] * SIZE // 2))
        boxes.append(brow_box(drawing, cell))
    sheet.save(TEXTURES / f"fios_{layer}.png")
    add("brow_boxes", "Float32", np.array(boxes))
    lines.append(f"metadata/brow_layer = {layer}")
    lashes().save(TEXTURES / f"fios_{layer + 1}.png")
    lines.append(f"metadata/lash_layer = {layer + 1}")
    lines.append(f"metadata/layers = {layer + 2}")
    OUT.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
