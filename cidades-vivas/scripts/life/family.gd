extends Node
## Vida de família do protagonista. O casamento e a separação pertencem a
## Consequences. A filiação, a guarda e as despesas continuam depois do término.

var game: Node
var cfg: Dictionary
var children := []
var plan := {}
var debt := 0
var _bill_day := -1
var _meal := -1
var _routine := -1
var _last_day := -1
var _people := preload("res://scripts/life/family_residents.gd").new()
var _panel := ""
var _selected := 0


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/familia.json", {})
	_last_day = Clock.day()
	Clock.day_changed.connect(_day)


func snapshot() -> Dictionary:
	if children.is_empty() and plan.is_empty() and _routine < 0 and _meal < 0:
		return {}
	_people.capture(children)
	return {"filhos": children, "plano": plan, "saldo": debt, "conta": _bill_day,
		"refeicao": _meal, "rotina": _routine, "dia": _last_day}.duplicate(true)


func restore(data: Dictionary) -> void:
	children = data.get("filhos", []).duplicate(true)
	plan = data.get("plano", {}).duplicate(true)
	debt = int(data.get("saldo", 0))
	_bill_day = int(data.get("conta", -1))
	_meal = int(data.get("refeicao", -1))
	_routine = int(data.get("rotina", -1))
	_last_day = int(data.get("dia", Clock.day()))
	_people.restore(children, game.sim, int(cfg.anos_escola))
	for row: Dictionary in children:
		_sync(row)
	_day(Clock.day())
	begin()


func _sync(row: Dictionary) -> void:
	_people.sync(row, game, int(cfg.anos_escola), cfg.rotina_escolar)


func _spouse() -> int:
	var id: int = game.consequences.partner
	var r: Dictionary = game.consequences.contacts.get(id, {})
	return id if r.get("tipo") == "casamento" and not r.get("morto", false) else -1


func _name() -> String:
	return game.consequences.contacts.get(_spouse(), {}).get("nome", "")


func _at_home() -> bool:
	var b: Building = game.household.home
	if b == null or game.player.mode != Player.FOOT:
		return false
	var info := b.locate(game.player.global_position + Vector3.UP * 0.3)
	return info.inside and info.unit == game.sim.player_home.unit


func _gps(pos: Vector3) -> String:
	game.hud.set_waypoint(pos)
	return cfg.mensagens.gps


func _home_gps() -> String:
	if not game.household.home:
		return cfg.mensagens.indisponivel
	_gps(game.household.home.entrance_world)
	return cfg.mensagens.casa


func _line(key: String, p: Person) -> String:
	var pool: Array = cfg.falas[key]
	return pool[posmod(p.id + Clock.day(), pool.size())]


func _notify(key: String, values := {}) -> void:
	game.consequences._notify("Família", String(cfg.mensagens[key]).format(values))


func _partner() -> Person:
	var id := _spouse()
	if id < 0:
		return null
	var p: Person = game.life.find(id)
	if not p or not p.is_adult() or not ActionGate.allows("paquerar", game.player, p):
		return null
	var r: Dictionary = game.consequences.record(p)
	if game.consequences._consent(p, "familia", r) != "" or float(r.afeto) < float(cfg.min_confianca):
		if game.consequences._free(p):
			p.say(_line("espera", p))
		return null
	return p


func _share(p: Person, key: String) -> void:
	var r: Dictionary = game.consequences.record(p)
	r.ultimo = Clock.day()
	r.afeto = minf(1.0, float(r.afeto) + 0.06)
	r.opiniao = minf(1.0, float(r.opiniao) + 0.05)
	game.consequences._sync(p, r)
	p.say(_line(key, p))
	p.remember(Clock.minutes, cfg.lembrancas.rotina)
	p.set_meta("encontro_ate", Clock.minutes + 60.0)
	game.life._hold(game.life.world_of(p), p, {"pose": "em_pe_falando",
		"label": "Combinando os planos da família", "mins": 35.0, "face": game.player.global_position})


