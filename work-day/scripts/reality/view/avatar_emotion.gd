extends RefCounted
## Emoções do reality (as 19 do contrato) no rosto e no corpo. Cada uma mistura uma ou duas das
## expressões de data/expressoes.json e acrescenta o que falta (boca, olhar, ombros). O resultado tem
## as mesmas chaves de NpcExpression.params, mais: choro, riso, balanco (embriaguez), tremor e as unidades de um lado só:
##   canto_lado  um canto da boca sobe e o outro não (AU12/14 unilateral: deboche, desprezo)
##   sob_lado    uma sobrancelha só (AU2 unilateral)
##   aperta      lábios apertados, cantos presos (AU23/24)
##   bochecha    maçã do rosto que sobe e fecha o olho por baixo (AU6): o que separa o riso de verdade do educado
## Além das 19 há as sociais (ciume, inveja, sarcasmo, constrangimento, surpresa, desprezo, sorrisos), pedidas por
## reactions.gd conforme a relação; a simulação não as conhece. E a emoção escondida vaza por um instante: ver leak().

## nome -> [[expressão base, peso], ...], ajustes
const MAP := {
	"neutro": [[], {}],
	"felicidade": [[["feliz", 1.0]], {"boca_larga": 0.12, "bochecha": 0.75, "sobrancelha": -0.1}],
	"tristeza": [[["preocupado", 0.7], ["cansado", 0.35]], {"sorriso": -0.35, "olhar_baixo": 6.0, "inclina_sob": 7.0, "ombros": -5.0, "franze": -0.1, "aperta": 0.25}],
	"ansiedade": [[["ansioso", 1.0]], {}],
	"raiva": [[["irritado", 1.0]], {"franze": 0.35, "inclina_sob": -4.5, "sorriso": 0.3, "boca_larga": 0.3, "aperta": 0.9, "coluna": 3.0, "palpebra": 1.0}],
	"medo": [[["ansioso", 0.9]], {"sobrancelha": 0.55, "inclina_sob": 6.0, "palpebra": -5.0, "boca_abre": 2.6, "boca_larga": 0.25, "coluna": 4.0, "peito": 5.0, "ombros": 5.0, "tremor": 0.5}],
	"vergonha": [[["preocupado", 0.45]], {"olhar_baixo": 9.0, "cabeca": 10.0, "sorriso": 0.3, "ombros": 5.0, "peito": 4.0, "boca_larga": -0.2, "inclina": 5.0}],
	"culpa": [[["preocupado", 0.9]], {"olhar_baixo": 7.0, "cabeca": 7.0, "ombros": -3.0, "inclina_sob": 5.0}],
	"orgulho": [[["confiante", 1.0]], {"sorriso": 0.15, "peito": -3.0, "cabeca": -4.0}],
	"esperanca": [[["feliz", 0.45], ["confiante", 0.25]], {"sobrancelha": 0.3, "inclina_sob": 4.0, "palpebra": -2.0, "cabeca": -3.0}],
	"frustracao": [[["frustrado", 1.0]], {"aperta": 0.6, "canto_lado": 0.25, "boca_larga": 0.1}],
	"solidao": [[["cansado", 0.5], ["preocupado", 0.45]], {"olhar_baixo": 5.0, "coluna": 3.0, "ombros": -2.0}],
	"saudade": [[["preocupado", 0.45]], {"sorriso": 0.35, "inclina": 6.0, "olhar_baixo": 2.0, "palpebra": 5.0}],
	"tedio": [[["desinteressado", 1.0]], {"palpebra": 3.0}],
	"entusiasmo": [[["entusiasmado", 1.0]], {}],
	"desconfianca": [[["concentrado", 0.6], ["desinteressado", 0.2]], {"franze": 0.3, "palpebra": 6.0, "sorriso": -0.15, "inclina": -6.0, "olhar_vaga": 0.3, "aperta": 0.45, "sob_lado": 0.55}],
	"alivio": [[["feliz", 0.5]], {"palpebra": 9.0, "ombros": -6.0, "respira_amp": 0.7, "boca_abre": 1.4, "sobrancelha": 0.2}],
	"estresse": [[["ansioso", 0.5], ["irritado", 0.45]], {"ombros": 3.0, "boca_larga": -0.2}],
	"euforia": [[["entusiasmado", 1.0], ["feliz", 0.4]], {"boca_abre": 3.4, "boca_larga": 0.35, "sobrancelha": 0.1, "sorriso": 0.2, "bochecha": 0.9, "palpebra": 3.0}],
	"exaustao": [[["cansado", 1.0]], {"palpebra": 5.0, "coluna": 4.0, "ombros": -3.0, "cabeca": 3.0}],
	"ciume": [[["irritado", 0.42], ["ansioso", 0.25]], {"aperta": 0.95, "palpebra": 4.0, "olhar_vaga": 0.2, "sob_lado": 0.2, "inclina": -3.0, "ombros": 3.0}],
	"inveja": [[["concentrado", 0.5]], {"canto_lado": -0.35, "aperta": 0.6, "palpebra": 7.0, "sorriso": -0.1, "sob_lado": 0.3, "inclina": 5.0, "cabeca": 3.0}],
	"sarcasmo": [[], {"canto_lado": 1.0, "sob_lado": 1.0, "palpebra": 6.0, "sorriso": 0.12, "inclina": 7.0, "cabeca": -4.0}],
	"constrangimento": [[["ansioso", 0.3]], {"sorriso": 0.5, "boca_larga": 0.45, "aperta": 0.6, "inclina_sob": 6.0, "olhar_baixo": 7.0, "cabeca": 5.0, "ombros": 5.0, "inclina": 4.0}],
	"desprezo": [[], {"canto_lado": 0.75, "palpebra": 6.0, "cabeca": -6.0, "franze": 0.15, "aperta": 0.4}],
	"surpresa": [[], {"sobrancelha": 0.9, "palpebra": -9.0, "boca_abre": 4.6, "boca_larga": -0.12, "cabeca": -3.0, "peito": -2.0}],
	"sorriso_genuino": [[["feliz", 1.0]], {"bochecha": 1.0, "boca_abre": 1.6, "boca_larga": 0.2, "sobrancelha": -0.12, "inclina": 3.0}],
	"sorriso_forcado": [[], {"sorriso": 0.55, "boca_larga": 0.55, "aperta": 0.45, "canto_lado": 0.22, "palpebra": -1.5, "sobrancelha": 0.12, "olhar_vaga": 0.2}],
}
const EXTRA := ["choro", "riso", "tremor", "canto_lado", "sob_lado", "aperta", "bochecha"]
const FACE := ["sorriso", "sobrancelha", "franze", "inclina_sob", "palpebra", "boca_abre", "boca_larga", "olhar_baixo", "canto_lado", "sob_lado", "aperta", "bochecha"]

