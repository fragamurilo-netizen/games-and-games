extends Node
## Cursos presenciais. O celular só orienta e marca a rota. Toda ação de
## matrícula, estudo, convivência ou avaliação confere o prédio e a sala.

const UI := preload("res://scripts/ui/aurora.gd")
const ClassGroup := preload("res://scripts/play/college_class.gd")
var _group: ClassGroup
var _until_check := 0.0
var game: Node
var cfg: Dictionary
var careers: Dictionary
var campuses := {}
var diplomas := {}
var record := {}
var course := ""
var campus := -1
var _local_menu: CanvasLayer
var _pause_confirm := false
var _report := false


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	cfg = DB._read("life/faculdade.json", {})
	careers = DB._read("life/carreiras.json", {})
	course = cfg.cursos.keys()[0]
	var streamer: InteriorStreamer = g.get("interiors")
	if streamer and streamer.civic:
		for id: int in streamer.civic.by_id:
			var entry: Dictionary = streamer.civic.by_id[id]
			if entry.uso != "faculdade":
				continue
			var bd := streamer.costa.data.building(id)
			if not streamer.supported(bd):
				continue
			var door := CivicService._door(streamer.costa.data, bd)
			if streamer.costa.data.is_water(door.x, door.z):
				continue
			campuses[id] = entry.duplicate()
			campuses[id].porta = door
	Clock.day_changed.connect(_day)


func enrolled(id: String) -> bool:
	return course == id and not record.is_empty() and not record.trancado


func graduated(id: String) -> bool:
	return diplomas.has(id)


func snapshot() -> Dictionary:
	return {"curso": course, "campus": campus, "ficha": record.duplicate(true), "diplomas": diplomas.duplicate(true)}


func restore(data: Dictionary) -> void:
	diplomas = data.get("diplomas", {}).duplicate(true)
	course = str(data.get("curso", cfg.cursos.keys()[0]))
	record = data.get("ficha", {}).duplicate(true)
	if not cfg.cursos.has(course):
		course = cfg.cursos.keys()[0]
		record.clear()
	campus = int(data.get("campus", -1))
	if not campuses.has(campus):
		# Uma remarcação de lotes pode trocar a numeração após atualizar o mapa.
		campus = -1
		if not record.is_empty():
			for key: int in campuses:
				if campuses[key].nome == record.get("nome", ""):
					campus = key
					break
			_select_nearest()
	_pause_confirm = false
	_report = false


func _select_nearest() -> void:
	if campus != -1 or campuses.is_empty():
		return
	var best := INF
	for id: int in campuses:
		var where: Vector3 = campuses[id].porta
		var distance := where.distance_squared_to(game.player.global_position)
		if distance < best:
			campus = id
			best = distance


func _notify(message: String) -> void:
	if game.get("phone"):
		game.phone.notify("Faculdade", message)


func _day(day: int) -> void:
	if record.is_empty() or record.trancado or _done():
		return
	# Acordar, viajar e pular vários dias contam apenas os dias letivos.
	var start := maxi(int(record.controle), int(record.inicio))
	for d in range(start, day):
		if posmod(Clock.weekday() - (day - d), 7) in [0, 6] or int(record.ultima) == d:
			continue
		record.faltas += 1
		record.seguidas += 1
		if record.seguidas >= int(cfg.ausencias_seguidas):
			record.trancado = true
			_notify("Matrícula suspensa por faltas. Vá à recepção para retomar o curso.")
			break
		if d + 1 == day:
			_notify("Uma falta em %s. A biblioteca oferece reposição." % _course().nome)
	record.controle = day


func _course() -> Dictionary:
	return cfg.cursos[course]


func _done() -> bool:
	return not record.is_empty() and int(record.modulo) >= _course().unidades.size()


func _unit() -> Dictionary:
	return _course().unidades[int(record.modulo)]


func _attendance() -> float:
	var attended := int(record.presencas)
	return 100.0 * attended / maxi(1, attended + int(record.faltas) - int(record.repostas))


