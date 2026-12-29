extends RefCounted
## A apresentação e a disputa compartilham o esqueleto, os limites e os
## apoios do atleta. Só há alvos de postura e gesto aqui, em coordenadas
## do corpo. Nenhum sorteio entra no relógio ou no resultado da prova.

const PHOTOS := ["", "portrait", "fold", "focus", "welcome", "champion", ""]
const SPORTS := {
	"atletismo": "sprint", "natacao": "streamline", "remo": "pull", "canoagem": "pull",
	"ciclismo": "rider", "triatlo": "sprint", "arco": "target", "tiro": "target", "golfe": "target",
	"peso": "power", "saltos": "salute", "trampolim": "salute", "ginastica": "salute",
	"ritmica": "salute", "artistico": "salute", "boxe": "guard", "taekwondo": "guard",
	"esgrima": "blade", "judo": "grapple", "luta": "grapple", "tenis": "return",
	"mesa": "return", "badminton": "return", "squash": "return", "volei": "receive",
	"volei_praia": "receive", "futebol": "field", "handebol": "receive", "hoquei": "return",
	"polo": "streamline", "lacrosse": "return", "basquete": "receive", "rugby": "grapple",
	"flag": "sprint", "surfe": "carve", "skate": "carve", "bmx": "rider", "escalada": "chalk",
	"vela": "pull", "beisebol": "return", "softbol": "return", "cricket": "return",
	"hipismo": "rider", "pentatlo": "blade", "esqui": "carve", "snowboard": "carve"
}


static func sport(person: Dictionary, event: Dictionary = {}) -> String:
	var discipline := str(event.get("forte", person.get("modalidade", "")))
	match str(event.get("script", "")):
		"field_throw": return "power"
		"field_jump": return "spring"
		"race_pace":
			if discipline == "atletismo":
				return "distance"
		"slalom": return "paddle"
	return str(SPORTS.get(discipline, "portrait"))


static func photo(index: int, person: Dictionary, event: Dictionary) -> String:
	return sport(person, event) if index == 0 else str(PHOTOS[clampi(index, 1, PHOTOS.size() - 1)])


## A vitória de quem terminou sem fôlego começa com uma expiração.
## O cumprimento vem antes da festa mais longa de cada personalidade.
static func victory(person: Dictionary, effort: float) -> Array:
	var style := sport(person)
	var nature := str(person.get("traco", "calmo"))
	if effort > 0.77 and nature != "explosivo":
		return ["release", 1.95]
	if style in ["guard", "grapple", "blade"] and nature in ["calmo", "timido", "focado", "frio"]:
		return ["bow", 2.05]
	if nature in ["showman", "brincalhao", "emotivo"]:
		return ["salute_team", 2.36]
	if style in ["power", "field", "receive", "sprint"] or nature == "explosivo":
		return ["rally", 1.65]
	return ["champion", 1.85]


## Fila estreita da apresentação. O jogador apoia a passada antes de
## saudar a arquibancada e volta a atenção para a frente.
static func lineup(person: Dictionary) -> Array:
	var key := int(person.get("visual", person.get("semente", 0)))
	var lag := 0.18 + 0.071 * float(posmod(key, 7))
	var moment := 1.42 + 0.13 * float(posmod(key, 5))
	var nature := str(person.get("traco", "calmo"))
	var pose_name: String = "fold" if posmod(key, 3) == 0 else "portrait"
	var seq: Array = [["", lag]]
	match nature:
		"emotivo": seq.append(["escudo", moment])
		"explosivo": seq.append(["soltar", moment, 0.76])
		"focado": seq.append(["foco", moment])
		"showman": seq.append(["aceno", moment, 0.87])
		"brincalhao": seq.append(["aplauso", moment, 0.85])
		"timido": seq.append(["focus", moment])
		"frio": pose_name = "fold"
		_: pose_name = "focus" if posmod(key, 2) else "portrait"
	seq.append([pose_name, 4.4])
	return seq


