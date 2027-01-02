"""Catálogo de tatuagens originais: o que cada desenho é, onde cabe e o tamanho natural. Lido por desenha.py e monta.py.

Nenhum desenho copia tatuagem de ninguém nem arte de terceiros: cada um é desenhado do zero a partir do texto daqui, com um
modelo de imagem de licença aberta (Apache 2.0) rodando na própria máquina, ou pela conta de traco.py.

D(id, nome, tema, partes, cm, estilo, texto, [largura, altura], volta). partes usa as letras de PARTES; cm é o maior lado.
O id é o do save: nunca mude nem reaproveite. Desenho novo entra no fim.
"""

PARTES = {
    "o": "delt", "b": "sleeve", "a": "forearm", "k": "clav", "p": "chest", "m": "pec", "e": "sternum", "g": "belly", "f": "flank",
    "c": "back", "n": "neck", "t": "thigh", "l": "calf", "r": "rosto", "h": "cabeca", "u": "nuca", "x": "mao", "d": "pe",
}
ESTILO = {
    "trad": "old school traditional tattoo flash, bold black outlines, solid black fills, whip shading",
    "neo": "neo traditional tattoo flash, clean bold outlines, rich black and grey shading",
    "jap": "japanese irezumi tattoo flash, bold outlines, black and grey gradient shading",
    "real": "black and grey realism tattoo design, smooth needle shading, strong contrast",
    "fina": "fine line single needle tattoo, thin delicate black lines, almost no shading",
    "pont": "dotwork stipple tattoo design, dot shading, solid blacks",
    "grav": "antique woodcut engraving style tattoo, parallel hatching lines, solid blacks",
    "preto": "solid blackwork tattoo, heavy black shapes with negative space details",
    "chic": "chicano style black and grey tattoo, soft pencil shading, fine lines",
    "geo": "geometric tattoo design, straight precise lines and triangles, dot shading",
    "trib": "tribal blackwork tattoo, flowing pointed solid black shapes",
}
FIM = "black ink only, monochrome, plain pure white background, one single isolated design, centered, full design visible, no text, no letters, no frame, no border, no skin"
DESENHOS = []


def D(ident, nome, tema, partes, cm, estilo, texto, lados=(576, 576), volta=False):
    DESENHOS.append(dict(id=ident, nome=nome, tema=tema, partes=[PARTES[c] for c in partes], cm=cm, estilo=estilo,
                         texto="%s, %s, %s" % (texto, ESTILO[estilo], FIM), lados=list(lados), volta=volta))


ALTO, LARGO, FITA = (448, 704), (704, 448), (768, 320)

