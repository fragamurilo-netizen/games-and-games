extends Node
## Vagas e avaliações ficam no celular. Bater ponto, executar e entregar
## tarefas exige voltar à cena apropriada e usar E. O tempo de deslocamento
## é o do mundo. Cada contrato guarda o lote permanente, nunca o nó da cena.

const Wardrobe := preload("res://scripts/life/wardrobe.gd")
const Location := preload("res://scripts/play/local_orders.gd")
const GARMENTS := ["blusa","calca","calcado","cor_blusa","cor_calca","cor_calcado",
	"estampa_blusa","estampa_calca","cinto","coldre","chapeu","chinelo"]
var game: Node
var jobs := {}
var record := {}
var shift := {}
var news: Array = []
var index := 0
var _station := {}
var _cancel := false
var _onsite := false
var _deciding := false
var _clock := 0.0
var _tasks := {}
var duty := preload("res://scripts/play/field_duty.gd").new()


func setup(g: Node) -> void:
	game = g
	jobs = DB._read("life/carreiras.json", {})
	for id in jobs:
		_tasks[id] = DB._read("life/carreiras/%s.json" % id, {})


func snapshot() -> Dictionary:
	return {"historico": record.duplicate(true), "escala": shift.duplicate(true),
		"publicacoes": news.duplicate(true), "indice": index}


func restore(saved: Dictionary) -> void:
	record = saved.get("historico", {}).duplicate(true)
	news = saved.get("publicacoes", []).slice(0, 5)
	index = clampi(int(saved.get("indice", 0)), 0, jobs.size() - 1)
	shift = saved.get("escala", {}).duplicate(true)
	if not shift.is_empty():
		if not jobs.has(shift.get("id")):
			shift.clear()
		else:
			_mark()
	_station.clear()
	_onsite = false
	_deciding = false
	_cancel = false


func _process(delta: float) -> void:
	if shift.is_empty():
		return
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = 0.75
	if Clock.minutes > float(shift.limite):
		_leave(true)


func _record(id: String) -> Dictionary:
	return record.get(id, {"turnos": 0, "pontos": 0, "renda": 0, "faltas": 0, "ultimo": -1, "acertos": 0})


func _status(id: String) -> String:
	if jobs[id].get("livre", false) or (game.college and game.college.graduated(id)):
		var grades: Array = jobs[id].graus
		return grades[mini(grades.size() - 1, int(_record(id).pontos) / 6)]
	if game.college and game.college.enrolled(id):
		return "Estágio supervisionado"
	return "Requer matrícula ou diploma"


func _eligible(id: String) -> bool:
	return jobs[id].get("livre", false) or (game.college and (game.college.graduated(id) or game.college.enrolled(id)))


func _pay(id: String) -> int:
	var intern: bool = not jobs[id].get("livre", false) and game.college and not game.college.graduated(id)
	var base := float(jobs[id].salario) * (0.42 if intern else 1.0)
	return roundi(base * (1.0 + 0.2 * mini(2, int(_record(id).pontos) / 6)))


func _nearest(uses: Array, pos: Vector3, excluded := -1) -> Dictionary:
	var stream: InteriorStreamer = game.interiors
	if not stream:
		return {}
	var world := stream.costa.data
	var distance := INF
	var best := {}
	for key in stream.civic.by_id:
		if int(key) == excluded:
			continue
		var item: Dictionary = stream.civic.by_id[key]
		if item.uso not in uses:
			continue
		var b := world.building(int(key))
		if not stream.supported(b):
			continue
		var entrance := CivicService._door(world, b)
		var meters := Location.distance(entrance, pos)
		if meters >= distance or world.is_water(entrance.x, entrance.z):
			continue
		distance = meters
		best = {"lote": int(b.id), "nome": item.nome, "porta": Location.point(entrance)}
	return best


func _nearest_office(setores: Array, pos: Vector3) -> Dictionary:
	## Vaga em escritório: a empresa do setor mais perto; o ponto é batido no andar dela.
	var stream: InteriorStreamer = game.interiors
	if not stream or not stream.offices:
		return {}
	var world := stream.costa.data
	var distance := INF
	var best := {}
	for pair: Array in stream.offices.companies_of(setores):
		var b := world.building(int(pair[0]))
		if not stream.supported(b):
			continue
		var entrance := CivicService._door(world, b)
		var meters := Location.distance(entrance, pos)
		if meters >= distance or world.is_water(entrance.x, entrance.z):
			continue
		distance = meters
		var e: Dictionary = pair[1]
		best = {"lote": int(b.id), "nome": "%s · %dº andar, %s" % [e.nome, int(e.de), stream.offices.info(int(pair[0])).nome],
			"porta": Location.point(entrance), "andar": int(e.de)}
	return best