## Deslocamento até a comemoração escolhida. Companheiros próximos
## reagem primeiro, os demais percebem o lance já durante a corrida.
static func goal(person: Dictionary, score: int, scorer: bool, distance: float = 0.0) -> Array:
	var nature := str(person.get("traco", "calmo"))
	var key := int(person.get("visual", person.get("semente", 0))) + score
	var styles: Array
	match nature:
		"explosivo", "showman", "brincalhao": styles = ["bracos", "champion", "rally"]
		"focado", "frio": styles = ["punho", "rally", "peito"]
		"timido", "emotivo": styles = ["escudo", "salute_team", "torcida"]
		_: styles = ["bracos", "punho", "salute_team"]
	var first: String = styles[posmod(key, styles.size())]
	if scorer:
		return [[first, 2.4]]
	var second := "aplauso" if posmod(key, 2) == 0 else "dedo"
	return [["", clampf(0.07 + 0.014 * distance, 0.08, 0.58)], [first, 1.54], [second, 1.52]]


## Quadril em cm (flexão, recuo e transferência lateral), inclinação
## da coluna e giro da bacia em graus. Os pés ficam por conta do IK.
const STANCE := {
	"portrait":   [0.6, 0.0, 2.3, -2.0,  8.0],
	"fold":       [1.0, 0.5, 2.8, -2.5, 12.0],
	"focus":      [1.6, 1.4, 0.8,  4.0,  3.0],
	"welcome":    [0.9, 0.0, 2.6, -3.0,  6.0],
	"champion":   [1.3, 0.0, 3.5, -4.0,  9.0],
	"sprint":     [5.0, 1.8, 2.7, 12.0, 15.0],
	"spring":     [3.8, 2.4, 3.7,  7.5, 10.0],
	"distance":   [1.8, 0.7, 2.4,  5.0,  5.0],
	"streamline": [0.8, 0.0, 1.0, -1.0,  0.0],
	"pull":       [3.8, 4.2, 1.5,  9.0,  5.0],
	"paddle":     [4.2, 4.0, 2.2,  9.0, 14.0],
	"rider":      [5.1, 5.5, 0.7, 16.0,  2.0],
	"target":     [1.3, 0.0, 1.6,  0.0, 17.0],
	"power":      [3.5, 2.8, 0.4,  4.0,  0.0],
	"salute":     [0.6, 0.0, 0.8, -3.0,  2.0],
	"guard":      [5.4, 2.1, 3.0, 10.0, 16.0],
	"grapple":    [7.3, 6.0, 2.0, 17.0,  8.0],
	"blade":      [5.3, 2.0, 3.6,  5.0, 21.0],
	"return":     [5.4, 4.3, 3.2, 11.5, 12.0],
	"receive":    [6.2, 5.6, 1.5, 13.0,  3.0],
	"field":      [2.9, 1.7, 3.7,  7.0,  9.0],
	"carve":      [6.7, 5.6, 4.4, 11.0, 17.0],
	"chalk":      [1.3, 0.7, 1.7,  3.0,  6.0],
	"rally":      [2.3, 0.8, 3.3,  1.0, 12.0],
	"salute_team":[1.7, 0.7, 2.2,  3.0,  8.0],
	"release":    [2.0, 1.3, 1.4,  3.0,  5.0],
	"bow":        [1.5, 1.3, 0.8,  1.0,  1.0],
}

var drop := 0.0
var back := 0.0
var load_x := 0.0
var pitch := 0.0
var chest := 0.0
var neck := 0.0
var gaze := 0.0
var yaw := 0.0
var roll := 0.0
var twist := 0.0
var lean := 0.0
var shoulders := Vector2.ZERO
var grip := 0.0
var _wave := 0.0
var _drive := 0.0
var _lift := 0.0


