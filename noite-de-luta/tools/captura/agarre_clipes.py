"""As escolhas de `agarre.py`. Os números são as linhas de GrappleMap.txt em que cada entrada começa.

CLIPES são as quedas, cada uma um caminho de transições; `(linha, True)` toca a transição ao contrário e `troca` diz que
quem ataca é o segundo atleta da fonte. `de` é de onde ela sai (solto ou clinch), `golpes` os nomes da técnica no motor,
`para` as posições em que o motor pode parar depois dela.
NOS são as posições de descanso do chão, por classe e variação do motor (`ground_holds.gd`).
PEGAS são as finalizações encaixadas, pelo nome da cena em `mat_fins.gd`: a posição e qual dos dois atletas da fonte é quem
está por cima no motor (o que ataca é sempre o certo para a técnica)."""

CLIPES = {
    # Duas pernas: entra por baixo, corre com as pernas dele e cai por cima.
    "duplo_passa": {"de": "solto", "para": ["lateral", "meia"], "golpes": ["duas_pernas", "baiana"], "passos": [30509, 30557, 30464, 30447, 30520]},
    "duplo_ergue": {"de": "solto", "para": ["lateral", "meia"], "golpes": ["baiana", "levantamento"], "passos": [30509, 30557, 30437, 30496, 30447, 30538]},
    "duplo_joelho": {"de": "clinch", "para": ["meia", "lateral"], "golpes": ["duas_pernas"], "passos": [26726, 13760], "troca": True},
    # Uma perna: no alto, varrendo, empurrando a cabeça.
    "single_leva": {"de": "solto", "para": ["meia", "lateral"], "golpes": ["single"], "passos": [26600, 27176, 27112]},
    "single_peito": {"de": "solto", "para": ["guarda"], "golpes": ["single"], "passos": [26600, 27141, 29341]},
    "single_cabeca": {"de": "solto", "para": ["lateral"], "golpes": ["single"], "passos": [26600, 27196, 27211]},
    "tornozelo": {"de": "clinch", "para": ["guarda"], "golpes": ["ankle_pick"], "passos": [26686], "troca": True},
    "rasteira_dentro": {"de": "clinch", "para": ["guarda"], "golpes": ["trip"], "passos": [26074, 33262], "troca": True},
    "rasteira_fora": {"de": "clinch", "para": ["lateral"], "golpes": ["trip"], "passos": [11340], "troca": True},
    "quadril": {"de": "clinch", "para": ["lateral"], "golpes": ["quadril"], "passos": [11368]},
    "seoi": {"de": "clinch", "para": ["lateral"], "golpes": ["seoi"], "passos": [15944]},
    "uchi_mata": {"de": "clinch", "para": ["lateral"], "golpes": ["uchi_mata"], "passos": [36594]},
    "te_guruma": {"de": "clinch", "para": ["lateral"], "golpes": ["levantamento"], "passos": [26600, 27176, 30823]},
    "flanco": {"de": "clinch", "para": ["meia"], "golpes": ["corpo"], "passos": [30246]},
    "osoto": {"de": "clinch", "para": ["lateral"], "golpes": ["trip"], "passos": [16060]},
    "osoto_joelho": {"de": "clinch", "para": ["lateral"], "golpes": ["trip", "harai"], "passos": [23008]},
    "ogoshi": {"de": "clinch", "para": ["lateral"], "golpes": ["harai", "quadril"], "passos": [36545]},
    "giro_lateral": {"de": "clinch", "para": ["lateral"], "golpes": ["pegada_cinto", "corpo"], "passos": [26796], "troca": True},
    "rasteira_braco": {"de": "clinch", "para": ["lateral"], "golpes": ["trip"], "passos": [26844], "troca": True},
    "joelho_pe": {"de": "clinch", "para": ["lateral"], "golpes": ["ankle_pick", "single_baixa"], "passos": [27009], "troca": True},
    "suplex": {"de": "clinch", "para": ["lateral"], "golpes": ["suplex", "pegada_cinto"], "passos": [30601], "troca": True},
    "te_guruma_alto": {"de": "clinch", "para": ["lateral"], "golpes": ["levantamento"], "passos": [36094]},
    "perna_trancada": {"de": "clinch", "para": ["meia"], "golpes": ["single", "corpo"], "passos": [23729]},
    "perna_trancada_meia": {"de": "clinch", "para": ["meia"], "golpes": ["single"], "passos": [23791]},
    "perna_longe": {"de": "clinch", "para": ["lateral"], "golpes": ["single_baixa"], "passos": [11641]},
    "barzegar": {"de": "clinch", "para": ["lateral"], "golpes": ["single"], "passos": [27255]},
    "bombeiro": {"de": "clinch", "para": ["lateral"], "golpes": ["levantamento"], "passos": [24950, 26983]},
    "bombeiro_joelho": {"de": "clinch", "para": ["lateral"], "golpes": ["levantamento"], "passos": [29063, 26983]},
    "vassoura": {"de": "clinch", "para": ["costas"], "golpes": ["mat_return"], "passos": [30326]},
    "snapdown": {"de": "clinch", "para": ["costas"], "golpes": ["snap"], "passos": [12491], "troca": True},
    "puxa_guarda": {"de": "clinch", "para": ["guarda"], "golpes": ["puxar_guarda"], "passos": [19469]},
    "puxa_guarda_b": {"de": "clinch", "para": ["guarda"], "golpes": ["puxar_guarda"], "passos": [26771, 28452]},
    "puxa_guarda_c": {"de": "clinch", "para": ["guarda"], "golpes": ["puxar_guarda"], "passos": [28617]},
}