func _come_for_dinner(p: Person) -> void:
	# A malha de interiores pertence ao SimWorld da cidade inicial.
	# Quem mora na região continua com sua própria rota e agenda.
	if p.has_meta("regiao") or not game.household.home:
		return
	var b: Building = game.household.home
	for entry: Dictionary in b.rooms.values():
		if entry.unit != game.sim.player_home.unit or entry.tipo != "sala" or entry.cells.is_empty():
			continue
		var cell: Vector2i = entry.cells[0]
		var target := b.world_xf() * (b.plan.cell_center(cell.x, cell.y) + Vector3.UP * b.plan.floor_y(int(entry.floor)))
		game.sim._set_goal(p, {"act": "reacao", "pos": target, "bid": b.bid, "floor": int(entry.floor),
			"label": "Indo ao jantar da família", "then": {"pose": "em_pe", "label": "Preparando a mesa", "mins": 120.0}})
		return


func _start(birth: bool) -> String:
	var age: int = game.player.age
	if age < ActionGate.ADULT_MIN or not game.household.home or not plan.is_empty() or children.size() >= int(cfg.limite_filhos):
		return cfg.mensagens.indisponivel
	var p := _partner()
	if not p and (birth or _spouse() >= 0):
		return cfg.mensagens.autorizacao
	if birth:
		var sex: String = game.player.looks.get("sexo", "m")
		if p.sex == sex or (age if sex == "f" else p.age) > 45:
			return cfg.mensagens.adotar
	var profile: Dictionary = game.get("profile") if game.get("profile") else {}
	var surname := String(profile.get("nome", "")).strip_edges()
	surname = surname.get_slice(" ", surname.get_slice_count(" ") - 1) if " " in surname else ""
	if p:
		age = mini(age, p.age)
		if surname == "":
			surname = p.last
		_share(p, "acordo")
	plan = {"etapa": "gestacao" if birth else "visita", "inicio": Clock.day(),
		"prazo": Clock.day() + int(cfg.dias_gestacao if birth else cfg.visita_dias), "avisado": false,
		"idade": 0 if birth else mini(8, age - int(cfg.min_anos_diferenca)), "par": _spouse(),
		"aparencia": p.looks.duplicate(true) if birth else {}, "sobrenome": surname, "consultas": 0}
	_panel = "planos"
	return cfg.mensagens.gestacao.format({"dias": cfg.dias_gestacao}) if birth else cfg.mensagens.aprovado


func _receive(day: int) -> void:
	var row := _people.create(plan, game, day, children.size())
	children.append(row)
	plan = {}
	if _bill_day < 0:
		_bill_day = day + int(cfg.intervalo_despesas)
	_sync(row)
	_notify("chegada", row)


func _review_plan(today: int) -> void:
	if plan.is_empty():
		return
	if plan.etapa == "gestacao":
		if today >= int(plan.prazo):
			_receive(int(plan.prazo))
		elif not plan.avisado and _checkup_due():
			plan.avisado = true
			_notify("pre_natal")
	elif int(plan.par) != _spouse():
		plan = {}
		_notify("mudanca")
	elif today >= int(plan.prazo) and not plan.avisado:
		plan.avisado = true
		_notify("agendar" if plan.etapa == "visita" else "pronto")


func _checkup_due() -> bool:
	var n := int(plan.consultas)
	return n < cfg.consultas.size() and Clock.day() - int(plan.inicio) >= int(cfg.consultas[n])


func _checkup() -> String:
	if not _checkup_due() or not game.get("costa") or not game.get("interiors"):
		return cfg.mensagens.indisponivel
	var here: Vector3 = game.player.global_position
	var clinic := CivicService.nearest(game.costa.data, game.interiors.civic, here, cfg.saude)
	if clinic.is_empty():
		return cfg.mensagens.indisponivel
	if here.distance_to(clinic.porta) > 8.0 or game.player.mode != Player.FOOT:
		return "%s  ·  %s" % [_gps(clinic.porta), clinic.nome]
	plan.consultas = int(plan.consultas) + 1
	plan.avisado = false
	Clock.advance(float(cfg.tempo_escola))
	return cfg.mensagens.consulta


