class_name Errands
extends RefCounted
## Pedido digitado vira tarefa de verdade: a pessoa levanta, anda, fala com quem precisa, faz e
## volta para contar. Cada tarefa é uma lista de passos (data/ia/papo/ordens.json); as falas ficam
## em data/ia/papo/tarefas.json. Uma tarefa por pessoa; qualquer coisa mais urgente (RH, incidente,
## fim do expediente) interrompe sem travar ninguém.

const ACT := "tarefa_livre"
const REACH := 1.65
const LIMIT := 95.0

var jobs: Dictionary = {}       # pessoa -> tarefa em curso
var data: Dictionary = DB._read("ia/papo/tarefas.json", {})
var done := 0
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func new_day() -> void:
	jobs.clear()


func busy(e: Employee) -> bool:
	return jobs.has(e.id)


## Custo em dinheiro da tarefa (comprar lanche etc.).
func cost(job: Dictionary) -> float:
	var c: Dictionary = job.get("caixa", {})
	return 0.0 if c.is_empty() else float(c.base) + float(c.pessoa) * sim.active_staff().filter(func(o: Employee) -> bool: return o.present()).size()


## Começa a tarefa. Devolve "" ou o motivo de não dar.
func give(e: Employee, job: Dictionary) -> String:
	if not e.present() or e.gone():
		return "fora"
	if job.has("atividade"):
		var a: Dictionary = DB.activities.get(job.atividade, {})
		if a.is_empty() or not sim._available(e, a):
			return "ocupado"
		job = {"id": job.id, "atividade": job.atividade, "passos": []}
	var price := cost(job)
	if price > 0.0:
		if sim.money < price:
			return "caixa"
		sim.money -= price
		sim.report["custos"] = float(sim.report.get("custos", 0.0)) + price
	drop(e)
	var j: Dictionary = job.duplicate(true)
	j.merge({"i": 0, "limit": sim.abs_min + LIMIT, "left": -1.0, "phase": 0, "reply": "", "at": 0.0, "on": false, "alvo": "", "lugar": "", "x": "", "message": {}})
	jobs[e.id] = j
	return ""


func drop(e: Employee) -> void:
	var j: Dictionary = jobs.get(e.id, {})
	jobs.erase(e.id)
	if j.get("locked", "") != "":
		var o: Employee = sim.by_id.get(j.locked)
		if o != null:
			o.talking = false
	if e.act.get("id", "") == ACT:
		e.talking = false
		e.act = {}
		e.moving = false


## Chamado antes de a pessoa escolher o que fazer. Verdadeiro se ela tem tarefa.
func hold(e: Employee) -> bool:
	if not jobs.has(e.id) or e.gone() or e.status != "presente":
		return false
	if e.sai_cedo or (sim.hour >= e.saida_h and not e.hora_extra):
		drop(e)
		return false
	if e.ocupado_chefe:
		return true
	_resume(e)
	return true


func _resume(e: Employee) -> void:
	var j: Dictionary = jobs[e.id]
	j.on = true
	if j.has("atividade"):
		jobs.erase(e.id)
		sim._release(e)
		sim._start(e, DB.activities.get(j.atividade, {}))
		return
	sim._release(e)
	e.moving = false          # larga o caminho que estava fazendo
	e.path = PackedVector3Array()
	e.slot = {}
	e.act = {"id": ACT, "nome": str(j.nome), "onde": "", "carry": str(j.get("carry", ""))}
	e.phase = "fazendo"
	e.act_left = 999.0
	e.pose = "em_pe"
	j.started = false


## Um tique da tarefa. Verdadeiro se ela cuida da pessoa neste quadro.
func update(e: Employee, dm: float) -> bool:
	if not jobs.has(e.id):
		return false
	var j: Dictionary = jobs[e.id]
	if not j.on:
		if e.talking:
			return false          # termina a conversa em que está; se só ia puxar assunto, desiste
		_resume(e)
		return true
	if e.act.get("id", "") != ACT:
		if not e.act.is_empty():
			jobs.erase(e.id)      # outra coisa tomou a frente
			return false
		_resume(e)
		return true
	if sim.abs_min > float(j.limit):
		_end(e, "")
		return true
	if e.moving:
		sim._walk(e, dm)
		if e.moving and j.get("chase", "") != "":
			_chase(e, j)
		return true
	if int(j.i) >= j.passos.size():
		_end(e, "")
		return true
	var s: Dictionary = j.passos[j.i]
	if not j.get("started", false):
		j.started = true
		j.left = float(s.get("min", 0.0))
		j.phase = 0
		_enter(e, j, s)
		return true
	_run(e, j, s, dm)
	return true


