extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
const HURT := {
	"voto": "o voto aberto", "promessa": "a promessa quebrada", "segredo": "o segredo que vazou",
	"indicacao": "a indicação ao paredão", "discutir_alto": "a discussão aos gritos",
	"xingar": "o xingamento", "dedo_na_cara": "a briga cara a cara", "excluir": "a exclusão do grupo",
	"jogar_bebida": "a bebida jogada", "acusar": "a acusação", "romper_alianca": "o fim da aliança"
}
const HELP := {
	"ajudar_tarefa": "a ajuda nas tarefas", "dar_comida": "a comida dividida",
	"consolar": "o consolo na hora difícil", "protecao": "a proteção na votação",
	"saudade_junto": "a companhia na saudade"
}
const SORRY := ["pedir_desculpa", "reconciliar", "perdoar"]
const LABEL := {"magoa": "Ferida aberta", "teste": "Segunda chance", "reparo": "Confiança em recuperação",
	"gratidao": "Gratidão", "troca": "Favor retribuído", "frio": "Assunto encerrado"}
const HINT := {
	"magoa": "A mágoa ainda pesa na hora de votar.",
	"teste": "Uma atitude de cuidado nas próximas horas pode recuperar a confiança.",
	"reparo": "O gesto contou mais que as palavras.",
	"gratidao": "Há vontade de retribuir o apoio.",
	"troca": "O cuidado veio dos dois lados.",
	"frio": "A lembrança perdeu força, mas a relação guarda as consequências."
}

var _season: WeakRef
var s: RefCounted:
	get: return _season.get_ref()


func setup(season: RefCounted) -> void:
	_season = weakref(season)


func _mark(p: RefCounted, o: int, phase: String, note: String, hours: float) -> Dictionary:
	var r: Dictionary = p.ties.get(o, {"passos": [], "pausa": -1, "quedas": 0})
	r.fase = phase
	r.desde = s.now
	r.ate = s.now + hours * 60.0
	r.passos.append({"dia": s.day(), "min": int(s.now) % 1440, "txt": note})
	if r.passos.size() > 6:
		r.passos.pop_front()
	p.ties[o] = r
	return r


func hurt(p: RefCounted, o: int, cause: String, weight: float, witnessed := true) -> void:
	if p.id == o or o < 0: return
	var old: Dictionary = p.ties.get(o, {})
	if old.get("desde", -1) == s.now and old.get("fase") == "magoa" and old.peso >= weight: return
	var relapse: bool = old.get("fase") in ["teste", "reparo"] and old.ate > s.now
	var note: String = HURT[cause]
	if relapse:
		note = "A confiança sofreu novo abalo com " + note
		p.radd(o, D.CRED, -0.12)
		p.feel(14, 0.14, "recaida:" + str(o))
	var r := _mark(p, o, "magoa", note.left(1).to_upper() + note.substr(1), 96 + 72 * (1.0 - p.t("perdao")))
	r.quedas = mini(3, r.quedas + int(relapse))
	r.causa = HURT[cause]
	r.dia = s.day()
	r.peso = clampf(weight + r.quedas * 0.13, 0.0, 1.0)
	if witnessed:
		var q: RefCounted = s.cast[o]
		var regret: float = 0.45 * q.t("reconhece_erro") + 0.4 * q.t("empatia") + 0.35 * q.rel[p.id][D.LEAL] - 0.21 * q.t("orgulho")
		q.feel(6, maxf(0.0, regret) * weight * 0.23, "culpa:" + str(p.id))
		_drop(q, p.id)
		q.outreach[p.id] = {"fase": "desculpa", "causa": r.causa, "desde": s.now, "ate": s.now + 4320, "proxima": s.now + 330, "vontade": regret}
		if regret > 0.32:
			q.goal("reparar", p.id, "pedir_desculpa", minf(1.0, regret + 0.32), s.now)


func _offer(p: RefCounted, o: int, ok: bool) -> void:
	var r: Dictionary = p.ties.get(o, {})
	if r.get("fase") != "magoa" or r.ate <= s.now or apart(p, o): return
	if ok:
		_mark(p, o, "teste", "Aceitou conversar. Espera uma atitude.", 72)
		p.feel(8, 0.1, "chance:" + str(o))
		_drop(s.cast[o], p.id)
		s.cast[o].outreach[p.id] = {"fase": "prova", "causa": r.causa, "desde": s.now, "ate": r.ate, "proxima": s.now + 180}
	else:
		space(p, o)


func space(p: RefCounted, o: int) -> bool:
	var r: Dictionary = p.ties.get(o, {})
	if r.get("fase") not in ["magoa", "teste"] or r.ate <= s.now or apart(p, o): return false
	r.pausa = s.now + 1440.0
	_drop(s.cast[o], p.id)
	r.passos.append({"dia": s.day(), "min": int(s.now) % 1440, "txt": "Pediu um dia de espaço."})
	if r.passos.size() > 6: r.passos.pop_front()
	p.feel(15, 0.08, "espaco:" + str(o))
	return true


