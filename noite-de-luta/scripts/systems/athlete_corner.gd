extends RefCounted
## O atleta pode ensaiar uma abertura no treino. A escolha acompanha apenas
## aquele camp, mesmo se um substituto ocupar o lugar do adversário.
const Program := preload("res://scripts/systems/athlete_program.gd")
const RESPONSES := {
	"em_pe": {"name":"Contragolpear", "hint":"Treino em pé. Espere de longe e responda ao ataque. Ceder a iniciativa pode custar o round.",
		"plan":{"distancia":0, "postura":0, "contra":1, "jogo":0}},
	"wrestling": {"name":"Negar a queda", "hint":"Treino de wrestling. Mantenha distância e levante assim que cair. Você abre mão das próprias quedas.",
		"plan":{"distancia":0, "jogo":0, "por_baixo":0, "por_cima":3}},
	"fisico": {"name":"Forçar o ritmo", "hint":"Treino físico. Acelere o ataque ao corpo. Você também gasta mais fôlego.",
		"plan":{"ritmo":2, "alvo":2, "combinacoes":1}},
	"jiujitsu": {"name":"Conter as chaves", "hint":"Treino de jiu-jitsu. Busque controle por cima e a saída por baixo. O controle reduz o volume de golpes.",
		"plan":{"jogo":1, "por_cima":2, "por_baixo":0, "postura":0}},
}


static func _from_profile(opp: Fighter) -> String:
	return {"def_queda":"wrestling", "def_finalizacao":"jiujitsu"}.get(Camp.counter_attr(opp), "em_pe")


## A mesma amostra que o técnico usa na noite da luta. Históricos sem
## números, lutas anuladas ou ainda em andamento não entram na leitura.
static func report(w: GameWorld, f: Fighter, opp: Fighter) -> Dictionary:
	var read := FightStudy.tape(w, opp, f.id)
	read.loss = ""
	match read.style:
		"guarda":
			read.focus = "jiujitsu"
		"dominio", "entradas":
			read.focus = "wrestling"
		"volume", "precisao":
			read.focus = "em_pe"
		"exposto":
			read.focus = "fisico"
		_:
			read.focus = _from_profile(opp)
	for i in range(f.history.size()-1, -1, -1):
		var row: Dictionary = f.history[i]
		if row.get("res","") != "D":
			continue
		var method := String(row.get("method",""))
		if method == "FIN":
			read.loss = I18n.t("Última derrota por finalização. Treine a saída de baixo.")
		elif method in ["KO","TKO"]:
			read.loss = I18n.t("Última derrota por nocaute. Treine a defesa de golpes.")
		else:
			read.loss = I18n.t("Última derrota contra %s.") % row.get("opp_name", I18n.t("adversário anterior"))
		if read.style == "" and int(row.get("opp",-1)) == opp.id:
			if method == "FIN":
				read.focus = "jiujitsu"
			elif method in ["KO","TKO"]:
				read.focus = "em_pe"
		break
	return read


static func selected(f: Fighter, b: Bout) -> String:
	if int(f.camp.get("bout",-1)) != b.id or int(f.camp.get("studied",-1)) != b.other(f.id):
		return ""
	var key := String(f.camp.get("response",""))
	return key if key in RESPONSES else ""


static func rehearse(w: GameWorld, b: Bout, opp: Fighter, key: String) -> bool:
	var f := Program.athlete(w)
	if f == null or f.retired or b == null or Camp.bout_of(w,f) != b or b.week <= w.week:
		return false
	if opp == null or w.fighter(b.other(f.id)) != opp or f.id not in [b.a, b.b] or key not in RESPONSES:
		return false
	if selected(f,b) == key and f.training.focus == key:
		return false
	var camp := Camp.ensure(w,f)
	camp.studied = opp.id
	camp.response = key
	f.training.focus = key
	Program.note(w, I18n.t("Camp contra %s") % opp.short_name(), I18n.t(RESPONSES[key].name))
	return true


static func opening(w: GameWorld, f: Fighter, opp: Fighter, b: Bout) -> Dictionary:
	var plan := FightTells.coach_plan(w, f, opp, b).duplicate()
	var key := selected(f,b)
	if Program.athlete(w) == f and not key.is_empty():
		plan.merge(RESPONSES[key].plan, true)
	return plan
