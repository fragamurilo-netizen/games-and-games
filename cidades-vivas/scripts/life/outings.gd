extends Node
## Rolê. As publicações saem dos planos já calculados pelo bairro.
## O compromisso não substitui a agenda do anfitrião nem o teleporta.
## Um único compromisso ativo tem acompanhamento entre visitas ao celular.

var game: Node
var cfg: Dictionary
var plans := {}
var meeting := {}
var history: Array = []
var _next_check := 0.0
var _previous := 0.0
var _together := false
var _elapsed := 0.0
var _old_pose := ""


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/role.json", {})
	set_process(false)


func snapshot() -> Dictionary:
	return {"encontro": meeting.duplicate(true), "historico": history.duplicate(true)}


func restore(saved: Dictionary) -> void:
	_release()
	plans.clear()
	meeting = saved.get("encontro", {}).duplicate(true)
	history = saved.get("historico", []).duplicate(true)
	if not meeting.is_empty():
		if not cfg.atividades.has(meeting.get("atividade")) or meeting.get("ponto", []).size() != 3:
			meeting.clear()
		else:
			_follow()


func _point(plan: Dictionary) -> Vector3:
	return Vector3(plan.ponto[0], plan.ponto[1], plan.ponto[2])


func _time(t: float) -> String:
	var h := int(t) % 1440
	return "%02d:%02d" % [h / 60, h % 60]


func _rain() -> bool:
	return game.region != null and game.region._rain_out()


func _willing(p: Person) -> bool:
	if not p or not p.is_adult() or not p.alive() or p.fear > 0.3 or p.health <= 0.0:
		return false
	var r: Dictionary = game.consequences.contacts.get(p.id, {})
	if r.get("morto", false) or r.get("crime", "") != "" or int(r.get("luto", -1)) > Clock.day():
		return false
	if r.get("tipo", "") in ["inimigo", "ex"] or p.relation_to(Mind.PLAYER) == "inimigo":
		return false
	if p.mind and (p.mind as Mind).opinion_of(Mind.PLAYER) < -0.45:
		return false
	return not p.get_meta("encontro_match", false) or float(p.get_meta("encontro_ate", -1.0)) <= Clock.minutes


func _consider(p: Person, choices: Dictionary, now: float) -> void:
	if not p or not p.has_meta("plano") or not _willing(p):
		return
	var cache: Array = p.get_meta("plano")
	if int(cache[0]) != Clock.day():
		return
	# Cada pessoa só publica uma saída por vez. Não se mostram endereços
	# privados, intervalos no trabalho ou a agenda de crianças.
	var day := float(cache[0]) * 1440.0
	var agenda: Array = cache[1]
	for i in range(agenda.size() - 1):
		var place: Dictionary = agenda[i][1]
		var kind: String = place.get("faz", "")
		if not cfg.atividades.has(kind) or place.get("dentro", true) or place.has("pausa_trabalho"):
			continue
		var begin := day + float(agenda[i][0])
		var end := day + float(agenda[i + 1][0])
		if begin > now + float(cfg.limite_horas) * 60.0 or end <= now + float(cfg.tempo_junto) + 5.0:
			continue
		if begin < now and p.goal.get("act", "") not in ["ir", "lugar"]:
			continue
		var pos: Vector3 = place.get("centro", place.pos)
		var dist := pos.distance_to(game.player.global_position)
		if dist > float(cfg.raio_m):
			continue
		var key := "%d/%d" % [p.id, int(begin)]
		if choices.has(key):
			continue
		var done := false
		for item: Dictionary in history:
			if item.chave == key or (int(item.id) == p.id and float(item.t) + 240.0 > now):
				done = true
				break
		if done:
			continue
		var known: Dictionary = game.consequences.contacts.get(p.id, {})
		var weight := dist + maxf(begin - now, 0.0) * 2.25
		if p.on_screen and begin <= now:
			weight -= 100.0
		if float(known.get("afeto", 0.0)) > 0:
			weight -= 120.0
		if kind == "piquenique":
			weight -= 50.0
		choices[key] = {"id": p.id, "nome": p.full_name(), "atividade": kind,
			"inicio": begin, "fim": end, "ponto": [pos.x, pos.y, pos.z], "chave": key,
			"peso": weight, "chegou": false}
		return


func _feed() -> void:
	plans.clear()
	if not game.region or _rain():
		return
	var choices := {}
	var now := Clock.minutes
	for nb: NpcBody in game.npcs.bodies.values():
		if nb.person and not nb.hidden_by_cut:
			_consider(nb.person, choices, now)
	# Custo limitado por abertura do app. O sorteio da simulação fica intacto.
	var people: Array = game.region.people
	var n := people.size()
	var start := posmod(hash(int(now / 30.0)), maxi(1, n))
	for i in mini(n, 384):
		_consider(people[(start + i) % n], choices, now)
	var rows := choices.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.peso < b.peso)
	var kinds := {}
	for row: Dictionary in rows:
		if not kinds.has(row.atividade):
			plans[row.chave] = row
			kinds[row.atividade] = true
		if plans.size() == 3:
			return
	for row: Dictionary in rows:
		plans[row.chave] = row
		if plans.size() == 3:
			return


