class_name DeskInteractions
extends RefCounted
## Sessão ficcional do expediente. Não lê arquivos, contas nem se conecta a serviços.
## Memória persistente dentro da partida; não grava no arquivo do editor de NPCs.

const REACH := 2.25
const OWN_DESK := "mesa_chefe"
const ITEM_LABELS := {
	"foto_pet": "Foto do pet", "desenho_filho": "Desenho no biombo", "flamula_time": "Flâmula de time",
	"caneca_time": "Caneca de time", "caneca": "Caneca", "caneca_cha": "Caneca de chá",
	"caneca_engracada": "Caneca estampada", "garrafa_esporte": "Garrafa esportiva",
	"garrafa_agua": "Garrafa de água", "shaker": "Coqueteleira", "boneco": "Boneco",
	"fone_grande": "Fone de ouvido", "palheta": "Palheta", "fotos_mural": "Mural de fotos",
	"cartao_postal": "Cartão-postal", "versiculo": "Cartão com versículo",
	"tenis_chao": "Tênis", "post_its": "Lembretes",
}
const TOPICS := {"foto_pet": "pet", "desenho_filho": "estado_civil", "flamula_time": "time", "caneca_time": "time"}

var _sim: OfficeSim
var _positions: Dictionary = {}     # mesa -> posição no piso
var _approaches: Dictionary = {}    # mesa -> célula livre em frente
var _grants: Dictionary = {}        # mesa -> {id, dia}
var _reminders: Dictionary = {}     # mesa -> {id, dia, minuto, avisado}
var _notes: Dictionary = {}


func setup(s: OfficeSim, anchors: Array) -> void:
	_sim = s
	for a: Dictionary in anchors:
		if a.get("item", "") != "":
			continue
		var desk := str(a["desk"])
		var p: Vector3 = a["position"]
		_positions[desk] = Vector3(p.x, 0, p.z)
		var slot := s.layout.slot_of_owner(desk, "chefe" if desk == OWN_DESK else "trabalhar")
		if not slot.is_empty():
			var approach: Vector3 = slot.get("approach", slot["pos"])
			var cell := s.layout.free_cell_near(s.layout.to_cell(approach))
			_approaches[desk] = s.layout.cell_pos(cell)


func has_desk(desk: String) -> bool:
	return _positions.has(desk) and (desk == OWN_DESK or owner(desk) != null)


func owner(desk: String) -> Employee:
	for e: Employee in _sim.staff:
		if e.mesa == desk and not e.gone():
			return e
	return null


func near(desk: String) -> bool:
	if not _positions.has(desk):
		return false
	var p: Vector3 = _sim.boss["pos"]
	var desk_p: Vector3 = _positions[desk]
	return p.distance_squared_to(desk_p) <= REACH * REACH and _sim.layout.room_at(p) == _sim.layout.room_at(desk_p)


func approach(desk: String) -> String:
	if not has_desk(desk) or not _approaches.has(desk):
		return "Não há um posto de trabalho disponível nesta mesa."
	var target: Vector3 = _approaches[desk]
	var nav := _sim.layout.nav
	var here := _sim.layout.free_cell_near(_sim.layout.to_cell(_sim.boss["pos"]))
	var there := _sim.layout.to_cell(target)
	if not nav.is_in_boundsv(here) or not nav.is_in_boundsv(there) or nav.get_id_path(here, there).is_empty():
		return "Não encontrei um caminho livre até esta mesa."
	_sim.boss_walk_to(target)
	return ""


func available(desk: String) -> String:
	if _sim.day_over or not _sim.pending_event.is_empty():
		return "Conclua o evento atual antes de usar a mesa."
	if not has_desk(desk):
		return "Esse computador não está atribuído a ninguém."
	if not near(desk):
		return "Aproxime-se da mesa para interagir."
	return ""


func access(desk: String) -> bool:
	if available(desk) != "":
		return false
	if desk == OWN_DESK:
		return true
	var e := owner(desk)
	var grant: Dictionary = _grants.get(desk, {})
	return e != null and e.status == "presente" and grant.get("id") == e.id and grant.get("day") == _sim.day


func _contact(desk: String) -> String:
	var why := available(desk)
	if why != "":
		return why
	var e := owner(desk)
	if e == null:
		return "Esse posto não tem responsável."
	if e.status != "presente":
		return "%s está fora agora. Você pode agendar um lembrete." % e.apelido
	var p: Vector3 = _sim.boss["pos"]
	if p.distance_squared_to(e.pos) > 3.2 * 3.2 or _sim.layout.room_at(p) != _sim.layout.room_at(e.pos):
		return "%s está longe da mesa agora. Volte quando estiver por aqui." % e.apelido
	if e.ocupado_chefe or e.talking or e.partner != null or e.v("estresse") >= 0.78:
		return "%s não consegue parar agora. Tente mais tarde." % e.apelido
	return ""


func request(desk: String) -> String:
	if access(desk):
		return "Seu computador está aberto." if desk == OWN_DESK else "Acesso de trabalho já autorizado para hoje."
	var why := _contact(desk)
	if why != "":
		return why
	var e := owner(desk)
	if e.vezes("mesa_pedir_acesso", _sim.abs_min, 20.0) > 0:
		return "%s já respondeu. Aguarde antes de perguntar de novo." % e.apelido
	e.registrar("mesa_pedir_acesso", _sim.abs_min)
	if e.v("simpatia") * 0.6 + e.v("respeito") * 0.3 + e.t("sociabilidade") * 0.1 < 0.36:
		e.lembrar(_sim.day, "Preferiu não autorizar acesso ao computador.")
		_sim._feed("%s não autorizou o acesso ao computador." % e.apelido, "info", e.id)
		return "%s preferiu não compartilhar a estação. Você ainda pode usar o seu computador." % e.apelido
	_grants[desk] = {"id": e.id, "day": _sim.day}
	e.lembrar(_sim.day, "Autorizou uma consulta aos aplicativos de trabalho.")
	_sim._feed("%s liberou a estação de trabalho para você até o fim deste dia." % e.apelido, "info", e.id)
	return "Autorizado por %s. Só aplicativos de trabalho." % e.apelido


