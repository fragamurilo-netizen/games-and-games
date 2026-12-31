extends RefCounted
## Como cada um vive a vitória, do momento em que o árbitro separa até o anúncio. São atos curtos em sequência (corre,
## grita, cai de joelhos, não acredita, chama a torcida, vê se o outro está bem) e a personalidade escolhe o roteiro.
## Vale no 2D e no 3D. Só imagem: a escolha sai do número do lance, sem gastar sorteio da luta.

## Cada ato: segundos, chaves [fração do ato, pose] e o balanço [amplitude em graus, ciclos por segundo, fase] por junta.
const KNEES := {"nl_h": 84.0, "nl_k": 88.0, "fl_h": -6.0, "fl_k": 100.0}
const ACTS := {
	"rugido": {"dur": 1.7, "loud": 1.0, "keys": [
		[0.0, {"torso": 20.0, "head": 14.0, "crouch": 0.20, "na_s": 22.0, "na_e": 60.0, "fa_s": 18.0, "fa_e": 64.0}],
		[0.25, {"torso": -13.0, "head": -26.0, "crouch": 0.24, "na_s": 34.0, "na_e": 92.0, "fa_s": 30.0, "fa_e": 96.0, "az": 0.9}],
		[0.8, {"torso": -10.0, "head": -22.0, "crouch": 0.20, "na_s": 38.0, "na_e": 98.0, "fa_s": 34.0, "fa_e": 102.0, "az": 0.9}]],
		"wave": {"torso": [2.2, 5.5, 0.0], "na_e": [6.0, 5.5, 0.2], "fa_e": [6.0, 5.5, 0.4], "head": [2.5, 5.5, 0.1]}},
	"bracos": {"dur": 1.6, "loud": 0.6, "keys": [
		[0.0, {"torso": -6.0, "head": -12.0, "na_s": 120.0, "na_e": 60.0, "fa_s": 112.0, "fa_e": 64.0}],
		[0.3, {"torso": -9.0, "head": -20.0, "na_s": 160.0, "na_e": 16.0, "fa_s": 152.0, "fa_e": 20.0}]],
		"wave": {"na_s": [9.0, 2.1, 0.0], "fa_s": [9.0, 2.1, 0.08], "na_e": [12.0, 2.1, 0.1], "fa_e": [12.0, 2.1, 0.2], "crouch": [0.05, 2.1, 0.5]}},
	"pula": {"dur": 1.35, "loud": 0.8, "hop": 2.0, "keys": [
		[0.0, {"torso": 4.0, "head": -10.0, "na_s": 128.0, "na_e": 60.0, "fa_s": 122.0, "fa_e": 62.0}],
		[0.3, {"torso": -5.0, "head": -18.0, "na_s": 160.0, "na_e": 22.0, "fa_s": 154.0, "fa_e": 26.0}]], "wave": {}},
	"peito": {"dur": 1.4, "loud": 0.7, "keys": [
		[0.0, {"torso": -4.0, "head": -10.0, "na_s": -8.0, "na_e": 26.0, "fa_s": 48.0, "fa_e": 126.0}],
		[0.6, {"torso": -9.0, "head": -18.0, "na_s": -14.0, "na_e": 22.0, "fa_s": 48.0, "fa_e": 126.0}]],
		"wave": {"fa_e": [17.0, 3.0, 0.0], "torso": [2.0, 3.0, 0.25]}},
	"nao_acredito": {"dur": 1.9, "loud": 0.2, "keys": [
		[0.0, {"torso": 2.0, "head": 2.0, "na_s": 60.0, "na_e": 120.0, "fa_s": 56.0, "fa_e": 122.0}],
		[0.25, {"torso": -5.0, "head": -6.0, "na_s": 124.0, "na_e": 138.0, "fa_s": 120.0, "fa_e": 140.0, "az": 0.8}],
		[0.8, {"torso": 14.0, "head": 16.0, "na_s": 122.0, "na_e": 140.0, "fa_s": 118.0, "fa_e": 141.0, "az": 0.8}]],
		"wave": {"tw": [9.0, 0.7, 0.0], "head": [3.0, 0.9, 0.3]}},
	"joelhos": {"dur": 2.4, "loud": 0.5, "kneel": true, "keys": [
		[0.0, {"torso": 26.0, "head": 12.0, "na_s": 40.0, "na_e": 60.0, "fa_s": 36.0, "fa_e": 62.0}],
		[0.35, {"torso": -8.0, "head": -26.0, "na_s": 142.0, "na_e": 30.0, "fa_s": 134.0, "fa_e": 34.0}],
		[0.8, {"torso": 34.0, "head": 20.0, "na_s": 66.0, "na_e": 128.0, "fa_s": 62.0, "fa_e": 130.0}]], "wave": {"torso": [2.0, 1.3, 0.0]}},
	"reza": {"dur": 2.3, "loud": 0.0, "kneel": true, "keys": [
		[0.0, {"torso": 14.0, "head": 8.0, "na_s": 40.0, "na_e": 110.0, "fa_s": 40.0, "fa_e": 112.0}],
		[0.3, {"torso": 36.0, "head": 24.0, "na_s": 58.0, "na_e": 132.0, "fa_s": 58.0, "fa_e": 132.0}],
		[0.85, {"torso": 0.0, "head": -20.0, "na_s": 62.0, "na_e": 126.0, "fa_s": 62.0, "fa_e": 126.0}]], "wave": {"torso": [1.4, 0.8, 0.0]}},
	"soca_lona": {"dur": 1.6, "loud": 0.9, "kneel": true, "keys": [
		[0.0, {"torso": 40.0, "head": 4.0, "na_s": 40.0, "na_e": 40.0, "fa_s": 70.0, "fa_e": 70.0}],
		[0.3, {"torso": 56.0, "head": -6.0, "na_s": 44.0, "na_e": 30.0, "fa_s": 58.0, "fa_e": 60.0}]], "wave": {"fa_s": [34.0, 2.4, 0.0], "fa_e": [22.0, 2.4, 0.2], "torso": [4.0, 2.4, 0.1]}},
	"dedo": {"dur": 1.5, "loud": 0.0, "keys": [
		[0.0, {"torso": 2.0, "head": 4.0, "na_s": 72.0, "na_e": 138.0, "fa_s": 6.0, "fa_e": 28.0}],
		[0.35, {"torso": 2.0, "head": 2.0, "na_s": 78.0, "na_e": 142.0, "fa_s": 6.0, "fa_e": 28.0}],
		[0.65, {"torso": -7.0, "head": -24.0, "na_s": 170.0, "na_e": 6.0, "fa_s": 8.0, "fa_e": 28.0}]], "wave": {"na_s": [2.0, 1.4, 0.0]}},
	"ouvido": {"dur": 1.6, "loud": 0.0, "keys": [
		[0.0, {"torso": 8.0, "head": 2.0, "na_s": 88.0, "na_e": 120.0, "fa_s": 20.0, "fa_e": 40.0}],
		[0.3, {"torso": 17.0, "head": 2.0, "na_s": 104.0, "na_e": 141.0, "fa_s": 52.0, "fa_e": 28.0, "tw": 22.0}]],
		"wave": {"fa_e": [18.0, 1.8, 0.0], "head": [4.0, 1.8, 0.2]}},
	"ombro": {"dur": 1.2, "loud": 0.0, "keys": [
		[0.0, {"torso": 0.0, "head": -4.0, "na_s": 58.0, "na_e": 134.0, "fa_s": -4.0, "fa_e": 24.0}],
		[0.4, {"torso": -5.0, "head": -9.0, "na_s": 62.0, "na_e": 138.0, "fa_s": -4.0, "fa_e": 24.0, "tw": 10.0}]], "wave": {"na_e": [11.0, 3.4, 0.0]}},
	"danca": {"dur": 1.9, "loud": 0.2, "keys": [
		[0.0, {"torso": 6.0, "head": 0.0, "crouch": 0.18, "na_s": 44.0, "na_e": 92.0, "fa_s": 40.0, "fa_e": 94.0}],
		[1.0, {"torso": 2.0, "head": -4.0, "crouch": 0.18, "na_s": 52.0, "na_e": 88.0, "fa_s": 48.0, "fa_e": 90.0}]],
		"wave": {"na_s": [26.0, 1.7, 0.0], "fa_s": [26.0, 1.7, 0.5], "tw": [15.0, 0.85, 0.0], "crouch": [0.10, 1.7, 0.25], "head": [6.0, 1.7, 0.1]}},
	"calma": {"dur": 1.7, "loud": 0.0, "keys": [
		[0.0, {"torso": 4.0, "head": 2.0, "na_s": 48.0, "na_e": 40.0, "fa_s": 42.0, "fa_e": 44.0}],
		[0.4, {"torso": 6.0, "head": 4.0, "na_s": 60.0, "na_e": 18.0, "fa_s": 54.0, "fa_e": 22.0}]], "wave": {"na_s": [8.0, 1.1, 0.0], "fa_s": [8.0, 1.1, 0.05]}},
	"folego": {"dur": 1.9, "loud": 0.0, "keys": [
		[0.0, {"torso": 12.0, "head": 4.0, "na_s": 10.0, "na_e": 24.0, "fa_s": 2.0, "fa_e": 26.0}],
		[0.35, {"torso": 42.0, "head": -10.0, "crouch": 0.34, "na_s": 40.0, "na_e": 20.0, "fa_s": 36.0, "fa_e": 22.0}],
		[1.0, {"torso": 36.0, "head": -16.0, "crouch": 0.30, "na_s": 36.0, "na_e": 20.0, "fa_s": 32.0, "fa_e": 22.0}]], "wave": {"torso": [3.0, 0.9, 0.0], "rib": [1.6, 0.9, 0.1]}},
	## Já de olho em quem está sendo atendido: mãos na cintura, respira e confere.
	"olha": {"dur": 9.0, "loud": 0.0, "foe": true, "keys": [
		[0.0, {"torso": 4.0, "head": 6.0, "na_s": -20.0, "na_e": 62.0, "fa_s": -24.0, "fa_e": 64.0, "az": 0.9}],
		[1.0, {"torso": 7.0, "head": 10.0, "na_s": -20.0, "na_e": 64.0, "fa_s": -24.0, "fa_e": 66.0, "az": 0.9}]], "wave": {"torso": [1.8, 0.7, 0.0], "rib": [1.7, 0.7, 0.1], "head": [2.0, 0.3, 0.0]}},
	"aplaude": {"dur": 1.6, "loud": 0.0, "foe": true, "keys": [
		[0.0, {"torso": 6.0, "head": 6.0, "na_s": 44.0, "na_e": 82.0, "fa_s": 42.0, "fa_e": 84.0}],
		[1.0, {"torso": 6.0, "head": 8.0, "na_s": 44.0, "na_e": 82.0, "fa_s": 42.0, "fa_e": 84.0}]], "wave": {"na_e": [9.0, 2.4, 0.0], "fa_e": [9.0, 2.4, 0.5]}},
}
const PLANS := {
	"frio": [["calma", "olha"], ["ombro", "dedo", "olha"], ["folego", "olha"], ["dedo", "aplaude", "olha"]],
	"humilde": [["reza", "aplaude", "olha"], ["nao_acredito", "reza", "olha"], ["reza", "dedo", "olha"]],
	"guerra": [["rugido", "peito", "olha"], ["soca_lona", "rugido", "olha"], ["peito", "bracos", "olha"], ["rugido", "joelhos", "olha"]],
	"show": [["danca", "ouvido", "olha"], ["pula", "ouvido", "olha"], ["ouvido", "danca", "olha"], ["bracos", "ombro", "danca", "olha"]],
	"": [["bracos", "nao_acredito", "olha"], ["pula", "dedo", "olha"], ["joelhos", "bracos", "olha"], ["dedo", "bracos", "olha"], ["nao_acredito", "pula", "olha"]],
}
const BLEND := 0.34

