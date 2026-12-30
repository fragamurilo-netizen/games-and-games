extends RefCounted
## Expressão e idade do retrato realista. Cada careta foi medida em pares de fotos da mesma pessoa: um
## campo diz para onde vai cada ponto do rosto e um mapa diz como a dobra muda a luz da pele. Os controles
## abaixo combinam essas medidas por metade do rosto e por lado, então são independentes entre si.
## Uma expressão é um dicionário {controle: força}. Força pode ser um número ou Vector2(esquerda, direita)
## de quem olha a imagem.

const Bank := preload("res://scripts/generation/face_bank.gd")

enum { ALL, UPPER, LOWER }

## Controle -> parcelas [medida, força, metade, lado]. Lado -1 e 1 movem só aquela metade.
const CONTROLS := {
	"sorriso": [["sorriso", 1.0, ALL, 0]],
	"riso": [["riso", 1.0, ALL, 0]],
	"tristeza": [["tristeza", 1.0, ALL, 0]],
	"raiva": [["raiva", 1.0, ALL, 0]],
	"surpresa": [["surpresa", 1.0, ALL, 0]],
	"medo": [["medo", 1.0, ALL, 0]],
	"desconfianca": [["suspeita", 1.0, ALL, 0]],
	"confusao": [["suspeita", 0.75, UPPER, 0], ["raiva", 0.25, UPPER, 0], ["tristeza", 0.45, LOWER, 0]],
	"dor": [["dor", 1.0, ALL, 0]],
	"cansaco": [["cansaco", 1.0, ALL, 0]],
	"concentracao": [["foco", 1.0, ALL, 0]],
	"grito": [["grito", 1.0, ALL, 0]],
	# Músculo a músculo.
	"erguer_sobrancelha": [["surpresa", 0.9, UPPER, 0]],
	"erguer_esquerda": [["surpresa", 0.9, UPPER, -1]],
	"erguer_direita": [["surpresa", 0.9, UPPER, 1]],
	"franzir": [["raiva", 1.0, UPPER, 0]],
	"apertar_olhos": [["riso", 0.8, UPPER, 0]],
	"piscar": [["piscada", 1.0, UPPER, 0]],
	"canto_esquerdo": [["sorriso", 1.0, LOWER, -1]],
	"canto_direito": [["sorriso", 1.0, LOWER, 1]],
	"boca_triste": [["tristeza", 1.0, LOWER, 0]],
	"labio_preso": [["foco", 1.0, LOWER, 0]],
	# Fala: a boca de cada grupo de sons.
	"fala_a": [["grito", 0.42, LOWER, 0]],
	"fala_e": [["riso", 0.38, LOWER, 0]],
	"fala_o": [["surpresa", 0.85, LOWER, 0]],
	"fala_m": [["foco", 0.55, LOWER, 0]],
}

const LEVELS := [["i42", 42.0], ["i55", 55.0], ["i68", 68.0]]


## Lista de parcelas prontas: [medida, metade, força à esquerda, força à direita].
static func moves(express: Dictionary) -> Array:
	var out := []
	for control: String in express:
		var force: Vector2 = express[control] if express[control] is Vector2 else Vector2.ONE * float(express[control])
		if force.length_squared() < 0.0001:
			continue
		for part: Array in CONTROLS.get(control, []):
			if not Bank.measures.has("x_" + String(part[0])):
				continue
			var both := force * float(part[1])
			if int(part[3]) != 0:
				both *= Vector2(1.0, 0.0) if int(part[3]) < 0 else Vector2(0.0, 1.0)
			out.append([String(part[0]), int(part[2]), both.x, both.y])
	return out


## Move a malha já fechada. A soma por metade não passa do que a pele aguenta.
static func apply(mesh: PackedVector2Array, list: Array) -> void:
	if list.is_empty():
		return
	var total := [0.0, 0.0]
	for m: Array in list:
		var top := maxf(m[2], m[3])
		if m[1] != LOWER:
			total[0] += top
		if m[1] != UPPER:
			total[1] += top
	var ease := [1.0 / maxf(1.0, total[0] / 1.25), 1.0 / maxf(1.0, total[1] / 1.25)]
	var shut := Vector2.ZERO
	var lips := Bank.lip_depth(mesh)
	for m: Array in list:
		if m[0] == "piscada" and m[1] != LOWER:
			shut += Vector2(m[2], m[3])
		var field := Bank.field("x_" + String(m[0]))
		for i in Bank.points:
			var at := Bank.canon[i]
			var low := smoothstep(420.0, 505.0, at.y)
			var zone: float = (1.0 - low) * ease[0] * float(m[1] != LOWER) + low * ease[1] * float(m[1] != UPPER)
			if zone > 0.002:
				mesh[i] += field[i] * (zone * lerpf(m[2], m[3], smoothstep(468.0, 558.0, at.x)))
	Bank.close_lids(mesh, shut.x, shut.y)
	Bank.keep_lips(mesh, lips)


## O mapa de dobras de cada metade: o da parcela mais forte. Devolve [mapa, força] de cima e de baixo.
static func maps_of(list: Array, fem: bool, tone: float) -> Array:
	var best := [["", 0.0], ["", 0.0]]
	for m: Array in list:
		var force := maxf(m[2], m[3])
		for half in 2:
			if m[1] == ALL or m[1] == half + 1:
				if force > best[half][1]:
					best[half] = [m[0], force]
	return [[Bank.map_for(best[0][0], fem, tone), minf(1.0, best[0][1])], [Bank.map_for(best[1][0], fem, tone), minf(1.0, best[1][1])]]


