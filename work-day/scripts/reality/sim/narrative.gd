extends RefCounted
## Motor narrativo: não força nada. Olha o que a simulação produziu e reconhece histórias, com capítulos.

const Defs = preload("res://scripts/reality/sim/defs.gd")

var _season: WeakRef
var s: RefCounted:
	get: return _season.get_ref()
var arcs: Array = []            # {id, tipo, quem, titulo, ini, ult, calor, fase, caps:[{dia, txt, ev}]}
var days: Array = []            # {dia, destaques:[ev], audiencia}
var clips: Array = []
var best: Array = []            # melhores momentos da edição


func setup(season: RefCounted) -> void:
	_season = weakref(season)


func n(i: int) -> String:
	return s.cast[i].apelido


func arc(tipo: String, quem: Array, titulo: String, txt: String, calor: float, ev := -1) -> void:
	for a: Dictionary in arcs:
		if a["tipo"] == tipo and a["quem"] == quem and a["fase"] != "fim":
			a["ult"] = s.day()
			a["calor"] = minf(3.0, float(a["calor"]) + calor)
			if a["caps"].is_empty() or a["caps"][-1]["txt"] != txt:
				a["caps"].append({"dia": s.day(), "txt": txt, "ev": ev})
			return
	arcs.append({"id": s.next_id(), "tipo": tipo, "quem": quem, "titulo": titulo, "ini": s.day(), "ult": s.day(), "calor": calor, "fase": "aberta", "caps": [{"dia": s.day(), "txt": txt, "ev": ev}]})


func close(tipo: String, quem: Array, txt: String) -> void:
	for a: Dictionary in arcs:
		if a["tipo"] == tipo and a["quem"] == quem and a["fase"] != "fim":
			a["fase"] = "fim"
			a["ult"] = s.day()
			a["caps"].append({"dia": s.day(), "txt": txt, "ev": -1})


func has(tipo: String, quem: Array) -> bool:
	return arcs.any(func(a: Dictionary) -> bool: return a["tipo"] == tipo and a["quem"] == quem and a["fase"] != "fim")


func day_end(aired: Array) -> void:
	days.append({"dia": s.day(), "destaques": aired.slice(0, 8).map(func(e: Dictionary) -> int: return e["id"]), "evs": aired.slice(0, 8), "audiencia": s.audience.ratings[-1] if not s.audience.ratings.is_empty() else 0.0})
	for e: Dictionary in aired:
		if float(e["exib"]) > 0.75:
			best.append(e)
		if not e["d"].get("trecho", []).is_empty() or (e["tipo"] == "confessionario" and not e["d"].get("txt", []).is_empty()):
			clips.push_front(e)
	if clips.size() > 64: clips.resize(64)
	best.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["exib"] > y["exib"])
	if best.size() > 40:
		best.resize(40)
	_pairs()
	_public()
	for a: Dictionary in arcs:
		a["calor"] = float(a["calor"]) * 0.9