func _field(id: String, base: Dictionary) -> Dictionary:
	var job: Dictionary = jobs[id]
	if not job.has("campo"):
		return {}
	var start := DB.v3(base.porta)
	var central: Responders = game.crime._central()
	if central:
		for call: Responders.Job in central.jobs:
			if call.state > Responders.OUT or call.direct or call.pos.distance_to(start) > 1800.0:
				continue
			if game.city.index.building_at(call.pos + Vector3.UP * 0.3).inside:
				continue
			if job.chamado == "imprensa" or call.kind == job.chamado:
				return {"nome": game.place_name(call.pos), "porta": Location.point(call.pos),
					"chamado": call.kind, "pessoa": call.caller}
	return _nearest(job.campo, start, int(base.lote))


func begin() -> void:
	_cancel = false
	_deciding = _onsite and _present()
	_onsite = false
	_station = {}


func _id() -> String:
	return shift.get("id", jobs.keys()[index])


func _place() -> Dictionary:
	if shift.is_empty():
		return {}
	return shift.rua if not shift.rua.is_empty() and _task().get("rua", false) else shift.base


func _task() -> Dictionary:
	if shift.is_empty() or int(shift.etapa) < 0:
		return {}
	return _tasks[shift.id].tarefas[int(shift.etapa)]


func _mark() -> void:
	var place := _place()
	if not place.is_empty():
		game.hud.set_waypoint(DB.v3(place.porta))


func _present() -> bool:
	if shift.is_empty() or game.player.mode != Player.FOOT or game.player.carrying or game.player.health <= 0:
		return false
	var place := _place()
	var pos: Vector3 = game.player.global_position
	var door := DB.v3(place.porta)
	if Location.distance(pos, door) > 110.0:
		return false
	var index_world: WorldIndex = game.city.index
	var here := index_world.building_at(pos + Vector3.UP * 0.3)
	if place == shift.base:
		var b: Building = game.interiors.building_for(int(shift.base.lote))
		return b != null and here.inside and here.building == b and int(here.floor) == int(place.get("andar", 0))
	return not here.inside and Location.distance(pos, door) <= 6.0 and absf(pos.y - door.y) <= 3.0


func prompt() -> String:
	if shift.is_empty():
		return ""
	var action := duty.prompt(game, shift)
	if action != "":
		return action
	if not _present():
		return ""
	if int(shift.etapa) < 0:
		return "E  Bater ponto · " + String(jobs[shift.id].titulo)
	return "E  " + String(_task().acao)


func interact() -> void:
	if not shift.is_empty() and duty.interact(game, shift):
		return
	if not _present() or get_tree().paused or Clock.minutes > float(shift.limite):
		return
	if int(shift.etapa) < 0:
		_start()
		return
	_onsite = true
	game.phone.show_phone()
	game.phone._open("carreira")


func text_for() -> String:
	var id := _id()
	var job: Dictionary = jobs[id]
	var stats := _record(id)
	var header := "%s  ·  %s" % [job.titulo, _status(id)]
	if shift.is_empty():
		if _station.is_empty():
			_station = _nearest(job.get("usos", []), game.player.global_position)
			if _station.is_empty() and job.has("setores"):
				_station = _nearest_office(job.setores, game.player.global_position)
		var location := "Sem unidade disponível."
		if not _station.is_empty():
			location = "%s  ·  %d m" % [_station.nome, roundi(Location.distance(game.player.global_position, DB.v3(_station.porta)))]
		var guide := ("Escolha a vaga e suba até o andar da empresa. Use E lá para iniciar o turno." if job.has("setores") else "Escolha a vaga e entre no prédio. Use E no térreo para iniciar o turno.") if _eligible(id) else "Abra Faculdade no Bico. A matrícula libera o estágio, o diploma libera o cargo."
		return "%s\n\n%s\n%02dh às %02dh  ·  R$ %d por turno\n\n%s\n\n%s\n\n%d turnos  ·  %d faltas  ·  R$ %d recebidos" % [
			header, location, job.horario[0], job.horario[1], _pay(id), job.resumo, guide, stats.turnos, stats.faltas, stats.renda]
	if _cancel:
		return header + "\n\nDesistir da escala? O turno ficará sem pagamento e contará como falta."
	if _deciding and _present():
		return header + "\n\n" + String(_task().pergunta).format(shift.dados)
	var floor_n := int(shift.base.get("andar", 0))
	var guide := "Entre no prédio e use E no térreo para bater ponto." if floor_n == 0 else "Suba ao %dº andar e use E para bater ponto." % floor_n
	if int(shift.etapa) >= 0:
		guide = "%d de %d  ·  %s\n%s" % [int(shift.etapa) + 1, _tasks[id].tarefas.size(), _task().acao,
			"Use E na calçada indicada." if _place() != shift.base else ("Use E no %dº andar." % floor_n if floor_n > 0 else "Use E no térreo da unidade.")]
	var remaining := maxi(0, int(shift.limite - Clock.minutes))
	if shift.has("socorros"):
		guide += "\nAtendimentos de campo · %d" % int(shift.socorros)
	return "%s\n\n%s\n\n%s\n\nRestam %d h %02d min  ·  R$ %d de base" % [
		header, _place().nome, guide, remaining / 60, remaining % 60, shift.valor]