func _grade() -> float:
	var points := 0.0
	for score in record.notas:
		points += float(score)
	return points / float(_course().unidades.size())


func _fee() -> int:
	return int(cfg.matricula) if campuses[campus].rede == "particular" else 0


func _next_course() -> void:
	var ids: Array = cfg.cursos.keys()
	course = ids[(ids.find(course) + 1) % ids.size()]


func _agenda() -> String:
	if record.trancado:
		return "Matrícula trancada. Retome na recepção, no térreo."
	if _done():
		if _attendance() < float(cfg.presenca):
			return "Frequência insuficiente. Faça reposição na biblioteca, no térreo."
		if _grade() < float(cfg.nota):
			return "Nota abaixo da média. Revise na biblioteca e refaça a prova no laboratório."
		return "Aprovado. Retire o diploma na recepção, no térreo."
	if record.aula:
		return "Próximo passo · prova no laboratório, no primeiro ou segundo andar."
	var hint := "Procure uma sala de aula no primeiro andar."
	if int(record.ultima) == Clock.day():
		hint = "Próxima aula no próximo dia útil, no primeiro andar."
	return "%s\n%s" % [_unit().titulo, hint]


func text_for() -> String:
	if campuses.is_empty():
		return "Nenhuma faculdade acessível nesta região."
	_select_nearest()
	if _report:
		var certs := PackedStringArray(["Histórico acadêmico"])
		for id: String in diplomas:
			var cert: Dictionary = diplomas[id]
			certs.append("%s · %.1f\n%s\n%s · %.0f%% de frequência" % [cfg.cursos[id].nome, cert.nota, cert.campus, cert.data, cert.frequencia])
		if not record.is_empty():
			for i in record.notas.size():
				certs.append("%s · %.1f" % [_course().unidades[i].titulo, record.notas[i]])
		if certs.size() == 1:
			certs.append("Nenhuma prova concluída.")
		return "\n\n".join(certs)
	var site: Dictionary = campuses[campus]
	var distance := int(game.player.global_position.distance_to(site.porta))
	var job: String = careers.get(course, {}).get("titulo", _course().nome)
	var rows := PackedStringArray([_course().nome, "Carreira · " + job, "", "%s\n%s · %s · %d m" % [site.nome, site.bairro, site.cidade, distance]])
	if record.is_empty():
		if graduated(course):
			var cert: Dictionary = diplomas[course]
			rows.append("Diploma emitido em %s\n%s · Média %.1f · Frequência %.0f%%" % [cert.data, cert.campus, cert.nota, cert.frequencia])
		else:
			rows.append("Matrícula presencial na recepção · " + ("Gratuita" if _fee() == 0 else "R$ %d" % _fee()))
		rows.append("Aulas de segunda a sexta, das %02dh às %02dh. Uma aula por dia. Consulte as vagas de estágio e a carreira em Bico." % cfg.dia)
		for unit: Dictionary in _course().unidades:
			rows.append("• " + unit.titulo)
	else:
		rows.append(_agenda())
		if enrolled(course):
			rows.append("Estágio disponível em Bico › Carreiras.")
		rows.append("Aulas de segunda a sexta · %02dh a %02dh" % cfg.dia)
		rows.append("Aulas %d/%d  ·  Faltas %d  ·  Repostas %d" % [record.presencas, _course().unidades.size(), record.faltas, record.repostas])
		rows.append("Frequência %.0f%% de %d%%  ·  Média %.1f de %.1f" % [_attendance(), cfg.presenca, _grade(), cfg.nota])
		rows.append("Grupo de %s · Afinidade %d/5\nA biblioteca e a cantina ficam no térreo." % [_course().turma[1], record.lacos])
		if _pause_confirm:
			rows.append("Trancar suspende o estágio e a chamada. Retome na recepção.")
	if not diplomas.is_empty():
		rows.append("Diplomas · %d" % diplomas.size())
	return "\n".join(rows)


