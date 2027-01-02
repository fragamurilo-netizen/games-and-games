extends RefCounted
## As moças da placa: mulheres adultas e fictícias, cada uma com o rosto, a pele, o cabelo e o corpo dela.
## O rosto é de alguém do banco de retratos (`PersonBank`: gente gerada, ninguém de verdade) e passa pelo mesmo caminho do
## atleta, por isso a cabeça na arena tem a mesma qualidade. Quem está aqui saiu do sorteio dos atletas (`PersonBank.STAFF`).
## Uniforme da casa, como nos eventos de verdade. Nada daqui mexe no sorteio da luta.
const Cast := preload("res://scripts/generation/person_cast.gd")

## Número da ficha só para a chave do retrato: nenhum atleta chega perto.
const FIRST_ID := 7700000

## Quatro turmas, e cada noite leva uma de cada: negras, morenas, loiras e ruivas, asiáticas e castanhas.
## gente: pessoa no banco. cm, kg, e de 0 a 1: ms músculo, bf gordura, bu busto, ws cintura, hp quadril.
## hs: penteado do catálogo (raiz e cor no couro). corte: medidas de barbeiro do cabelo solto (`HumanPortrait.barbered`);
## preso: penteado preso (`Rig2D.tie`), para quem usa trança.
const CREWS := [
	[
		{"nome": "Dandara", "gente": 492, "idade": 26, "cm": 172, "kg": 61.0, "ms": 0.50, "bf": 0.20, "bu": 0.50, "ws": 0.30, "hp": 0.62, "hs": 32,
			"corte": {"lado": 32.0, "nuca": 36.0, "frente": 28.0, "volume": 3.8, "volume_lado": 4.2, "onda": 22.0, "camadas": 0.7, "risca": 0.10, "cor": ["#2b201a", "#4a372b", "#6b4f3c"]}},
		{"nome": "Zuri", "gente": 750, "idade": 27, "cm": 175, "kg": 62.5, "ms": 0.56, "bf": 0.19, "bu": 0.42, "ws": 0.28, "hp": 0.55, "hs": 240, "preso": 1},
		{"nome": "Naomi", "gente": 397, "idade": 28, "cm": 170, "kg": 60.0, "ms": 0.52, "bf": 0.20, "bu": 0.45, "ws": 0.34, "hp": 0.66, "hs": 6,
			"corte": {"lado": 9.5, "nuca": 9.0, "frente": 9.5, "volume": 6.0, "volume_lado": 6.0, "onda": 9.0, "camadas": 0.1, "arma": 1.0, "cor": ["#1a1412", "#2c211c", "#44322a"]}},
		{"nome": "Imani", "gente": 245, "idade": 28, "cm": 168, "kg": 58.5, "ms": 0.48, "bf": 0.21, "bu": 0.55, "ws": 0.32, "hp": 0.68, "hs": 76,
			"corte": {"lado": 38.0, "nuca": 42.0, "frente": 34.0, "volume": 2.8, "volume_lado": 2.4, "onda": 36.0, "camadas": 0.5, "risca": 0.08, "cor": ["#1c1613", "#33251f", "#4c382d"]}},
	],
	[
		{"nome": "Luana", "gente": 1030, "idade": 30, "cm": 168, "kg": 59.0, "ms": 0.46, "bf": 0.215, "bu": 0.55, "ws": 0.30, "hp": 0.68, "hs": 76,
			"corte": {"lado": 38.0, "nuca": 42.0, "frente": 34.0, "volume": 2.4, "volume_lado": 1.7, "onda": 46.0, "camadas": 0.5, "risca": 0.12, "cor": ["#33261f", "#553e31", "#6a4b38"]}},
		{"nome": "Yasmin", "gente": 582, "idade": 25, "cm": 166, "kg": 57.0, "ms": 0.44, "bf": 0.215, "bu": 0.48, "ws": 0.34, "hp": 0.62, "hs": 32,
			"corte": {"lado": 36.0, "nuca": 40.0, "frente": 32.0, "volume": 3.0, "volume_lado": 2.8, "onda": 32.0, "camadas": 0.8, "risca": -0.08, "cor": ["#1e1714", "#2e2019", "#6e4b36"]}},
		{"nome": "Jade", "gente": 1095, "idade": 31, "cm": 171, "kg": 62.0, "ms": 0.50, "bf": 0.21, "bu": 0.58, "ws": 0.33, "hp": 0.66, "hs": 32,
			"corte": {"lado": 40.0, "nuca": 44.0, "frente": 36.0, "volume": 3.0, "volume_lado": 2.6, "onda": 36.0, "camadas": 0.7, "risca": -0.10, "cor": ["#2b1f19", "#47301f", "#5e3f2c"]}},
		{"nome": "Nina", "gente": 247, "idade": 26, "cm": 169, "kg": 58.0, "ms": 0.45, "bf": 0.205, "bu": 0.44, "ws": 0.28, "hp": 0.55, "hs": 76,
			"corte": {"lado": 34.0, "nuca": 38.0, "frente": 30.0, "volume": 2.5, "volume_lado": 1.8, "onda": 40.0, "camadas": 0.5, "risca": 0.04, "cor": ["#2c1f19", "#4b3026", "#5a382a"]}},
		{"nome": "Samira", "gente": 28, "idade": 29, "cm": 170, "kg": 60.0, "ms": 0.43, "bf": 0.22, "bu": 0.60, "ws": 0.30, "hp": 0.64, "hs": 76,
			"corte": {"lado": 42.0, "nuca": 46.0, "frente": 38.0, "volume": 2.6, "volume_lado": 2.0, "onda": 36.0, "camadas": 0.6, "risca": 0.0, "cor": ["#1c1715", "#2e241f", "#35281f"]}},
	],
	[
		{"nome": "Ingrid", "gente": 376, "idade": 27, "cm": 177, "kg": 64.0, "ms": 0.48, "bf": 0.205, "bu": 0.50, "ws": 0.32, "hp": 0.52, "hs": 76,
			"corte": {"lado": 36.0, "nuca": 40.0, "frente": 32.0, "volume": 2.6, "volume_lado": 2.4, "onda": 44.0, "camadas": 0.6, "risca": 0.02, "cor": ["#8a6c50", "#b08a62", "#cfaa7a"]}},
		{"nome": "Sofie", "gente": 520, "idade": 26, "cm": 174, "kg": 60.5, "ms": 0.44, "bf": 0.20, "bu": 0.42, "ws": 0.30, "hp": 0.48, "hs": 8,
			"corte": {"lado": 40.0, "nuca": 44.0, "frente": 36.0, "volume": 2.2, "volume_lado": 1.6, "onda": 50.0, "camadas": 0.2, "risca": 0.0, "cor": ["#7e6244", "#ab8a5f", "#d0b489"]}},
		{"nome": "Vitória", "gente": 392, "idade": 31, "cm": 168, "kg": 59.0, "ms": 0.56, "bf": 0.19, "bu": 0.52, "ws": 0.30, "hp": 0.60, "hs": 8,
			"corte": {"lado": 36.0, "nuca": 40.0, "frente": 32.0, "volume": 2.5, "volume_lado": 2.0, "onda": 44.0, "camadas": 0.4, "risca": 0.10, "cor": ["#7c624a", "#b39a78", "#c4a67e"]}},
		{"nome": "Scarlet", "gente": 127, "idade": 30, "cm": 173, "kg": 62.0, "ms": 0.47, "bf": 0.21, "bu": 0.56, "ws": 0.29, "hp": 0.60, "hs": 76,
			"corte": {"lado": 40.0, "nuca": 44.0, "frente": 36.0, "volume": 2.8, "volume_lado": 2.6, "onda": 48.0, "camadas": 0.6, "risca": 0.0, "cor": ["#7c432a", "#9a5230", "#a85a34"]}},
		{"nome": "Maeve", "gente": 228, "idade": 26, "cm": 167, "kg": 57.5, "ms": 0.45, "bf": 0.21, "bu": 0.46, "ws": 0.33, "hp": 0.56, "hs": 76,
			"corte": {"lado": 32.0, "nuca": 35.0, "frente": 28.0, "volume": 3.0, "volume_lado": 3.0, "onda": 34.0, "camadas": 0.6, "risca": 0.06, "cor": ["#7a4327", "#98562f", "#a4602f"]}},
	],
	[
		{"nome": "Mei", "gente": 91, "idade": 27, "cm": 168, "kg": 56.0, "ms": 0.44, "bf": 0.205, "bu": 0.40, "ws": 0.32, "hp": 0.46, "hs": 8,
			"corte": {"lado": 40.0, "nuca": 44.0, "frente": 36.0, "volume": 1.5, "volume_lado": 0.9, "onda": 0.0, "camadas": 0.1, "risca": 0.02, "cor": ["#1a1614", "#2a221f", "#2c231f"]}},
		{"nome": "Hana", "gente": 464, "idade": 25, "cm": 165, "kg": 54.5, "ms": 0.42, "bf": 0.21, "bu": 0.44, "ws": 0.33, "hp": 0.48, "hs": 76,
			"corte": {"lado": 34.0, "nuca": 38.0, "frente": 30.0, "volume": 2.1, "volume_lado": 1.6, "onda": 42.0, "camadas": 0.5, "risca": 0.08, "cor": ["#1e1715", "#2c221f", "#2f2420"]}},
		{"nome": "Kalani", "gente": 292, "idade": 26, "cm": 166, "kg": 57.0, "ms": 0.48, "bf": 0.205, "bu": 0.46, "ws": 0.31, "hp": 0.58, "hs": 76,
			"corte": {"lado": 36.0, "nuca": 40.0, "frente": 32.0, "volume": 2.2, "volume_lado": 1.6, "onda": 40.0, "camadas": 0.5, "risca": -0.04, "cor": ["#251b17", "#452d21", "#553524"]}},
		{"nome": "Helena", "gente": 409, "idade": 32, "cm": 171, "kg": 60.0, "ms": 0.46, "bf": 0.21, "bu": 0.52, "ws": 0.30, "hp": 0.58, "hs": 76,
			"corte": {"lado": 38.0, "nuca": 42.0, "frente": 34.0, "volume": 2.6, "volume_lado": 2.0, "onda": 46.0, "camadas": 0.6, "risca": 0.0, "cor": ["#40302a", "#5c4233", "#6e4d3a"]}},
		{"nome": "Bianca", "gente": 34, "idade": 28, "cm": 169, "kg": 58.5, "ms": 0.45, "bf": 0.21, "bu": 0.50, "ws": 0.29, "hp": 0.60, "hs": 76,
			"corte": {"lado": 30.0, "nuca": 34.0, "frente": 26.0, "volume": 3.0, "volume_lado": 2.8, "onda": 30.0, "camadas": 0.7, "risca": 0.08, "cor": ["#191614", "#241e1b", "#2a211d"]}},
	],
]

