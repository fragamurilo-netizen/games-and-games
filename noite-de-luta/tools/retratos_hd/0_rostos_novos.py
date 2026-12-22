"""Passo 0: pedidos de rostos novos para o gerador (`gerar.py`).

Cada linha junta origem, idade, porte, traço marcante, cabelo e barba. São
pessoas fictícias. Nenhum nome ou foto de atleta entra no pedido.
"""
import json
import random
import sys

R = random.Random(366)
# origem, tom de pele de 0 a 10 (escala de FaceGen), cabelos que combinam
POVOS = [
    ("Brazilian mixed race", 5, "lscf"), ("Brazilian pardo", 4, "lscf"), ("Black Brazilian", 7, "cf"),
    ("Dagestani Caucasus", 2, "ls"), ("Chechen", 2, "ls"), ("Georgian", 2, "ls"), ("Armenian", 3, "ls"),
    ("Russian Slavic", 1, "l"), ("Ukrainian", 1, "l"), ("Polish", 1, "l"), ("Serbian Balkan", 2, "ls"),
    ("Irish", 0, "ls"), ("English", 1, "ls"), ("Scandinavian", 0, "l"), ("Dutch", 1, "l"), ("French", 2, "ls"),
    ("white American", 1, "ls"), ("African American", 7, "f"), ("light-skinned African American", 5, "cf"),
    ("Mexican mestizo", 4, "l"), ("Peruvian Andean", 5, "l"), ("Argentine", 2, "ls"), ("Cuban mulatto", 6, "cf"),
    ("Nigerian", 9, "f"), ("Cameroonian", 9, "f"), ("South Sudanese", 10, "f"), ("Senegalese", 9, "f"),
    ("Moroccan", 4, "sc"), ("Turkish", 3, "ls"), ("Iranian", 3, "ls"), ("Kazakh Central Asian", 3, "l"),
    ("Korean", 2, "l"), ("Japanese", 2, "l"), ("Chinese", 2, "l"), ("Filipino", 5, "l"), ("Thai", 5, "l"),
    ("Indian Punjabi", 5, "l"), ("Samoan Polynesian", 5, "sc"), ("Maori", 5, "sc"), ("Papuan Melanesian", 8, "f"),
    ("Italian", 3, "ls"), ("Spanish", 3, "ls"),
]
CORTE = {
    "l": ["buzz cut", "short crew cut", "side-parted straight hair", "slicked back undercut", "messy medium straight hair", "blunt short fringe",
          "long straight hair tied back in a bun", "receding thin hair", "high fade with textured top", "mullet with short sides", "mohawk with shaved sides",
          "curtain hair parted in the middle", "bowl cut", "shoulder-length straight hair", "balding on top with short sides", "spiky short hair", "edgar cut with straight fringe"],
    "s": ["buzz cut", "short wavy hair", "medium wavy hair swept back", "shoulder-length wavy hair behind the ears", "receding wavy hair",
          "wavy quiff with faded sides", "messy wavy fringe", "bald shaved head"],
    "c": ["short curly hair with taper fade", "loose curls on top, shaved sides", "big curly hair", "curly hair tied in a bun", "curly mohawk with faded sides", "curly fringe with faded sides"],
    "f": ["very short afro with sharp hairline", "bald shaved head", "medium afro", "cornrows", "short dreadlocks on top with faded sides",
          "long dreadlocks tied back", "high top fade", "box braids tied back", "waves buzz cut", "short twists with faded sides", "big round afro", "sponge curls with high fade"],
}
CORTE_F = {
    "l": ["straight hair in a tight ponytail", "two french braids", "short bob haircut", "hair in a high bun", "straight hair slicked back wet",
          "one side braid", "short pixie cut", "blunt bangs with tied hair"],
    "s": ["wavy hair in a loose bun", "two boxer braids", "wavy shoulder-length hair behind the ears"],
    "c": ["curly hair in a high puff", "natural loose curls to the jaw", "curly hair braided back"],
    "f": ["cornrows", "short natural afro", "box braids tied back", "bald shaved head", "braided bun"],
}
COR = {"l": ["black", "dark brown", "brown", "light brown", "dirty blonde", "blonde", "red"], "s": ["black", "dark brown", "brown"], "c": ["black", "dark brown"], "f": ["black"]}
BARBA = ["clean-shaven", "clean-shaven", "clean-shaven", "light stubble", "heavy stubble", "short boxed beard", "full medium beard",
         "very long bushy beard", "thick mustache only", "goatee", "beard without mustache", "patchy thin beard", "handlebar mustache with stubble"]
PORTE = ["gaunt hollow cheeks", "lean face", "lean face", "average face", "square heavy jaw", "round chubby face", "thick neck, heavy face",
         "long narrow face", "wide face, high cheekbones", "small weak chin", "double chin, fleshy face"]
MARCA = ["crooked broken nose", "flattened boxer nose", "large hooked nose", "small upturned nose", "wide nose", "cauliflower ears",
         "protruding ears", "deep-set eyes, heavy brow", "hooded sleepy eyes", "bushy thick eyebrows", "thin eyebrows", "acne scars",
         "scar through eyebrow", "deep forehead wrinkles", "freckles", "wide-set eyes", "close-set eyes", "full lips", "thin lips",
         "gap between brows, cleft chin", "dark circles under eyes", "sunburned weathered skin"]
JEITO = ["neutral expression", "neutral expression", "stern intimidating stare", "calm relaxed expression", "slight confident smirk",
         "tired serious expression", "frowning, angry eyes", "faint friendly smile, closed mouth"]


def pedido(k, fem):
    povo, tom, tipos = POVOS[(k * 5 + (2 if fem else 0)) % len(POVOS)]
    tipo = R.choice(tipos)
    idade = R.choice([19, 21, 23, 25, 27, 29, 31, 33, 35, 38, 41, 45] if not fem else [19, 21, 23, 25, 27, 29, 31, 34, 37, 41])
    corte = R.choice((CORTE_F if fem else CORTE)[tipo])
    cor = R.choice(COR[tipo] if tom < 3 else ["black", "black", "dark brown"])
    barba = "" if fem else R.choice(BARBA)
    porte = R.choice(PORTE)
    marcas = R.sample(MARCA, 2)
    jeito = R.choice(JEITO)
    pele = "very dark ebony skin, " if tom >= 9 else ("dark brown skin, " if tom >= 7 else ("very pale skin, " if tom == 0 else ""))
    cabelo = corte if "bald" in corte else f"{cor} {corte}"
    d = f"{idade} year old {povo} {'woman' if fem else 'man'}, {pele}{porte}, {marcas[0]}, {marcas[1]}, {cabelo}" + (f", {barba}" if barba else "")
    return {
        "id": f"{'w' if fem else 'm'}{k:03d}",
        "p": f"raw passport photo, {d}, {jeito}, bare neck and shoulders, facing camera, light gray background, flat even light, real skin, pores",
        "w": 1024, "h": 1024, "s": 6, "seed": 9100 + k + (5000 if fem else 0),
        "fem": fem, "tom": tom, "idade": idade, "corte": corte, "barba": barba, "marcas": marcas, "porte": porte, "jeito": jeito,
    }


h = [pedido(k, False) for k in range(int(sys.argv[2]))]
m = [pedido(k, True) for k in range(int(sys.argv[3]))]
lista = []
while h or m:
    lista += [h.pop(0)] if h else []
    lista += [h.pop(0)] if h else []
    lista += [m.pop(0)] if m else []
json.dump(lista, open(sys.argv[1], "w"), indent=0)