func _place(plan: Dictionary) -> String:
	var pos := _point(plan)
	var district := String(game.costa.place_name(pos)) if game.get("costa") else ""
	return "%s%d m" % [district + "  ·  " if district != "" else "", roundi(pos.distance_to(game.player.global_position))]


func text_for() -> String:
	var lines := PackedStringArray()
	if meeting.is_empty():
		_feed()
		lines.append("Hoje  ·  Perto de você")
		if _rain():
			lines.append("Com chuva, o pessoal adiou os encontros ao ar livre.")
		elif plans.is_empty():
			lines.append("Nenhum encontro público por perto nas próximas horas. Tente de novo mais tarde.")
		for plan: Dictionary in plans.values():
			var spec: Dictionary = cfg.atividades[plan.atividade]
			var when := "Agora" if Clock.minutes >= float(plan.inicio) else _time(plan.inicio)
			lines.append("%s  ·  %s até %s\n%s\n%s" % [plan.nome, when, _time(plan.fim), spec.post, _place(plan)])
	else:
		var spec: Dictionary = cfg.atividades[meeting.atividade]
		lines.append("Presença confirmada  ·  " + String(spec.titulo))
		lines.append("%s\n%s – %s  ·  %s" % [meeting.nome, _time(meeting.inicio), _time(meeting.fim), _place(meeting)])
		lines.append("Chegue a pé e de mãos livres. Use Interagir perto de %s e fique por perto por %d minutos." % [String(meeting.nome).get_slice(" ", 0), cfg.tempo_junto])
		lines.append("Avise até %d minutos antes do início se mudar de planos." % cfg.antecedencia_cancelar)
	if not history.is_empty():
		lines.append("Últimos encontros")
		for i in mini(3, history.size()):
			var item: Dictionary = history[i]
			lines.append("%s  ·  %s\n%s" % [item.nome, _time(item.t), item.texto])
	return "\n\n".join(lines)


func options() -> Array:
	if not meeting.is_empty():
		return [["gps", "Marcar no GPS"], ["sair", "Desmarcar"]]
	var out := []
	for plan: Dictionary in plans.values():
		out.append([plan.chave, "Vou  ·  %s com %s" % [cfg.atividades[plan.atividade].titulo, String(plan.nome).get_slice(" ", 0)]])
	return out


func perform(id: String) -> String:
	if not meeting.is_empty():
		if id == "sair":
			var late := Clock.minutes + float(cfg.antecedencia_cancelar) > float(meeting.inicio)
			return _finish("avisou_tarde" if late else "cancelado")
		if id == "gps":
			game.hud.set_waypoint(_point(meeting))
			return "Destino marcado no GPS."
		return ""
	if not plans.has(id):
		return ""
	var plan: Dictionary = plans[id]
	var p: Person = game.life.find(int(plan.id))
	if not _willing(p) or Clock.minutes + float(cfg.tempo_junto) >= float(plan.fim) or _rain():
		return cfg.avisos.indisponivel
	meeting = plan.duplicate(true)
	plans.clear()
	_follow()
	game.hud.set_waypoint(_point(meeting))
	return cfg.avisos.confirmado


func _follow() -> void:
	_previous = Clock.minutes
	_next_check = 0.0
	set_process(true)
	var p: Person = game.life.find(int(meeting.id))
	if p:
		if p.get_meta("encontro_match", false) and float(p.get_meta("encontro_ate", -1.0)) <= Clock.minutes:
			p.remove_meta("encontro_match")
		p.set_meta("encontro_ate", float(meeting.fim))


func _there(p: Person) -> bool:
	if not p or p.goal.get("act") != "lugar" or p.goal.get("faz") != meeting.atividade:
		return false
	if p.state not in [Person.ACT, Person.WALK] or not p.ride.is_empty() or not p.swim.is_empty():
		return false
	return p.pos.distance_squared_to(_point(meeting)) < 32.0 * 32.0


func _can_join(p: Person, reach: float) -> bool:
	var player: Player = game.player
	if not _there(p) or not _willing(p) or not player._hands_free() or player.health <= 0.0:
		return false
	if p.pos.distance_squared_to(player.global_position) > reach * reach or Clock.minutes < float(meeting.inicio):
		return false
	var body: NpcBody = game.npcs.bodies.get(p.id)
	return body != null and not body.hidden_by_cut and game.consequences.sees(p, player.global_position)


func prompt() -> String:
	if meeting.is_empty():
		return ""
	var p: Person = game.life.find(int(meeting.id))
	if _together:
		return "Em companhia de %s  ·  %d/%d min" % [String(meeting.nome).get_slice(" ", 0), int(_elapsed), cfg.tempo_junto]
	if Clock.minutes + float(cfg.tempo_junto) >= float(meeting.fim) or not _can_join(p, 2.6):
		return ""
	return "E  " + String(cfg.atividades[meeting.atividade].acao).format({"nome": p.display_name()})