func _next(e: Employee, j: Dictionary) -> void:
	j.i = int(j.i) + 1
	j.started = false
	j.erase("chase")
	if j.get("locked", "") != "":
		var o: Employee = sim.by_id.get(j.locked)
		if o != null:
			o.talking = false
		j.locked = ""
	e.talking = false
	if e.act.get("id", "") == ACT:
		e.pose = "em_pe"


func _enter(e: Employee, j: Dictionary, s: Dictionary) -> void:
	match str(s.faz):
		"ir":
			if s.has("tag"):
				var slot := sim._free_slot(e, s.tag)
				if slot.is_empty():
					_next(e, j)
					return
				e.slot = slot
				sim.reserved[slot.i] = e.id
				sim._route_slot(e)
			elif s.has("mesa"):
				e.slot = sim.workstation_slot(e.mesa, "trabalhar")
				if e.slot.is_empty():
					_next(e, j)
				else:
					sim._route_slot(e)
			elif s.has("pessoa"):
				j.chase = j.alvo
				_chase(e, j)
			elif s.has("planta"):
				_walk_to(e, _plant(e))
			else:
				var room := str(j.lugar) if s.sala == "{lugar}" else _room(str(s.sala))
				_walk_to(e, _spot_in(room, e))
		"sair":
			_leave_slot(e)
			sim._route(e, sim.layout.entrance)
		"tela":
			var o: Employee = sim.by_id.get(j.alvo)
			if o == null or not sim.pcs.at_desk(o):
				_next(e, j)
				return
			_walk_to(e, sim.pcs.view_spot(o, 1.0 if e.id < o.id else -1.0))
		"seguir", "esperar":
			_leave_slot(e)
			if str(s.faz) == "esperar":
				_speak(e, _pick(j.get("chegou", []), e))
		"falar":
			j.phase = 0
			j.left = 0.0
		"trazer":
			var o: Employee = sim.by_id.get(j.alvo)
			if o != null and o.present():
				give(o, {"id": "chamado", "nome": "indo falar com você", "alvo": "", "lugar": "", "x": "", "message": {}, "passos": [{"faz": "voltar"}, {"faz": "esperar", "min": 14}], "chegou": data.chamado_chegou})
			_next(e, j)
		"voltar", "entregar":
			_leave_slot(e)
			if s.has("item"):
				j.carry = s.item
				e.act.carry = s.item
			j.chase = "_chefe"
			_chase(e, j)
		"relatar":
			var line := str(j.reply) if j.reply != "" else _pick(j.get("fim", []), e, j)
			if line != "" and _near_boss(e, 3.4):
				_speak(e, line)
			elif line != "":
				sim._feed("%s: %s" % [e.apelido, line], "info", e.id)
			j.left = 2.2
		"equipe":
			for o: Employee in sim.active_staff():
				if o.present():
					for k: String in s.ef:
						o.add(k, float(s.ef[k]) * (0.6 + o.v("fome") * 0.6))
					o.estado["fome"] = clampf(float(o.estado["fome"]) * (1.0 + float(s.get("fome", 0.0))), 0.0, 100.0)
			sim._feed(_fields(str(s.feed), e, j), "bom", e.id)
			_next(e, j)
		"reunir":
			var room := _room("reuniao")
			var the := Answers._the(sim.layout.room_name(room)) if room != "" else "a sala"
			j.lugar = room
			_speak(e, _fields(_pick(data.reunir, e, j), e, j))
			var n := 0
			for o: Employee in sim.active_staff():
				if o != e and o.present() and not o.ocupado_chefe and not o.talking and not busy(o) and n < 10 and not o.doing("banheiro") and not o.doing("chorar"):
					n += 1
					give(o, {"id": "reunido", "nome": "esperando em " + the, "alvo": "", "lugar": room, "x": "", "message": {}, "passos": [{"faz": "ir", "sala": "{lugar}"}, {"faz": "esperar", "min": 22}]})
			j.left = 2.0
		"limpar":
			var m := _dirt(e)
			if m.is_empty():
				e.pose = "agachar"
				j.left = 5.0
			else:
				j.mess = m.id
				_walk_to(e, sim.layout.cell_pos(sim.layout.free_cell_near(sim.layout.to_cell(m.at))))
				j.left = 4.0
		"pose":
			e.pose = s.pose
		"trabalho":
			if not e.slot.is_empty():
				e.pose = str(e.slot.get("pose", "sentado_mesa"))
		"render":
			pass