# --- Grandes: costas, peito, barriga, flanco, coxa e perna ------------------------------------------------------------
D("asas_aguia", "Asas de águia abertas", "bicho", "cp", 44, "real", "pair of large detailed eagle wings spread open seen from behind, symmetrical, empty space in the middle", LARGO)
D("asas_anjo", "Asas de anjo caídas", "religioso", "c", 42, "grav", "pair of folded angel wings hanging down, long feathers, symmetrical, seen from behind", (576, 640))
D("fenix", "Fênix subindo", "mito", "cftl", 32, "neo", "phoenix bird rising with long curling tail feathers and flames", ALTO)
D("dragao_coluna", "Dragão na coluna", "oriental", "cftl", 40, "jap", "long serpent dragon coiling vertically between clouds", ALTO)
D("dragao_frente", "Cabeça de dragão", "oriental", "cpto", 24, "jap", "fierce eastern dragon head facing front with horns, whiskers and smoke")
D("dragao_peito", "Dragão sobre o ombro", "oriental", "pcf", 34, "jap", "eastern dragon body curving in a wide arc with claws, clouds and wind bars", LARGO)
D("tigre_desce", "Tigre descendo", "oriental", "cftl", 34, "jap", "tiger climbing down with open mouth, bamboo leaves and wind bars", ALTO)
D("tigre_cara", "Tigre rugindo", "bicho", "cptoa", 20, "real", "roaring tiger head, front view, fierce eyes")
D("carpas_circulo", "Duas carpas em círculo", "oriental", "ctp", 24, "jap", "two koi fish swimming in a circle with water splashes")
D("carpa_sobe", "Carpa subindo", "oriental", "atlfb", 20, "jap", "koi fish swimming upward through waves with maple leaves", ALTO)
D("samurai", "Samurai em guarda", "oriental", "cftl", 34, "jap", "samurai warrior in full armor holding a katana, dynamic stance", ALTO)
D("hannya", "Máscara hannya", "oriental", "cptoa", 18, "jap", "hannya demon mask with horns, sharp teeth and peony flowers")
D("oni", "Máscara oni", "oriental", "ctoa", 17, "jap", "oni demon mask with tusks, angry brow, rope and smoke")
D("leao_coroa", "Leão com coroa", "bicho", "pctoa", 20, "real", "majestic male lion head wearing a royal crown, full mane, front view")
D("leao_ruge", "Leão rugindo de perfil", "bicho", "cptmo", 22, "real", "roaring lion head in profile with flowing mane", LARGO)
D("lobo_floresta", "Lobo e floresta", "bicho", "ctlab", 24, "real", "howling wolf with pine forest and full moon inside its silhouette", ALTO)
D("urso_pe", "Urso de pé", "bicho", "cft", 28, "grav", "standing grizzly bear roaring with raised claws", ALTO)
D("gorila", "Gorila de frente", "bicho", "pct", 24, "real", "angry silverback gorilla head and shoulders, front view")
D("touro_ataca", "Touro em carga", "bicho", "cpt", 28, "grav", "charging bull with lowered horns, muscular body, dust", LARGO)
D("rinoceronte", "Rinoceronte", "bicho", "ctf", 24, "grav", "rhinoceros walking, strong armored skin texture", LARGO)
D("cobra_adaga", "Cobra na adaga", "bicho", "atlf", 22, "trad", "snake wrapped around a dagger, open mouth", ALTO)
D("medusa", "Medusa", "mito", "ctob", 20, "real", "medusa woman head with many snakes as hair, intense eyes")
D("caveira_rosas", "Caveira e rosas", "caveira", "cptob", 20, "real", "human skull surrounded by roses and leaves")
D("caveira_viking", "Caveira viking", "caveira", "ctoa", 19, "real", "skull with braided beard and horned iron helmet, crossed axes behind")
D("caveira_flor", "Caveira florida", "caveira", "cto", 18, "neo", "day of the dead decorated skull with flower eyes and ornamental patterns")
D("arcanjo", "Arcanjo com espada", "religioso", "cft", 36, "real", "winged archangel warrior holding a sword, armor, standing over clouds", ALTO)
D("anjo_ajoelha", "Anjo ajoelhado", "religioso", "cft", 30, "real", "marble statue of a kneeling angel in a long draped robe, big folded wings, head bowed in prayer, seen from the side", ALTO)
D("maos_rezam", "Mãos em oração", "religioso", "ptao", 18, "chic", "praying hands holding a rosary with cross and light rays", ALTO)
D("maria_raios", "Santa com raios", "religioso", "ctal", 24, "chic", "veiled holy mother statue with radiant halo and roses at the feet", ALTO)
D("coracao_sagrado", "Coração sagrado", "religioso", "pmeo", 13, "trad", "sacred heart with flames, thorns crown and light rays")
D("navio_tormenta", "Navio na tormenta", "mar", "pct", 30, "grav", "three mast sailing ship fighting giant storm waves, lightning", LARGO)
D("kraken", "Kraken e navio", "mar", "ctf", 32, "grav", "giant octopus kraken pulling down an old sailing ship", ALTO)
D("farol", "Farol e ondas", "mar", "altb", 18, "grav", "lighthouse on a rock with crashing waves and seagulls", ALTO)
D("netuno", "Rei do mar com tridente", "mito", "cftl", 34, "real", "bearded sea god holding a trident, waves around", ALTO)
D("raio_deus", "Deus do trovão", "mito", "cfto", 30, "real", "old bearded greek thunder god holding a lightning bolt, clouds", ALTO)
D("gladiador", "Gladiador", "guerreiro", "cfto", 30, "real", "roman gladiator with crested helmet, shield and short sword", ALTO)
D("espartano", "Espartano com lança", "guerreiro", "cftoa", 28, "neo", "spartan warrior with helmet, round shield and spear, attacking", ALTO)
D("elmo_esparta", "Elmo espartano", "guerreiro", "oamt", 13, "real", "spartan helmet with crest, side view, battle scratches")
D("valquiria", "Valquíria", "guerreiro", "cfto", 30, "neo", "valkyrie woman warrior with winged helmet, armor and spear", ALTO)
D("pai_corvos", "Ancião nórdico e corvos", "mito", "ctob", 24, "grav", "one eyed old norse wanderer with hooded cloak and two ravens", ALTO)
D("lobo_nordico", "Lobo de nós nórdicos", "mito", "ctoa", 18, "trib", "wolf biting made of interlaced nordic knotwork")
D("bussola_mapa", "Bússola e montanhas", "viagem", "ctoa", 18, "pont", "antique compass rose over mountains and old map lines")
D("relogio_rosas", "Relógio antigo e rosas", "tempo", "batlc", 20, "real", "antique pocket watch with roman dial, gears and roses", ALTO)
D("olho_raios", "Olho com raios", "símbolo", "ceuat", 14, "grav", "all seeing eye inside a triangle with light rays and clouds")
D("arvore_vida", "Árvore da vida", "natureza", "cft", 28, "pont", "tree of life with wide branches and roots forming a circle")
D("anubis", "Guardião egípcio", "mito", "cftl", 28, "preto", "egyptian jackal headed god standing with staff, hieroglyph style patterns", ALTO)
D("olho_horus", "Olho egípcio", "símbolo", "unfa", 9, "preto", "ancient egyptian eye symbol", LARGO)
D("escaravelho", "Escaravelho alado", "mito", "ecpu", 18, "preto", "egyptian winged scarab holding a sun disc, symmetrical", LARGO)
D("disco_sol", "Disco do sol", "símbolo", "cpot", 22, "grav", "round mesoamerican inspired sun stone disc with concentric carved rings and a face in the center")
D("guerreiro_onca", "Guerreiro onça", "guerreiro", "ctob", 26, "real", "mesoamerican jaguar warrior with jaguar helmet and feathers", ALTO)
D("serpente_plumas", "Serpente de plumas", "mito", "cftl", 32, "grav", "feathered serpent mythological creature coiling vertically", ALTO)
D("onca_mata", "Onça na mata", "bicho", "ctfo", 24, "real", "jaguar emerging from tropical leaves, staring, spotted fur", LARGO)
D("arara", "Arara e folhas", "bicho", "toab", 20, "neo", "macaw parrot on a branch with tropical leaves", ALTO)
D("jacare", "Jacaré", "bicho", "fltc", 24, "grav", "alligator seen from above with curved tail, detailed scales", ALTO)
D("tubarao", "Tubarão atacando", "mar", "fltca", 22, "real", "great white shark attacking upward with open jaws and bubbles", ALTO)
D("polvo", "Polvo", "mar", "otcb", 24, "grav", "octopus with long curling tentacles")
D("aranha_teia", "Aranha e teia", "bicho", "oacu", 18, "preto", "large spider hanging on a spider web")
D("escorpiao", "Escorpião", "bicho", "catlo", 16, "real", "scorpion seen from above with raised tail and claws", ALTO)
D("corvo_abre", "Corvo de asas abertas", "bicho", "pct", 28, "preto", "raven with wings wide open landing, sharp feathers", LARGO)
D("coruja_tempo", "Coruja e ampulheta", "bicho", "ptcb", 22, "neo", "owl with open wings holding an hourglass", ALTO)
D("cavalo_empina", "Cavalo empinado", "bicho", "cft", 26, "grav", "rearing wild horse with flowing mane", ALTO)
D("elefante", "Elefante ornado", "bicho", "ctf", 24, "pont", "elephant head front view with ornamental mandala patterns on forehead")
D("mao_ossos_rosa", "Mão de ossos com rosa", "caveira", "aolt", 16, "real", "skeleton hand holding a rose", ALTO)
D("ceifador", "Ceifador", "caveira", "cftl", 30, "grav", "grim reaper in hooded cloak with scythe", ALTO)
D("palhaco", "Palhaço sombrio", "rosto", "otcl", 18, "real", "scary clown face with evil smile, cracked makeup")
D("catrina", "Catrina", "rosto", "ctob", 22, "real", "woman with sugar skull face paint and flower crown", ALTO)
D("morro_pipa", "Morro e pipa", "lugar", "catbl", 20, "chic", "hillside neighborhood with stacked small houses, stairs and a kite flying above", ALTO)
D("mapa_mundi", "Mapa do mundo", "viagem", "cp", 34, "pont", "world map silhouette made of dots", LARGO)
D("coracao_flores", "Coração anatômico florido", "flor", "mpoa", 13, "grav", "anatomical heart with flowers growing from the arteries")
D("adaga_coracao", "Adaga no coração", "clássico", "oatlm", 13, "trad", "dagger piercing a heart with a blank ribbon", ALTO)
D("pantera_desce", "Pantera descendo", "clássico", "oatlc", 18, "trad", "crawling black panther with open mouth and claws", ALTO)
D("naja", "Naja armada", "bicho", "atlfo", 18, "neo", "king cobra with open hood ready to strike", ALTO)
D("naja_tigre", "Naja contra tigre", "oriental", "ct", 32, "jap", "cobra fighting a tiger, intertwined", ALTO)
D("grou", "Grou em voo", "oriental", "cfto", 24, "jap", "japanese crane flying with wings open, clouds and sun")
D("peonias", "Peônias", "flor", "otcf", 20, "jap", "three large peony flowers with leaves")
D("crisantemo", "Crisântemo", "flor", "otcx", 14, "jap", "single large chrysanthemum flower seen from the front")
D("onda", "Onda quebrando", "mar", "bactf", 20, "jap", "big breaking ocean wave with foam fingers, original composition", LARGO)
D("lotus_peito", "Lótus ornamental", "ornamento", "ecu", 18, "pont", "symmetrical ornamental lotus with hanging jewelry chains", ALTO)
D("lustre_esterno", "Ornamento do esterno", "ornamento", "ec", 20, "pont", "symmetrical ornamental underbust chandelier with moon, chains and beads", (640, 512))
D("raposa_caudas", "Raposa de nove caudas", "oriental", "cfto", 26, "jap", "nine tailed fox running, flowing tails", ALTO)
D("raposa_flores", "Raposa e flores", "bicho", "toal", 16, "neo", "fox head with flowers and leaves around")
D("mariposa_caveira", "Mariposa caveira", "bicho", "ecput", 18, "pont", "death's-head hawkmoth with open wings, symmetrical, skull on thorax", LARGO)
D("lua_mulher", "Mulher na lua", "rosto", "otab", 18, "grav", "crescent moon with a sleeping woman face, stars")
D("sol_lua", "Sol e lua", "símbolo", "cotab", 16, "grav", "sun and moon faces joined together, engraved rays")
D("astronauta", "Astronauta flutuando", "espaço", "tobal", 18, "real", "full body astronaut in space suit floating, holding a string tied to a small moon balloon, few stars", ALTO)
D("baleia", "Baleia e mar", "mar", "cfta", 20, "pont", "whale diving with stars inside its body", LARGO)
D("pitbull_corrente", "Pit bull de coleira", "bicho", "tolc", 18, "real", "strong pit bull dog head with chain collar, front view")
D("galo_briga", "Galo de briga", "bicho", "tolc", 20, "neo", "fighting rooster with spread wings and sharp spurs")
D("aguia_cobra", "Águia e cobra", "bicho", "cpo", 30, "trad", "eagle with open wings fighting a snake")
D("aguia_peito", "Águia no peito", "clássico", "p", 34, "trad", "eagle with wide open wings facing front, symmetrical chest piece", LARGO)
D("rosas_peito", "Rosas e andorinhas", "clássico", "p", 34, "trad", "symmetrical chest piece with two swallows and a rose in the middle with leaves", LARGO)
D("caveira_asas", "Caveira de asas", "caveira", "pc", 34, "trad", "skull with open bat wings, symmetrical", LARGO)
D("mariposa_barriga", "Mariposa na barriga", "bicho", "geu", 26, "trad", "giant moth with open wings, symmetrical, bold patterns", LARGO)
D("leao_barriga", "Cara de leão aberta", "bicho", "gc", 26, "trad", "symmetrical roaring lion face, mouth wide open")
D("morcego", "Morcego aberto", "bicho", "pgcu", 24, "preto", "bat with wings wide open, symmetrical", LARGO)
D("rei_cartas", "Rei das cartas", "jogo", "tolab", 18, "grav", "playing card king, half normal half skull, mirrored", ALTO)
D("carro_antigo", "Carro rebaixado", "máquina", "ctal", 20, "chic", "classic lowrider car front three quarter view with palm trees", LARGO)
D("motor_v2", "Motor em V", "máquina", "ctol", 18, "real", "v-twin motorcycle engine with wings")
D("arvore_seca", "Floresta no braço", "natureza", "abl", 24, "preto", "tall pine trees forest with fog and birds", LARGO, True)
D("anjo_guerra", "Anjo da guerra de costas", "religioso", "c", 40, "real", "armored angel warrior seen from behind, sword pointing down, wide wings", ALTO)

