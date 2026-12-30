extends RefCounted
## Instruções do jogador. Só lê o round que terminou. A primeira condição
## satisfeita tem prioridade. Sem aviso, volta ao plano escolhido na abertura.
const Box := preload("res://scripts/systems/boxing_match.gd")
const NAMES := {
	"range":"Jab e saída", "press":"Encurralar", "ribs":"Castigar o corpo",
	"reply":"Contragolpear", "recover":"Recuperar o gás", "finish":"Buscar o nocaute",
	"legs":"Cortar a base", "ride":"Queda e controle", "sub":"Caçar a finalização",
	"shell":"Fechar a guarda", "tie":"Amarrar por dentro"
}
const EXPLAIN := {
	"range":"Pontue de longe e saia do eixo. Se o rival encurtar, ceda espaço.",
	"press":"Aumente o volume para tirar espaço. Vigie o fôlego.",
	"ribs":"Encadeie golpes no tronco. O rosto fica mais exposto na entrada.",
	"reply":"Espere o ataque e responda na saída. O volume pode cair.",
	"recover":"Proteja a cabeça e diminua o ritmo. Você pode perder a iniciativa.",
	"finish":"Ataque a cabeça em sequências longas. Há risco de contragolpe.",
	"legs":"Use a distância para atacar as pernas. Cuidado com a queda.",
	"ride":"Encurte, derrube e estabilize por cima. Evite abrir a guarda.",
	"sub":"Busque o encaixe em cima ou por baixo. Aceite arriscar a posição.",
	"shell":"Guarda alta e resposta curta. O tronco fica mais exposto.",
	"tie":"Trave no clinch após a troca. Insistir pode custar um ponto."
}
const SIGNALS := {
	"gas":"Fôlego em 45% ou menos", "drop":"Sofri knockdown",
	"out":"Rival acertou 5 a mais", "volume":"Rival tentou 25 ou mais",
	"miss":"Acertei menos de 35% em 10+ tentativas", "body":"Sofri 4 golpes no tronco",
	"hurt":"Derrubei com um golpe", "last":"Último round",
	"mat":"Cedi 30 s de controle", "shot":"Sofri uma queda",
	"jab":"Sofri 6 jabs", "counter":"Sofri 3 contragolpes", "off":"Desligado"
}
const MMA := {
	"range":[0,1,1,0,0,0,0,0,0], "press":[1,2,2,2,0,1,0,0,0],
	"ribs":[1,1,1,1,2,0,0,0,0], "reply":[0,0,1,1,0,0,0,0,1],
	"recover":[0,0,0,0,0,0,2,0,0], "finish":[1,2,2,2,1,0,0,0,0],
	"legs":[0,1,1,0,3,0,0,0,0], "ride":[2,1,1,0,0,2,2,1,0],
	"sub":[2,2,1,1,0,2,1,2,0]
}
const FIELDS := ["distancia","postura","ritmo","combinacoes","alvo","jogo","por_cima","por_baixo","contra"]
# O tratamento de cortes e inchaço continua a cargo de quem escolhe o cuidado.
const BOXING := {
	"range":["distancia","movel","regular","duplo","pivo","livre","toque"],
	"press":["pressao","alta","forte","duplo","cerco","roubar","livre"],
	"ribs":["corpo","movel","regular","tronco","pivo","livre","peso"],
	"reply":["contra","movel","regular","isca","pivo","ferir","livre"],
	"recover":["distancia","alta","medido","livre","pivo","salvar","toque"],
	"finish":["pressao","alta","forte","isca","cerco","ferir","peso"],
	"shell":["contra","alta","medido","livre","pivo","salvar","livre"],
	"tie":["clinch","fechada","medido","tronco","amarrar","salvar","livre"]
}
const FILE := "user://prancheta-%s.json"
const KEYS := ["start","if1","then1","if2","then2"]


static func options(boxing: bool, signal_key: bool) -> Array:
	if not signal_key:
		return BOXING.keys() if boxing else MMA.keys()
	var keys := SIGNALS.keys()
	for ignore in (["mat","shot"] if boxing else ["jab","counter"]):
		keys.erase(ignore)
	return keys


