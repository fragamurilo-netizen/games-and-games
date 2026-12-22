"""Prepara as texturas de pele do MakeHuman (CC0) para os moradores de Cidades Vivas.

    godot --headless --path . -- --tool=check_makehuman --pele=/tmp/pele.json
    python3 tools/content/makehuman_pele.py /tmp/pele.json /tmp/mh /tmp/mh/pacote/skins

A segunda pasta tem o base.obj; a terceira, as pastas de pele do pacote
makehuman_system_assets_cc0 (ver docs/ESTILO.md). Requer NumPy, SciPy e Pillow.

Cada pessoa do jogo tem a sua cor de pele. A textura entra só como variação em
volta dessa cor: gravamos textura / tom médio * 0,5 e o shader multiplica a cor
da pessoa por isso. Saem oito camadas (clara e escura, mulher e homem, jovem e
idosa) em dois arquivos cada: o corpo inteiro em 1024 e o recorte da cabeça na
resolução original. O cabelo pintado no couro cabeludo e a sombra da região
íntima são apagados aqui: cabelo, barba e roupa de baixo são do jogo.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage, sparse

from makehuman import head_rect

OUT = Path(__file__).resolve().parents[2] / "assets/textures/gente/pele"
SIZE = 2048
# camada = tom * 2 + sexo (+ 4 para a pele idosa)
LAYERS = [
    "young_caucasian_female/young_lightskinned_female_diffuse",
    "young_caucasian_male/young_lightskinned_male_diffuse",
    "young_african_female/young_darkskinned_female_diffuse",
    "young_african_male/young_darkskinned_male_diffuse",
    "old_caucasian_female/old_lightskinned_female_diffuse",
    "old_caucasian_male/old_lightskinned_male_diffuse",
    "old_african_female/old_darkskinned_female_diffuse",
    "old_african_male/old_darkskinned_male_diffuse",
]


def hairline(angle):
    """Raiz do cabelo da pessoa de referência, com folga (a mesma tabela do shader)."""
    pts = [(0, .75), (.38, .74), (.8, .66), (1.1, .58), (1.21, .47), (1.32, .44), (1.42, .57),
           (1.78, .59), (2.15, .4), (2.6, .3), (3.15, .29)]
    xs, ys = zip(*pts)
    return np.interp(angle, xs, ys)


def read_obj(path):
    verts, coords, quads, quads_uv = [], [], [], []
    body = False
    for line in path.read_text().splitlines():
        if line.startswith("v "):
            verts.append([float(x) for x in line.split()[1:]])
        elif line.startswith("vt "):
            coords.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("g "):
            body = line[2:].strip() == "body"
        elif line.startswith("f ") and body:
            corners = [x.split("/") for x in line.split()[1:]]
            quads.append([int(c[0]) - 1 for c in corners])
            quads_uv.append([int(c[1]) - 1 for c in corners])
    return np.array(verts), np.array(coords), np.array(quads), np.array(quads_uv)


def raster(quads_uv, coords, values):
    """Máscara 0..1 na textura: cada face pintada com o seu valor."""
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    pixels = coords * [SIZE, -SIZE] + [0, SIZE]
    for face, value in zip(quads_uv, values):
        if value > 0:
            draw.polygon([tuple(p) for p in pixels[face]], fill=int(255 * value))
    return np.asarray(image, dtype=np.float32) / 255


def fill(image, hole, valid):
    """Tapa `hole` com a pele em volta, do detalhe largo para o fino (em um quarto do tamanho).

    Só entra como fonte a pele da mesma ilha (`valid`) que não seja pelo escuro.
    """
    low, high = image.min(axis=-1), image.max(axis=-1)
    keep = np.clip(valid - hole, 0, 1) * ((low > .36) & (high < .8) & (high < 1.3 * low))
    small = np.stack([ndimage.zoom(image[..., c] * keep, .25, order=1) for c in range(3)], axis=-1)
    weight = ndimage.zoom(keep, .25, order=1)
    out = np.zeros_like(small)
    done = np.zeros_like(weight)
    for sigma in (3, 8, 20, 50, 120):
        blur = np.stack([ndimage.gaussian_filter(small[..., c], sigma) for c in range(3)], axis=-1)
        w = ndimage.gaussian_filter(weight, sigma)
        ok = (w > .02) & (done < .5)
        out[ok] = blur[ok] / w[ok][:, None]
        done[ok] = 1
    out[done < .5] = .5
    for sigma in (2, 2):
        out = np.stack([ndimage.gaussian_filter(out[..., c], sigma) for c in range(3)], axis=-1)
    big = np.stack([ndimage.zoom(out[..., c], 4, order=1) for c in range(3)], axis=-1)
    return image * (1 - hole[..., None]) + big * hole[..., None]


def segment(points, a, b):
    """Distância de cada ponto ao osso a-b e a posição ao longo dele (0 em a, 1 em b)."""
    way = b - a
    along = np.clip((points - a) @ way / (way @ way), 0, 1)
    return np.linalg.norm(points - (a + along[:, None] * way), axis=1), along


def ramp(x, start, end):
    return np.clip((x - start) / (end - start), 0, 1)


def body_hair(ref, skin, coords, quads, quads_uv, body):
    """Onde nascem os pelos do corpo, na textura do corpo: R = braços e pernas, G = peito e
    linha da barriga (o jogo só usa em homem adulto), B = direção em que o pelo deita
    (ângulo / pi, no espaço da textura). Nada abaixo do umbigo no tronco nem no alto da coxa.
    """
    center = skin[quads].mean(axis=1)
    side = np.abs(center[:, 0])
    joints = np.array(ref["joints"])
    limbs = np.zeros(len(quads))
    mirror = center * [1, 1, 1]
    mirror[:, 0] = side
    # ossos do lado esquerdo da referência: ombro 6, cotovelo 7, pulso 8, quadril 13, joelho 14, tornozelo 15
    near, along = segment(mirror, joints[7], joints[8])
    limbs = np.maximum(limbs, (near < .055) * ramp(along, .02, .2) * (1 - ramp(along, .68, .96)))
    near, along = segment(mirror, joints[6], joints[7])
    limbs = np.maximum(limbs, .22 * (near < .06) * (side > .15) * ramp(along, .35, .6))
    near, along = segment(mirror, joints[14], joints[15])
    limbs = np.maximum(limbs, (near < .085) * ramp(along, .03, .16) * (1 - ramp(along, .78, .97)))
    near, along = segment(mirror, joints[13], joints[14])
    limbs = np.maximum(limbs, .45 * (near < .11) * ramp(along, .4, .62))
    front = center[:, 2] > .02
    chest = front * (1 - ramp(side, .05, .15) ** 2) * ramp(center[:, 1], 1.2, 1.26) * (1 - ramp(center[:, 1], 1.33, 1.38))
    line = .7 * front * (1 - ramp(side, .008, .035)) * ramp(center[:, 1], .99, 1.03) * (1 - ramp(center[:, 1], 1.18, 1.24))
    trunk = np.maximum(chest, line)
    # direção: o pelo deita para baixo ao longo do membro, isto é, contra o gradiente da altura
    pixels = coords * [1, -1] + [0, 1]
    angle = np.zeros(len(quads))
    for k, (face, face_uv) in enumerate(zip(quads, quads_uv)):
        if limbs[k] + trunk[k] <= 0:
            continue
        spread = pixels[face_uv] - pixels[face_uv].mean(axis=0)
        drop = skin[face][:, 1] - skin[face][:, 1].mean()
        slope = np.linalg.lstsq(spread, drop, rcond=None)[0]
        angle[k] = (np.arctan2(slope[1], slope[0]) % np.pi) / np.pi
    covered = raster(quads_uv, coords, body.astype(float))
    layers = []
    for values in (limbs * body, trunk * body):
        soft = ndimage.gaussian_filter(raster(quads_uv, coords, values), 7)
        layers.append(soft / np.maximum(ndimage.gaussian_filter(covered, 7), .05))
    lay = raster(quads_uv, coords, np.maximum(angle, 1 / 255) * ((limbs + trunk) > 0))
    nearest = ndimage.distance_transform_edt(lay == 0, return_distances=False, return_indices=True)
    layers.append(lay[tuple(nearest)])
    out = np.clip(np.dstack(layers), 0, 1)
    small = Image.fromarray((out * 255 + .5).astype(np.uint8)).resize((SIZE // 4, SIZE // 4), Image.BILINEAR)
    turn = Image.fromarray((out[..., 2] * 255 + .5).astype(np.uint8)).resize((SIZE // 4, SIZE // 4), Image.NEAREST)
    bands = list(small.split())
    bands[2] = turn
    Image.merge("RGB", bands).save(OUT.parent / "pelos.png")


def main():
    ref = json.loads(Path(sys.argv[1]).read_text())
    folder, skins = Path(sys.argv[2]), Path(sys.argv[3])
    _, coords, quads, quads_uv = read_obj(folder / "base.obj")
    skin = np.array(ref["xyz"])
    edges = np.vstack([quads_uv[:, [k, (k + 1) % 4]] for k in range(4)])
    _, island = sparse.csgraph.connected_components(
        sparse.csr_matrix((np.ones(len(edges)), edges.T), shape=(len(coords), len(coords))), directed=False)
    face_island = island[quads_uv[:, 0]]
    head_id = face_island[np.argmax(skin[quads].mean(axis=1)[:, 1])]
    torso_id = np.bincount(face_island).argmax()
    rect = head_rect(coords[island == head_id])
    box = np.round(rect * SIZE).astype(int)
    # --- máscaras pela posição de cada face na pessoa de referência
    center = skin[quads].mean(axis=1)
    local = (center - np.array(ref["origin"])) / ref["hh"]
    angle = np.arctan2(np.abs(local[:, 0]), local[:, 2])
    scalp = ((face_island == head_id) & (local[:, 1] > hairline(angle))).astype(float)
    height = ref["height"]
    groin = ((face_island == torso_id) & (np.abs(center[:, 0]) < .055 * height) & (center[:, 2] > -.02 * height)
             & (center[:, 1] > .44 * height) & (center[:, 1] < .545 * height)).astype(float)
    OUT.mkdir(parents=True, exist_ok=True)
    body_hair(ref, skin, coords, quads, quads_uv, face_island != head_id)
    if "--so-pelos" in sys.argv:
        return
    head = raster(quads_uv, coords, (face_island == head_id).astype(float))
    torso = raster(quads_uv, coords, (face_island == torso_id).astype(float))
    hole_scalp = ndimage.binary_dilation(raster(quads_uv, coords, scalp) > 0, iterations=14).astype(np.float32)
    hole_scalp = np.clip(ndimage.gaussian_filter(hole_scalp, 9) * 1.6, 0, 1)
    hole_groin = np.clip(ndimage.gaussian_filter(raster(quads_uv, coords, groin), 14) * 1.6, 0, 1)
    # Onde o cabelo pintado pode descer além da linha de referência: lados e nuca.
    hairy = ((face_island == head_id) & ((angle > 1.85) | ((angle > 1.0) & (local[:, 1] > .5)))).astype(float)
    hairy = ndimage.gaussian_filter(raster(quads_uv, coords, hairy), 4)
    tone = (torso > 0) & (hole_groin < .01)
    # Emenda do pescoço (a ilha da cabeça acaba na altura do queixo): a cabeça tem o seu
    # próprio tom médio e, perto da costura, é levada aos poucos ao tom do pescoço.
    chin = ref["chin"]
    low = center[:, 1] < chin + .025
    seam_head = raster(quads_uv, coords, ((face_island == head_id) & low).astype(float)) > 0
    seam_body = raster(quads_uv, coords, ((face_island == torso_id) & (center[:, 1] > chin - .035)).astype(float)) > 0
    blend = np.clip((chin + .06 - center[:, 1]) / .055, 0, 1) * (face_island == head_id)
    blend = ndimage.gaussian_filter(raster(quads_uv, coords, blend), 6)
    around = ndimage.binary_dilation(head > 0, iterations=12)
    OUT.mkdir(parents=True, exist_ok=True)
    for layer, name in enumerate(LAYERS):
        source = next(skins.glob(name + "*.png"))
        image = np.asarray(Image.open(source).convert("RGB").resize((SIZE, SIZE)), dtype=np.float32) / 255
        mean = np.median(image[tone], axis=0)
        ratio = image / mean * .5
        face = (head > 0) & (hole_scalp < .01) & (ratio.min(axis=-1) > .36)
        own = np.median(ratio[face], axis=0) / .5
        ratio[around] /= own
        gain = np.median(ratio[seam_body], axis=0) / np.median(ratio[seam_head], axis=0)
        ratio *= 1 + (gain - 1) * blend[..., None]
        # Barba e pelo grisalho sobre pele escura sairiam azulados na divisão pelo
        # tom médio: nenhum canal passa do vermelho, como na pele de verdade.
        ratio[..., 1] = np.minimum(ratio[..., 1], ratio[..., 0] * 1.03)
        ratio[..., 2] = np.minimum(ratio[..., 2], ratio[..., 0] * 1.04)
        dark = ndimage.gaussian_filter((ratio.mean(axis=-1) < .33).astype(np.float32), 5) * hairy
        hole = np.maximum(hole_scalp, np.clip(dark * 2.5, 0, 1))
        ratio = fill(ratio, hole, head)
        ratio = np.clip(fill(ratio, hole_groin, torso), 0, 1)
        out = Image.fromarray((ratio * 255 + .5).astype(np.uint8))
        out.resize((SIZE // 2, SIZE // 2), Image.LANCZOS).save(OUT / f"corpo_{layer}.jpg", quality=92)
        out.crop((box[0], box[1], box[2], box[3])).save(OUT / f"rosto_{layer}.jpg", quality=92)
        print(layer, source.name, "tom médio", np.round(mean, 3), "rosto", np.round(own, 2), "pescoço", np.round(gain, 2))


if __name__ == "__main__":
    main()
