"""Passo 0b: pedidos de corpos novos."""
import json
import sys

# id, texto, músculo, gordura, quilos
H = [
    ("magro", "very skinny slim young man, 55 kg, bony narrow shoulders, thin arms, flat stomach, faint ribs", .30, .09, 57),
    ("fibroso", "lean wiry man, 61 kg, thin sinewy arms, flat lean stomach, narrow waist, light definition", .46, .08, 61),
    ("leve", "slim athletic man, 66 kg, lean runner body, slightly visible abs, modest chest", .55, .11, 66),
    ("comum", "average ordinary man, 72 kg, smooth stomach without visible abs, normal arms", .45, .18, 71),
    ("comprido", "tall lanky man, long torso, long thin arms, 77 kg, sloping shoulders, flat stomach", .47, .12, 80),
    ("baixo", "short stocky man, broad ribcage, short thick arms, thick neck, 70 kg, solid stomach without abs", .66, .19, 72),
    ("pai", "ordinary dad bod man, 84 kg, soft chest, small belly, love handles, chest hair", .46, .28, 86),
    ("solido", "thick solid wrestler man, 88 kg, wide waist, big sloping traps, heavy arms, smooth belly without abs", .74, .24, 93),
    ("atletico", "fit athletic man, 80 kg, natural muscle, lightly visible abs, chest hair", .72, .13, 80),
    ("forte", "strong muscular man, 95 kg, wide shoulders, big chest, visible abs", .88, .12, 98),
    ("pesadao", "big heavy strong man, 112 kg, thick barrel torso, soft round stomach, hairy chest, massive arms", .78, .31, 113),
    ("barriga", "overweight man, 122 kg, big round belly hanging over waistband, soft chest, thick arms", .55, .44, 125),
    ("gordo", "obese man, 135 kg, very large belly, sagging chest, fat arms, wide waist", .45, .55, 138),
    ("veterano", "45 year old man, 84 kg, aging loose skin, faded muscle, gray chest hair, slight belly", .55, .23, 84),
]
M = [
    ("miuda", "petite thin woman, 50 kg, slender arms, narrow shoulders, flat smooth stomach", .28, .17, 50),
    ("magra", "slim woman, 54 kg, lean slender arms, flat stomach", .38, .18, 54),
    ("comum", "average ordinary woman, 58 kg, soft smooth stomach, normal arms", .38, .26, 58),
    ("atletica", "fit athletic woman, 58 kg, toned arms, flat stomach, faint abs", .58, .17, 58),
    ("compacta", "short stocky woman, 62 kg, strong thick arms, solid waist, wide hips", .62, .25, 62),
    ("alta", "tall lean woman, long arms, long torso, 64 kg, narrow waist", .45, .19, 65),
    ("forte", "strong muscular woman, 66 kg, broad shoulders, defined arms, visible abs", .78, .16, 66),
    ("cheia", "curvy heavier woman, 72 kg, soft stomach, full arms, wide hips", .42, .33, 73),
]
TOM = [("fair skinned ", 1.5), ("tan brown skinned ", 4.5), ("dark skinned Black ", 8.0)]
POSE = {"baixo": "standing straight, arms hanging down at sides", "cruzado": "standing straight, arms crossed over chest", "costas": "standing straight, both hands behind back"}
NAO = "bodybuilder, ripped, oily skin, 3d render, illustration"

lista = []
for t, (tom, valor) in enumerate(TOM):
    for fem, grupo in ((False, H), (True, M)):
        for k, (nome, texto, ms, bf, kg) in enumerate(grupo):
            pose = ["baixo", "baixo", "cruzado", "baixo", "costas"][(k * 2 + t * 3) % 5]
            roupa = "black racerback sports crop top, loose black board shorts, hair tied up in a bun" if fem else "short hair, shirtless, loose black board shorts"
            lista.append({
                "id": f"{'w' if fem else 'm'}_{nome}_{t}",
                "p": f"amateur photo, {tom}{texto}, {roupa}, {POSE[pose]}, front view, cropped from head to hips, plain light gray wall, flat even light, real skin",
                "n": ("cleavage, " if fem else "") + (NAO if ms > .7 else NAO + ", muscular, six pack, abs"),
                "g": 1.45, "s": 6, "w": 896, "h": 1088, "seed": 4200 + k * 7 + t * 100 + (50 if fem else 0),
                "fem": fem, "ms": ms, "bf": bf, "kg": kg, "tom": valor, "pose": pose,
            })
json.dump(lista, open(sys.argv[1], "w"), indent=0)
print(len(lista))