## O apoio começa antes do tronco. A extensão do cotovelo e do punho
## chega por último. O gesto permanece legível depois da arrancada.
func sample(action: String, t: float, lead: float, leg: float, amplitude: float) -> void:
	var base: Array = STANCE[action]
	var side := leg if action in ["portrait", "fold", "focus", "distance", "chalk"] else lead
	_wave = sin(t * 2.05 + 0.35)
	_drive = smoothstep(0.12, 0.74, t)
	_lift = smoothstep(0.32, 0.97, t)
	var brace := sin(PI * smoothstep(0.02, 0.75, t))
	var power := 0.86 + 0.22 * amplitude
	drop = float(base[0]) * 0.01
	back = float(base[1]) * 0.01
	load_x = side * float(base[2]) * 0.01 * (0.81 + 0.19 * _wave)
	pitch = float(base[3])
	chest = -1.8 - 0.7 * _wave
	neck = -0.66 * pitch
	gaze = 2.2 * sin(t * 0.85)
	yaw = side * float(base[4])
	roll = -load_x * 53.0
	twist = -0.3 * yaw
	lean = 0.65 * roll
	shoulders = Vector2.ZERO
	match action:
		"portrait", "fold":
			neck = 5.0
			gaze = -side * 3.5
			shoulders = Vector2(2.5, 2.5) if action == "fold" else Vector2.ZERO
		"focus", "chalk":
			neck = 14.5 - 10.0 * smoothstep(0.7, 1.9, t)
			gaze = lead * 3.0
			chest += 2.2 * cos(t * 1.85)
		"sprint", "spring", "field", "distance":
			var pulse := 0.5 + 0.5 * sin(t * 3.1)
			drop += 0.009 * pulse
			pitch += 2.0 * pulse
			twist -= side * (8.0 + 3.0 * sin(t * 3.1 - 0.3))
			gaze += 9.0 * side * sin(t * 0.9) if action == "field" else 0.0
		"streamline", "salute":
			shoulders = Vector2.ONE * (10.0 + 5.0 * _drive)
			neck = 1.0 if action == "streamline" else -6.0
			chest -= 2.5 * _drive
		"guard", "grapple", "receive", "return":
			var rock := sin(t * 3.3)
			load_x += 0.017 * rock
			drop += 0.010 * absf(rock)
			twist -= side * 4.5 * sin(t * 3.3 - 0.4)
			neck = 3.0 if action == "guard" else -0.68 * pitch
			shoulders = Vector2.ONE * (5.8 if action == "guard" else 2.0)
		"target", "blade":
			gaze += 0.42 * yaw
			shoulders.y = 4.5
			twist = 0.12 * yaw
		"pull", "paddle", "rider", "carve":
			lean -= load_x * 85.0
			twist -= 0.62 * yaw + 3.2 * sin(t * 1.7)
			gaze = side * 9.0 if action == "carve" else 0.0
		"power":
			chest -= 4.8 * _drive
			shoulders = Vector2.ONE * (5.4 + 2.6 * _wave)
			neck = 4.0 - 7.5 * _drive
		"welcome", "champion", "rally", "salute_team":
			var force := power * (1.0 if action in ["champion", "rally"] else 0.55)
			drop += 0.049 * brace * force
			back += 0.026 * brace * force
			pitch += 11.0 * brace * force
			chest -= 3.5 * _drive * force
			neck = 8.0 - 12.0 * _drive
			load_x *= 1.0 - 1.8 * _drive
			yaw *= 1.0 - 1.4 * smoothstep(0.08, 0.66, t)
			twist = lead * (-8.0 + 15.0 * _drive)
			gaze = lead * (4.0 + 7.5 * sin(t * 1.4)) if action != "champion" else 1.5
			shoulders = Vector2(2.0 + (6.0 if action == "salute_team" else 11.0) * _lift, 3.0)
		"release", "bow":
			var bend := sin(PI * smoothstep(0.0, 1.64, t))
			drop += bend * 0.031
			back += bend * 0.055
			pitch += bend * (26.0 if action == "bow" else 15.0)
			neck = 7.0 * bend - 3.0
			shoulders = Vector2.ONE * (1.0 + 5.0 * (1.0 - bend))