func options() -> Array:
	if campuses.is_empty():
		return []
	_select_nearest()
	if _report:
		return [["voltar", "Voltar ao curso"]]
	if _pause_confirm:
		return [["confirmar", "Confirmar trancamento"], ["voltar", "Continuar estudando"]]
	var result := [["gps", "Marcar campus no GPS"]]
	if record.is_empty():
		result.append(["curso", "Próximo curso"])
		result.append(["campus", "Próximo campus"])
	else:
		result.append(["boletim", "Notas e diplomas"])
		if not record.trancado:
			result.append(["trancar", "Trancar matrícula"])
	return result


func perform(id: String) -> String:
	_select_nearest()
	if campus < 0:
		return "Campus indisponível."
	match id:
		"gps":
			game.hud.set_waypoint(campuses[campus].porta)
			return "Destino marcado na entrada do campus."
		"curso":
			if record.is_empty():
				_next_course()
		"campus":
			if record.is_empty():
				var ids := campuses.keys()
				campus = ids[(ids.find(campus) + 1) % ids.size()]
		"boletim":
			_report = true
		"trancar":
			_pause_confirm = not record.is_empty() and not record.trancado
		"confirmar":
			if _pause_confirm and not record.is_empty():
				record.trancado = true
				_pause_confirm = false
				return "Matrícula trancada. As notas ficam guardadas."
		"voltar":
			_pause_confirm = false
			_report = false
	return ""


func _where() -> Dictionary:
	if campuses.is_empty() or game.player.mode != Player.FOOT or game.player.health <= 0 or game.player.carrying:
		return {}
	var pos: Vector3 = game.player.global_position
	# A maior parte do tempo o jogador está a quilômetros do campus.
	if not record.is_empty() and campus >= 0 and pos.distance_squared_to(campuses[campus].porta) > 120.0 * 120.0:
		return {}
	var here: Dictionary = game.city.index.building_at(pos + Vector3.UP * 0.3)
	var b: Building = here.building
	if not here.inside or b == null or not "faculdade" in b.tags or not b.is_open_at(Clock.hour_f(), Clock.weekday()):
		return {}
	var id := String(b.def.id).trim_prefix("mapa_").to_int()
	if not campuses.has(id) or (not record.is_empty() and campus != id):
		return {}
	var room: Dictionary = b.rooms.get("%d:%s" % [here.floor, here.room], {})
	return {"campus":id, "tipo":room.get("tipo", ""), "b":b, "info":here}


func _action(here: Dictionary) -> String:
	if here.is_empty():
		return ""
	match here.tipo:
		"recepcao":
			if record.is_empty():
				return "matricular"
			if record.trancado:
				return "retomar"
			if _done() and _attendance() >= float(cfg.presenca) and _grade() >= float(cfg.nota):
				return "diploma"
	if not enrolled(course) or Clock.is_weekend() or Clock.hour() < int(cfg.dia[0]) or Clock.hour() >= int(cfg.dia[1]):
		return ""
	var day := Clock.day()
	match here.tipo:
		"sala_aula_faculdade":
			if not _done() and not record.aula and int(record.ultima) != day:
				return "aula"
		"laboratorio":
			if not _done() and record.aula:
				return "prova"
			if _done() and int(record.recuperar) >= 0:
				return "recuperar"
		"biblioteca":
			if int(record.estudo) != day:
				if int(record.faltas) > int(record.repostas):
					return "repor"
				if _done() and _grade() < float(cfg.nota) and int(record.recuperar) < 0:
					return "revisar"
				if not _done() and not record.preparo:
					return "estudo"
		"cantina":
			if int(record.encontro) != day and int(record.lacos) < 5:
				return "grupo"
	return ""


func prompt() -> String:
	var id := _action(_where())
	if id == "":
		return ""
	return "E  " + str(cfg.acoes[id])


func interact() -> void:
	if get_tree().paused:
		return
	var here := _where()
	var id := _action(here)
	if id == "":
		return
	if id == "matricular":
		campus = here.campus
	_present(id)