## Para fotos e testes: prende o roteiro.
var pin: Array = []


func plan(cele: String, luck: float) -> Array:
	if not pin.is_empty():
		return pin
	var list: Array = PLANS.get(cele, PLANS[""])
	return list[mini(int(luck * list.size()), list.size() - 1)]


## Que ato é este instante: [nome, segundos dentro dele, nome do anterior].
static func at(list: Array, t: float) -> Array:
	var left := maxf(0.0, t)
	var last := ""
	for n: String in list:
		var dur := float(ACTS[n].dur)
		if left < dur or n == list[-1]:
			return [n, left, last]
		left -= dur
		last = n
	return ["olha", left, last]


static func _shape(base: Dictionary, name: String, s: float) -> Dictionary:
	var act: Dictionary = ACTS[name]
	var p := clampf(s / float(act.dur), 0.0, 1.0)
	var keys: Array = act.keys
	var out: Dictionary = base.merged(keys[0][1], true)
	for n in range(1, keys.size()):
		var from := float(keys[n - 1][0])
		out = Rig2D.blend(out, base.merged(keys[n][1], true), smoothstep(from, float(keys[n][0]), p))
	for key: String in act.wave:
		var w: Array = act.wave[key]
		out[key] = float(out.get(key, 0.0)) + float(w[0]) * sin(TAU * (float(w[1]) * s + float(w[2]))) * smoothstep(0.0, 0.3, s)
	if bool(act.get("kneel", false)):
		# O joelho desce no começo e sobe no fim do ato.
		var down := smoothstep(0.0, 0.34, s) * (1.0 - smoothstep(float(act.dur) - 0.36, float(act.dur), s))
		for key: String in KNEES:
			out[key] = lerpf(float(base.get(key, 0.0)), float(KNEES[key]), down)
	if act.has("hop"):
		var beat := s / float(act.dur) * float(act.hop)
		var f := clampf((fposmod(beat, 1.0) - 0.28) / 0.5, 0.0, 1.0) if beat < float(act.hop) else 0.0
		var air := 4.0 * f * (1.0 - f)
		out.y = 0.62 * air
		out.crouch = 0.30 * (1.0 - smoothstep(0.0, 0.24, absf(fposmod(beat + 0.14, 1.0) - 0.36))) * (1.0 - air)
		out.nl_k = float(out.get("nl_k", 0.0)) + 24.0 * air
		out.fl_k = float(out.get("fl_k", 0.0)) + 32.0 * air
	return out


static func pose(base: Dictionary, list: Array, t: float) -> Dictionary:
	var now := at(list, t)
	var out := _shape(base, now[0], now[1])
	if String(now[2]) != "" and float(now[1]) < BLEND:
		out = Rig2D.blend(_shape(base, now[2], float(ACTS[now[2]].dur)), out, smoothstep(0.0, BLEND, float(now[1])))
	return out


static func loud(list: Array, t: float) -> float:
	var now := at(list, t)
	return float(ACTS[now[0]].loud) * smoothstep(0.1, 0.35, float(now[1])) * (1.0 - smoothstep(0.75, 1.0, float(now[1]) / float(ACTS[now[0]].dur)))


static func to_foe(list: Array, t: float) -> bool:
	return bool(ACTS[at(list, t)[0]].get("foe", false))
