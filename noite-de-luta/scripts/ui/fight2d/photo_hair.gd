extends RefCounted
## Corte e barba da pessoa fotografada no retrato (PersonCast). A ficha sorteia o penteado antes de escolher a
## pessoa, e a troca mais próxima às vezes era um repartido na luta e uma franja no cartaz: aqui a foto manda
## no caminho do fio, na altura e no volume dos lados.

const Cast := preload("res://scripts/generation/person_cast.gd")
## Cabelo que passa do ombro ou já vem preso na foto: na luta ele vai preso.
const LONG := ["tranca", "preso", "longo", "medio", "cacho_longo", "cacho_medio"]

## Por corte do banco: altura no alto e nos lados em raios da cabeça, franja, topete, sentido do pente e risca.
const CUTS := {
	"raspado": {"buzz": true, "top": 0.035, "side": 0.02, "front": 0.0, "lift": 0.0, "flow": -1, "part": 0},
	"ralo": {"buzz": false, "top": 0.06, "side": 0.03, "front": 0.0, "lift": 0.0, "flow": -1, "part": 0},
	"curto": {"buzz": false, "top": 0.10, "side": 0.035, "front": 0.25, "lift": 0.0, "flow": -1, "part": 0},
	"franja": {"buzz": false, "top": 0.15, "side": 0.045, "front": 0.62, "lift": 0.0, "flow": -1, "part": 0},
	"social": {"buzz": false, "top": 0.14, "side": 0.045, "front": 0.2, "lift": 0.0, "flow": -1, "part": 0},
	"topete": {"buzz": false, "top": 0.24, "side": 0.045, "front": 0.0, "lift": 1.0, "flow": 0, "part": 0},
	"crespo": {"buzz": false, "top": 0.10, "side": 0.05, "front": 0.1, "lift": 0.0, "flow": -1, "part": 0, "curly": true, "fiber": 3},
	"afro": {"buzz": false, "top": 0.36, "side": 0.26, "front": 0.1, "lift": 0.0, "flow": -1, "part": 0, "curly": true, "fiber": 3},
	"cacho": {"buzz": false, "top": 0.24, "side": 0.09, "front": 0.4, "lift": 0.0, "flow": -1, "part": 0, "curly": true, "fiber": 2},
	"cacho_medio": {"buzz": false, "top": 0.32, "side": 0.16, "front": 0.4, "lift": 0.0, "flow": -1, "part": 0, "curly": true, "fiber": 2},
}
## Altura do alto do cabelo na foto, em distâncias do olho ao queixo: mediana de 134 retratos por corte.
const TALL := {"careca": 0.89, "raspado": 0.95, "ralo": 0.96, "curto": 0.99, "social": 1.01, "franja": 1.005, "topete": 1.085, "crespo": 1.04,
	"afro": 1.23, "cacho": 1.10, "cacho_medio": 1.12}
## Barbas do banco que fecham o rosto: nelas o amarelado do queixo é fio, não mancha.
const FULL := ["curta", "cheia", "longa", "cavanhaque", "sem_bigode", "bigode"]

## Barba curta do catálogo, para quem aparece barbado na foto e não na ficha.
const SHORT_BEARD := 2

## Cor do fio claro na luz, pelo nome que o banco dá a ela. A luz do estúdio vem de lado e deixa o loiro e o ruivo
## meio castanhos na foto; sem isto eles entravam na luta com o cabelo de outra pessoa.
const NAMED := {"blonde": Color8(158, 124, 88), "bleached platinum blonde": Color8(196, 176, 142), "dirty blonde": Color8(126, 95, 66),
	"ginger red": Color8(142, 82, 48), "light brown": Color8(108, 79, 56), "gray": Color8(142, 137, 131)}


static func true_tone(lit: Color, called: String) -> Color:
	# "Loiro escuro" e "castanho claro" o banco dá também a quem saiu moreno na foto: aí ela pesa mais.
	return lit.lerp(NAMED[called], 0.2 if called in ["dirty blonde", "light brown"] else 0.5) if NAMED.has(called) else lit


static func person(f: Fighter) -> Dictionary:
	var id := Cast.first_of(int(f.look.get(Cast.FIELD, -1)))
	return Cast.People.people[id] if Cast.People.has(id, f.is_female()) else {}


## O corte que se vê na foto. `corte` é o que foi pedido ao gerar a pessoa; `visto`, o que a foto mostra quando não obedeceu.
static func cut(f: Fighter) -> String:
	var who := person(f)
	return String(who.get("visto", who.get("corte", "")))


## Alto, lado, franja, onda e pente medidos na foto (`tools/retratos_hd/22_cabelo.py`). Vazio: não há medida.
static func seen_size(f: Fighter) -> Array:
	return person(f).get("pelo", [])


## Quanto fio branco a pessoa da foto tem. A ficha sorteia a idade do cabelo sem saber quem é a pessoa, e o moreno do
## retrato entrava grisalho na luta. Negativo: não há pessoa, vale a ficha.
static func silver(f: Fighter) -> float:
	var called := String(person(f).get("cor", ""))
	return -1.0 if called == "" else float({"graying dark": 0.45, "gray": 0.85}.get(called, 0.0))