# --- Médias: braço, antebraço, ombro, peito, coxa e panturrilha -------------------------------------------------------
D("rosa_trad", "Rosa clássica", "flor", "oaxnltu", 9, "trad", "single rose with two leaves")
D("rosa_real", "Rosa sombreada", "flor", "oaxntm", 10, "real", "single open rose, soft petals")
D("rosa_ramo", "Rosa de cabo longo", "flor", "atlf", 14, "fina", "long stem rose with thorns and leaves", ALTO)
D("peonia_fina", "Peônia de traço fino", "flor", "otafk", 11, "fina", "peony flower with leaves")
D("girassol", "Girassol", "flor", "otalk", 10, "grav", "sunflower head with leaves")
D("lirio", "Lírio", "flor", "atlfo", 12, "fina", "lily flower branch", ALTO)
D("hibisco", "Hibisco", "flor", "otalx", 10, "neo", "hibiscus flower with leaves")
D("cerejeira", "Galho de cerejeira", "flor", "ofatkb", 18, "jap", "cherry blossom branch with falling petals", LARGO)
D("bambu", "Bambu", "natureza", "flta", 18, "jap", "bamboo stalks with leaves", ALTO)
D("folha_palma", "Folha de palmeira", "natureza", "atlf", 15, "fina", "single tropical palm leaf", ALTO)
D("costela_adao", "Costela-de-adão", "natureza", "otal", 11, "preto", "monstera leaf, solid black with white veins")
D("oliveira", "Ramo de oliveira", "natureza", "akxfu", 12, "fina", "olive branch with small fruits", FITA)
D("louros", "Coroa de louros", "símbolo", "opha", 11, "trad", "laurel wreath open at the top, empty in the middle")
D("papoula", "Papoula", "flor", "atlok", 11, "grav", "poppy flower with bud and stem", ALTO)
D("flores_campo", "Buquê do campo", "flor", "atlok", 14, "fina", "bouquet of wild flowers tied with string", ALTO)
D("cacto", "Cacto do deserto", "natureza", "atl", 9, "trad", "desert cactus with flower and small sun")
D("cogumelos", "Cogumelos", "natureza", "atl", 9, "pont", "three mushrooms with grass")
D("bonsai", "Bonsai", "oriental", "atlo", 12, "jap", "bonsai tree in a pot")
D("andorinha", "Andorinha", "clássico", "xnkopau", 8, "trad", "swallow bird flying")
D("andorinhas_par", "Par de andorinhas", "clássico", "pknu", 20, "trad", "two swallows facing each other, symmetrical", LARGO)
D("beija_flor", "Beija-flor", "bicho", "okanf", 10, "neo", "hummingbird hovering next to a flower")
D("falcao", "Falcão em mergulho", "bicho", "oapt", 14, "grav", "falcon diving with folded wings and open claws", ALTO)
D("penas", "Pena com contas", "natureza", "aflt", 14, "pont", "feather with beads and leather string", ALTO)
D("coruja", "Coruja", "bicho", "oatlu", 11, "pont", "owl sitting on a branch, big eyes")
D("cobra_s", "Cobra em S", "bicho", "aftln", 14, "preto", "snake in an S curve with patterned scales", ALTO)
D("cobra_rabo", "Cobra que morde a cauda", "símbolo", "aoutc", 11, "preto", "snake eating its own tail forming a circle")
D("lagarto", "Lagartixa", "bicho", "alfu", 10, "trib", "gecko lizard seen from above with pattern on the back", ALTO)
D("tartaruga_mar", "Tartaruga polinésia", "polinésio", "otlac", 12, "trib", "sea turtle with polynesian inspired patterns on the shell")
D("arraia", "Arraia polinésia", "polinésio", "otlcu", 13, "trib", "manta ray with polynesian inspired patterns")
D("martelo_mar", "Tubarão-martelo polinésio", "polinésio", "otlca", 14, "trib", "hammerhead shark with polynesian inspired patterns", ALTO)
D("caranguejo", "Caranguejo", "mar", "oatl", 10, "grav", "crab seen from above with raised claws")
D("cavalo_marinho", "Cavalo-marinho", "mar", "atl", 10, "pont", "seahorse", ALTO)
D("peixe_betta", "Peixe de briga", "mar", "oatf", 12, "neo", "betta fighting fish with flowing fins")
D("abelha", "Abelha", "bicho", "xankl", 6, "grav", "bee seen from above")
D("libelula", "Libélula", "bicho", "akulf", 8, "fina", "dragonfly with open wings")
D("borboleta", "Borboleta", "bicho", "okutnx", 9, "grav", "butterfly with open wings, symmetrical")
D("besouro", "Besouro", "bicho", "aotl", 8, "grav", "stag beetle seen from above, symmetrical", ALTO)
D("aranha", "Aranha", "bicho", "xnauh", 6, "preto", "black spider seen from above, symmetrical")
D("lobo_geo", "Lobo geométrico", "geométrico", "oatcl", 13, "geo", "wolf head front view, half realistic half geometric")
D("urso_geo", "Urso geométrico", "geométrico", "oatl", 12, "geo", "bear head made of triangles")
D("cervo", "Cervo", "bicho", "otcal", 16, "pont", "deer head with large antlers, front view", ALTO)
D("carneiro", "Carneiro", "bicho", "otcm", 13, "grav", "ram head with curled horns, front view")
D("touro", "Cabeça de touro", "bicho", "otcml", 13, "trad", "angry bull head front view with nose ring")
D("gato_preto", "Gato preto", "bicho", "atln", 9, "trad", "black cat with arched back", ALTO)
D("cao_boxer", "Cachorro de briga antigo", "bicho", "otla", 11, "trad", "bulldog with boxing gloves, old school")
D("macaco", "Macaco pensativo", "bicho", "oatl", 12, "real", "chimpanzee portrait, serious look")
D("olhos_tigre", "Olhos de tigre", "bicho", "acpt", 16, "real", "close up of tiger eyes, torn edge effect", FITA)
D("caveira", "Caveira", "caveira", "oaxtlmnh", 9, "trad", "simple skull front view")
D("caveira_cartola", "Caveira de cartola", "caveira", "oatl", 12, "neo", "skull wearing a top hat with cards", ALTO)
D("caveira_vela", "Caveira e vela", "caveira", "oatl", 12, "trad", "skull with a melting candle on top", ALTO)
D("caveira_boi", "Crânio de boi", "caveira", "tocme", 15, "pont", "bull skull with feathers, front view")
D("ossos_danca", "Esqueleto dançando", "caveira", "atl", 12, "trad", "dancing skeleton with hat", ALTO)
D("adaga", "Adaga", "clássico", "atlfn", 12, "trad", "dagger with ornate handle and a drop of blood", ALTO)
D("espada_ramos", "Espada com ramos", "guerreiro", "atflc", 18, "fina", "medieval sword with vines and small flowers around the blade", ALTO)
D("katana", "Katana", "oriental", "afltc", 22, "jap", "katana sword with cherry blossoms", (320, 768))
D("machados", "Machados cruzados", "guerreiro", "opctu", 13, "grav", "two crossed viking axes with rope")
D("martelo_norte", "Martelo nórdico", "mito", "oamtu", 11, "grav", "nordic war hammer with knotwork carvings and lightning", ALTO)
D("kabuto", "Elmo de samurai", "oriental", "otcam", 15, "jap", "samurai kabuto helmet with face mask")
D("mascaras", "Máscaras de teatro", "símbolo", "oatmc", 13, "chic", "two theater masks, one laughing and one crying, with smoke")
D("lucha", "Máscara de luta livre", "luta", "oatl", 10, "trad", "original lucha libre wrestling mask with flames pattern")
D("luvas_boxe", "Luvas penduradas", "luta", "oatmlu", 11, "trad", "pair of old boxing gloves hanging from laces", ALTO)
D("soco_bandagem", "Punho com bandagem", "luta", "oatmcl", 11, "real", "clenched fist wrapped with hand wraps, front view")
D("octogono", "Jaula e corrente", "luta", "opctm", 13, "trad", "octagon badge with chain link fence pattern inside and two crossed fists with wrapped hands in the middle")
D("joelho_muay", "Lutador tailandês", "luta", "tolac", 16, "jap", "muay thai fighter throwing a flying knee, headband", ALTO)
D("jiu_jitsu", "Encarada", "luta", "oatcl", 13, "preto", "two boxers silhouettes face to face, staring at each other, profile view")
D("faixa_no", "Faixa amarrada", "luta", "oatl", 11, "trad", "black martial arts belt with a tight flat knot in the middle and two hanging ends, front view", LARGO)
D("soqueira_rosa", "Algemas e rosa", "clássico", "oatlp", 11, "trad", "handcuffs with a rose in the middle", LARGO)
D("cartas", "Quatro ases", "jogo", "oatlx", 10, "trad", "fan of four playing cards, each card with only one big suit symbol, spade heart diamond club, flames behind")
D("dados", "Dados", "jogo", "oatln", 7, "trad", "pair of dice with motion lines")
D("ferradura", "Ferradura da sorte", "clássico", "oatlk", 8, "trad", "horseshoe with four leaf clover and star")
D("relogio_bolso", "Relógio de bolso", "tempo", "oabt", 12, "real", "pocket watch with chain, roman dial", ALTO)
D("ampulheta", "Ampulheta", "tempo", "aotl", 11, "trad", "hourglass with wings", ALTO)
D("bussola", "Bússola", "viagem", "oaktuc", 11, "pont", "compass rose with fine circles")
D("ancora", "Âncora", "mar", "oaxlnt", 9, "trad", "anchor with rope", ALTO)
D("timao", "Timão", "mar", "ostlu".replace("s", "a"), 10, "trad", "ship steering wheel with rope")
D("veleiro", "Veleiro", "mar", "oatp", 13, "trad", "old sailing ship with waves and sun")
D("escafandro", "Mergulhador antigo", "mar", "oatl", 13, "grav", "antique diving helmet with octopus tentacles")
D("microfone", "Microfone antigo", "música", "oatlx", 9, "trad", "vintage microphone with stars and blank ribbon", ALTO)
D("violao", "Violão e rosa", "música", "aoft", 14, "neo", "acoustic guitar with rose", ALTO)
D("toca_fitas", "Som antigo", "música", "oatl", 10, "trad", "boombox cassette player")
D("pistoes", "Pistões cruzados", "máquina", "oatlu", 11, "trad", "two crossed engine pistons with flames")
D("avioneta", "Avião antigo", "viagem", "oapt", 13, "grav", "vintage propeller airplane with clouds", LARGO)
D("montanha_circulo", "Montanhas no círculo", "natureza", "oatlu", 9, "pont", "mountains and pine trees inside a circle with stars")
D("onda_circulo", "Onda no círculo", "mar", "oatlu", 8, "grav", "ocean wave inside a circle with sun")
D("palmeiras", "Palmeiras ao pôr do sol", "lugar", "oatl", 10, "preto", "palm trees silhouettes with striped sun")
D("vulcao", "Vulcão", "natureza", "oatl", 11, "grav", "erupting volcano with smoke and lava")
D("torii", "Portal e sol", "oriental", "oatlc", 12, "jap", "torii gate with red sun, waves and pine")
D("lanterna", "Lanterna de papel", "oriental", "oatl", 12, "jap", "japanese paper lantern with smoke and maple leaves", ALTO)
D("leque", "Leque de guerra", "oriental", "okat", 13, "jap", "open folding fan with wave pattern", LARGO)
D("terco", "Terço", "religioso", "axkpdl", 14, "chic", "rosary beads with cross hanging", ALTO)
D("cruz_asas", "Cruz com asas", "religioso", "cuope", 16, "chic", "stone cross with wings, symmetrical", LARGO)
D("cruz_celta", "Cruz de nós", "religioso", "oatcu", 13, "grav", "celtic cross with interlaced knotwork", ALTO)
D("pomba", "Pomba com ramo", "religioso", "omkpna", 10, "chic", "dove flying with an olive branch and light rays")
D("coroa_espinhos", "Coroa de espinhos", "religioso", "hoac", 15, "real", "woven ring of twisted thorny branches, crown of thorns, oval seen from slightly above", LARGO)
D("olho_lagrima", "Olho com lágrima", "rosto", "oaxuc", 9, "real", "realistic human eye with a tear", LARGO)
D("labios", "Lábios", "rosto", "nkft", 6, "real", "woman lips biting", LARGO)
D("cigana", "Cigana", "rosto", "oatl", 13, "trad", "traditional woman portrait with headscarf, earrings and rose", ALTO)
D("marinheiro", "Velho marinheiro", "rosto", "oatl", 13, "trad", "old bearded sailor with pipe and cap", ALTO)
D("pirata", "Pirata", "rosto", "oatl", 13, "trad", "pirate skull with hat and crossed swords")
D("robo", "Robô antigo", "espaço", "oatl", 10, "trad", "vintage toy robot", ALTO)
D("disco_voador", "Disco voador", "espaço", "oatl", 9, "pont", "classic round flying saucer hovering above pine trees, cone of light beam going down", ALTO)
D("saturno", "Planeta com anéis", "espaço", "oakxnl", 7, "pont", "ringed planet with stars")
D("foguete", "Foguete", "espaço", "oatl", 9, "trad", "vintage rocket taking off", ALTO)
D("diamante", "Diamante", "símbolo", "xnoahr", 6, "trad", "cut diamond with shine lines")
D("coroa_rei", "Coroa de rei", "símbolo", "nxoakhu", 8, "real", "royal crown with jewels", LARGO)
D("coroa_rainha", "Coroa de rainha", "símbolo", "nxoaku", 7, "fina", "delicate queen tiara crown", LARGO)
D("chave_antiga", "Chave antiga", "símbolo", "akfnl", 9, "trad", "antique skeleton key with heart shaped handle", ALTO)
D("cadeado", "Cadeado coração", "símbolo", "xnakol", 7, "trad", "heart shaped padlock with keyhole and chain")
D("lampada", "Lâmpada com flor", "símbolo", "aotl", 8, "fina", "light bulb with a small flower inside", ALTO)
D("livro", "Livro aberto", "símbolo", "aotu", 9, "fina", "open book with plants growing from the pages")
D("bomba", "Bomba antiga", "clássico", "oatl", 8, "trad", "round cartoon bomb with lit fuse")
D("pimenta_fogo", "Pimentas em chamas", "clássico", "oatl", 9, "trad", "chili peppers with flames")
D("touro_mecanico", "Lobo de capuz", "bicho", "otla", 13, "neo", "wolf wearing a hood with glowing eyes", ALTO)
D("anjo_menino", "Anjinho", "religioso", "omtal", 12, "chic", "cherub baby angel with wings on a cloud")
D("leoa_filhote", "Leoa e filhote", "bicho", "otcmf", 18, "real", "lioness resting her head over a small lion cub that leans on her chest, two separate animals")
D("pegada_bebe", "Pezinho de bebê", "família", "mkaon", 6, "pont", "baby footprint")
D("ninho", "Andorinha e ninho", "família", "omatc", 13, "neo", "bird feeding chicks in a nest on a branch")