static var _cards := {}


## Quem leva a placa: `slot` de 0 a 3 dentro da noite. A ordem das turmas e quem vem de cada uma saem de `seed_v`.
static func pick(seed_v: int, slot: int) -> Dictionary:
	var order := [0, 1, 2, 3]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_v, "turmas da placa"])
	for i in range(3, 0, -1):
		var k := rng.randi() % (i + 1)
		var keep: int = order[i]
		order[i] = order[k]
		order[k] = keep
	var crew: Array = CREWS[order[posmod(slot, 4)]]
	return crew[absi(hash([seed_v, "placa", posmod(slot, 4)])) % crew.size()]


static func everyone() -> Array:
	var out := []
	for crew: Array in CREWS:
		out.append_array(crew)
	return out


## A ficha dela, fora do mundo da carreira: só o que o retrato e o boneco leem.
static func card(who: Dictionary, w: GameWorld) -> Fighter:
	var key := int(who.gente)
	var f: Fighter = _cards.get(key)
	if f == null:
		f = Fighter.new()
		f.id = FIRST_ID + key
		f.first = who.nome
		f.sex = "f"
		f.face_seed = hash(["placa", key])
		f.eth = int(Cast.People.people[key].eth) if Cast.People.has(key, true) else FaceGen.E_LAT
		f.height_cm = int(who.cm)
		f.reach_cm = int(who.cm)
		f.natural_kg = float(who.kg)
		f.division = "F57"
		f.look = {"fem": 1, Cast.FIELD: Cast.pack(key, false), "hs": int(who.hs), "ms": who.ms, "bf": who.bf, "bu": who.bu, "ws": who.ws, "hp": who.hp,
			"body_h": float(who.cm), "body_kg": float(who.kg), "mk": 2, "placa": int(who.get("preso", 0))}
		_cards[key] = f
	f.birth_year = (w.year() if w != null else 2027) - int(who.idade)
	f.birth_month = 1
	return f