func _from_event(e: Dictionary) -> void:
	var q: Array = e["quem"]
	if q.is_empty(): return
	if e["tipo"] == "volta":
		arc("retorno", [q[0]], "A segunda chance de " + n(q[0]), "%s voltou ao jogo." % n(q[0]), 1.1, e["id"])
	elif e["tipo"] in ["eliminacao", "expulsao", "desistencia", "campeao"]:
		for story: Dictionary in arcs:
			if story["fase"] != "fim" and story["tipo"] != "grupo" and q[0] in story["quem"]:
				close(story["tipo"], story["quem"], ("%s venceu a edição." if e["tipo"] == "campeao" else "%s saiu da casa.") % n(q[0]))
	if q.size() < 2:
		return
	var a := int(q[0])
	var b := int(q[1])
	var pr := [mini(a, b), maxi(a, b)]
	match str(e.d.get("marco", "")):
		"encontro":
			if e.d.lembranca and e.d.ok:
				arc("companhia", pr, "O tempo de %s e %s" % [n(a), n(b)], "“%s”" % e.d.fala, e.forca, e.id)
			return
		"versao":
			var result: String = e.d.resposta
			if result in ["palpite", "alerta", "elo", "relato", "nega", "recua", "confirma", "muda"]:
				arc("versao", pr, "O que %s ouviu de %s" % [n(a), n(b)], "“%s”" % e.d.fala, e.forca, e.id)
				if result in ["recua", "confirma", "muda"]: close("versao", pr, s.accounts.text.estado[result])
			return
		"chance":
			arc("reparo", pr, "Segunda chance entre %s e %s" % [n(a), n(b)], "Os dois aceitaram conversar. A confiança ainda está em jogo.", 0.55, e.id)
			return
		"reparo":
			arc("reparo", pr, "A reaproximação de %s e %s" % [n(a), n(b)], "%s mostrou que falava sério com %s." % [n(a), s.bonds.HELP[e.d.inter]], 1.2, e.id)
			close("rivalidade", pr, "%s e %s voltaram a se aproximar." % [n(a), n(b)])
			close("reparo", pr, "%s começou a confiar de novo." % n(b))
		"recaida":
			close("reparo", pr, "%s voltou a magoar %s." % [n(a), n(b)])
		"troca":
			arc("reciprocidade", pr, "A parceria de %s e %s" % [n(a), n(b)], "%s retribuiu o apoio de %s." % [n(a), n(b)], 0.54, e.id)
	match str(e["tipo"]):
		"indicacao":
			if has("retorno", [b]):
				arc("retorno", [b], "", "%s indicou %s ao paredão." % [n(a), n(b)], 0.5, e["id"])
			if has("rivalidade", pr):
				arc("rivalidade", pr, "", "%s indicou %s ao paredão." % [n(a), n(b)], 0.8, e["id"])
			if has("amizade", pr):
				close("amizade", pr, "A indicação de %s colocou %s no paredão." % [n(a), n(b)])
		"beijo":
			if e["d"].get("primeiro", false):
				arc("romance", pr, "%s e %s" % [n(pr[0]), n(pr[1])], "O primeiro beijo de %s e %s." % [n(a), n(b)], 1.0, e["id"])
		"noite_juntos":
			if e["d"].get("primeira", false):
				arc("romance", pr, "%s e %s" % [n(pr[0]), n(pr[1])], "%s e %s passam a primeira noite juntos." % [n(a), n(b)], 1.0, e["id"])
			if e["d"].get("traicao", false):
				arc("triangulo", pr, "A noite que ninguém devia saber", "%s e %s dormiram juntos, e tinha gente esperando no outro quarto." % [n(a), n(b)], 1.4, e["id"])
		"agressao", "bebida_cara":
			arc("rivalidade", pr, "%s contra %s" % [n(pr[0]), n(pr[1])], ("%s partiu para cima de %s." if e["tipo"] == "agressao" else "%s jogou a bebida em %s no meio da festa.") % [n(a), n(b)], 1.4, e["id"])
		"casal": arc("romance", pr, "%s e %s" % [n(pr[0]), n(pr[1])], "%s e %s assumem o casal." % [n(a), n(b)], 1.0, e["id"])
		"termino": close("romance", pr, "%s termina com %s." % [n(a), n(b)])
		"promessa_quebrada":
			close("amizade", pr, "%s não cumpriu o que prometeu a %s." % [n(a), n(b)])
			arc("traicao", [a, b], "%s traiu %s" % [n(a), n(b)], "%s descobre que %s não cumpriu a palavra." % [n(b), n(a)], 1.2, e["id"])
		"mentira_descoberta": arc("mentira", [a], "A mentira de " + n(a), "A versão de %s cai quando %s e %s conversam." % [n(a), n(b), n(q[2]) if q.size() > 2 else "a casa"], 1.2, e["id"])
		"briga":
			if (s.cast[a].rel[b] as PackedFloat32Array)[Defs.CONFL] > 0.3:
				arc("rivalidade", pr, "%s contra %s" % [n(pr[0]), n(pr[1])], "Mais um bate-boca entre %s e %s." % [n(a), n(b)], 0.6, e["id"])
		"pazes":
			if e.d.get("ok", true) and has("rivalidade", pr):
				close("rivalidade", pr, "%s e %s fazem as pazes." % [n(a), n(b)])
				arc("reconciliacao", pr, "As pazes de %s e %s" % [n(pr[0]), n(pr[1])], "Depois de tudo, %s procura %s para recomeçar." % [n(a), n(b)], 1.2, e["id"])
		"rompimento": arc("racha", pr, "O racha de %s e %s" % [n(pr[0]), n(pr[1])], "%s rompe a parceria com %s." % [n(a), n(b)], 1.0, e["id"])