func _run(e: Employee, j: Dictionary, s: Dictionary, dm: float) -> void:
	j.left = float(j.left) - dm
	match str(s.faz):
		"ir":
			if j.get("chase", "") != "":
				var o: Employee = sim.by_id.get(j.alvo)
				if o == null or not o.present():
					j.reply = _fields(_pick(data.nao_achou, e, j), e, j)
					j.passos = [{"faz": "voltar"}, {"faz": "relatar"}]
					j.i = -1
					_next(e, j)
				elif _near(e, o.pos, REACH) and not o.moving:
					_next(e, j)
				else:
					_chase(e, j)
			else:
				_next(e, j)
		"sair":
			if e.pos.distance_to(sim.layout.entrance) < 1.2:
				e.act = {"id": ACT, "nome": str(j.nome), "onde": "fora"}
				e.act_left = float(s.min)
				e.status = "fora"
				j.limit = float(j.limit) + float(s.min)
				_next(e, j)
			else:
				_next(e, j)
		"tela":
			_screen(e, j, dm)
		"seguir":
			_follow(e, j, dm)
			if float(j.left) <= 0.0:
				_speak(e, _pick(data.seguir_fim, e, j))
				_next(e, j)
		"esperar":
			_face(e, sim.boss.pos if _near_boss(e, 6.0) else e.pos + Vector3(0, 0, 1))
			if float(j.left) <= 0.0:
				if j.id == "vir_sala" or j.id == "chamado":
					_speak(e, _pick(data.esperar_fim, e, j))
				_next(e, j)
		"voltar", "entregar":
			if sim.boss.get("offsite", false):
				_next(e, j)
			elif _near_boss(e, REACH + 0.25):
				if s.has("item"):
					_hand(e, j, s.item)
				_next(e, j)
			else:
				_chase(e, j)
		"falar":
			_talk(e, j, s, dm)
		"limpar":
			e.pose = "agachar"
			if float(j.left) <= 0.0:
				if int(j.get("mess", 0)) != 0:
					sim.free.clean(j.mess)
					j.mess = 0
					j.cleaned = int(j.get("cleaned", 0)) + 1
					if not _dirt(e).is_empty():
						j.i = int(j.i) - 1
					else:
						sim._feed(_fields(data.limpou, e, j), "info", e.id)
				_next(e, j)
		"trabalho":
			if float(j.left) <= 0.0:
				var pts := float(DB.cfg("trabalho.pontos_minuto", 0.02)) * 60.0 * float(s.get("pontos", 4)) / 6.0
				sim._progress(pts, true, e.id)
				e.produzido_hoje += pts
				_next(e, j)
		"render":
			var o: Employee = sim.by_id.get(j.alvo)
			if o != null:
				o.acelera_ate = maxf(o.acelera_ate, sim.abs_min + 20.0)
				o.add("estresse", -0.25 * dm)
				_face(e, o.pos)
				e.pose = "em_pe_usando"
			if float(j.left) <= 0.0:
				sim._feed(_pick(j.get("fim", []), e, j), "bom", e.id)
				j.fim = []
				_next(e, j)
		_:
			if float(j.left) <= 0.0:
				_next(e, j)


# ------------------------------------------------------------------ andar

func _walk_to(e: Employee, to: Vector3) -> void:
	_leave_slot(e)
	if to.is_finite():
		sim._route(e, to)


func _leave_slot(e: Employee) -> void:
	if not e.slot.is_empty() and sim.reserved.get(e.slot.i, "") == e.id:
		sim.reserved.erase(e.slot.i)
	e.slot = {}


func _chase(e: Employee, j: Dictionary) -> void:
	if sim.abs_min < float(j.at):
		return
	j.at = sim.abs_min + 0.6
	if j.chase == "_chefe":
		var p := sim._coffee_delivery_spot(e.pos, sim.boss.pos)
		if p.is_finite() and (not e.moving or (j.get("goal", Vector3.INF) as Vector3).distance_to(p) > 1.5):
			j.goal = p
			sim._route(e, p)
		return
	var o: Employee = sim.by_id.get(j.chase)
	if o == null:
		return
	if _near(e, o.pos, REACH) and not o.moving:
		e.moving = false
		return
	var to := sim._spot_near(o)
	if not e.moving or (j.get("goal", Vector3.INF) as Vector3).distance_to(to) > 1.5:
		j.goal = to
		_leave_slot(e)
		sim._route(e, to)


func _follow(e: Employee, j: Dictionary, _dm: float) -> void:
	var bp: Vector3 = sim.boss.pos
	if sim.boss.get("offsite", false):
		j.left = 0.0
		return
	if e.pos.distance_to(bp) > 2.3 and sim.abs_min >= float(j.at):
		j.at = sim.abs_min + 0.25
		sim._route(e, sim._spot_near_boss(e))
	elif not e.moving:
		_face(e, bp)