# --- Pequenas de traço fino -------------------------------------------------------------------------------------------
for ident, nome, tema, partes, cm, texto in [
    ("mini_borboleta", "Borboletinha", "bicho", "xnkurad", 3.5, "tiny butterfly"), ("mini_rosa", "Rosinha", "flor", "xnkurad", 4, "tiny rose with stem"),
    ("mini_andorinha", "Andorinha pequena", "bicho", "xnkurad", 4, "tiny swallow bird silhouette"), ("mini_lua_flor", "Lua com flor", "símbolo", "nkuad", 4.5, "small crescent moon with a flower"),
    ("mini_sol", "Solzinho", "símbolo", "xnkuad", 3.5, "small hand drawn sun with rays"), ("mini_onda", "Ondinha", "mar", "xnkad", 4, "minimal ocean wave"),
    ("mini_montanha", "Montanhas de linha", "natureza", "xnkad", 5, "minimal mountain range line"), ("mini_gato", "Gatinho", "bicho", "xnkad", 4, "tiny sitting cat seen from behind"),
    ("mini_cereja", "Cerejas", "clássico", "xnkadr", 3.5, "pair of cherries"), ("mini_cogumelo", "Cogumelinho", "natureza", "xad", 4, "tiny mushroom"),
    ("mini_abelha", "Abelhinha", "bicho", "xnkad", 3, "tiny bee"), ("mini_baleia", "Baleinha", "mar", "xnkad", 4, "tiny whale"), ("mini_tartaruga", "Tartaruguinha", "mar", "xnkad", 4, "tiny sea turtle"),
    ("mini_elefante", "Elefantinho", "bicho", "xnkad", 4, "tiny elephant"), ("mini_aviao", "Avião de papel", "viagem", "xnkad", 5, "paper plane with dashed loop trail"), ("mini_xicara", "Xícara", "símbolo", "xad", 4, "tiny coffee cup with steam"),
    ("mini_caveira", "Caveirinha", "caveira", "xnrahud", 3, "tiny skull"), ("mini_adaga", "Adaguinha", "clássico", "xnrad", 5, "tiny dagger"), ("mini_cobra", "Cobrinha", "bicho", "xnrad", 5, "tiny curled snake"),
    ("mini_escorpiao", "Escorpião pequeno", "bicho", "xnruad", 4, "tiny scorpion"), ("mini_trevo", "Trevo", "símbolo", "xnkard", 3, "four leaf clover"), ("mini_dente_leao", "Dente-de-leão", "flor", "akuf", 9, "dandelion with seeds blowing away"),
    ("mini_pena", "Peninha", "natureza", "xnkuad", 6, "small feather"), ("mini_beija_flor", "Beija-flor pequeno", "bicho", "nkuad", 5, "tiny hummingbird"), ("mini_ramo", "Raminho", "natureza", "xnkuad", 6, "small leafy twig"),
    ("mini_pimenta", "Pimenta", "clássico", "xnad", 4, "single chili pepper"), ("mini_raposa", "Raposinha", "bicho", "xnkad", 4, "tiny sleeping fox"), ("mini_aranha", "Aranhinha", "bicho", "xnrhu", 3, "tiny spider hanging from a thread"),
    ("mini_vela", "Velinha", "símbolo", "xad", 4, "small candle burning"), ("mini_foguete", "Foguetinho", "espaço", "xad", 4, "tiny rocket"), ("mini_luva", "Luvinha de boxe", "luta", "xnkard", 4, "tiny boxing glove"),
    ("mini_punho", "Punho pequeno", "luta", "xnkad", 4, "tiny clenched fist"), ("mini_lobo", "Lobinho", "bicho", "xnkad", 4, "tiny howling wolf"), ("mini_leao", "Leãozinho", "bicho", "xnkad", 4, "tiny lion face line"),
    ("mini_anjo", "Anjinho de linha", "religioso", "xnkad", 5, "tiny angel line drawing"), ("mini_maos", "Mãozinhas em oração", "religioso", "xnkad", 5, "tiny praying hands"), ("mini_olho", "Olhinho", "símbolo", "xnuad", 4, "small eye with lashes line"),
    ("mini_fogo", "Chaminha", "clássico", "xnkard", 3, "small flame"), ("mini_bike", "Bicicleta", "viagem", "ad", 6, "small bicycle line drawing"), ("mini_arvore", "Pinheirinho", "natureza", "xnad", 5, "tiny pine tree"),
]:
    D(ident, nome, tema, partes, cm, "fina", texto, (448, 448))

