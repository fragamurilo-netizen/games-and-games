class_name RealRep
extends RefCounted
## Repertório individual dos atletas do Mundo real (data/world/repertorio_real.json, gerado por
## tools/repertorio_real.py a partir das lutas do UFC). A escola diz como a turma luta; isto diz
## como *ele* luta: onde mira, de onde golpeia, em que ritmo, que arma encerrou as lutas dele,
## que finalização procura e como se move.
##
## Fica salvo no lutador (`vida.rep`), então o motor lê sem abrir arquivo durante a semana
## (as lutas correm em paralelo). Chaves: t marcas, g golpes de escola, s finalizações, j estilo
## de jogo, mv [cadência, quique, pressão, pêndulo], sig golpe da casa, gol golpes marcantes,
## z cabeça/corpo/perna, p distância/clinch/chão, r golpes tentados por minuto, n lutas, k os hábitos round a round
## (tools/conduta_real.py, lidos por Conduta).

const PATH := "res://data/world/repertorio_real.json"

static var _data: Dictionary = {}


static func _doc() -> Dictionary:
	if _data.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for(PATH)))
		_data = raw if raw is Dictionary else {"_": {}}
	return _data


static func of(f: Fighter) -> Dictionary:
	var r: Variant = f.vida.get("rep")
	return r if r is Dictionary else {}


## Os números dele vêm de lutas de verdade (o "treino" é o repertório fictício do circuito).
static func measured(f: Fighter) -> bool:
	var rep := of(f)
	return not rep.is_empty() and not rep.has("treino")


## Golpes tentados por minuto de cada tipo no UFC (tools/comportamento_real.json).
const TYPE_PACE := {"pressao": 12.0, "contragolpe": 6.4, "nocauteador": 7.6, "distancia": 8.8, "sprawl": 8.6, "wrestleboxe": 9.3,
	"grade": 7.1, "pressao_chao": 6.7, "controle": 7.1, "finalizador": 6.8, "brigador": 9.8, "completo": 7.9}


## Quanto ele bate acima ou abaixo da média do tipo dele. Três lutas de peso para a média: uma noite só engana.
static func own_pace(f: Fighter, rep: Dictionary) -> float:
	if rep.has("treino"):
		return float(rep["r"]) / 7.6
	var mean := float(TYPE_PACE.get(Archetype.of(f), 7.9))
	var n := float(rep.get("n", 1))
	return clampf(1.06 * (float(rep["r"]) * n + mean * 3.0) / (n + 3.0) / mean, 0.55, 1.8)


## Na criação do Mundo real: números do UFC (quando há) mais os golpes escritos no elenco.
## Chamar na thread principal (lê o arquivo uma vez).
static func apply(f: Fighter, e: Dictionary, grit: bool = true) -> void:
	var rep: Dictionary = (_doc().get(String(f.vida.get("ufcstats", "")), {}) as Dictionary).duplicate(true)
	# Das outras ligas (3.23): o que a carreira na ESPN mostra (RealBouts), sem números de golpe.
	# O golpe da casa delas já vem escolhido (pode ser uma finalização).
	var keep_sig := false
	if rep.is_empty() and e.get("_rep") is Dictionary:
		keep_sig = (e["_rep"] as Dictionary).has("sig")
		rep = (e["_rep"] as Dictionary).duplicate(true)
		rep["gol"] = (rep.get("gol", []) as Array).filter(func(k: Variant) -> bool: return String(k) in FightEngine.STRIKES)
		if (rep["gol"] as Array).is_empty():
			rep.erase("gol")
	var golpes: Array = []
	if e.get("golpes") is Array:
		for k: Variant in e["golpes"]:
			if String(k) in FightEngine.STRIKES:
				golpes.append(String(k))
		rep["gol"] = golpes
	elif rep.get("gol") is Array:
		golpes = rep["gol"]
	if not golpes.is_empty() and not (keep_sig and not (e.get("golpes") is Array)):
		rep["sig"] = golpes[0]
	if rep.is_empty():
		f.vida.erase("rep")
		return
	f.vida["rep"] = rep
	if grit:
		_grit(f, rep)
	var sig := String(rep.get("sig", ""))
	if sig != "" and (sig in FightEngine.STRIKES or Styles.doc().get("subs", {}).has(sig)):
		f.sig = sig


## Coração e queixo pelo que ele viveu no UFC (percentis no elenco, a partir de quatro lutas):
## quem vence tarde, levanta do knockdown e ganha em cinco rounds tem coração; quem quase nunca
## é nocauteado nem vai ao chão tem queixo. Antes desta versão os dois saíam do sorteio.
static func _grit(f: Fighter, rep: Dictionary) -> void:
	var level := float(f.level())
	for pair: Array in [["cr", "coracao"], ["qx", "queixo"]]:
		if rep.has(pair[0]):
			var target := level + (float(rep[pair[0]]) - 0.5) * 36.0
			f.attrs[pair[1]] = clampf(lerpf(f.a(pair[1]), target, 0.75), 20.0, 98.0)