static func valid(d: Dictionary, boxing: bool) -> bool:
	for k: String in KEYS:
		if not d.get(k) in options(boxing,k.begins_with("if")):
			return false
	return d.if1 == "off" or d.if1 != d.if2


static func recommend(f: Fighter, rival: Fighter, boxing: bool) -> Dictionary:
	var lead := "range" if f.reach_cm >= rival.reach_cm else "press"
	if not boxing and f.a("queda") > rival.a("def_queda")+4.:
		lead = "sub" if f.a("finalizacao") > rival.a("def_finalizacao") else "ride"
	elif f.a("defesa") > rival.a("maos")+6.:
		lead = "reply"
	return {"start":lead,"if1":"gas","then1":"recover","if2":"out","then2":"press" if lead!="press" else "reply"}


static func load_last(boxing: bool) -> Dictionary:
	var path := FILE % ("boxe" if boxing else "mma")
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary or not valid(parser.data,boxing):
		return {}
	return parser.data


static func save_last(d: Dictionary, boxing: bool) -> bool:
	if not valid(d, boxing):
		return false
	var path := FILE % ("boxe" if boxing else "mma")
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path)==OK


static func _evidence(key: String, own: Dictionary, rival: Dictionary, gas: float, last: bool) -> String:
	var tried := int(own.get("sig_att",own.get("thrown",0)))
	var hit := _hits(own)
	var gap := _hits(rival) - hit
	match key:
		"gas":
			if gas <= .45: return "Fôlego em %d%%" % roundi(100*gas)
		"miss":
			if tried >= 10 and 100*hit < 35*tried: return "%d acertos em %d tentativas" % [hit,tried]
		"out":
			if gap >= 5: return "Rival acertou %d a mais" % gap
		"volume":
			var attempts := int(rival.get("sig_att",rival.get("thrown",0)))
			if attempts >= 25: return "Rival tentou %d golpes" % attempts
		"last":
			if last: return "Último round"
		"mat":
			if float(rival.get("ctrl",0.)) >= 30.: return "Rival controlou por %d s" % int(rival.ctrl)
		"drop","hurt","body","shot","jab","counter":
			var field: String = {"drop":"kd","hurt":"kd","body":"body","shot":"td","jab":"jab_landed","counter":"counters"}[key]
			var n := int((own if key=="hurt" else rival).get(field,0))
			if n >= int({"body":4,"jab":6,"counter":3}.get(key,1)):
				return SIGNALS[key] if key in ["drop","hurt","shot"] else "Rival acertou %d %s" % [n,{"body":"no tronco","jab":"jabs","counter":"contragolpes"}[key]]
	return ""


static func choose(d: Dictionary, previous: Array, side: int, gas: float, last: bool) -> Dictionary:
	if previous.size()==2:
		for slot in ["1","2"]:
			var why := _evidence(d["if"+slot],previous[side],previous[1-side],gas,last)
			if not why.is_empty():
				return {"action":d["then"+slot],"reason":why,"rule":int(slot)}
	return {"action":d.start,"reason":"Abertura" if previous.is_empty() else "Plano base","rule":0}


static func mma_plan(base: Dictionary, action: String) -> Dictionary:
	var order := base.duplicate()
	for i in FIELDS.size():
		order[FIELDS[i]] = MMA[action][i]
	return order


static func box_order(action: String, care: String) -> String:
	var p: Array = BOXING[action]
	return Box.command(p[0],p[1],p[2],care,p[3],p[4],p[5],p[6])


static func _hits(stats: Dictionary) -> int:
	return int(stats.get("sig_land",stats.get("landed",0)))


static func record(n: int, side: int, stats: Array, decision: Dictionary) -> Dictionary:
	return {"round":n,"made":_hits(stats[side]),"taken":_hits(stats[1-side]),
		"reason":decision.reason,"action":decision.action,"rule":decision.rule}
