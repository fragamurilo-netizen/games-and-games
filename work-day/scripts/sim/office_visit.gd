extends RefCounted
## Convite para conversar na sala da direção. Os dois percorrem a planta e
## cada cadeira fica reservada só durante a visita. O relógio não anda no menu.
var data: Dictionary = DB._read("ia/visita.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get: return _office.get_ref()
var guest := ""
var phase := ""
var choices: Array[String] = []
var _until := 0.0
var _leaving := false
var _intro := ""


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func _pick(e: Employee, topic: String, options: Array) -> Variant:
	# A primeira chamada revela o jeito da pessoa. Nas seguintes, reveza
	# com as outras falas sem consumir o sorteio da simulação.
	var visit := maxi(0, e.historico.get("office_visit", []).size() - 1)
	var style: String = e.mente.get("identity", {}).get("style", "")
	var voice: Dictionary = data.voices.get(style, {})
	if voice.has(topic):
		if visit % (options.size() + 1) == 0:
			return voice[topic]
		visit -= 1 + visit / (options.size() + 1)
	var offset := absi(hash("%s/%s/%s" % [sim.company.id, e.id, topic]))
	return options[(offset + visit) % options.size()]


func available(e: Employee, releasing := false) -> String:
	if e == null or e.status != "presente" or e.sai_cedo or e.idade < 22 or e.mente.has("casualty"):
		return "Pessoa indisponível."
	if not guest.is_empty() or sim.day_over or sim.boss.get("offsite", false) or not sim.boss.task.is_empty() or sim.boss.talking or sim.response.serving() or not sim.pending_event.is_empty():
		return "Conclua a atividade atual antes de chamar alguém."
	if e.ocupado_chefe or e.talking or e.partner != null or e.mente.has("waiting_for") or e.mente.has("listener") or e.mente.has("abordagem") or (sim._coffee_active() and sim.coffee_order.employee == e.id):
		return "Espere a pessoa terminar o que está fazendo."
	if e.doing("banheiro") or e.doing("visitar_rh") or e.doing("chorar") or OfficePerception._private_room(sim.layout, sim.layout.room_at(e.pos)):
		return "Espere a pessoa voltar ao trabalho."
	if not releasing and (sim.hour > e.saida_h - 0.25 or sim.abs_min - e.ultima("office_visit") < 40.0):
		return "Deixe a conversa para mais tarde."
	return ""


func start(id: String) -> String:
	var e: Employee = sim.by_id.get(id)
	var reason := available(e)
	if reason != "":
		return reason
	var chair := sim.layout.slot_of_owner("mesa_chefe", "chefe")
	var seat := {}
	for slot: Dictionary in sim.layout.slots_by_tag("visita_chefe"):
		if slot.furn == chair.get("furn", -1) and not sim.reserved.has(slot.i) and sim._service_reachable(e.pos, slot.approach):
			seat = slot
			break
	if seat.is_empty() or chair.is_empty() or not sim._service_reachable(sim.boss.pos, chair.approach):
		return "Sem lugar disponível na sala da chefia."
	e.registrar("office_visit", sim.abs_min)
	sim._boss_say(data.call)
	var post := NpcMind.posture(e, sim.day)
	if e.v("bexiga") > 0.87 or e.v("fome") > 0.92 or e.v("estresse") > 0.94:
		sim._say(e, data.busy)
		return e.apelido + " pediu mais tempo."
	if post.medo > 0.72 or e.assedio > 0 or int(e.mente.get("emergency_day", -4)) >= sim.day - 1:
		sim._say(e, data.wary)
		return e.apelido + " prefere conversar na frente dos colegas."
	phase = "walking"
	choices.clear()
	_leaving = false
	_until = sim.abs_min + 45.0
	sim._release(e)
	e.slot = seat
	sim.reserved[seat.i] = id
	e.ocupado_chefe = true
	e.act = {"id":"office_visit", "nome":"conversa na direção"}
	sim._route_slot(e)
	sim._say(e, _pick(e, "ack", data.ack))
	if not sim.boss.sentado or (sim.boss.pos as Vector3).distance_to(chair.pos) > 0.1:
		sim.boss_go_desk()
	guest = id
	sim.boss.task = {"acao":"office_visit", "sentar":true}
	sim._feed("%s está a caminho da sua sala." % e.apelido, "info", id)
	return ""


func arrived(e: Employee) -> void:
	e.phase = "fazendo"
	e.pose = e.slot.pose
	e.yaw = e.slot.yaw


func tick() -> bool:
	var e: Employee = sim.by_id.get(guest)
	if not e or not e.ocupado_chefe or not e.present() or e.status == "saindo" or e.mente.has("casualty") or sim.boss.get("offsite", false) or sim.hour >= e.saida_h or sim.abs_min >= _until:
		finish()
		return true
	if phase == "walking":
		if sim.boss.moving:
			return false
		if not e.moving:
			phase = "choose"
			_intro = _pick(e, "greeting", data.greeting)
			_until = sim.abs_min + 30.0
			sim._say(e, _intro)
			sim.boss.pose = "sentado"
		return true
	if phase == "talk":
		var task: Dictionary = sim.boss.task
		if task.has("reply_at") and sim.abs_min >= task.reply_at:
			task.erase("reply_at")
			sim.boss.fala = ""
			sim._say(e, task.reply)
		if sim.abs_min >= task.ate:
			if _leaving or choices.size() >= 4 or e.v("bexiga") > 0.9:
				finish()
			else:
				phase = "choose"
				_intro = task.reply
				sim.boss.talking = false
				sim.boss.pose = "sentado"
				sim.boss.task = {"acao":"office_visit"}
				e.talking = false
				e.pose = "sentado"
		return true
	return true


func topics() -> Array[String]:
	var names: Array[String] = []
	if phase != "choose":
		return names
	var e: Employee = sim.by_id[guest]
	for action: String in data.topics:
		if action in choices or (action == "approve" and "idea" not in choices):
			continue
		if sim.bonds.handles(action) and (not sim.bonds.visible(e, action) or sim.bonds.state(e).days.get(action) == sim.day):
			continue
		if action == "sair_junto" and sim.bonds.state(e).stage not in ["interest", "dated"]:
			continue
		names.append(action)
	return names


func choose(action: String) -> bool:
	if action not in topics():
		return false
	var e: Employee = sim.by_id[guest]
	var line: String = data.topics[action][1]
	var reply := ""
	var mood := "friendly"
	var work := action
	choices.append(action)
	var task := {"acao":"office_visit", "alvo":guest, "started":sim.abs_min, "ate":sim.abs_min + 5.6,
		"reply_at":sim.abs_min + 2.35, "player_choice":true}
	if action == "thanks":
		work = "bond_thanks"
	if sim.bonds.handles(work):
		line = sim.bonds.data.actions[work][3]
		var answer := sim.bonds.respond(e, work, task)
		reply = answer.fala
		mood = answer.mood
	elif action == "joke":
		var joke: Array = _pick(e, "joke", data.jokes[sim.company.id])
		line = joke[0]
		var post := NpcMind.posture(e, sim.day)
		var score := sim.formula(data.joke_score, {"humor":e.v("humor"), "sociable":e.t("sociabilidade"),
			"trust":post.confia, "stress":e.v("estresse"), "fear":post.medo})
		var fun := score >= 0.24
		reply = joke[1 if fun else 2]
		mood = "friendly" if fun else "boundary"
		e.add("humor", 9 if fun else -5)
		e.add("simpatia", 4 if fun else -3)
	elif action == "idea":
		sim.ai.personality(e)
		reply = e.mente.identity.proposal
		e.add("respeito", 3)
	else:
		reply = _pick(e, action, data.replies[action])
		if action == "pressure":
			mood = "boundary"
			e.add("estresse", 10)
			e.add("satisfacao", -5)
		elif action == "early":
			e.add("satisfacao", 10)
			e.add("simpatia", 6)
			_leaving = true
			e.sai_cedo = true
		elif action == "approve":
			e.mente.personal_day.approved = true
			e.add("motivacao", 8)
			e.add("satisfacao", 6)
	task.reply = e.g(reply)
	task.mood = mood
	sim.boss.task = task
	sim.boss.talking = true
	sim.boss.pose = "sentar_falando"
	e.talking = true
	e.pose = "sentar_falando"
	e.fala = ""
	sim._boss_say(line)
	e.lembrar(sim.day, "Na sala da direção, ouviu “%s”" % line)
	phase = "talk"
	_until = sim.abs_min + 36.0
	return true


func finish(chat := false) -> void:
	if guest.is_empty():
		return
	var e: Employee = sim.by_id.get(guest)
	guest = ""
	phase = ""
	if sim.boss.task.get("acao") == "office_visit":
		sim.boss.task = {}
		sim.boss.talking = false
		sim.boss.moving = false
		sim.boss.fala = ""
		sim.boss.pose = "sentado_mesa" if sim.boss.sentado else "em_pe"
	if not e or e.status != "presente" or e.mente.has("casualty"):
		return
	e.ocupado_chefe = false
	e.talking = false
	e.fala = ""
	e.moving = false
	if chat:
		e.act_left = 0.4
		e.pose = "sentado"
		return
	sim._release(e)
	e.slot = {}
	e.pose = "em_pe"
	if _leaving:
		sim._go_home(e)
	else:
		e.path = PackedVector3Array()
