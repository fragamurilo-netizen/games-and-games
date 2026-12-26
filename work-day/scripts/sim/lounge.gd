extends RefCounted
## A chefia inicia a pausa ao chegar ao móvel. O convite entra na próxima
## decisão livre dos colegas. Nenhuma reserva é feita em nome de outra pessoa.
const COMMON := ["K", "L"]
const MAX_GUESTS := 2
const BREAKS := ["almocar", "descansar", "cafe", "sinuca", "agua"]
const WINDOW := 22.0
const COOLDOWN := 60.0
var data: Dictionary = DB._read("lounge.json", {})
var gathering := {}
var last := {}
var screens := {}
var lunch := {}
var _next := {}
var _serial := 0
var _last_check := 0.0
var _visits := {}


func _kind(sim: OfficeSim, task: Dictionary) -> String:
	var i := int(task.slot.furn)
	if i < 0 or i >= sim.layout.furniture.size():
		return ""
	var item: String = sim.layout.furniture[i].recipe
	if item == "bancada_copa" and task.slot.tag != "cafe":
		item = task.slot.tag
	if item in ["geladeira","frigobar","microondas"]:
		return "heat" if item == "microondas" else "pack"
	for key: String in data.actions:
		if item in data.actions[key].items:
			return key
	return ""


func start(sim: OfficeSim, task: Dictionary) -> void:
	var kind := _kind(sim, task)
	var room: String = task.slot.room
	if kind.is_empty() or OfficePerception._private_room(sim.layout, room):
		return
	if kind in ["heat","pack"]:
		task.lunch = {"op":kind, "start":sim.abs_min}
		return
	var item: Dictionary = data.actions[kind]
	_serial += 1
	var index: int = task.slot.furn
	if kind == "show":
		screens[index] = not screens.get(index, false)
		if not screens[index]:
			if gathering.get("index") == index:
				gathering = {}
			task.label = data.turned_off
			sim._feed(task.label)
			return
	var visit := int(_visits.get(kind, 0))
	_visits[kind] = visit + 1
	var session := {"kind":kind, "index":index, "id":_serial, "room":room, "day":sim.day,
		"pos":sim.boss.pos, "start":sim.abs_min, "visit":visit, "guests":[], "joined":[],
		"complete":false, "repeat":float(_next.get(kind, -1.0)) > sim.abs_min, "disturbed":false}
	task.lounge = session
	if session.repeat:
		task.label = data.repeat
		return
	if not item.open.is_empty():
		sim._boss_say(item.open[visit % item.open.size()])
	if room in COMMON and kind in ["rest","table","pool","show","coffee","read"]:
		var activity: Dictionary = DB.activities[item.activity]
		if sim.layout.slots_by_tag(activity.tag).any(func(s: Dictionary) -> bool: return s.room == room and not sim.reserved.has(s.i)):
			gathering = session
			sim._feed(str(data.invitation).format({"room":sim.layout.room_name(room),"minutes":int(WINDOW)}))


func _eligible(e: Employee) -> bool:
	if e.status != "presente" or e.ocupado_chefe or e.talking:
		return false
	for key: String in ["casualty", "waiting_for", "abordagem", "listener", "tarefa", "peer_plan"]:
		if e.mente.has(key):
			return false
	return not e.mente.get("life_shift", {}).get("shock", false)


func _open(sim: OfficeSim) -> bool:
	return not gathering.is_empty() and sim.day == gathering.day and sim.abs_min < gathering.start + WINDOW and not sim.day_over and not sim.response.serving() and sim.confrontation.active.is_empty()


func option(sim: OfficeSim, e: Employee) -> Dictionary:
	if not _open(sim) or not _eligible(e) or e.hora_extra or e.sai_cedo or e.v("bexiga") >= 0.68 or e.v("medo") > 0.58 or e.assedio > 0:
		return {}
	if sim.hour + 0.3 >= e.saida_h or e.id in gathering.joined or gathering.joined.size() >= MAX_GUESTS:
		return {}
	var act: Dictionary = DB.activities[data.actions[gathering.kind].activity]
	if (e.v("fome") > 0.8 and act.id != "almocar") or (act.id == "almocar" and not sim._lunch() and e.v("fome") < 0.48):
		return {}
	var slot := sim._free_slot(e, act.tag, gathering.room)
	if slot.is_empty() or not sim._service_reachable(e.pos, slot.approach):
		return {}
	var dist := e.pos.distance_to(slot.approach)
	if sim.abs_min + dist / OfficeSim.WALK + 1.0 >= gathering.start + WINDOW:
		return {}
	var score := sim.formula(data.weight, e.vars({"distancia":dist,"prazo":sim._pressure()}))
	return {"id":act.id,"room":gathering.room,"bonus":score,"session":gathering.id}


func invited(_sim: OfficeSim, e: Employee, a: Dictionary) -> void:
	if not a.has("session") or e.slot.is_empty() or a.session != gathering.get("id"):
		return
	gathering.joined.append(e.id)


func tick(sim: OfficeSim, dm: float) -> void:
	if dm <= 0 or sim.abs_min < _last_check:
		return
	var current: Dictionary = sim.boss.task.get("lounge", {})
	if gathering.is_empty() and current.is_empty():
		return
	_last_check = sim.abs_min + 0.5
	if not _open(sim):
		gathering = {}
	if not current.is_empty() and not current.repeat and sim.abs_min - current.start >= 1.15:
		_nearby(sim, current, true)
	if not gathering.is_empty() and gathering.complete:
		_nearby(sim, gathering, false)
		_pair_talk(sim, gathering)