func apart(p: RefCounted, o: int) -> bool:
	return s.now < p.ties.get(o, {}).get("pausa", -1) or s.now < s.cast[o].ties.get(p.id, {}).get("pausa", -1)


func give(giver: RefCounted, target: RefCounted, action: String) -> void:
	var p: int = giver.id
	var o: int = target.id
	if p == o: return
	if action == "ajudar_tarefa":
		var work := minf(0.12, s.sujeira)
		s.sujeira -= work
		giver.needs[3] = maxf(0.0, giver.needs[3] - 0.035 - work * 0.22)
		target.needs[12] = minf(1.0, target.needs[12] + work * 0.6)
	elif action == "dar_comida":
		var share := clampf(s.comida_pronta, 0.0, 0.13)
		s.comida_pronta -= share
		target.needs[0] = minf(1.0, target.needs[0] + share * 1.8)
	var own: Dictionary = giver.ties.get(o, {})
	var other: Dictionary = target.ties.get(p, {})
	var paid: bool = own.get("fase") == "gratidao" and own.ate > s.now and s.now - own.desde >= 120
	if paid:
		_mark(giver, o, "troca", "Retribuiu com " + HELP[action] + ".", 72)
		giver.radd(o, D.LEAL, 0.05)
		target.radd(p, D.RECI, 0.08)
	if other.get("ate", -1) > s.now:
		if other.fase == "teste" and s.now - other.desde >= 180 and not apart(target, p):
			_drop(giver, o)
			_mark(target, p, "reparo", "A confiança voltou com " + HELP[action] + ".", 120)
			var trust: float = (0.08 + 0.08 * target.t("perdao")) / (1.0 + other.quedas * 0.4)
			target.radd(p, D.CONF, trust)
			target.radd(p, D.RESS, -trust)
			target.radd(p, D.CRED, trust * 0.6)
			target.feel(15, trust, "reparo:" + str(p))
			giver.feel(6, -0.08, "reparo:" + str(o))
			target.st["reparos"] = target.st.get("reparos", 0) + 1
			return
		if other.fase in ["teste", "magoa", "reparo"] or s.now - other.desde < 1440: return
	if paid or action != "protecao" and own.get("fase") == "troca" and own.ate > s.now: return
	var r := _mark(target, p, "gratidao", "Recebeu " + HELP[action] + ".", 96)
	r.causa = HELP[action]
	r.dia = s.day()
	r.peso = 1.0 if action == "protecao" else 0.55


func resolve(c: Dictionary) -> void:
	var a: RefCounted = s.cast[c.a]
	var b: RefCounted = s.cast[c.b]
	var prior: String = b.ties.get(a.id, {}).get("fase", "")
	var prior_a: String = a.ties.get(b.id, {}).get("fase", "")
	if c.inter in HURT:
		if prior in ["teste", "reparo"] and b.ties[a.id].ate > s.now:
			c["marco"] = "recaida"
		hurt(b, a.id, c.inter, 0.5 if c.inter in ["excluir", "acusar"] else 0.74)
	elif c.inter in SORRY:
		if c.inter != "perdoar": _offer(b, c.a, c.ok)
		if c.inter != "pedir_desculpa" and c.ok: _offer(a, c.b, true)
		if c.ok and ((prior == "magoa" and b.ties[a.id].fase == "teste") or (prior_a == "magoa" and a.ties[b.id].fase == "teste")):
			c["marco"] = "chance"
	elif c.ok and c.inter in HELP:
		give(a, b, c.inter)
		if prior == "teste" and b.ties[a.id].fase == "reparo":
			c["marco"] = "reparo"
		elif prior_a == "gratidao" and a.ties[b.id].fase == "troca":
			c["marco"] = "troca"


func bias(p: RefCounted, o: int) -> float:
	var r: Dictionary = p.ties.get(o, {})
	if r.get("ate", -1) <= s.now: return 0.0
	var w: float = r.peso * sqrt((r.ate - s.now) / (r.ate - r.desde))
	match r.fase:
		"magoa": return w * (0.5 - 0.25 * p.t("perdao") + 0.12 * p.t("orgulho"))
		"teste": return w * 0.11
		"gratidao": return -w * (0.15 + 0.31 * p.t("lealdade"))
		"reparo", "troca": return -w * 0.17
	return 0.0