func options() -> Array:
	if shift.is_empty():
		var result := [["anterior", "Vaga anterior"], ["proxima", "Próxima vaga"]]
		if _eligible(_id()) and not _station.is_empty():
			result.push_front(["aceitar", "Reservar turno e marcar no GPS"])
		return result
	if _cancel:
		return [["confirmar", "Desistir da escala"], ["voltar", "Manter o turno"]]
	if _deciding and _present():
		var choices := []
		for i in shift.ordem:
			choices.append(["resposta_%d" % int(i), String(_task().opcoes[int(i)]).format(shift.dados)])
		return choices
	return [["gps", "Retomar rota"], ["desistir", "Cancelar turno"]]


func perform(key: String) -> String:
	if shift.is_empty():
		if key in ["anterior", "proxima"]:
			index = posmod(index + (1 if key == "proxima" else -1), jobs.size())
			_station = {}
			return ""
		if key == "aceitar" and _eligible(_id()) and not _station.is_empty():
			var id := _id()
			if int(_record(id).ultimo) == Clock.day():
				return "Seu turno de hoje já foi registrado."
			if not game.daily.job.is_empty():
				return "Termine a entrega antes de reservar o turno."
			shift = {"id": id, "base": _station.duplicate(true), "etapa": -1, "rua": {}, "valor": _pay(id),
				"limite": Clock.minutes + 1440.0, "acertos": 0, "ordem": [], "dados": {}}
			if game.hud.waypoint.is_finite():
				shift.anterior = Location.point(game.hud.waypoint)
			_mark()
			return "Escala reservada por 24 horas."
		return ""
	if key == "gps":
		_mark()
		return "Destino marcado."
	if key == "desistir":
		_cancel = true
	elif key == "confirmar" and _cancel:
		_leave(false)
		return "Escala encerrada."
	elif key == "voltar":
		_cancel = false
	elif key.begins_with("resposta_") and not _cancel and _deciding and _present() and Clock.minutes <= float(shift.limite):
		var option := key.trim_prefix("resposta_")
		var choice := int(option)
		if option.is_valid_int() and choice >= 0 and choice < _task().opcoes.size():
			return _resolve(choice)
	return ""


func _start() -> void:
	var id := _id()
	var job: Dictionary = jobs[id]
	if not _eligible(id):
		game.hud.toast("Regularize sua matrícula ou cancele a escala.", "info")
		return
	if Clock.hour_f() < float(job.horario[0]) or Clock.hour_f() >= float(job.horario[1]):
		game.hud.toast("Início do turno entre %02dh e %02dh." % job.horario, "info")
		return
	var field := _field(id, shift.base)
	if job.has("campo") and field.is_empty():
		game.hud.toast("Sem endereço disponível para a visita.", "info")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, Clock.day(), int(shift.base.lote)])
	var total := rng.randi_range(18, 47)
	var rate := rng.randi_range(130, 280)
	var nights := rng.randi_range(2, 4)
	shift.dados = {"total": total, "troco": 50 - total, "mais": 52 - total, "menos": 48 - total,
		"diaria": rate, "noites": nights, "reserva": rate * nights, "parcial": rate * (nights - 1),
		"extra": rate * (nights + 1), "local": field.get("nome", ""), "hora": Clock.hhmm(),
		"pauta": _tasks[id].get("ocorrencia" if field.has("chamado") else "visita", "")}
	shift.rua = field
	shift.etapa = 0
	shift.limite = Clock.minutes + 540.0
	shift.roupa = {}
	var looks: Dictionary = game.player.looks
	for key in GARMENTS:
		if looks.has(key):
			shift.roupa[key] = looks[key]
			looks.erase(key)
	looks.sexo = looks.get("sexo", "m")
	Wardrobe._uniform(rng, looks, job.uniforme, false)
	game.player.refresh_body()
	_next_task()
	game.hud.toast("Ponto registrado. Use E para " + String(_task().acao).to_lower() + ".", "info")