func _visit() -> String:
	if Clock.day() < int(plan.prazo):
		return cfg.mensagens.aguardar
	if not _at_home():
		return _home_gps()
	if plan.etapa == "visita":
		if Clock.hour() < 9 or Clock.hour() >= 18:
			return cfg.mensagens.horario
		plan.etapa = "acolher"
		plan.prazo = Clock.day() + int(cfg.espera_dias)
		plan.avisado = false
		Clock.advance(float(cfg.tempo_casa))
		return cfg.mensagens.visitado.format({"dias": cfg.espera_dias})
	_receive(Clock.day())
	begin()
	return cfg.mensagens.chegada.format(children.back())


func _custody(row: Dictionary) -> void:
	var id := int(row.par)
	var former: Dictionary = game.consequences.contacts.get(id, {})
	var old: String = row.guarda
	if id >= 0 and former.get("morto", false):
		row.guarda = "luto"
	elif id >= 0 and id != _spouse() and int(row.idade) < ActionGate.ADULT_MIN:
		row.guarda = "alternada"
	else:
		row.guarda = "casa"
	if old != row.guarda and row.guarda != "casa":
		var mourning: bool = row.guarda == "luto"
		var p: Person = _people.residents.get(int(row.chave))
		if p:
			p.remember(Clock.minutes, cfg.lembrancas.luto if mourning else cfg.lembrancas.separacao)
			game.life.mind(p).feel("tristeza", 0.55)
		row.luto = Clock.day() + 7
		_notify("luto" if mourning else "guarda", row)
	var saturday := Clock.day() - (1 if Clock.weekday() == 0 else 0)
	row.fora = row.guarda == "alternada" and Clock.is_weekend() and posmod(saturday, 14) < 7


func _weekly() -> int:
	var total := 0
	for row: Dictionary in children:
		if row.morto or int(row.idade) >= ActionGate.ADULT_MIN:
			continue
		var shared := int(row.par) >= 0 and int(row.par) == _spouse()
		total += int(cfg.cesta) / 2 if shared else int(cfg.cesta)
		if row.guarda == "alternada":
			total += int(cfg.pensao)
	return total


func _day(today: int) -> void:
	if today <= _last_day:
		return
	var elapsed := today - _last_day
	_last_day = today
	_review_plan(today)
	_people.capture(children)
	for row: Dictionary in children:
		if row.morto:
			continue
		var years := int((today - int(row.aniversario)) / int(cfg.dias_ano))
		if years > 0:
			row.idade = int(row.idade) + years
			if int(row.idade) >= ActionGate.ADULT_MIN:
				row.aviso = false
			row.aniversario = int(row.aniversario) + years * int(cfg.dias_ano)
			_notify("aniversario", row)
		if not row.fora and int(row.idade) < ActionGate.ADULT_MIN:
			var days := mini(elapsed, today - int(row.chegada))
			row.cuidado = maxi(0, int(row.cuidado) - days * (8 if int(row.idade) < int(cfg.anos_escola) else 4))
			row.afeto = maxi(0, int(row.afeto) - mini(days, maxi(0, today - int(row.ultima) - 2)) * 2)
			var child: Person = _people.residents.get(int(row.chave))
			if child and int(row.cuidado) < 40:
				child.needs.social = minf(0.25, float(child.needs.get("social", 0.0)))
				game.life.mind(child).feel("tristeza", 0.12)
			if int(row.cuidado) < 40 and not row.get("alerta", false):
				row.alerta = true
				_notify("atencao", row)
			elif int(row.cuidado) >= 40:
				row.alerta = false
			if int(row.idade) >= int(cfg.anos_escola) and game.sim.school_bid >= 0:
				if today >= int(row.reuniao) and not row.aviso:
					row.aviso = true
					_notify("reuniao", row)
				if today >= int(row.reuniao) + 7:
					row.nota = maxi(1, int(row.nota) - 1)
					row.reuniao = today
		_custody(row)
		_sync(row)
	if _bill_day < 0 or today < _bill_day:
		return
	var weeks := 1 + int((today - _bill_day) / int(cfg.intervalo_despesas))
	_bill_day += weeks * int(cfg.intervalo_despesas)
	var amount := weeks * _weekly()
	if amount > 0 and not game.household.move(-amount, "Alimentação e pensão"):
		debt += amount
		_notify("divida", {"valor": debt})


