extends RefCounted
## Emoções do reality (as 19 do contrato) no rosto e no corpo. Cada uma mistura uma ou duas das
## expressões de data/expressoes.json e acrescenta o que falta (boca, olhar, ombros). O resultado tem
## as mesmas chaves de NpcExpression.params, mais: choro, riso, balanco (embriaguez), tremor.

## nome -> [[expressão base, peso], ...], ajustes
const MAP := {
	"neutro": [[], {}],
	"felicidade": [[["feliz", 1.0]], {"boca_larga": 0.15}],
	"tristeza": [[["preocupado", 0.7], ["cansado", 0.35]], {"sorriso": -0.35, "olhar_baixo": 6.0, "inclina_sob": 5.0, "ombros": -5.0, "franze": -0.15}],
	"ansiedade": [[["ansioso", 1.0]], {}],
	"raiva": [[["irritado", 1.0]], {"franze": 0.35, "inclina_sob": -3.0, "boca_larga": -0.15, "coluna": 3.0, "palpebra": 2.0}],
	"medo": [[["ansioso", 0.9]], {"sobrancelha": 0.55, "inclina_sob": 6.0, "palpebra": -5.0, "boca_abre": 2.6, "boca_larga": 0.25, "coluna": 4.0, "peito": 5.0, "ombros": 5.0, "tremor": 0.5}],
	"vergonha": [[["preocupado", 0.45]], {"olhar_baixo": 9.0, "cabeca": 10.0, "sorriso": 0.3, "ombros": 5.0, "peito": 4.0, "boca_larga": -0.2, "inclina": 5.0}],
	"culpa": [[["preocupado", 0.9]], {"olhar_baixo": 7.0, "cabeca": 7.0, "ombros": -3.0, "inclina_sob": 5.0}],
	"orgulho": [[["confiante", 1.0]], {"sorriso": 0.15, "peito": -3.0, "cabeca": -4.0}],
	"esperanca": [[["feliz", 0.45], ["confiante", 0.25]], {"sobrancelha": 0.3, "inclina_sob": 4.0, "palpebra": -2.0, "cabeca": -3.0}],
	"frustracao": [[["frustrado", 1.0]], {}],
	"solidao": [[["cansado", 0.5], ["preocupado", 0.45]], {"olhar_baixo": 5.0, "coluna": 3.0, "ombros": -2.0}],
	"saudade": [[["preocupado", 0.45]], {"sorriso": 0.35, "inclina": 6.0, "olhar_baixo": 2.0, "palpebra": 5.0}],
	"tedio": [[["desinteressado", 1.0]], {"palpebra": 3.0}],
	"entusiasmo": [[["entusiasmado", 1.0]], {}],
	"desconfianca": [[["concentrado", 0.6], ["desinteressado", 0.2]], {"franze": 0.3, "palpebra": 6.0, "sorriso": -0.3, "inclina": -6.0, "olhar_vaga": 0.3, "boca_larga": -0.25}],
	"alivio": [[["feliz", 0.5]], {"palpebra": 9.0, "ombros": -6.0, "respira_amp": 0.7, "boca_abre": 1.4, "sobrancelha": 0.2}],
	"estresse": [[["ansioso", 0.5], ["irritado", 0.45]], {"ombros": 3.0, "boca_larga": -0.2}],
	"euforia": [[["entusiasmado", 1.0], ["feliz", 0.4]], {"boca_abre": 3.4, "boca_larga": 0.35, "sobrancelha": 0.2, "sorriso": 0.2}],
	"exaustao": [[["cansado", 1.0]], {"palpebra": 5.0, "coluna": 4.0, "ombros": -3.0, "cabeca": 3.0}],
}
const EXTRA := ["choro", "riso", "tremor"]

var params_now: Dictionary = {}
var _target: Dictionary = {}
var _key := ""


## Parâmetros de rosto e corpo de uma emoção na intensidade w (0..1).
static func params(name: String, w: float) -> Dictionary:
	var out := NpcExpression.neutral()
	for k: String in EXTRA:
		out[k] = 0.0
	var spec: Array = MAP.get(name, MAP["neutro"])
	w = clampf(w, 0.0, 1.0)
	for part: Array in spec[0]:
		var q := NpcExpression.params_for(str(part[0]), w * float(part[1]))
		for k: String in q:
			if k in NpcExpression.MULS:
				out[k] = float(out[k]) * float(q[k])
			else:
				out[k] = float(out[k]) + float(q[k])
	var adj: Dictionary = spec[1]
	for k: String in adj:
		out[k] = float(out.get(k, 0.0)) + float(adj[k]) * w
	# a sobrancelha dos cartões descansa com cara de bravo: relaxa a base
	out["inclina_sob"] = float(out["inclina_sob"]) + 6.5
	out["sobrancelha"] = float(out["sobrancelha"]) + 0.08
	out["palpebra"] = float(out["palpebra"]) + 2.5
	out["sorriso"] = float(out["sorriso"]) + 0.14
	out["sorriso"] = clampf(float(out["sorriso"]), -1.0, 1.0)
	out["sobrancelha"] = clampf(float(out["sobrancelha"]), -0.7, 0.9)
	out["franze"] = clampf(float(out["franze"]), 0.0, 1.2)
	return out


## Mistura gradual: rosto em ~0,5 s, corpo em ~1,5 s. energy, stress e drunk pesam por cima.
func update(name: String, w: float, energy: float, drunk: float, dt: float, snap := false) -> Dictionary:
	var key := "%s|%.2f|%.1f|%.1f" % [name, w, energy, drunk]
	if key != _key or _target.is_empty():
		_key = key
		_target = params(name, w)
		var tired := clampf((0.4 - energy) * 1.6, 0.0, 0.6)
		_target["palpebra"] = float(_target["palpebra"]) + 12.0 * tired + 7.0 * drunk
		_target["coluna"] = float(_target["coluna"]) + 8.0 * tired
		_target["cabeca"] = float(_target["cabeca"]) + 6.0 * tired
		_target["andar_vel"] = float(_target["andar_vel"]) * (1.0 - 0.2 * tired)
		_target["olhar_vaga"] = float(_target["olhar_vaga"]) * (1.0 + 0.5 * drunk)
	if snap or params_now.is_empty():
		params_now = _target.duplicate()
		return params_now
	var fast := 1.0 - exp(-4.5 * maxf(dt, 0.0))
	var slow := 1.0 - exp(-1.5 * maxf(dt, 0.0))
	const FACE := ["sorriso", "sobrancelha", "franze", "inclina_sob", "palpebra", "boca_abre", "boca_larga", "olhar_baixo"]
	for k: String in _target:
		params_now[k] = lerpf(float(params_now[k]), float(_target[k]), fast if k in FACE else slow)
	return params_now