## Chamado pelo OfficeSim quando a rota da tarefa termina.
func arrived(e: Employee) -> void:
	e.moving = false
	e.phase = "fazendo"
	if not e.slot.is_empty():
		e.pos = e.slot.pos
		e.yaw = float(e.slot.yaw)
		e.pose = "em_pe_usando"
	else:
		e.pose = "em_pe"


func _near(e: Employee, at: Vector3, reach: float) -> bool:
	return e.pos.distance_to(at) <= reach and sim.layout.room_at(e.pos) == sim.layout.room_at(at)


func _near_boss(e: Employee, reach: float) -> bool:
	return not sim.boss.get("offsite", false) and e.pos.distance_to(sim.boss.pos) <= reach and sim.layout.room_at(e.pos) == sim.layout.room_at(sim.boss.pos)


func _face(e: Employee, at: Vector3) -> void:
	var d := at - e.pos
	if Vector2(d.x, d.z).length() > 0.05:
		e.yaw = atan2(d.x, d.z)


func _room(what: String) -> String:
	if what.length() == 1:
		return what if sim.layout.rooms.has(what) else ""
	return Answers.place(sim, Answers.PLACES.get(what, what))


func _spot_in(room: String, e: Employee) -> Vector3:
	if room == "":
		return Vector3.INF
	var center := sim.layout.room_center(room)
	var angle := Tastes.roll(e, "lugar" + room) * TAU
	var cell := sim.layout.free_cell_near(sim.layout.to_cell(center + Vector3(cos(angle), 0, sin(angle)) * 1.1))
	return sim.layout.cell_pos(cell)


func _plant(e: Employee) -> Vector3:
	var best := Vector3.INF
	var near := INF
	for f: Dictionary in sim.layout.furniture:
		if str(f.recipe).begins_with("planta"):
			var at: Vector3 = f.xf.origin
			var d := e.pos.distance_squared_to(at)
			if d < near:
				near = d
				best = Vector3(at.x, 0, at.z)
	return sim.layout.cell_pos(sim.layout.free_cell_near(sim.layout.to_cell(best))) if best.is_finite() else Vector3.INF


## A sujeira mais perto de quem vai limpar.
func _dirt(e: Employee) -> Dictionary:
	var best := {}
	var near := INF
	for m: Dictionary in sim.free.marks:
		var d := e.pos.distance_squared_to(m.at)
		if d < near:
			near = d
			best = m
	return best


## Em pé atrás de um colega: assistindo ao que ele mostra ou limpando o vírus.
func _screen(e: Employee, j: Dictionary, dm: float) -> void:
	var fixing: bool = j.id == "limpar_pc"
	var o: Employee = sim.by_id.get(j.alvo)
	var ok: bool = o != null and (sim.pcs.ills.has(o.id) and sim.pcs.at_desk(o) if fixing else true)
	if ok and int(j.phase) == 0:
		j.phase = 1
		if fixing:
			_face(e, o.pos + sim.pcs._fwd(o) * 0.6)
			_speak(e, sim.pcs._line(sim.pcs.data.entre_eles.ti_chega, e))
		else:
			ok = sim.pcs.arrived(e, o.id)
	elif ok and fixing:
		e.pose = "em_pe_usando"
	elif ok:
		ok = sim.pcs.watch(e, o.id, dm)
	if ok and float(j.left) > 0.0:
		return
	if ok and fixing:
		sim.pcs.cure(o, e)
	elif not fixing:
		sim.pcs.left(e, j.alvo)
	_next(e, j)


# ------------------------------------------------------------------ falar com o colega

func _talk(e: Employee, j: Dictionary, s: Dictionary, dm: float) -> void:
	var o: Employee = sim.by_id.get(j.alvo)
	if o == null or not o.present():
		_next(e, j)
		return
	var phase := int(j.phase)
	if phase == 0:
		# Espera a pessoa terminar o que está falando.
		if (o.talking or o.ocupado_chefe) and float(j.left) > -6.0:
			return
		j.locked = o.id
		o.talking = true
		e.talking = true
		e.pose = "conversar"
		_face(e, o.pos)
		if o.slot.is_empty():
			_face(o, e.pos)
			o.pose = "conversar"
		_speak(e, _opening(e, o, j, str(s.tipo)))
		j.phase = 1
		j.left = 2.6
	elif float(j.left) <= 0.0:
		if phase == 1:
			_speak(o, _answer(e, o, j, str(s.tipo)))
			j.phase = 2
			j.left = 2.8
		else:
			_next(e, j)