static func bearded(f: Fighter) -> bool:
	return String(person(f).get("barba", "")) in FULL


## Como o cabelo comprido vai preso na luta, na numeração de `Rig2D.tie_of`: 1 duas tranças, 2 uma, 3 coque
## baixo, 5 rabo. Ela, de trança na foto, entra de trança; de cabelo preso, de rabo ou coque; o solto é preso por
## sorteio próprio do rosto. Ele prende atrás. Zero deixa como a ficha manda. 4 é o coque alto.
static func tied(label: String, female: bool, seed_value: int) -> int:
	if female and label in ["cacho", "afro"]:
		# O cacho solto do retrato vai até o queixo. Na luta ela prende: sem isto virava um corte alto de homem.
		return 4 if label == "afro" else (3 if absi(hash([seed_value, "preso na luta"])) % 100 < 50 else 5)
	if not label in LONG or (not female and label in ["tranca", "cacho_medio"]):
		return 0
	if label == "tranca":
		return 1
	var x := absi(hash([seed_value, "preso na luta"])) % 100
	if not female:
		return 3 if label != "longo" or x < 55 else 5
	if label == "preso":
		return 5 if x < 55 else 3
	return 1 if x < 45 else (2 if x < 70 else (5 if x < 90 else 3))


## Cabelo comprido puxado para trás. O volume e o resto do desenho são os mesmos para todas.
static func gathered(shape: Dictionary, label: String) -> Dictionary:
	var out := shape.duplicate()
	out.merge({"buzz": false, "bald": false, "ridge": false, "strands": false, "flat": false, "rows": 0, "bun": HairShape.BUN_NONE, "part": 0, "front": 0.0, "lift": 0.0, "fd": 0,
		"top": 0.12, "side": 0.10, "back": 1.0, "op": 1.0, "curly": label.begins_with("cacho") or label == "afro"}, true)
	if label == "afro":
		out["fiber"] = 3
	return out


## `shape` é a silhueta da ficha. Quando a pessoa do retrato tem corte curto, ele vale também para a nuca: a ficha de
## cabelo comprido punha uma franja de tigela em quem aparecia de cabelo curto. Moicano e cabeça raspada ficam.
static func fit(shape: Dictionary, label: String, face: Dictionary, seen: Dictionary, size := []) -> Dictionary:
	if label == "tranca" and not shape.is_empty() and not bool(face.get("fem", false)):
		# Trança rente deles: carreiras na cabeça toda, sem coque nem mecha caindo, como no retrato.
		var rows := shape.duplicate()
		rows.merge({"buzz": false, "bald": false, "ridge": false, "strands": false, "bun": HairShape.BUN_NONE, "back": 0.0, "rows": maxi(6, int(shape.get("rows", 0))), "fd": 0, "curly": true, "fiber": 3}, true)
		return rows
	if not CUTS.has(label) or shape.is_empty() or bool(shape.get("bald", false)) or bool(shape.get("ridge", false)):
		return shape
	var own: Dictionary = CUTS[label]
	var out := shape.duplicate()
	out.merge({"strands": false, "rows": 0, "bun": HairShape.BUN_NONE, "back": minf(float(shape.get("back", 0.0)), 0.12)}, true)
	out.merge(own, true)
	if not own.has("curly"):
		# Cabelo crespo cortado baixo continua crespo; o resto da foto é liso.
		var coil := int(face.get("texture", 0)) >= 3
		out.curly = coil
		out.fiber = 3 if coil else mini(int(shape.get("fiber", 0)), 1)
	if size.size() >= 3:
		# Medido nesta pessoa: a altura, o volume dos lados e a franja são os da foto, não os de um corte médio.
		out.top = float(size[0]) / maxf(0.5, float(face.get("hair_volume", 1.0)) if not bool(out.buzz) else 1.0)
		out.side = float(size[1]) / maxf(0.5, float(face.get("hair_volume", 1.0)) if not bool(out.buzz) else 1.0)
		out.front = float(size[2]) * 0.8
		out.wave = float(size[3]) if size.size() > 3 and not bool(out.get("curly", false)) else 0.0
		out.sweep = float(size[4]) if size.size() > 4 else 0.0
		# Lado rente é degradê alto; lado cheio não tem degradê nenhum.
		out.fd = 2 if float(size[1]) < 0.022 else (1 if float(size[1]) < 0.045 else 0)
		return out
	if not bool(out.buzz):
		# Mais alto ou mais baixo que o comum do corte, como na foto.
		var reach: PackedFloat32Array = seen.get("raio", PackedFloat32Array())
		if reach.size() == HumanPortrait.RIM and float(seen.get("queixo", 0.0)) > 0.5:
			var ratio := (reach[HumanPortrait.RIM / 2] + float(seen.olho)) / float(seen.queixo)
			out.top = clampf(float(own.top) + (ratio - float(TALL[label])) * 0.8, float(own.top) * 0.55, float(own.top) * 1.6)
	# O degradê sorteado na ficha é mais alto que o da maioria das fotos: fica no máximo o médio.
	out.fd = mini(int(shape.get("fd", 0)), 2)
	return out