func _enroll() -> String:
	if graduated(course):
		return "Você já tem esse diploma."
	var amount := _fee()
	if Game.money < amount:
		return "Saldo insuficiente. Há campi públicos gratuitos."
	if amount > 0:
		if game.get("household"):
			if not game.household.move(-amount, "Matrícula · " + _course().nome):
				return "Não foi possível pagar a matrícula."
		else:
			Game.add_money(-amount)
	record = {"nome": campuses[campus].nome, "inicio": Clock.day() + int(Clock.hour() >= int(cfg.dia[1])),
		"controle": Clock.day(), "ultima": -1, "faltas": 0, "repostas": 0, "seguidas": 0, "presencas": 0,
		"modulo": 0, "aula": false, "preparo": false, "trancado": false, "estudo": -1, "notas": [],
		"encontro": -1, "lacos": 0, "recuperar": -1}
	_report = false
	return "Matrícula ativa. " + _agenda()


func _take(id: String, answer := -1) -> String:
	# Revalida a sala, mesmo após abrir um painel e restaurar um salvamento.
	var here := _where()
	if id.is_empty() or id != _action(here) or int(here.campus) != campus:
		return "Volte à sala indicada na agenda."
	var mins := 0
	var message := ""
	match id:
		"matricular":
			return _enroll()
		"retomar":
			record.trancado = false
			record.inicio = Clock.day() + int(Clock.hour() >= int(cfg.dia[1]))
			record.controle = Clock.day()
			record.seguidas = 0
			_pause_confirm = false
			return "Matrícula retomada."
		"aula":
			record.aula = true
			record.ultima = Clock.day()
			record.seguidas = 0
			record.presencas += 1
			mins = int(cfg.duracao)
			message = "Presença registrada. Faça a prova no laboratório."
		"estudo", "repor", "revisar":
			record.estudo = Clock.day()
			mins = int(cfg.estudo)
			if id == "repor":
				record.repostas += 1
				mins = int(cfg.reposicao)
				message = "Reposição concluída."
			elif id == "revisar":
				record.recuperar = record.notas.find(record.notas.min())
				message = "Recuperação liberada no laboratório."
			else:
				record.preparo = true
				message = "Revisão concluída. Bônus de estudo nesta unidade."
		"grupo":
			record.encontro = Clock.day()
			record.lacos += 1
			mins = 20
			message = "Grupo de estudos · Afinidade %d/5" % record.lacos
			if not _done() and int(record.lacos) >= 2:
				record.preparo = true
				message += "\nBônus de estudo para a próxima prova."
		"prova", "recuperar":
			if answer < 0 or answer > 2:
				return "Escolha uma resposta."
			var module := int(record.modulo if id == "prova" else record.recuperar)
			var unit: Dictionary = _course().unidades[module]
			var right := answer == int(unit.correta)
			var score := 10.0 if right else (3.0 if record.preparo else 0.0)
			if id == "prova":
				record.notas.append(score)
				record.modulo += 1
				record.preparo = false
				record.aula = false
			else:
				record.notas[module] = maxf(record.notas[module], score)
				record.recuperar = -1
			mins = 25
			message = ("%s · %.1f\n" % ["Correto" if right else "Reveja o caso", score]) + unit.retorno
		"diploma":
			diplomas[course] = {"campus": campuses[campus].nome, "data": Clock.date_label(), "nota": _grade(), "frequencia": _attendance()}
			record = {}
			_report = false
			_pause_confirm = false
			return "Diploma de %s registrado. Candidate-se na área." % _course().nome
	if mins:
		Clock.advance(mins)
	return message


func _input(event: InputEvent) -> void:
	if _local_menu and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _local_menu:
		_local_menu.hide()
		_local_menu.queue_free()
		_local_menu = null
		get_tree().paused = false
	set_process_input(false)


func _choose(id: String, answer := -1) -> void:
	var message := _take(id, answer)
	_close()
	game.hud.toast(message, "info")


func _browse() -> void:
	_next_course()
	_present("matricular")


