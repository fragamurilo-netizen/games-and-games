extends RefCounted
## Boxeador do mundo das carreiras de boxe. Leve de propósito: passam de novecentos
## ao mesmo tempo, e só quem aparece na tela ou sobe no ringue vira `Fighter`.

const KEYS: Array[String] = ["maos", "defesa", "movimentacao", "potencia", "velocidade",
	"cardio", "queixo", "forca", "qi", "coracao", "clinch"]
## Quanto cada atributo decide uma luta no motor de boxe (regressão em 10.400 lutas;
## tools/boxe_curva_runner.gd mede de novo quando o motor mudar).
const WEIGHT: Array[float] = [0.172, 0.149, 0.174, 0.056, 0.146, 0.113, 0.013, 0.0, 0.149, 0.025, 0.003]

enum {W, L, D, KW, KL}
enum {PLAIN, STAR, ROAD}   # comum, promessa protegida, adversário de aluguel

const STRIDE := 5
## Passado compacto de cada luta: semana, rival, código, cartel do rival na época, cidade.
enum {B_WEEK, B_FOE, B_CODE, B_REC, B_CITY}

var id := 0
var seed := 0
var first := ""
var last := ""
var nick := ""
var flip := false
var nation := "BRA"
var city := ""
var div := 0
var born := 0
var style := "equilibrado"
var left := false
var cm := 175
var reach := 178
var skill := 50.0
var off := PackedFloat32Array()
var pot := 60.0
var peak := 28.5
var level0 := 50.0
var rec := PackedInt32Array([0, 0, 0, 0, 0])
var ama := PackedInt32Array([0, 0, 0])
var streak := 0
var rating := 50.0
var ready := 0
var last_week := -9999
var debut := 0
var wear := 0.0
var role := PLAIN
var house := -1
var agent := 0
var fame := 3.0
var crowned := 0
var booked := false
## Temperamento de 0 a 100: disciplina, lealdade, ganância, vaidade, coragem.
var temper := PackedByteArray([50, 50, 50, 50, 50])
var tape := PackedInt32Array()
var gone := false


func fights() -> int:
	return rec[W] + rec[L] + rec[D]


func record() -> String:
	return "%d-%d-%d" % [rec[W], rec[L], rec[D]]


func name() -> String:
	return last + " " + first if flip else first + " " + last


func age(week: int) -> float:
	return (week - born) / 52.0


func a(key: String) -> float:
	return clampf(skill + off[KEYS.find(key)], 25.0, 99.0)


func at(ix: int) -> float:
	return clampf(skill + off[ix], 25.0, 99.0)


## Soco e resistência medidos contra o próprio nível, para o resultado rápido.
func punch() -> float:
	return off[3] * 0.8 + off[7] * 0.2


func chin() -> float:
	return off[6] * 0.65 + off[9] * 0.35


## Treino: mexe num atributo só e refaz o nível sem mudar os outros.
func train(key: String, gain: float) -> void:
	var ix := KEYS.find(key)
	if ix < 0:
		return
	var old := at(ix)
	var now := clampf(old + gain, 25.0, 99.0)
	var lift := (now - old) * WEIGHT[ix]
	skill += lift
	for i in off.size():
		off[i] -= lift
	off[ix] += now - old


func level_out() -> void:
	var mean := 0.0
	for i in off.size():
		mean += off[i] * WEIGHT[i]
	for i in off.size():
		off[i] -= mean


static func pack_record(p) -> int:
	return p.rec[W] | (p.rec[L] << 9) | (p.rec[D] << 18)


static func record_text(packed: int) -> String:
	return "%d-%d-%d" % [packed & 511, (packed >> 9) & 511, packed >> 18]


## Código da luta: resultado (0 derrota, 1 empate, 2 vitória), método, assalto, tamanho,
## cinturões mundiais em jogo, nível do cinturão menor, eliminatória e luta em casa.
static func code(res: int, method: int, at_round: int, rounds: int, belts: int, minor: int, elim: bool, home: bool) -> int:
	return res | (method << 2) | (at_round << 5) | (rounds << 9) | (belts << 13) | (minor << 17) | (int(elim) << 19) | (int(home) << 20)


static func read(c: int) -> Dictionary:
	return {"res": (c & 3) - 1, "method": (c >> 2) & 7, "round": (c >> 5) & 15, "rounds": (c >> 9) & 15,
		"belts": (c >> 13) & 15, "minor": (c >> 17) & 3, "elim": bool((c >> 19) & 1), "home": bool((c >> 20) & 1)}


func to_list() -> Array:
	return [id, seed, first, last, nick, flip, nation, city, div, born, style, left, cm, reach, skill, off, pot, peak,
		level0, rec, ama, streak, rating, ready, last_week, debut, wear, role, house, agent, fame, crowned, booked, temper, tape]


static func valid(v: Variant) -> bool:
	if not v is Array or v.size() != 35:
		return false
	for i in [0, 1, 8, 9, 12, 13, 21, 23, 24, 25, 27, 28, 29, 31]:
		if not v[i] is int:
			return false
	for i in [2, 3, 4, 6, 7, 10]:
		if not v[i] is String:
			return false
	for i in [14, 16, 17, 18, 22, 26, 30]:
		if not v[i] is float or not is_finite(v[i]):
			return false
	if not v[15] is PackedFloat32Array or v[15].size() != KEYS.size() or not v[19] is PackedInt32Array or v[19].size() != 5:
		return false
	if not v[20] is PackedInt32Array or v[20].size() != 3 or not v[33] is PackedByteArray or v[33].size() != 5:
		return false
	return v[5] is bool and v[11] is bool and v[32] is bool and v[34] is PackedInt32Array and v[34].size() % STRIDE == 0


func from_list(v: Array) -> void:
	id = v[0]
	seed = v[1]
	first = v[2]
	last = v[3]
	nick = v[4]
	flip = v[5]
	nation = v[6]
	city = v[7]
	div = v[8]
	born = v[9]
	style = v[10]
	left = v[11]
	cm = v[12]
	reach = v[13]
	skill = v[14]
	off = v[15]
	pot = v[16]
	peak = v[17]
	level0 = v[18]
	rec = v[19]
	ama = v[20]
	streak = v[21]
	rating = v[22]
	ready = v[23]
	last_week = v[24]
	debut = v[25]
	wear = v[26]
	role = v[27]
	house = v[28]
	agent = v[29]
	fame = v[30]
	crowned = v[31]
	booked = v[32]
	temper = v[33]
	tape = v[34]