# --- Fechadas: a folha inteira é tinta e dá a volta no braço ou na perna ----------------------------------------------
CHEIA = "dense full bleed black and grey tattoo artwork filling the entire rectangular canvas edge to edge, dark smoky shaded background between the elements, no empty white areas, flat flash sheet, black ink only, monochrome, no arm, no body, no skin, no text, no letters, no frame, no border"


def M(ident, nome, tema, estilo, texto, partes="balt"):
    D(ident, nome, tema, partes, 34, estilo, "", (800, 640), True)
    DESENHOS[-1]["texto"] = "%s, %s, %s" % (texto, ESTILO[estilo], CHEIA)


M("fechada_carpa", "Fechada japonesa, carpas", "japão", "jap", "two koi fish swimming through big waves, wind bars, chrysanthemums and maple leaves")
M("fechada_dragao", "Fechada japonesa, dragão", "japão", "jap", "japanese dragon body winding through clouds, wind bars and peonies, big scales")
M("fechada_samurai", "Fechada samurai", "japão", "jap", "samurai warrior with helmet and katana, cherry blossoms, temple roof, waves")
M("fechada_leao", "Fechada leão e relógio", "clássico", "real", "lion head, antique pocket watch, roses and stairs, smoke between them")
M("fechada_lobos", "Fechada floresta e lobos", "natureza", "real", "wolf heads in a dark pine forest with moon, mist and ravens")
M("fechada_norte", "Fechada nórdica", "nórdico", "grav", "viking longship in a storm, bearded warrior with axe, ravens, interlaced knotwork")
M("fechada_fe", "Fechada religiosa", "religioso", "real", "praying hands with rosary, dove, cathedral window, angel statue, clouds and light rays")
M("fechada_rua", "Fechada de rua", "chicano", "chic", "woman with clown face paint, roses, dice, playing cards, old city skyline, smoke")
M("fechada_mar", "Fechada do mar", "mar", "grav", "kraken octopus tentacles wrapping an old sailing ship, waves, compass rose, anchor")
M("fechada_onca", "Fechada mata e onça", "brasil", "real", "jaguar face among jungle leaves, macaw, monstera and palm leaves, vines")
M("fechada_grega", "Fechada grega", "grego", "real", "greek god marble statue heads, columns, laurel, lightning and clouds")
M("fechada_maquina", "Fechada biomecânica", "máquina", "real", "biomechanical gears, pistons, cables and metal plates, torn layers")
M("fechada_caveiras", "Fechada caveiras e rosas", "caveira", "neo", "many skulls with roses and leaves between them")
M("fechada_flores", "Fechada de flores", "flor", "neo", "peonies, roses, lilies and leaves packed together, butterflies")
M("fechada_asteca", "Fechada asteca", "mexicano", "grav", "aztec eagle warrior, stone calendar fragments, feathered serpent, step pyramid")
M("fechada_espaco", "Fechada do espaço", "espaço", "pont", "planets, saturn, astronaut helmet, nebula clouds and stars")