## Alvos expressos como frações do braço a partir do ombro ou em
## coordenadas relativas ao esterno. Mãos ocupadas ficam com a prova.
func hand(action: String, t: float, sign_x: float, good: bool, shoulder: Vector3, center: Vector3, basis: Basis, length: float, scale: float, depth: float) -> Dictionary:
	var dir := Vector3(sign_x * 0.12, -0.91, 0.25)
	var axis := Vector3(sign_x * 0.65, -1.0, -0.56)
	var fingers := Vector3(-sign_x * 0.13, -0.20, 1.0)
	var palm := Vector3(-sign_x, -0.3, 0.0)
	var anchored := false
	grip = 0.21
	match action:
		"portrait":
			if not good:
				return {}
			dir = Vector3(sign_x * 0.09, -0.80, 0.22)
			axis = Vector3(sign_x, -0.25, -1.0)
			fingers = Vector3(-sign_x * 0.25, -0.91, 0.26)
		"fold":
			# O segundo antebraço passa por baixo do primeiro. Durante
			# a aproximação o cotovelo fica à frente das costelas.
			anchored = true
			var cross := smoothstep(0.02 if good else 0.19, 0.54 if good else 0.82, t)
			dir = Vector3(sign_x * lerpf(0.17, -0.105 if good else -0.085, cross), (-0.116 if good else -0.205) - 0.08 * (1.0 - cross), depth + (0.092 if good else 0.038) + 0.065 * (1.0 - cross))
			fingers = Vector3(-sign_x, 0.31 if good else 0.75, -0.59)
			palm = Vector3(0, 0.15, -1)
			axis = Vector3(sign_x * 0.9, -1.0, 0.35)
			grip = 0.20
		"focus", "chalk", "bow":
			anchored = true
			var rub := 0.023 * sin(t * 6.8) if action == "chalk" else 0.0
			dir = Vector3(sign_x * (0.076 + rub), (-0.155 if action == "chalk" else -0.265) + (0.046 if good else -0.020), depth + (0.14 if good else 0.093))
			fingers = Vector3(-sign_x, -0.12, -0.06)
			palm = Vector3(0, -1.0 if good else 1.0, -0.20)
			grip = 0.57 if good else 0.35
		"sprint", "distance", "spring", "field":
			var reach := 1.0 if action == "sprint" else (0.85 if action == "spring" else 0.65)
			dir = Vector3(sign_x * 0.07, -0.32 + 0.15 * reach, 0.40 + reach * 0.21) if good else Vector3(sign_x * 0.15, -0.69, -0.37 * reach)
			dir.z += _wave * 0.044 * (1.0 if good else -1.0)
			axis = Vector3(sign_x * 0.3, -1.0, -0.92)
			fingers = Vector3(-sign_x * 0.18, 0.7 if good else -0.82, 0.85)
			grip = 0.16 if action == "sprint" else 0.44
		"streamline", "salute":
			if action == "streamline":
				anchored = true
				dir = Vector3(sign_x * 0.045, length / scale * 0.90, 0.10 + (0.032 if good else -0.028))
			else:
				dir = Vector3(sign_x * (0.60 - 0.18 * _drive), 0.83, 0.07).normalized() * 0.966
			fingers = Vector3(sign_x * (0.36 if action == "salute" else -0.16), 1, 0.05)
			axis = Vector3(sign_x, 0.0, -0.65)
			palm = Vector3(0.0, -0.10, 1.0)
			grip = 0.0
		"guard", "grapple":
			anchored = true
			if action == "guard":
				dir = Vector3(sign_x * 0.139, (0.065 if good else 0.022) + 0.009 * _wave, depth + (0.093 if good else 0.22))
				fingers = Vector3(-sign_x * 0.32, 1, 0.18)
				grip = 0.97
			else:
				dir = Vector3(sign_x * 0.165, -0.115 if good else -0.052, 0.38 + (0.06 if good else 0.0))
				fingers = Vector3(-sign_x * 0.27, 0.19, 1)
				grip = 0.42
			axis = Vector3(sign_x * 0.57, -1, -0.30)
		"blade", "target":
			if action == "target":
				anchored = true
				dir = Vector3(sign_x * 0.073, -0.126 if good else -0.181, depth + (0.117 if good else 0.158))
				fingers = Vector3(-sign_x * 0.95, 0.1, 0.25)
			elif good:
				dir = Vector3(0.02 * sign_x, -0.09, 0.89)
				grip = 0.72
			else:
				dir = Vector3(0.57 * sign_x, 0.17, -0.49)
				fingers = Vector3(0.42 * sign_x, 1, 0.0)
		"power":
			dir = Vector3(sign_x * 0.26, -0.89, 0.20)
			fingers = Vector3(0.0, -1.0, 0.33)
			grip = 0.77
		"receive", "return":
			dir = Vector3(sign_x * (0.04 if action == "receive" else -0.14), -0.33 + 0.08 * _wave, 0.67 if good else 0.57)
			fingers = Vector3(-sign_x * 0.18, 0.23 if action == "receive" else 0.66, 1)
			grip = 0.10 if action == "receive" else 0.38
		"rider", "pull", "paddle":
			dir = Vector3(sign_x * 0.03, -0.50, 0.63) if action == "rider" else Vector3(-sign_x * 0.12, -0.45, 0.52 - 0.15 * _wave)
			if action == "paddle":
				dir.y += 0.40 if good else -0.04
			grip = 0.56
			fingers = Vector3(-sign_x * 0.25, -0.7, 0.7)
			palm = Vector3(0.0, -1, -0.45)
		"carve":
			dir = Vector3(sign_x * (0.68 + 0.10 * _wave), -0.36 if good else -0.46, 0.32 if good else -0.14)
			fingers = dir
			palm = Vector3(0, -1, 0.05)
		"champion", "rally", "welcome", "salute_team":
			if good:
				var salute := action in ["welcome", "salute_team"]
				var reach := Vector3(sign_x * (0.59 if salute else 0.25), 0.57 if salute else 0.86, 0.38 if salute else 0.14)
				if action == "rally":
					reach = Vector3(sign_x * 0.18, 0.53, 0.61)
				elif action == "salute_team":
					# Ao encontrar os colegas, a palma aberta chega à frente
					# para o toque de mãos sem invadir o lugar ao lado.
					reach = Vector3(sign_x * 0.12, 0.18, 0.81)
				dir = Vector3(-sign_x * 0.11, -0.16, 0.43).lerp(reach, _lift)
				axis = Vector3(sign_x * 0.92, -0.64, -0.53)
				fingers = Vector3(sign_x * 0.24 * sin(t * 6.7) if action == "welcome" else 0.0, 1.0, 0.16)
				palm = Vector3(0.0, -0.07, 1.0) if salute else Vector3(-sign_x, 0, -0.19)
				grip = 0.045 if salute else 0.98
			elif action == "rally":
				dir = Vector3(sign_x * 0.13, -0.66, 0.22)
				grip = 0.92
			else:
				anchored = true
				dir = Vector3(sign_x * 0.073, -0.092, depth + 0.075)
				fingers = Vector3(-sign_x, 0.18, -0.26)
				palm = Vector3(0.0, 0.15, -1.0)
				grip = 0.83 if action == "champion" else 0.12
		"release":
			dir = Vector3(sign_x * (0.27 + 0.39 * _lift), -0.62 + 0.37 * _lift, 0.35)
			fingers = Vector3(sign_x, 0.0, 0.53)
			palm = Vector3(0.0, 1, 0.5)
			grip = 0.1
	var target := center + basis * (dir * scale) if anchored else shoulder + basis * (dir * length)
	return {"pos": target, "polo": basis * axis, "dedos": basis * fingers, "palma": basis * palm, "palma_no_alvo": false}