## Deixa o retrato dela pronto para o boneco. `then` é chamado quando a leitura termina. Volta true se já está.
static func ensure(who: Dictionary, w: GameWorld, then := Callable()) -> bool:
	return Cast.People.ready() and HumanPortrait.ensure(card(who, w), w, then)


const LOOSE := {"lado": 30.0, "nuca": 33.0, "frente": 28.0, "de": 0.0, "volume": 2.2, "volume_lado": 1.6, "risca": 0.0, "franja": "", "camadas": 0.4, "onda": 0.0,
	"solta": 0.35, "orelha": false, "alto": 0.95}


## O boneco dela, ainda sem uniforme. Sem o retrato (aparelho sem vídeo, modo desenhado) vale o rosto da ficha.
static func figure(who: Dictionary, w: GameWorld) -> Rig2D:
	var world := w if w != null else GameWorld.new()
	var r := Rig2D.from_fighter(world, card(who, world), 1.0)
	if who.has("corte"):
		var cut := LOOSE.duplicate()
		cut.merge(who.corte, true)
		r.face["corte"] = cut
		r.hair_shape = r.hair_shape.duplicate()
		r.hair_shape.merge({"back": maxf(0.5, float(r.hair_shape.get("back", 0.0))), "bun": HairShape.BUN_NONE, "strands": false, "rows": 0, "buzz": false, "bald": false}, true)
	return r