# --- Tribal que precisa de mão solta ----------------------------------------------------------------------------------
D("tribal_ombro", "Tribal do ombro", "ornamento", "obtlm", 17, "trib", "neo tribal shoulder piece, thick curved blades flowing outwards, sharp points, abstract")
D("tribal_braco", "Tribal comprido", "ornamento", "batl", 21, "trib", "long vertical neo tribal piece, interlocking curved blades and hooks, abstract", ALTO)
D("tribal_lombar", "Tribal da lombar", "ornamento", "cg", 27, "trib", "wide symmetrical neo tribal piece with central point and curved wings, abstract", LARGO)
D("tribal_cabeca", "Tribal da cabeça", "ornamento", "ho", 18, "trib", "curved neo tribal flame piece sweeping to one side, long sharp points, abstract", LARGO)
D("tribal_perna", "Tribal da perna", "ornamento", "tlf", 30, "trib", "tall vertical neo tribal piece, thick blades and thorns following a curved spine, abstract", ALTO)
D("sigilo_braco", "Sigilo de braço", "ornamento", "obatlf", 19, "trib", "cyber sigilism, thin sharp chrome thorns branching along a vertical line, abstract", ALTO)
D("sigilo_pescoco", "Sigilo do pescoço", "ornamento", "nho", 11, "trib", "cyber sigilism ornament, thin curved thorns and spikes, abstract", ALTO)
D("sigilo_rosto", "Lâminas no rosto", "ornamento", "rhn", 6, "trib", "small vertical ornament of three thin curved sharp blades, abstract, minimal", ALTO)
D("chama_tribal", "Chama tribal", "ornamento", "lath", 20, "trib", "tribal flames rising, abstract", ALTO)
D("sol_tribal", "Sol tribal", "ornamento", "ocmlu", 13, "trib", "tribal sun with curved pointed rays")