func _opening(e: Employee, o: Employee, j: Dictionary, kind: String) -> String:
	match kind:
		"recado":
			var key := "pergunta_ida" if j.message.get("kind", "") == "pergunta" else "recado_ida"
			return _fields(_pick(data[key], e, j), e, j)
		"chamado", "sondar", "ajuda", "pazes":
			return _fields(_pick(data[kind + "_ida"], e, j), e, j)
	return ""


func _answer(e: Employee, o: Employee, j: Dictionary, kind: String) -> String:
	match kind:
		"chamado":
			j.reply = ""
			return _pick(data.chamado_volta, o, j)
		"recado":
			# O recado chega como se o chefe falasse: vale a opinião e o humor de quem ouve.
			var said := sim.ai.hear(o, str(j.message.get("text", "")), e)
			j.resposta = said
			j.reply = _fields(_pick(data.recado_fim, e, j), e, j)
			return said
		"sondar":
			var post := NpcMind.posture(o, sim.day)
			var s := o.v("simpatia") + float(post.confia) * 0.4 - float(post.raiva) * 0.6 + o.v("satisfacao") * 0.4 - 0.4
			var how := "boa" if s > 0.62 else ("media" if s > 0.34 else "ruim")
			if o.habilidade * 0.5 + (1.0 - e.t("sociabilidade")) * 0.5 > 0.62 and float(e.rel(o.id).amizade) < 15.0:
				how = "desconfia"
				o.add("simpatia", -3)
			j.reply = _fields(_pick(data["sondar_fim_" + how], e, j), e, j)
			return _pick(data["sondar_" + how], o, j)
		"ajuda":
			o.add_rel(e.id, "amizade", 5.0)
			e.add_rel(o.id, "amizade", 3.0)
			return _pick(data.ajuda_volta, o, j)
		"pazes":
			var ok := float(o.rel(e.id).amizade) > -45.0 and o.t("orgulho") * 0.6 + Tastes.roll(o, "pazes%d" % sim.day) * 0.5 < 0.62 + o.t("empatia") * 0.25
			for pair: Array in [[e, o], [o, e]]:
				pair[0].add_rel(pair[1].id, "amizade", 16.0 if ok else -3.0)
			j.reply = _fields(_pick(data["pazes_fim_sim" if ok else "pazes_fim_nao"], e, j), e, j)
			return _pick(data["pazes_sim" if ok else "pazes_nao"], o, j)
	return ""


func _hand(e: Employee, j: Dictionary, item: String) -> void:
	_face(e, sim.boss.pos)
	e.act.carry = ""
	j.carry = ""
	var line := _pick(j.get("fim", []), e, j)
	_speak(e, line)
	j.fim = []
	e.lembrar(sim.day, "Fez um favor para o chefe: %s." % str(j.nome))
	sim._feed("%s entregou o que você pediu." % e.apelido, "bom", e.id)
	delivered.emit(e.id, item)


signal delivered(id: String, item: String)


# ------------------------------------------------------------------ falas e fim

func _pick(list: Array, e: Employee, _j := {}) -> String:
	if list.is_empty():
		return ""
	return sim.ai.papo.choose(list, e, NpcMind.posture(e, sim.day), "tarefa_%d" % hash(list[0]))


func _fields(line: String, e: Employee, j: Dictionary) -> String:
	var o: Employee = sim.by_id.get(j.get("alvo", ""))
	var said := str(j.get("message", {}).get("quote", ""))
	if j.get("message", {}).get("kind", "") == "pergunta":
		said = Answers.cap(said).trim_suffix("?") + "?"
	elif said != "":
		said = Answers.cap(said).trim_suffix(".") + "."
	return FreeTalk.fill(line, {"alvo": o.apelido if o != null else "", "nome": e.apelido, "recado": said, "resposta": j.get("resposta", ""), "x": j.get("x", ""), "inf": j.get("x", ""),
		"lugar": Answers._the(sim.layout.room_name(j.lugar)) if sim.layout.rooms.has(str(j.get("lugar", ""))) else "a sala"})


func _speak(e: Employee, line: String) -> void:
	if line != "":
		sim._say(e, sim.ai.papo.polish(FreeTalk.fill(line, {"nome": e.apelido}), e))


func _end(e: Employee, _why: String) -> void:
	var j: Dictionary = jobs.get(e.id, {})
	drop(e)
	done += 1
	if not j.is_empty():
		finished.emit(e.id, str(j.id))
	sim._decide(e)


signal finished(id: String, what: String)