NOS = {
    ("guarda", ""): [1592, 427, 295, 660, 2569, 2557, 2563, 1321, 2744, 2605, 409, 2858, 3488, 2750, 3241],
    ("guarda", "aberta"): [43, 373, 3545, 965, 2413, 1665],
    ("guarda", "borboleta"): [1671, 456, 1020, 1080, 1520, 1544, 1429, 516, 1863],
    ("guarda", "em_pe"): [3223, 2467, 977, 1887, 235, 2888],
    ("meia", ""): [929, 935, 2049, 337, 1170, 3295, 61, 3404, 3020, 2780, 3338, 743, 3516, 773, 534],
    ("lateral", ""): [1, 1351, 857, 863, 1134, 319, 1556, 1815, 2677, 797, 109, 881, 3205, 103, 1604, 157, 163, 594],
    ("lateral", "joelho"): [1158, 1152, 1038, 355, 3476],
    ("lateral", "norte_sul"): [13, 803, 3332],
    ("montada", ""): [899, 2109, 1225, 3229, 1206, 1309, 2115, 1532],
    ("montada", "alta"): [990],
    ("costas", ""): [1466, 1514, 1550, 2768, 19, 1659],
    ("costas", "brucos"): [3163, 809, 2348],
    ("costas", "tartaruga"): [1423, 1002, 719, 1333, 3026, 3037, 187, 971, 1454, 3464],
    ("defesa", ""): [1731, 911, 923, 2211, 1989],
}
# Posições de onde quem está por cima consegue bater: peito erguido, cabeça do outro ao alcance do braço.
EXTRAS = {"bate": {1592, 427, 2557, 2563, 2605, 409, 43, 373, 3545, 2413, 965, 1671, 456, 235, 2888, 2467, 929, 3295, 1170, 534, 61,
                   157, 594, 1158, 1152, 3476, 1309, 2115, 990, 3026, 187, 3464, 1454, 3037, 1466, 1514, 1550, 2768, 19, 1659, 2348}}

PEGAS = {
    "mata_leao": [(1188, 0), (3175, 0), (31, 0), (3247, 0), (809, 0)],
    "neck_crank_c": [(31, 0), (3175, 0)],
    "twister": [(3032, 0)],
    "armbar_t": [(917, 0), (343, 0)],
    "armbar_b": [(588, 0), (1580, 0)],
    "triangulo_b": [(1441, 0), (1472, 0), (1327, 0)],
    "triangulo_t": [(1140, 0)],
    "guilhotina_b": [(415, 0), (439, 0), (1291, 0), (2396, 0)],
    "guilhotina_t": [(450, 0)],
    "kimura_t": [(1490, 0), (1538, 0), (887, 0), (875, 0)],
    "kimura_b": [(25, 0), (1363, 0)],
    "katagatame": [(881, 0), (1237, 0), (1767, 0)],
    "darce": [(1773, 0), (1821, 0), (1574, 0)],
    "darce_s": [(1773, 0), (1574, 0)],
    "anaconda": [(1821, 0), (1773, 0)],
    "frontal": [(55, 0), (911, 0)],
    "omoplata": [(1695, 0), (606, 0), (2133, 0)],
    "heel_t": [(1297, 1), (1929, 0)],
    "heel_b": [(1297, 0), (1929, 1)],
    "knee_t": [(791, 0)],
    "knee_b": [(791, 1)],
    "foot_t": [(1881, 0), (1267, 0)],
    "foot_b": [(1881, 1), (1267, 1)],
    "norte_sul": [(803, 0)],
    "neck_crank_l": [(1447, 0)],
    "ezekiel_t": [(1225, 0)],
}

# De que classe cada finalização sai.
DE_ONDE = {"mata_leao": "costas", "neck_crank_c": "costas", "twister": "costas", "armbar_t": "montada", "armbar_b": "guarda", "triangulo_b": "guarda",
           "triangulo_t": "montada", "guilhotina_b": "guarda", "guilhotina_t": "meia", "kimura_t": "lateral", "kimura_b": "guarda", "katagatame": "lateral",
           "darce": "meia", "darce_s": "meia", "anaconda": "meia", "frontal": "defesa", "omoplata": "guarda", "heel_t": "meia", "heel_b": "meia",
           "knee_t": "meia", "knee_b": "meia", "foot_t": "meia", "foot_b": "meia", "norte_sul": "lateral", "neck_crank_l": "lateral", "ezekiel_t": "montada"}

FORA = {
    "etiquetas": {"rubber_guard", "twister_side", "x_guard", "deep_half", "inverted_guard", "spider_guard", "lockdown", "electric_chair"},
    "nomes": ["lapel", "sleeve", " gi ", "collar grip", "twister", "calf slicer", "rubber", "new york", "chill dog", "mission control"],
    "linhas": set(),
}