func _available(p: Person) -> bool:
	return game.consequences._free(p) and ActionGate.allows("conversar", game.player, p) and p.goal.get("act") not in ["estudar", "trabalhar", "dormir"]


func talk(p: Person) -> bool:
	if not get_tree().paused and _available(p):
		game.consequences._menu.present(self, p)
	elif not get_tree().paused:
		game.hud.toast(cfg.mensagens.ocupado, "info")
	return true


func record(p: Person) -> Dictionary:
	return {"tipo": "filho" if p.sex == "m" else "filha"}


func choices(p: Person) -> Array:
	if not p.has_meta("filho_jogador") or not _available(p):
		return []
	var actions := ["ouvir"]
	if not p.is_adult():
		actions.append("licao")
	if p.is_child():
		actions.append("brincar")
	return actions


func _care(row: Dictionary, key: String, minutes: int) -> String:
	if row.morto:
		return cfg.mensagens.indisponivel
	if row.fora:
		return cfg.mensagens.folga
	if int(row.atividades.get(key, -1)) == Clock.day():
		return cfg.mensagens.tarefa
	row.atividades[key] = Clock.day()
	row.ultima = Clock.day()
	row.cuidado = mini(100, int(row.cuidado) + 20)
	row.afeto = mini(100, int(row.afeto) + (10 if int(row.luto) > Clock.day() else 5))
	if key in ["licao", "escola"]:
		row.nota = mini(10, int(row.nota) + 1)
	var p: Person = _people.residents.get(int(row.chave))
	if p:
		p.needs.social = 1.0
		p.needs.diversao = 1.0
		p.remember(Clock.minutes, cfg.lembrancas[key])
		game.life.mind(p).feel("tristeza", -0.4)
		_sync(row)
		if key != "escola":
			game.life._hold(game.sim, p, {"pose": "em_pe_falando", "label": "Em família", "mins": minutes + 3.0, "face": game.player.global_position})
			p.say(_line(key, p))
	Clock.advance(minutes)
	return ""


func interact(p: Person, key: String) -> bool:
	if key not in choices(p):
		return false
	var row: Dictionary = children[int(p.get_meta("filho_jogador"))]
	var result := _care(row, key, int(cfg.tempo_casa))
	if not result.is_empty():
		game.hud.toast(result, "info")
	return result.is_empty()


func _school(row: Dictionary) -> String:
	var b: Building = game.city.index.building(game.sim.school_bid)
	if not b:
		return cfg.mensagens.indisponivel
	if game.player.mode != Player.FOOT or game.player.global_position.distance_to(b.entrance_world) > 8.0:
		return _gps(b.entrance_world)
	if Clock.is_weekend() or Clock.hour() < 8 or Clock.hour() >= 16:
		return cfg.mensagens.reuniao.format(row)
	row.reuniao = Clock.day() + 14
	row.aviso = false
	return _care(row, "escola", int(cfg.tempo_escola))


func _in_unit(p: Person) -> bool:
	if not p.alive() or p.bid != game.sim.player_home.bid or p.state == Person.AWAY:
		return false
	var info: Dictionary = game.household.home.locate(p.pos)
	return info.inside and info.unit == game.sim.player_home.unit


func _meal_at_home() -> String:
	if _meal == Clock.day():
		return cfg.mensagens.tarefa
	if not _at_home():
		return _home_gps()
	if not game.household.move(-int(cfg.refeicao), "Refeição em família"):
		return cfg.mensagens.insuficiente
	_meal = Clock.day()
	for row: Dictionary in children:
		if row.fora or row.morto:
			continue
		var p: Person = _people.residents.get(int(row.chave))
		if p and not _in_unit(p):
			continue
		row.cuidado = mini(100, int(row.cuidado) + 12)
		if p:
			p.needs.fome = 1.0
			p.remember(Clock.minutes, cfg.lembrancas.refeicao)
	if _spouse() >= 0:
		var spouse: Person = game.life.find(_spouse())
		if spouse and not spouse.has_meta("regiao") and _in_unit(spouse):
			spouse.needs.fome = 1.0
			spouse.needs.social = 1.0
			spouse.remember(Clock.minutes, cfg.lembrancas.refeicao)
			var r: Dictionary = game.consequences.record(spouse)
			r.ultimo = Clock.day()
			r.afeto = minf(1.0, float(r.afeto) + 0.05)
			game.consequences._sync(spouse, r)
	if game.get("daily"):
		game.daily.metabolism.eat(game.household.cfg.casa.receita)
	Clock.advance(float(cfg.tempo_casa))
	return cfg.mensagens.mesa