func _label(box: VBoxContainer, value: String, font: Font, size: int, color: Color) -> void:
	var line := UI.label(value, font, size, color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(line)


func _present(id: String) -> void:
	if _local_menu:
		_local_menu.hide()
		_local_menu.queue_free()
	get_tree().paused = true
	set_process_input(true)
	_local_menu = CanvasLayer.new()
	_local_menu.layer = 25
	add_child(_local_menu)
	var shade := ColorRect.new()
	shade.color = Color("030e1b99")
	_local_menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(20, UI.PANEL, UI.EDGE, 26, 22))
	panel.custom_minimum_size.x = 620
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var degree := _course()
	var action: String = cfg.acoes[id]
	var topic: String = degree.nome
	var detail := ""
	var answers := []
	match id:
		"matricular":
			var fee := "Gratuita" if _fee() == 0 else "R$ %d" % _fee()
			detail = "%s · %s\nSegunda a sexta, das %02dh às %02dh. Uma aula por dia com avaliação no laboratório. Para obter o diploma, alcance %.1f de média e %d%% de presença." % [action, fee, cfg.dia[0], cfg.dia[1], cfg.nota, cfg.presenca]
			if graduated(course):
				detail = "Você já concluiu este curso."
		"grupo":
			topic = "Grupo de %s e %s" % [degree.turma[1], degree.turma[2]]
			var n := int(record.lacos)
			detail = "%s\n“%s”\n\n20 min · A partir do segundo encontro, o grupo ajuda a preparar a próxima prova." % [degree.turma[1 + n % 2], degree.encontros[n]]
		"retomar":
			detail = "O estágio e a chamada voltam a valer. Suas notas e faltas anteriores continuam no boletim."
		"diploma":
			detail = "Média %.1f · Frequência %.0f%%\nO diploma libera as vagas de formação na sua área." % [_grade(), _attendance()]
		"repor":
			detail = "%d min · Uma reposição por dia na biblioteca. Faltam %d." % [cfg.reposicao, record.faltas - record.repostas]
		_:
			var module := int(record.modulo)
			if id == "revisar":
				module = record.notas.find(record.notas.min())
			elif id == "recuperar":
				module = int(record.recuperar)
			var unit: Dictionary = degree.unidades[module]
			topic = unit.titulo
			if id in ["prova", "recuperar"]:
				detail = "25 min · %s" % unit.caso
				answers = unit.alternativas
			else:
				var mins := int(cfg.duracao if id == "aula" else cfg.estudo)
				detail = "Prof.ª %s · %d min\n%s" % [degree.turma[0], mins, unit.estudo]
	_label(box, campuses[campus].nome, UI.MED, 22, UI.TEAL)
	_label(box, topic, UI.HEAD, 34, UI.TXT)
	_label(box, detail, UI.BODY, 21, UI.DIM)
	box.add_child(UI.rule())
	if not answers.is_empty():
		for i in answers.size():
			box.add_child(UI.button(answers[i], _choose.bind(id, i)))
	elif id != "matricular" or not graduated(course):
		box.add_child(UI.button(action, _choose.bind(id), true))
	if id == "matricular":
		box.add_child(UI.button("Próximo curso", _browse))
	box.add_child(UI.button("Voltar", _close))
	for control in box.get_children():
		if control is Button:
			control.grab_focus()
			break


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not is_instance_valid(_group):
		if not enrolled(course):
			return
		_until_check -= delta
		if _until_check > 0.0:
			return
		_until_check = 0.4
	_sync_class()


func _sync_class() -> void:
	var here := _where()
	var key := ""
	if here.get("tipo") == "sala_aula_faculdade" and enrolled(course) and Clock.hour() >= int(cfg.dia[0]) and Clock.hour() < int(cfg.dia[1]):
		key = "%s:%s:%s" % [here.campus, here.info.floor, here.info.room]
	if is_instance_valid(_group):
		if _group.room == key:
			return
		_group.hide()
		_group.queue_free()
		_group = null
	if key != "":
		_group = ClassGroup.new()
		here.b.floor_nodes[here.info.floor].add_child(_group)
		_group.setup(game, here, _course().turma)