var params_now: Dictionary = {}
var _target: Dictionary = {}
var _key := ""
var _hid: Dictionary = {}          # rosto da emoção que a pessoa está segurando
var _hid_key := ""
var _leak_t := -1.0                # relógio do vazamento em curso
var _leak_in := 2.5
var _leak_len := 0.28
var _leak_k := 0.0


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
	out["inclina_sob"] = float(out["inclina_sob"]) + 5.0
	out["sobrancelha"] = float(out["sobrancelha"]) + 0.10
	out["palpebra"] = float(out["palpebra"]) + 1.0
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
	for k: String in _target:
		params_now[k] = lerpf(float(params_now[k]), float(_target[k]), fast if k in FACE else slow)
	return params_now


## Emoção segurada: de tempos em tempos escapa por um terço de segundo e o rosto volta à máscara. Quanto mais forte o que
## se esconde e menor o controle, mais vezes e mais inteira ela aparece. Devolve o que somar no rosto (vazio na maior parte do tempo).
func leak(name: String, w: float, control: float, dt: float) -> Dictionary:
	if name == "" or w <= 0.05:
		_leak_t = -1.0
		return {}
	if name != _hid_key:
		_hid_key = name
		_hid = params(name, 1.0)
		_leak_in = randf_range(0.5, 1.8)
	if _leak_t < 0.0:
		_leak_in -= dt * (0.6 + w)
		if _leak_in > 0.0:
			return {}
		_leak_in = randf_range(2.6, 7.5) * lerpf(0.7, 1.7, clampf(control, 0.0, 1.0))
		_leak_len = randf_range(0.20, 0.42)
		_leak_k = clampf(0.35 + 0.65 * w - 0.25 * control, 0.2, 0.95)
		_leak_t = 0.0
	_leak_t += dt
	if _leak_t >= _leak_len:
		_leak_t = -1.0
		return {}
	var e := smoothstep(0.0, 0.25, _leak_t / _leak_len) * (1.0 - smoothstep(0.55, 1.0, _leak_t / _leak_len)) * _leak_k
	var out := {}
	for k: String in FACE:
		out[k] = (float(_hid[k]) - float(params_now.get(k, 0.0))) * e
	return out