func begin() -> void:
	_people.capture(children)
	_panel = ""
	_selected = 0
	_review_plan(Clock.day())
	for row: Dictionary in children:
		if not row.morto:
			_custody(row)
			_sync(row)


func _child_text(row: Dictionary) -> String:
	var lines := ["%s %s  ·  %d anos" % [row.nome, row.sobrenome, int(row.idade)]]
	if row.morto:
		return lines[0] + "\n\nEm memória"
	lines.append("Vínculo %d/100  ·  Cuidados %d/100" % [int(row.afeto), int(row.cuidado)])
	if row.fora:
		lines.append(cfg.mensagens.folga)
	elif int(row.idade) < int(cfg.anos_escola):
		lines.append(cfg.mensagens.acolhimento)
	else:
		var p: Person = _people.residents.get(int(row.chave))
		if p:
			lines.append("%s  ·  %s" % [p.label, p.mood_label()])
		if int(row.idade) < ActionGate.ADULT_MIN and game.sim.school_bid >= 0:
			lines.append("Boletim  ·  %d/10" % int(row.nota))
			if row.aviso:
				lines.append(cfg.mensagens.reuniao.format(row))
	if int(row.luto) > Clock.day():
		lines.append(cfg.mensagens.apoio)
	elif int(row.cuidado) < 40:
		lines.append(cfg.mensagens.atencao)
	return "\n\n".join(lines)


func text_for() -> String:
	var msg: Dictionary = cfg.mensagens
	match _panel:
		"adocao":
			return msg.adocao.format({"dias": int(cfg.visita_dias), "espera": int(cfg.espera_dias)})
		"gestacao":
			return msg.gestacao.format({"dias": int(cfg.dias_gestacao)})
		"planos":
			if plan.is_empty():
				return msg.casal.format({"nome": _name()}) if _spouse() >= 0 else msg.inicio
			var remaining := maxi(0, int(plan.prazo) - Clock.day())
			if plan.etapa == "gestacao":
				var text := "Bebê a caminho  ·  %d dias até a chegada\n\nPré-natal  ·  %d de %d consultas" % [remaining, int(plan.consultas), cfg.consultas.size()]
				if _checkup_due():
					text += "\n\n" + String(msg.pre_natal)
				return text
			var stage: String = "Visita domiciliar" if plan.etapa == "visita" else "Chegada à família"
			if remaining:
				return "Adoção  ·  %s em %d dias" % [stage, remaining]
			return msg.agendar if plan.etapa == "visita" else msg.pronto
		"lar":
			var budget := "%s\n\nDespesas semanais  ·  R$ %d\nEm aberto  ·  R$ %d" % [game.household.address(), _weekly(), debt]
			if _bill_day >= 0:
				budget += "\nPróximo débito em %d dias" % maxi(0, _bill_day - Clock.day())
			return budget
		"filhos":
			return msg.convivio
		"filho":
			return _child_text(children[_selected])
	var lines := []
	if _spouse() >= 0:
		var r: Dictionary = game.consequences.contacts[_spouse()]
		lines.append("%s  ·  %d dias de casamento\nConfiança  ·  %d/100" % [r.nome, Clock.day() - int(r.desde), roundi(float(r.afeto) * 100)])
	if not plan.is_empty():
		lines.append("Acompanhamento  ·  " + ("Gestação" if plan.etapa == "gestacao" else "Adoção"))
	for row: Dictionary in children:
		lines.append("%s  ·  %d anos%s" % [row.nome, int(row.idade), "  ·  Reunião" if row.aviso else ""])
	if lines.is_empty():
		lines.append(msg.inicio if game.player.age >= ActionGate.ADULT_MIN else msg.idade)
	return "\n\n".join(lines)