func _pairs() -> void:
	for i: int in s.inside:
		for j: int in s.inside:
			if j <= i:
				continue
			var x: PackedFloat32Array = s.cast[i].rel[j]
			var y: PackedFloat32Array = s.cast[j].rel[i]
			var af := minf(x[Defs.AFIN], y[Defs.AFIN])
			if af > 0.62 and minf(x[Defs.INTI], y[Defs.INTI]) > 0.5 and not has("amizade", [i, j]) and not has("romance", [i, j]):
				var odd: bool = absi(s.cast[i].idade - s.cast[j].idade) > 15 or x[Defs.COMP] < 0.45
				arc("amizade", [i, j], ("A amizade improvável de %s e %s" if odd else "%s e %s, inseparáveis") % [n(i), n(j)], "%s e %s viram a dupla que ninguém separa." % [n(i), n(j)], 0.8)
			if maxf(x[Defs.RIVA], y[Defs.RIVA]) > 0.5 and minf(x[Defs.RIVA], y[Defs.RIVA]) > 0.3 and not has("rivalidade", [i, j]):
				arc("rivalidade", [i, j], "%s contra %s" % [n(i), n(j)], "A casa percebe que %s e %s não cabem no mesmo sofá." % [n(i), n(j)], 0.9)
			if y[Defs.ATRA] > 0.5 and x[Defs.ATRA] < 0.12 and y[Defs.AFIN] > 0.4 and not has("nao_correspondido", [j, i]):
				arc("nao_correspondido", [j, i], "%s só tem olhos para %s" % [n(j), n(i)], "%s gosta de %s, e não é recíproco." % [n(j), n(i)], 0.5)
			if x[Defs.ATRA] > 0.5 and y[Defs.ATRA] < 0.12 and x[Defs.AFIN] > 0.4 and not has("nao_correspondido", [i, j]):
				arc("nao_correspondido", [i, j], "%s só tem olhos para %s" % [n(i), n(j)], "%s gosta de %s, e não é recíproco." % [n(i), n(j)], 0.5)
	for g: Dictionary in s.strat.active_groups():
		if g["membros"].size() >= 4 and not has("grupo", [g["id"]]):
			arc("grupo", [g["id"]], g["nome"], "%s já tem %d pessoas: %s." % [g["nome"], g["membros"].size(), ", ".join(g["membros"].map(n))], 0.6)


func _public() -> void:
	var h: Array = s.audience.pop_hist
	if h.size() < 8:
		return
	for i: int in s.inside:
		var now := float(h[-1][i])
		var lo := 9.0
		var hi := -9.0
		for d in range(maxi(0, h.size() - 21), h.size()):
			lo = minf(lo, h[d][i])
			hi = maxf(hi, h[d][i])
		if lo < -0.06 and now > 0.12 and not has("virada", [i]):
			arc("virada", [i], "A virada de " + n(i), "%s entrou sem agradar e agora tem torcida." % n(i), 1.0)
		if hi > 0.2 and now < 0.0 and not has("queda", [i]):
			arc("queda", [i], "A queda de " + n(i), "%s era favorit%s e perde o público." % [n(i), "a" if s.cast[i].sexo == "f" else "o"], 1.0)
		if s.day() > 25 and s.cast[i].st["exposicao"] < 25.0 and now > 0.05 and not has("azarao", [i]):
			arc("azarao", [i], n(i) + " corre por fora", "Pouca câmera, pouca briga e nenhum voto: %s vai ficando." % n(i), 0.4)


func hot(k := 6) -> Array:
	var l := arcs.filter(func(a: Dictionary) -> bool: return a["fase"] != "fim")
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["calor"] > y["calor"])
	return l.slice(0, k)


func story_of(p: int) -> Array:
	return arcs.filter(func(a: Dictionary) -> bool: return p in a["quem"] and a["tipo"] != "grupo")


func highlights(person: int, partner := -1, limit := 10) -> Array:
	if s.confined() or person < 0 or person >= s.cast.size() or person == partner or limit < 1:
		return []
	var unique := {}
	var sources := [clips, best]
	for day: Dictionary in days: sources.append(day.get("evs", []))
	for source: Array in sources:
		for ev: Dictionary in source:
			if not ev.get("ar", false) or unique.has(ev.id) or person not in ev.quem: continue
			if partner >= 0 and partner not in ev.quem: continue
			var data: Dictionary = ev.d
			if ev.tipo == "confessionario":
				if data.get("txt", []).is_empty(): continue
			elif data.get("trecho", []).is_empty() or data.get("palco", []).is_empty():
				continue
			unique[ev.id] = ev
	var ordered := unique.values()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.abs < b.abs if a.abs != b.abs else a.id < b.id)
	if ordered.size() <= limit: return ordered
	var result := []
	var width := float(ordered.size()) / limit
	for i in limit:
		var strongest: Dictionary = ordered[floori(i * width)]
		var end := ordered.size() if i == limit - 1 else floori((i + 1) * width)
		for k in range(floori(i * width) + 1, end):
			if ordered[k].exib > strongest.exib: strongest = ordered[k]
		result.append(strongest)
	return result