func daily(p: RefCounted) -> void:
	for o: int in p.ties:
		var r: Dictionary = p.ties[o]
		if r.fase == "frio": continue
		if r.ate <= s.now:
			var failed: bool = r.fase == "teste" and s.cast[o].in_house()
			if failed:
				_drop(s.cast[o], p.id)
				p.radd(o, D.CRED, -0.06)
				p.feel(9, 0.08, "frustracao:" + str(o))
			_mark(p, o, "frio", "Faltou uma atitude." if failed else "A lembrança perdeu força.", 0)
			continue
		if not s.cast[o].in_house() or apart(p, o): continue
		if r.fase == "gratidao" and p.t("empatia") + p.t("lealdade") > 0.8:
			p.goal("retribuir", o, "dar_comida" if p.t("empatia") > 0.6 else "ajudar_tarefa", 0.55 + 0.34 * r.peso, s.now)
		elif r.fase == "magoa" and p.t("perdao") > 0.62 and p.emo[3] < 0.35:
			p.goal("reconciliar", o, "reconciliar", 0.82, s.now)


func reflection(p: RefCounted) -> String:
	var time: float = s.now - 1800.0
	var result := ""
	for o: int in p.ties:
		var r: Dictionary = p.ties[o]
		if r.desde <= time or r.ate <= s.now: continue
		var name: String = s.cast[o].apelido
		time = r.desde
		match r.fase:
			"magoa": result = "Quando olho pra %s, lembro de uma coisa. Ainda me dói %s." % [name, r.causa]
			"teste": result = "Quero acreditar em %s. Vou ver o que acontece quando o jogo apertar." % name
			"reparo": result = "Eu tava com o pé atrás com %s. Hoje já consigo baixar a guarda." % name
			"gratidao": result = "Eu não esqueci o que %s fez por mim. Se eu tiver chance, vou retribuir." % name
			"troca": result = "Dessa vez fui eu que cuidei de %s." % name
	return result


func climate(a: RefCounted, b: RefCounted, d: Dictionary) -> String:
	if d.cat == "conflito": return "tensao"
	if d.id in SORRY: return "reparo"
	if d.id in HELP:
		if b.ties.get(a.id, {}).get("fase") == "teste": return "reparo"
		return "carinho"
	if d.cat == "romance": return "carinho"
	if d.cat == "estrategia": return "cautela"
	return ""


func conversation(c: Dictionary, a: RefCounted, b: RefCounted) -> Array:
	var r: Dictionary = b.ties.get(a.id, {})
	if r.get("ate", -1) <= s.now or not c.priv: return []
	var when := "hoje" if r.dia == s.day() else "no dia %d" % r.dia
	if c.inter in ["pedir_desculpa", "reconciliar"] and r.fase == "magoa":
		var reply := "Ainda dói. Preciso de um dia pra mim."
		if c.ok:
			reply = "Eu vou tentar. Mas preciso ver isso na prática." if b.t("perdao") > 0.48 else "Eu ouvi. E vou prestar atenção no que você faz daqui pra frente."
		return ["Me escuta um pouco?" if a.t("orgulho") > 0.5 else "Eu vacilei com você. Desculpa.", "Você sabe o que me pegou? Foi %s, %s." % [r.causa, when], "Tem como a gente recomeçar?", reply]
	if c.inter in HELP and r.fase == "teste" and c.ok and s.now - r.desde >= 180:
		return ["Dá licença? Vim te dar uma força.", "Depois do que rolou, achei que você ia me evitar.", "Falei que ia tentar, lembra?", "Lembro. Valeu por vir."]
	return []


func follow_up(p: RefCounted) -> void:
	for o: int in p.outreach.keys():
		var x: Dictionary = p.outreach[o]
		if x.ate <= s.now or not s.cast[o].in_house():
			_drop(p, o)
			continue
		if s.now < x.proxima or apart(p, o): continue
		x.proxima = s.now + 300
		if x.fase == "desculpa":
			if x.vontade > 0.32 and p.emo[3] < 0.67:
				p.goal("reparar", o, "pedir_desculpa", minf(1.13, x.vontade + 0.42), s.now)
			continue
		var action := "dar_comida" if s.comida_pronta >= 0.18 and s.sujeira < 0.36 else "ajudar_tarefa"
		var intent: float = 0.32 * p.t("empatia") + 0.37 * p.t("consistencia_moral") + 0.26 * p.t("lealdade")
		intent += 0.19 * p.rel[o][D.AFIN] - 0.22 * p.emo[3]
		if intent >= 0.28:
			p.goal("reparar", o, action, 0.5 + intent + 0.24 * smoothstep(0, 3600, s.now - x.desde), s.now)


func _drop(p: RefCounted, o: int) -> void:
	p.outreach.erase(o)
	p.goals = p.goals.filter(func(g: Dictionary) -> bool: return g.tipo != "reparar" or g.alvo != o)


func reminder(p: RefCounted, o: int) -> String:
	var x: Dictionary = p.outreach.get(o, {})
	if x.get("ate", -1) <= s.now: return ""
	if x.fase == "desculpa": return "Falar sobre " + x.causa
	if s.now < x.desde + 180: return "Dê tempo à conversa. Volte em %d h." % ceili((x.desde + 180 - s.now) / 60.0)
	return "Mostre que mudou. Restam %d h." % ceili((x.ate - s.now) / 60.0)