func join() -> void:
	if meeting.is_empty() or _together or prompt().is_empty():
		return
	var p: Person = game.life.find(int(meeting.id))
	var spec: Dictionary = cfg.atividades[meeting.atividade]
	_together = true
	_elapsed = 0.0
	_previous = Clock.minutes
	meeting.chegou = true
	# Quem caminha ou joga bola segue seu percurso durante a visita.
	if not spec.get("movimento", false) and p.state == Person.ACT:
		_old_pose = p.pose
		p.goal["conversando_ate"] = Clock.minutes + float(cfg.tempo_junto) + 1.0
		p.pose = "em_pe_falando"
		var delta_pos: Vector3 = game.player.global_position - p.pos
		p.yaw = atan2(delta_pos.x, delta_pos.z)
		game.life.mind(p).chat_cd = Clock.minutes + 10.0
	p.say(spec.fala, 4.0)
	game.hud.toast(cfg.avisos.inicio, "info")


func _process(delta: float) -> void:
	_next_check -= delta
	if _next_check > 0.0:
		return
	_next_check = 0.3
	_tick()


func _tick() -> void:
	if meeting.is_empty():
		return
	var p: Person = game.life.find(int(meeting.id))
	var now := Clock.minutes
	var dt := maxf(0.0, now - _previous)
	_previous = now
	if p and not _willing(p):
		_finish("indisponivel")
		return
	if now < float(meeting.inicio):
		return
	if _rain():
		_finish("chuva")
		return
	if now >= float(meeting.fim):
		_finish("falta" if meeting.chegou else "indisponivel")
		return
	if not p:
		return
	if not p.has_meta("encontro_ate"):
		p.set_meta("encontro_ate", float(meeting.fim))
	if not meeting.chegou and _there(p):
		meeting.chegou = true
		game.phone.notify(meeting.nome, cfg.avisos.chegou)
	if not _together:
		return
	if not _can_join(p, 9.0):
		_stop_visit(p)
		game.hud.toast(cfg.avisos.volte, "info")
		return
	# Pular o relógio por sono, viagem ou refeição não completa uma visita.
	_elapsed += minf(dt, 1.0)
	if _elapsed >= float(cfg.tempo_junto):
		_finish("presenca")


func _stop_visit(p: Person) -> void:
	if p and p.goal.has("conversando_ate"):
		p.goal.erase("conversando_ate")
		if p.pose == "em_pe_falando" and _old_pose != "":
			p.pose = _old_pose
	_old_pose = ""
	_together = false
	_elapsed = 0.0


func _release() -> void:
	if not meeting.is_empty():
		var p: Person = game.life.find(int(meeting.id))
		_stop_visit(p)
		if p and p.has_meta("encontro_ate") and not p.get_meta("encontro_match", false):
			p.remove_meta("encontro_ate")
	meeting.clear()
	set_process(false)


func _finish(result: String) -> String:
	var p: Person = game.life.find(int(meeting.id))
	var spec: Dictionary = cfg.atividades[meeting.atividade]
	var success := result == "presenca"
	var message: String = spec.sucesso if success else cfg.avisos[result]
	if p and _willing(p) and cfg.confianca.has(result):
		var r: Dictionary = game.consequences.record(p)
		var delta := float(cfg.confianca[result])
		r.afeto = clampf(float(r.afeto) + delta, -1.0, 1.0)
		r.opiniao = clampf(float(r.opiniao) + delta, -1.0, 1.0)
		if success:
			r.ultimo = Clock.day()
			if r.tipo in ["desconhecido", "conhecido"]:
				r.tipo = "amigo" if r.afeto >= 0.3 else "conhecido"
			p.needs.social = minf(1.0, float(p.needs.get("social", 0.5)) + 0.18)
			p.needs.diversao = minf(1.0, float(p.needs.get("diversao", 0.5)) + 0.12)
			if game.get("grooming"):
				game.grooming.greet(p, "role")
			p.say(message, 4.0)
		game.life.mind(p).feel("alegria" if success else "tristeza", absf(delta))
		game.consequences._sync(p, r)
		var memory := String(cfg.memorias[result]).format({"atividade": spec.titulo})
		var memo := {"t": Clock.minutes, "texto": memory, "valor": delta * 3.0, "viu": true, "id": "role_" + result}
		r.lembrancas.append(memo)
		if r.lembrancas.size() > 6:
			r.lembrancas.pop_front()
		game.consequences._recall(p, memo)
	history.push_front({"chave": meeting.chave, "t": Clock.minutes, "id": meeting.id, "nome": meeting.nome, "texto": message})
	if history.size() > 8:
		history.pop_back()
	if game.hud.waypoint.is_equal_approx(_point(meeting)):
		game.hud.set_waypoint(Vector3.INF)
	if result not in ["avisou_tarde", "cancelado"]:
		game.phone.notify(meeting.nome, message)
	_release()
	return message