## Saves de antes da 3.12: quem tem ficha do UFCStats recebe o repertório (sem mexer em atributos).
static func migrate(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.vida.has("ufcstats") and measured(f) and not of(f).has("k"):
			# Os hábitos round a round (Conduta) chegaram depois do repertório.
			var fresh: Dictionary = _doc().get(String(f.vida["ufcstats"]), {})
			if fresh.has("k"):
				of(f)["k"] = (fresh["k"] as Dictionary).duplicate()
		if f.vida.has("ufcstats") and not f.vida.has("rep"):
			var sig_before := f.sig
			apply(f, {}, false)
			if sig_before != "" and not f.vida.has("rep"):
				f.sig = sig_before


## O estilo de jogo que os números mostram com clareza ("" quando não mostram).
static func game_style(f: Fighter) -> String:
	return String(of(f).get("j", ""))


## Soma o repertório dele ao perfil da escola (cópia feita em Archetype.profile).
static func blend(f: Fighter, p: Dictionary) -> void:
	var rep := of(f)
	if rep.is_empty():
		return
	var tr: Dictionary = p["traits"]
	var t: Dictionary = rep.get("t", {})
	for k: String in t:
		# A escola dá a base; o que ele mostrou nas lutas pesa mais que a média da turma.
		tr[k] = clampf(maxf(float(tr.get(k, 0.0)), float(t[k])) + 0.25 * minf(float(tr.get(k, 0.0)), float(t[k])), 0.0, 1.0)
	var st: Dictionary = p["strikes"]
	var g: Dictionary = rep.get("g", {})
	for k: String in g:
		st[k] = float(st.get(k, 1.0)) * float(g[k])
	var gol: Array = rep.get("gol", [])
	for n in gol.size():
		var k := String(gol[n])
		st[k] = float(st.get(k, 1.0)) * (1.75 if n == 0 else 1.4)
	# Onde ele mira e em que ritmo, contra a média do elenco no UFC (76% cabeça, 14% corpo, 10% perna;
	# 7,6 golpes tentados por minuto). O motor multiplica o peso dos golpes de cada alvo e a cadência.
	var z: Array = rep.get("z", [])
	if z.size() == 3:
		p["zone"] = {"head": clampf(float(z[0]) / 0.76, 0.7, 1.25), "body": clampf(pow(float(z[1]) / 0.14, 1.1), 0.5, 2.2),
			"legs": clampf(pow(float(z[2]) / 0.10, 1.1), 0.45, 2.4)}
	if rep.has("r"):
		p["pace"] = clampf(pow(float(rep["r"]) / 7.6, 0.85), 0.7, 1.45)
		p["own"] = own_pace(f, rep)
	var subs: Dictionary = p["subs"]
	var s: Dictionary = rep.get("s", {})
	for k: String in s:
		subs[k] = float(subs.get(k, 0.0)) + float(s[k])


## Movimento no palco: [cadência, quique, pressão (-1 recua, 1 avança), pêndulo da cintura].
## Quem não tem números mexe-se pelo estilo de jogo de hoje.
static func motion(f: Fighter) -> Array:
	var mv: Variant = of(f).get("mv")
	if mv is Array and (mv as Array).size() == 4:
		return mv
	match Archetype.of(f):
		"pressao":
			return [1.1, 0.9, 0.7, 1.0]
		"brigador":
			return [1.04, 0.8, 0.6, 0.7]
		"contragolpe":
			return [0.96, 1.0, -0.6, 1.4]
		"distancia":
			return [1.04, 1.25, -0.5, 1.1]
		"nocauteador":
			return [0.95, 0.85, 0.2, 0.9]
		"sprawl":
			return [1.0, 1.0, 0.0, 1.1]
		"pressao_chao", "controle", "wrestleboxe":
			return [1.02, 0.6, 0.5, 0.9]
		"grade":
			return [0.98, 0.6, 0.6, 0.8]
		"finalizador":
			return [0.94, 0.7, -0.1, 0.9]
	return [1.0, 1.0, 0.0, 1.0]


## Linha curta da ficha: onde mira e de onde golpeia, pelos números do UFC.
static func reading(f: Fighter) -> String:
	var rep := of(f)
	var z: Array = rep.get("z", [])
	var p: Array = rep.get("p", [])
	if z.size() != 3 or p.size() != 3:
		return ""
	return "%d%% cabeça · %d%% corpo · %d%% perna — %d%% de longe, %d%% no clinch, %d%% no chão · %s golpes por minuto" % [
		roundi(float(z[0]) * 100.0), roundi(float(z[1]) * 100.0), roundi(float(z[2]) * 100.0),
		roundi(float(p[0]) * 100.0), roundi(float(p[1]) * 100.0), roundi(float(p[2]) * 100.0), ("%.1f" % float(rep.get("r", 0.0))).replace(".", ",")]