func _next_task() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Clock.day(), _id(), int(shift.etapa)])
	shift.ordem = range(_task().opcoes.size())
	for i in range(shift.ordem.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = shift.ordem[j]
		shift.ordem[j] = shift.ordem[i]
		shift.ordem[i] = tmp
	_mark()


func _field_work(action: String) -> void:
	var pos: Vector3 = game.player.global_position
	var central: Responders = game.crime._central()
	if central and shift.rua.has("chamado") and action == "apoio":
		# O atendimento pode ter terminado enquanto o jogador vinha até aqui.
		for call: Responders.Job in central.jobs:
			if call.kind == shift.rua.chamado and call.state <= Responders.OUT and call.pos.distance_to(pos) < 8.0:
				call.t = minf(call.t, central._clock)
				break
	# A entrevista ou orientação fica na memória de quem estava perto.
	var nearest: Person
	var limit := 9.0
	for w: SimWorld in game.life.worlds():
		for p: Person in w.people:
			if not p.is_adult() or p.bid >= 0 or p.state not in [Person.IDLE, Person.WALK, Person.ACT] or not p.alive():
				continue
			var d := p.pos.distance_to(pos)
			if d < limit and p.health > 50.0 and (not central or central._contact(pos, p.pos, limit)):
				limit = d
				nearest = p
	if nearest:
		nearest.remember(Clock.minutes, _tasks[shift.id].memoria)
		nearest.say(_tasks[shift.id].resposta)
		shift.fonte = nearest.id


func _resolve(choice: int) -> String:
	var task := _task()
	var minutes := int(task.min)
	if Clock.minutes + minutes > float(shift.limite):
		_leave(true)
		return "Tempo insuficiente para concluir a tarefa."
	var id := _id()
	_deciding = false
	var success := choice == 0
	var message := "Revisão necessária. " + String(task.retorno).format(shift.dados)
	if success:
		shift.acertos = int(shift.acertos) + 1
		message = "Etapa concluída."
		var effect := String(task.get("efeito", ""))
		if effect in ["apoio", "entrevista"]:
			_field_work(effect)
			if effect == "entrevista":
				shift.checado = true
		if effect == "publicar":
			if shift.get("checado", false):
				news.push_front(Clock.date_label() + " · " + String(_tasks[id].manchete).format(shift.dados))
				news.resize(mini(5, news.size()))
				message = "Matéria no app Notícias."
			else:
				message = "A redação reteve a matéria por falta de checagem."
	game.daily.metabolism.exert(float(minutes) * (1.6 if task.get("rua", false) else 0.45))
	if int(shift.etapa) + 1 == _tasks[id].tarefas.size():
		message += " " + _finish()
	else:
		shift.etapa = int(shift.etapa) + 1
		_next_task()
	# O relógio pode disparar o salvamento imediatamente durante esta chamada.
	Clock.advance(minutes)
	return message


func _finish() -> String:
	var id := _id()
	var stats := _record(id)
	var hits := int(shift.acertos)
	var count: int = _tasks[id].tarefas.size()
	var amount := roundi(float(shift.valor) * (0.7 + 0.5 * hits / count))
	stats.turnos = int(stats.turnos) + 1
	stats.pontos = int(stats.pontos) + (2 if hits == count else (1 if hits * 2 >= count else 0))
	stats.acertos = int(stats.acertos) + hits
	stats.renda = int(stats.renda) + amount
	stats.ultimo = Clock.day()
	record[id] = stats
	game.household.move(amount, jobs[id].titulo)
	_clear()
	return "%d/%d · R$ %d recebidos." % [hits, count, amount]


func _leave(missed: bool) -> void:
	var id := _id()
	var stats := _record(id)
	stats.faltas = int(stats.faltas) + 1
	stats.ultimo = Clock.day()
	record[id] = stats
	_clear()
	if missed:
		game.phone.notify("Escala encerrada", "Prazo vencido. Uma falta registrada.")


func _clear() -> void:
	if game.hud.waypoint.is_equal_approx(DB.v3(_place().porta)):
		game.hud.set_waypoint(DB.v3(shift.anterior) if shift.has("anterior") else Vector3.INF)
	if shift.has("roupa"):
		var looks: Dictionary = game.player.looks
		for key in GARMENTS:
			looks.erase(key)
		looks.merge(shift.roupa, true)
		game.player.refresh_body()
	shift = {}
	_station = {}
	_deciding = false
	_onsite = false
	_cancel = false