func schedule(desk: String) -> String:
	var why := available(desk)
	if why != "":
		return why
	var e := owner(desk)
	if e == null:
		return "Não é preciso agendar sua própria mesa."
	var current: Dictionary = _reminders.get(desk, {})
	if current.get("day") == _sim.day and current.get("id") == e.id and not current.get("done", false):
		return "Já há um lembrete para esta mesa."
	if _sim.hour + 0.25 >= float(DB.cfg("tempo.fim", 18.0)):
		return "Não dá tempo de voltar no expediente de hoje."
	_reminders[desk] = {"id": e.id, "name": e.apelido, "day": _sim.day, "at": _sim.abs_min + 15.0, "done": false}
	return "Lembrete para voltar à mesa de %s em 15 minutos de jogo." % e.apelido


func tick() -> void:
	for desk: String in _reminders:
		var r: Dictionary = _reminders[desk]
		if r["done"] or r["day"] != _sim.day or _sim.abs_min < float(r["at"]):
			continue
		r["done"] = true
		var e := owner(desk)
		if e != null and e.id == r["id"]:
			_sim._feed("Lembrete: volte à mesa de %s." % e.apelido, "info", e.id)


func agenda(desk: String) -> PackedStringArray:
	var out := PackedStringArray(["Dia %d · %s" % [_sim.day, _sim.clock_text()]])
	var e := owner(desk)
	if e != null:
		out.append("Jornada prevista: %s–%s" % [_fmt_hour(e.chegada_h), _fmt_hour(e.saida_h)])
	for r: Dictionary in _reminders.values():
		if r["day"] == _sim.day and not r["done"] and (desk == OWN_DESK or (e != null and r["id"] == e.id)):
			var remaining := maxi(0, ceili(float(r["at"]) - _sim.abs_min))
			out.append("Mesa de %s · lembrete em %d min" % [r["name"], remaining])
	if out.size() == (2 if e != null else 1):
		out.append("Nenhum retorno agendado hoje.")
	return out


static func _fmt_hour(h: float) -> String:
	var minutes := roundi(h * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func project_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for p: Dictionary in _sim.projects:
		var due := int(p.get("prazo_dia", _sim.day)) - _sim.day
		var ratio := clampf(float(p.get("feito", 0)) / maxf(1.0, float(p.get("pontos", 1))), 0.0, 1.0)
		rows.append({"title": "%s · %s" % [p["nome"], p["cliente"]],
			"due": "Atrasado há %d dia(s)" % -due if due < 0 else ("Vence hoje" if due == 0 else "Prazo em %d dia(s)" % due),
			"progress": ratio})
	return rows


func request_update(desk: String) -> String:
	if not access(desk) or desk == OWN_DESK:
		return "Peça autorização no computador de um funcionário primeiro."
	var why := _contact(desk)
	if why != "":
		return why
	var e := owner(desk)
	if _sim.projects.is_empty():
		return "Não há projetos em andamento."
	if e.vezes("mesa_atualizacao", _sim.abs_min, 60.0) > 0:
		return "Você já pediu uma atualização recente a %s." % e.apelido
	if e.v("estresse") >= 0.62:
		return "%s precisa de mais tempo antes de preparar uma atualização." % e.apelido
	e.registrar("mesa_atualizacao", _sim.abs_min)
	e.add("estresse", 1.0)
	var p: Dictionary = _sim.projects[0]
	_sim._feed("%s atualizou o andamento de %s na estação." % [e.apelido, p["nome"]], "info", e.id)
	return "%s confirmou o andamento de %s." % [e.apelido, p["nome"]]


func ask_item(desk: String, item: String) -> String:
	var why := _contact(desk)
	if why != "":
		return why
	var e := owner(desk)
	if not item in e.desk_items() or not ITEM_LABELS.has(item):
		return "Este objeto não corresponde aos itens atuais da mesa."
	var key := "mesa_item_" + item
	if e.vezes(key, _sim.abs_min, 60.0) > 0:
		return "Vocês já conversaram sobre esse objeto recentemente."
	e.registrar(key, _sim.abs_min)
	if e.v("simpatia") < 0.33:
		_sim._feed("%s preferiu não conversar sobre o objeto." % e.apelido, "info", e.id)
		return "%s preferiu manter o assunto pessoal." % e.apelido
	var reply := "%s comentou sobre o objeto." % e.apelido
	var fact: String = TOPICS.get(item, "")
	if fact != "":
		for row: Array in e.life_facts(true):
			if row[0] == fact:
				if not fact in e.conhecidos:
					e.conhecidos.append(fact)
				reply = "%s: %s" % [e.apelido, row[1]]
				break
	e.add("simpatia", 1.0)
	e.lembrar(_sim.day, "Conversaram sobre " + str(ITEM_LABELS[item]).to_lower() + ".")
	_sim._feed(reply, "info", e.id)
	return reply


func note(desk: String) -> String:
	return str(_notes.get(desk, "")) if access(desk) else ""


func save_note(desk: String, value: String) -> bool:
	if not access(desk):
		return false
	_notes[desk] = value.strip_edges().substr(0, 600)
	return true