func _nearby(sim: OfficeSim, session: Dictionary, present: bool) -> void:
	var item: Dictionary = data.actions[session.kind]
	if item.reply.is_empty() or session.guests.size() >= MAX_GUESTS:
		return
	for e: Employee in sim.staff:
		if not _eligible(e) or e.moving or e.phase != "fazendo" or e.id in session.guests or not e.fala.is_empty():
			continue
		if sim.layout.room_at(e.pos) != session.room or e.pos.distance_to(session.pos) > (6.5 if session.kind == "show" else 4.0):
			continue
		if present and e.doing("trabalhar") and session.kind == "show" and not session.disturbed and (e.v("estresse") > 0.6 or e.t("disciplina") >= 0.65):
			sim._say(e, data.complaints[session.visit % data.complaints.size()])
			e.add("estresse", 3)
			e.add("simpatia", -2)
			session.disturbed = true
			sim._feed(str(data.distracted).format({"name":e.apelido}), "ruim", e.id)
			continue
		if e.act.get("id") not in BREAKS:
			continue
		if not present and e.act.get("session") != session.id:
			continue
		if e.assedio > 0 or e.v("medo") > 0.58:
			continue
		if e.id not in session.joined:
			if session.joined.size() >= MAX_GUESTS:
				continue
			session.joined.append(e.id)
		if present:
			sim._say(e, item.reply[(session.visit + session.guests.size()) % item.reply.size()])
		session.guests.append(e.id)
		if session.guests.size() >= MAX_GUESTS:
			break


# Quem chega depois pode conversar com o colega, sem ganhar memória de
# encontro com a chefia. Ambos precisam continuar presentes até a resposta.
func _pair_talk(sim: OfficeSim, session: Dictionary) -> void:
	if session.guests.size() != 2 or session.get("finished", false):
		return
	var first: Employee = sim.by_id.get(session.guests.front())
	var e: Employee = sim.by_id.get(session.guests.back())
	for who: Employee in [first, e]:
		if who == null or not _eligible(who) or who.moving or who.phase != "fazendo" or sim.layout.room_at(who.pos) != session.room or who.act.get("id") not in BREAKS:
			session.finished = true
			return
	if first.pos.distance_to(e.pos) > 3.7 or sim.social.feelings.read(first, e).boundary or minf(first.rel(e.id).amizade, e.rel(first.id).amizade) < 0:
		session.finished = true
		return
	var options: Array = data.talk[session.kind]
	var lines: Array = options[session.visit % options.size()]
	if not session.has("reply_at"):
		if not first.fala.is_empty() or not e.fala.is_empty():
			return
		sim._say(first, lines[0])
		session.reply_at = sim.abs_min + 2.2
		return
	if sim.abs_min < session.reply_at:
		return
	session.finished = true
	if not e.fala.is_empty() or first.fala != lines[0]:
		return
	sim._say(e, lines[1])
	session.answered = true
	var memo := str(data.pair).format({"a":first.apelido,"b":e.apelido})
	for who: Employee in [first,e]:
		var other := e if who == first else first
		who.add_rel(other.id,"amizade",2.0)
		who.add("social",-5)
		who.lembrar(sim.day,memo)
		sim.bonds.touch(who)
	sim._feed(memo,"info",e.id)


# Uma marmita por expediente. A geladeira e o frigobar usam o mesmo
# estado. Uma pausa à mesa continua possível sem completar essa sequência.
func _prepare(sim: OfficeSim, op: Dictionary) -> void:
	if sim.abs_min - op.start < 3.99:
		return
	var info: Dictionary = data.lunch
	if lunch.get("day") != sim.day:
		lunch = {"day":sim.day, "step":"stored", "hot_until":-1.0}
	if lunch.step == "eaten":
		sim._feed(info.empty)
	elif op.op == "pack":
		sim._feed(info.take if lunch.step == "stored" else info.carry)
		lunch.step = "ready"
	elif lunch.step == "stored":
		sim._feed(info.need)
	elif sim.abs_min < lunch.hot_until:
		sim._feed(info.wait)
	else:
		lunch.hot_until = sim.abs_min + float(info.minutes)
		sim._boss_say(info.smell)
		sim._feed(str(info.serve).format({"minutes":int(info.minutes)}))


func _meal(sim: OfficeSim, item: Dictionary, started: float) -> String:
	if lunch.get("day") != sim.day or lunch.get("step") != "ready":
		return item.result
	lunch.step = "eaten"
	var meal: Dictionary = data.lunch.hot if started <= lunch.hot_until else data.lunch.cold
	Campanha.apply_effects(meal.effects)
	return meal.result


func end_use(sim: OfficeSim, task: Dictionary) -> void:
	if task.has("lunch"):
		_prepare(sim, task.lunch)
		return
	var session: Dictionary = task.get("lounge", {})
	if session.is_empty() or session.complete or session.repeat:
		return
	if sim.abs_min - session.start < 3.99:
		if gathering.get("id") == session.id:
			gathering = {}
		return
	session.complete = true
	_next[session.kind] = sim.abs_min + COOLDOWN
	var item: Dictionary = data.actions[session.kind]
	Campanha.apply_effects(item.effects)
	var result: String = _meal(sim, item, session.start) if session.kind == "table" else item.result
	var names := PackedStringArray()
	for id: String in session.guests:
		var e: Employee = sim.by_id.get(id)
		if e == null or not e.present() or e.mente.has("casualty"):
			continue
		for key: String in item.coworker:
			e.add(key,item.coworker[key])
		e.lembrar(sim.day,item.memory)
		sim.bonds.touch(e)
		names.append(e.apelido)
	last = session
	var summary: String = data.alone
	if names.size() > 0:
		summary = data.company if names.size() == 1 else data.group
	sim._feed(summary.format({"result":result, "name":" e ".join(names)}), "bom")
