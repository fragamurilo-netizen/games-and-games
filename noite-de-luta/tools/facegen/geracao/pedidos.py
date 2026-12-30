"""Escreve os pedidos de pessoas fictícias. pedidos.py SAIDA.json --homens N --mulheres N --semente S"""
import json, random, sys, argparse
A = argparse.ArgumentParser(); A.add_argument("saida"); A.add_argument("--homens", type=int, default=8); A.add_argument("--mulheres", type=int, default=4)
A.add_argument("--semente", type=int, default=1); A.add_argument("--pre", default="n"); a = A.parse_args()
# povo: (texto, afinidade, tom de pele possível)
POVOS = [
 ("Irish", {"euro": 1}, ["very pale pink", "pale freckled"], 1.0), ("English", {"euro": 1}, ["pale pink", "light"], 1.0), ("Swedish", {"euro": 1}, ["pale", "light"], .8),
 ("Polish", {"euro": 1}, ["pale", "light beige"], .9), ("Russian", {"euro": 1}, ["pale", "light beige"], 1.1), ("Ukrainian", {"euro": 1}, ["light", "light beige"], .8),
 ("Dutch", {"euro": 1}, ["pale pink", "light"], .7), ("German", {"euro": 1}, ["light", "light beige"], .7), ("white American from the Midwest", {"euro": 1}, ["light", "ruddy light"], 1.2),
 ("French", {"euro": .8, "medi": .5}, ["light", "light olive"], .7), ("Italian", {"medi": 1, "euro": .5}, ["light olive", "olive"], .8), ("Spanish", {"medi": 1, "euro": .5}, ["light olive", "olive"], .6),
 ("Portuguese-Brazilian", {"medi": .9, "euro": .6, "lati": .5}, ["light olive", "tanned"], .9), ("Turkish", {"medi": 1}, ["light olive", "olive"], .7), ("Iranian", {"medi": 1}, ["olive", "light olive"], .7),
 ("Lebanese", {"medi": 1}, ["olive"], .5), ("Moroccan", {"medi": 1}, ["olive", "light brown"], .7), ("Dagestani", {"medi": 1, "euro": .4}, ["light", "light olive"], 1.0), ("Chechen", {"medi": .9, "euro": .5}, ["light", "light olive"], .8),
 ("Georgian from the Caucasus", {"medi": 1, "euro": .4}, ["light olive", "light"], .7), ("Armenian", {"medi": 1}, ["olive", "light olive"], .6),
 ("mixed-race Brazilian pardo", {"lati": 1, "afro": .4}, ["light brown", "medium brown"], 1.4), ("Mexican mestizo", {"lati": 1}, ["light brown", "tan"], 1.3), ("Peruvian Andean", {"lati": 1, "asia": .3}, ["medium brown", "reddish brown"], .8),
 ("Colombian", {"lati": 1, "medi": .4}, ["tan", "light brown"], .7), ("Argentine", {"medi": .8, "euro": .7, "lati": .4}, ["light olive", "light"], .6), ("Puerto Rican", {"lati": 1, "afro": .4}, ["light brown", "tan"], .7),
 ("Ecuadorian", {"lati": 1}, ["medium brown", "tan"], .5), ("Cuban mixed-race", {"lati": .9, "afro": .7}, ["medium brown", "light brown"], .6),
 ("Nigerian", {"afro": 1}, ["deep dark brown", "dark brown"], 1.1), ("Cameroonian", {"afro": 1}, ["deep dark brown", "very dark"], .8), ("Congolese", {"afro": 1}, ["very dark", "deep dark brown"], .7),
 ("African American", {"afro": 1}, ["medium brown", "dark brown", "light brown"], 1.5), ("Afro-Brazilian", {"afro": 1, "lati": .4}, ["dark brown", "medium brown"], 1.1), ("Jamaican", {"afro": 1}, ["dark brown", "deep dark brown"], .7),
 ("Ghanaian", {"afro": 1}, ["deep dark brown"], .5), ("Senegalese", {"afro": 1}, ["very dark"], .5), ("Ethiopian", {"afro": .8, "suda": .3, "medi": .2}, ["medium brown", "dark brown"], .4), ("South African Zulu", {"afro": 1}, ["dark brown"], .4),
 ("Japanese", {"asia": 1}, ["light", "light beige"], 1.0), ("Korean", {"asia": 1}, ["light", "light beige"], 1.0), ("Chinese Han", {"asia": 1}, ["light beige", "tan"], 1.1), ("Mongolian", {"asia": 1}, ["tan", "ruddy tan"], .7),
 ("Kazakh", {"asia": 1, "medi": .3}, ["light beige", "tan"], .8), ("Uzbek", {"asia": .7, "medi": .7}, ["light olive", "tan"], .6), ("Vietnamese", {"asia": 1, "ocea": .4}, ["tan", "light brown"], .5), ("Thai", {"asia": .9, "ocea": .6}, ["tan", "medium brown"], .7),
 ("Filipino", {"ocea": .9, "asia": .7}, ["tan", "medium brown"], .8), ("Indonesian", {"ocea": .9, "asia": .6}, ["medium brown"], .5),
 ("Indian Punjabi", {"suda": 1}, ["light brown", "medium brown"], .8), ("Pakistani Pashtun", {"suda": .8, "medi": .6}, ["light brown", "olive"], .6), ("South Indian Tamil", {"suda": 1}, ["dark brown", "medium brown"], .6),
 ("Samoan", {"ocea": 1}, ["medium brown", "light brown"], .8), ("Maori New Zealander", {"ocea": 1}, ["light brown", "medium brown"], .7), ("Tongan", {"ocea": 1}, ["medium brown"], .4), ("Hawaiian", {"ocea": 1, "asia": .4}, ["light brown", "tan"], .5),
 ("Aboriginal Australian", {"ocea": .7, "afro": .5}, ["dark brown"], .25)]