func _keys() -> Array:
	match _panel:
		"adocao":
			return ["pedido", "voltar"]
		"gestacao":
			return ["confirmar", "voltar"]
		"lar":
			var keys := []
			if debt > 0:
				keys.append("pagar")
			if _spouse() >= 0 and _routine != Clock.day():
				keys.append("familia")
			if keys.size() < 2:
				keys.append("preparar" if _meal != Clock.day() else "endereco")
			keys.append("voltar")
			return keys
		"filhos":
			var keys := []
			for row: Dictionary in children:
				keys.append("filho_%d" % int(row.chave))
			return keys + ["voltar"]
		"filho":
			var row: Dictionary = children[_selected]
			var keys := []
			if not row.morto and not row.fora:
				keys.append("encontrar" if _people.residents.has(_selected) else "acompanhar")
				if row.aviso and int(row.idade) < ActionGate.ADULT_MIN:
					keys.append("escola")
			return keys + ["voltar"]
		"planos":
			if plan.is_empty():
				return ["adocao", "gestacao", "voltar"] if _spouse() >= 0 else ["adocao", "voltar"]
			if plan.etapa == "gestacao":
				return ["consulta", "voltar"] if _checkup_due() else ["voltar"]
			return [plan.etapa, "cancelar", "voltar"]
	var keys := []
	if not plan.is_empty() or (children.size() < int(cfg.limite_filhos) and game.player.age >= ActionGate.ADULT_MIN):
		keys.append("planos")
	if not children.is_empty():
		keys.append("filhos")
	if _spouse() >= 0 or not children.is_empty() or not plan.is_empty():
		keys.append("lar")
	return keys


func options() -> Array:
	var out := []
	for key: String in _keys():
		if key.begins_with("filho_"):
			var row: Dictionary = children[int(key.get_slice("_", 1))]
			out.append([key, "%s  ·  %d anos" % [row.nome, int(row.idade)]])
		else:
			out.append([key, String(cfg.opcoes[key]).format({"preco": debt if key == "pagar" else int(cfg.refeicao)})])
	return out


func perform(id: String) -> String:
	_review_plan(Clock.day())
	if id not in _keys():
		return cfg.mensagens.indisponivel
	if id.begins_with("filho_"):
		_selected = int(id.get_slice("_", 1))
		_panel = "filho"
		return ""
	match id:
		"voltar":
			begin()
		"planos", "lar", "filhos", "adocao", "gestacao":
			_panel = id
		"pedido", "confirmar":
			return _start(id == "confirmar")
		"visita", "acolher":
			return _visit()
		"consulta":
			return _checkup()
		"cancelar":
			plan = {}
			begin()
			return cfg.mensagens.cancelado
		"familia":
			var p := _partner()
			if not p:
				return cfg.mensagens.autorizacao
			_share(p, "rotina")
			_come_for_dinner(p)
			_routine = Clock.day()
			for row: Dictionary in children:
				if not row.fora and not row.morto and int(row.par) == p.id:
					row.cuidado = mini(100, int(row.cuidado) + 8)
			Clock.advance(float(cfg.tempo_casa))
			return cfg.lembrancas.rotina
		"pagar":
			if not game.household.move(-debt, "Pendências da família"):
				return cfg.mensagens.insuficiente
			debt = 0
			return cfg.mensagens.pago
		"preparar":
			return _meal_at_home()
		"endereco":
			return _home_gps()
		"escola":
			var result := _school(children[_selected])
			return cfg.lembrancas.escola if result.is_empty() else result
		"acompanhar":
			if not _at_home():
				return _home_gps()
			var result := _care(children[_selected], "acompanhar", int(cfg.tempo_casa))
			return cfg.mensagens.cuidados if result.is_empty() else result
		"encontrar":
			var p: Person = _people.residents[_selected]
			var b: Building = game.city.index.building(p.bid) if p.bid >= 0 else null
			_gps(b.entrance_world if b else p.pos)
			return cfg.mensagens.encontrar
	return ""