## Anos além (ou aquém) da pessoa fotografada: {"values": medidas, "map": nome, "force": força do mapa}.
static func ageing(age: float, photo_age: float) -> Dictionary:
	var out := {"values": {}, "map": "", "force": 0.0}
	if age < photo_age - 3.0 and age < 24.0:
		var k := clampf((photo_age - age) / maxf(8.0, photo_age - 18.0), 0.0, 1.0)
		out.values = {"x_i19": k * 0.8}
		out.map = "i19"
		out.force = k * 0.8
		return out
	var from := maxf(24.0, photo_age)
	if age <= from + 1.0:
		return out
	var before := ["", from]
	for level: Array in LEVELS:
		var top := float(level[1])
		if top <= from + 3.0:
			before = level
			continue
		var t := clampf((age - float(before[1])) / (top - float(before[1])), 0.0, 1.12)
		if t < 1.0 or level == LEVELS[-1]:
			# A forma passa de um degrau ao outro sem salto. A pele usa o degrau de cima, na força que falta.
			if before[0] != "" and t < 1.0:
				out.values["x_" + String(before[0])] = 1.0 - t
			out.values["x_" + String(level[0])] = t
			out.map = level[0]
			out.force = clampf((age - from) / (top - from), 0.0, 1.12)
			return out
		before = level
	return out


## O rosto em repouso de cada um: ninguém é neutro. Um pouco de tensão, desconfiança ou calma, mais de um lado.
static func resting(person: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "repouso"])
	const MOODS := ["concentracao", "raiva", "cansaco", "sorriso", "desconfianca", "tristeza"]
	var first: String = MOODS[rng.rand_weighted(PackedFloat32Array([3.0, 2.0, 1.4, 1.6, 1.4, 0.8]))]
	var force := rng.randf_range(0.04, 0.20)
	var lean := rng.randf_range(-0.35, 0.35)
	var out := {first: Vector2(force * (1.0 + lean), force * (1.0 - lean))}
	if rng.randf() < 0.45:
		out["canto_esquerdo" if rng.randf() < 0.5 else "canto_direito"] = rng.randf_range(0.03, 0.14)
	return out


## Microexpressão: um lampejo curto em cima da expressão de base. `t` em segundos.
static func flicker(person: int, t: float) -> Dictionary:
	var beat := int(floor(t / 2.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "lampejo", beat])
	if rng.randf() > 0.55:
		return {}
	const SPARKS := ["erguer_esquerda", "erguer_direita", "canto_esquerdo", "canto_direito", "labio_preso", "apertar_olhos", "franzir"]
	var start := rng.randf_range(0.2, 1.7)
	var at := t - beat * 2.7 - start
	var life := rng.randf_range(0.25, 0.7)
	if at < 0.0 or at > life:
		return {}
	return {SPARKS[rng.randi_range(0, SPARKS.size() - 1)]: sin(PI * at / life) * rng.randf_range(0.10, 0.30)}


## Piscadas em intervalos de gente: 2 a 6 segundos, fechando mais rápido do que abre.
static func blink(person: int, t: float) -> float:
	var cycle := 3.9 + float(hash([person, "pisca"]) % 100) / 60.0
	var turn := floorf(t / cycle)
	var at := t - turn * cycle - 0.4 - float(hash([person, int(turn)]) % 100) / 100.0 * (cycle - 1.0)
	if at < 0.0 or at > 0.30:
		return 0.0
	return smoothstep(0.0, 0.09, at) * (1.0 - smoothstep(0.13, 0.30, at))


const SOUNDS := {"a": "fala_a", "á": "fala_a", "â": "fala_a", "ã": "fala_a", "e": "fala_e", "é": "fala_e", "ê": "fala_e", "i": "fala_e", "í": "fala_e",
	"o": "fala_o", "ó": "fala_o", "ô": "fala_o", "õ": "fala_o", "u": "fala_o", "ú": "fala_o", "m": "fala_m", "b": "fala_m", "p": "fala_m", "f": "fala_m", "v": "fala_m"}


## A boca que acompanha um texto falado, `t` segundos depois do começo, a `rate` letras por segundo.
static func speech(text: String, t: float, rate := 13.0) -> Dictionary:
	var pos := t * rate
	var i := int(floor(pos))
	if t < 0.0 or i >= text.length():
		return {}
	var out := {}
	var f := pos - i
	for k in 2:
		if i + k < text.length():
			var sound: String = SOUNDS.get(text[i + k].to_lower(), "")
			if sound != "":
				out[sound] = float(out.get(sound, 0.0)) + ((1.0 - f) if k == 0 else f)
	return out


static func mixed(a: Dictionary, b: Dictionary, k := 1.0) -> Dictionary:
	var out := a.duplicate()
	for key: String in b:
		var add: Vector2 = b[key] if b[key] is Vector2 else Vector2.ONE * float(b[key])
		var had: Vector2 = Vector2.ZERO
		if out.has(key):
			had = out[key] if out[key] is Vector2 else Vector2.ONE * float(out[key])
		out[key] = had + add * k
	return out