ROSTO = ["long narrow face", "round face", "wide square face", "oval face", "heart-shaped face", "diamond-shaped face", "short wide face", "rectangular face", "triangular face with a wide jaw"]
TESTA = ["high forehead", "low forehead", "broad forehead", "narrow forehead", "sloping forehead", "prominent brow ridge", ""]
MALAR = ["high prominent cheekbones", "flat cheekbones", "wide cheekbones", "subtle cheekbones", ""]
MANDIB = ["heavy square jaw", "narrow tapered jaw", "soft rounded jaw", "wide jaw", "weak receding jawline", "sharp angular jaw", ""]
QUEIXO = ["short chin", "long chin", "protruding chin", "receding chin", "cleft chin", "broad flat chin", "pointed chin", ""]
NARIZ = ["wide flat nose", "long thin nose", "hooked aquiline nose", "short upturned nose", "bulbous round-tipped nose", "crooked broken nose bent to one side", "straight narrow nose", "broad nose with wide nostrils", "big nose with a bump on the bridge", "small button nose", "flattened boxer nose"]
OLHO = ["deep-set eyes", "wide-set eyes", "close-set eyes", "small narrow eyes", "large round eyes", "hooded eyelids", "downturned eyes", "upturned almond eyes", "slightly asymmetrical eyes", "heavy-lidded sleepy eyes", "slightly protruding eyes"]
SOBR = ["thick straight eyebrows", "thin eyebrows", "bushy eyebrows", "sparse light eyebrows", "arched eyebrows", "low flat eyebrows", "thick eyebrows almost meeting in the middle", "short eyebrows"]
LABIO = ["thin lips", "full lips", "wide mouth", "small mouth", "thin upper lip and full lower lip", "asymmetrical mouth", "downturned mouth corners", "very full lips"]
ORELHA = ["protruding ears", "small flat ears", "large ears", "cauliflower ears from wrestling", "", "", ""]
PELEM = ["acne scars on the cheeks", "a few moles", "large visible pores", "oily skin shine on forehead and nose", "dry weathered skin", "a small scar on one eyebrow", "a small scar on the cheek", "uneven skin tone with redness", "dark circles under the eyes", "smooth young skin", "scattered freckles", "slight razor irritation on the neck", "", ""]
CARNE = ["lean gaunt face with hollow cheeks", "lean face", "average face fullness", "fleshy face with full cheeks", "chubby face with a soft double chin"]
IRIS_CLARA = ["blue eyes", "gray-blue eyes", "green eyes", "hazel eyes", "light brown eyes", "brown eyes"]
R = random.Random(a.semente)
FIM = "Real unretouched photo, natural skin texture with visible pores and fine peach fuzz, slight natural facial asymmetry, ordinary-looking person, not a model. Plain light gray seamless studio background, one large frontal softbox slightly above the camera, soft even exposure, neutral white balance, 85mm lens, sharp focus. Head and bare shoulders centered, whole head visible with space above, looking straight at the camera."
out = []
def sorteia(fem, k, usados):
    w = [p[3] / (1 + usados.get(p[0], 0) * 2.2) for p in POVOS]
    p = R.choices(POVOS, w)[0]; usados[p[0]] = usados.get(p[0], 0) + 1
    idade = min(43, max(19, int(R.gauss(28.5, 5.8))))
    peso = R.choices(range(5), [2, 4, 4, 2.2, 1.0] if not fem else [1, 4, 5, 2, .5])[0]
    corpo = R.choice([["slim build, narrow shoulders, thin neck", "slim athletic build"], ["athletic build", "wiry athletic build"], ["athletic build, muscular neck", "solid build"], ["stocky build, thick neck, broad shoulders", "big heavyweight build, thick neck"], ["very heavy big build, very thick neck, rounded shoulders", "big heavyweight build with some body fat"]][peso])
    asia = p[1].get("asia", 0) >= .9
    olho = R.choice(OLHO)
    if asia and R.random() < .75: olho = R.choice(["monolid eyes", "small monolid eyes", "epicanthic eyes with a slight double eyelid", "puffy monolid eyes", "narrow upturned monolid eyes"])
    cor = ""
    if p[1].get("euro", 0) >= .8: cor = R.choice(IRIS_CLARA)
    elif p[1].get("euro", 0) >= .4: cor = R.choice(["brown eyes", "dark brown eyes", "hazel eyes", "green eyes", "gray eyes"])
    tr = [R.choice(ROSTO), R.choice(NARIZ), olho, cor, R.choice(LABIO), R.choice(SOBR)] + R.sample([R.choice(TESTA), R.choice(MALAR), R.choice(MANDIB), R.choice(QUEIXO), R.choice(ORELHA)], 3) + [CARNE[peso], R.choice(PELEM)]
    tr = [t for t in tr if t]
    if fem: tr = [t for t in tr if t not in ("cauliflower ears from wrestling", "heavy square jaw", "slight razor irritation on the neck")]
    return p, idade, peso, corpo, tr
usados = {}
for k in range(a.homens + a.mulheres):
    fem = k >= a.homens
    if k == a.homens: usados = {}
    p, idade, peso, corpo, tr = sorteia(fem, k, usados)
    tom = R.choice(p[2])
    quem = "woman" if fem else "man"
    cab = "completely shaved smooth bald head with a naturally rounded skull, no makeup, wearing a plain black strapless athletic top" if fem else "completely shaved smooth bald head with a naturally rounded skull, razor-smooth scalp, freshly clean-shaven smooth cheeks and chin, shirtless"
    t = f"Official athlete ID headshot of a {idade} year old {p[0]} {quem}, {tom} skin, {cab}, {corpo}. Distinctive face: {', '.join(tr)}. Neutral relaxed expression, mouth closed. {FIM}"
    out.append({"id": f"{a.pre}{'w' if fem else 'm'}{k if not fem else k - a.homens:03d}", "texto": t, "semente": R.randrange(1 << 30), "fem": fem, "origem": p[1], "povo": p[0], "tom": tom, "idade": idade, "peso": peso, "tracos": tr})
json.dump(out, open(a.saida, "w"), indent=1, ensure_ascii=False); print(len(out))
