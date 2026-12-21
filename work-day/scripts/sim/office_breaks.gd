extends RefCounted
## A pausa acontece no lugar em que a chefia está. O ato e o público são
## confirmados no primeiro gole ou mordida. O restante é só duração da pose.
var data: Dictionary = DB._read("pausas.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()
var spent := 0
var taxi := 0
var counts := {}
var _wears_off := 0.0
var _serial := 0
var _cursors := {}
var last := {}


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func new_day() -> void:
	spent = 0
	taxi = 0
	counts.clear()
	_wears_off = 0.0
	last.clear()


func pace() -> float:
	return 1.0 - 0.11 * clampf((_wears_off - sim.abs_min) / 85.0, 0.0, 3.0)


func _period() -> String:
	if sim.hour < 12.0:
		return "morning"
	if sim._lunch():
		return "lunch"
	return "late" if sim.hour >= 17.0 else "afternoon"


func _zone(room: String) -> String:
	return room if room in data.places else "other"


func _sense(kind: String, tone: String) -> Dictionary:
	var witnesses := sim.perception.gather(sim.layout, sim.staff, sim.boss.pos, "boss")
	for id: String in witnesses.keys():
		var e: Employee = sim.by_id[id]
		if e.mente.has("casualty") or (witnesses[id] == "heard" and tone == "quiet" and kind != "beer" and not (kind == "smoke" and sim.layout.room_at(e.pos) == sim.layout.room_at(sim.boss.pos))):
			witnesses.erase(id)
	return witnesses


func _receipt(kind: String) -> Dictionary:
	var item: Dictionary = data.items[kind]
	var needs: Dictionary = item.needs.duplicate()
	if kind == "coffee" and counts.get(kind,0) >= 2:
		needs.estresse = 0.14
	return {"price":0 if kind == "coffee" and not sim.boss.coffee.is_empty() else int(item.price),
		"taxi":32 if kind == "beer" and taxi == 0 else 0, "needs":needs}


func preview(kind: String, tone: String) -> Dictionary:
	var room := sim.layout.room_at(sim.boss.pos)
	var result := {"reason":"", "room":sim.layout.room_name(room), "people":0, "expense":spent + taxi,
		"beers":int(counts.get("beer",0)), "alert":data.places[_zone(room)].risk}
	if kind in data.items:
		result.merge(_receipt(kind))
	if kind not in data.items or tone not in data.tones or sim.day_over or sim.boss.get("offsite", false) or sim.response.serving():
		result.reason = data.unavailable
	elif room == "" or OfficePerception._private_room(sim.layout, room):
		result.reason = data.privacy
	elif not sim.boss.task.is_empty() or sim.boss.moving or sim.boss.talking or not sim.pending_event.is_empty() or sim._coffee_active():
		result.reason = data.alert
	elif sim.hour + data.items[kind].minutes / 60.0 >= float(sim._cfg_t.get("fecha",20)):
		result.reason = data.hours
	else:
		result.people = _sense(kind, tone).size()
	return result


func start(kind: String, tone: String) -> String:
	var info := preview(kind, tone)
	if info.reason != "":
		return info.reason
	if sim.boss.sentado:
		var chair := sim.layout.slot_of_owner("mesa_chefe","chefe")
		if not chair.is_empty() and sim.boss.pos.distance_to(chair.pos) < 0.85:
			sim.boss.pos = chair.approach
	sim.boss.sentado = false
	sim.boss.pose = "em_pe"
	sim.boss.task = {"acao":"break_time","kind":kind,"tone":tone,"start":sim.abs_min,"progress":0.0,"done":false}
	return ""


func cancel() -> void:
	if sim.boss.task.get("acao") == "break_time":
		sim.boss.task = {}
		sim.boss.pose = "em_pe"
		sim.boss.fala = ""


func tick(task: Dictionary) -> void:
	task.progress = clampf((sim.abs_min - float(task.start)) / float(data.items[task.kind].minutes),0.0,1.0)
	if not task.done and task.progress >= 0.28:
		task.done = true
		_apply(task.kind, task.tone)
	if task.progress >= 1.0:
		sim.boss.task = {}


static func profile(e: Employee) -> String:
	if e.v("estresse") >= 0.70:
		return "overloaded"
	if e.t("etica") >= 0.76 or e.t("disciplina") >= 0.84:
		return "strict"
	if e.caso or e.v("simpatia") >= 0.72 or e.mente.get("boss_bond", {}).get("stage") == "friend":
		return "friend"
	if e.t("sociabilidade") >= 0.55:
		return "outgoing"
	return "reserved"


func reaction(kind: String, tone: String, zone: String, period: String, listener: String, repeat: int) -> Dictionary:
	# O mesmo cálculo atende à cena, às respostas no chat e ao teste da matriz de situações.
	var item: Dictionary = data.items[kind]
	var area: Dictionary = data.places[zone]
	var time: Dictionary = data.periods[period]
	var person: Dictionary = data.profiles[listener]
	var risk := int(item.risk + area.weight + time.risk + person.risk) + mini(4,repeat)
	if tone == "pressure":
		risk += 4 if period == "lunch" or zone in ["K","L"] else 2
	elif tone == "gossip":
		risk += 3
	elif tone == "listen" and listener == "overloaded":
		risk -= 4
	elif tone == "toast" and not sim.report.entregues.is_empty():
		risk -= 3
	var upset := risk >= 7 or kind == "smoke"
	var complaint := risk >= 11 and kind in ["smoke","beer"]
	var effects := {}
	for row: Dictionary in [area,time,person,data.tones[tone]]:
		for k: String in row.effects:
			var change := float(row.effects[k])
			if row == data.tones[tone] and upset and change > 0 and k != "estresse":
				change = -change
			effects[k] = float(effects.get(k,0.0)) + change
	effects.estresse = float(effects.get("estresse",0.0)) + clampi(risk, -3, 16) * 0.4
	if upset:
		effects.respeito = float(effects.get("respeito",0.0)) - 3.0
	var reply: String = data.negative[tone] if upset else data.positive[tone]
	if complaint:
		reply = data.complaint
	elif kind == "smoke" or tone == "quiet":
		reply = item.opinion
	var context: String = area.line if upset and area.weight > 1 else (time.line if upset else person.line)
	return {"line":reply, "context":context, "effects":effects, "risk":risk, "complaint":complaint, "upset":upset}


func _charge(cost: int, label: String) -> void:
	sim.money -= cost
	sim.report.custos += cost
	var message := label.format({"cost":cost})
	sim.report.fatos.append(message)
	sim._feed(message, "ruim")


func _voice(bank: String, key: String) -> String:
	var options: Array = data.voices[bank][key]
	var id := bank + "/" + key
	var cursor := int(_cursors.get(id, absi(hash(str(sim.company.id) + id))))
	_cursors[id] = (cursor + 1) % options.size()
	return options[cursor % options.size()]


func _spoken(result: Dictionary, kind: String, tone: String, listener: String) -> void:
	if result.complaint:
		result.line = _voice("bad", "complaint")
	elif kind == "smoke" or (kind == "beer" and result.upset):
		result.line = _voice("bad", kind)
	elif result.upset:
		result.line = _voice("bad", tone)
	elif tone == "listen" and listener in ["strict", "outgoing", "overloaded"]:
		result.line = _voice("local", sim.company.id)
	else:
		result.line = _voice("good", kind if tone == "quiet" else tone)
	if not result.upset:
		result.context = _voice("profiles", listener)


func _apply(kind: String, tone: String) -> void:
	_serial += 1
	var item: Dictionary = data.items[kind]
	var how: Dictionary = data.tones[tone]
	var zone := _zone(sim.layout.room_at(sim.boss.pos))
	var period := _period()
	var seen := _sense(kind,tone)
	var repeat := int(counts.get(kind, 0))
	counts[kind] = repeat + 1
	var receipt := _receipt(kind)
	if kind == "coffee":
		sim.boss_drink_coffee()
	spent += receipt.price
	Campanha.apply_effects(receipt.needs)
	if kind == "beer":
		_wears_off = maxf(sim.abs_min, _wears_off) + 85.0
		if taxi == 0:
			taxi = receipt.taxi
			sim.report.fatos.append(str(data.taxi).format({"cost":taxi}))
	if kind == "smoke" and (zone in ["T","A","R"] or repeat == 1):
		_charge(180,data.clean)
	elif zone in ["T","A"] and (repeat > 0 or kind == "beer" or pace() < 0.95):
		_charge(90 if kind == "snack" else 260, data.spill)
	if zone == "R" and kind in ["beer","smoke"]:
		sim.reputacao = maxf(0.0,sim.reputacao - 3.0)
	if how.line != "":
		sim._boss_say(_voice("boss", tone))
	sim.perception.record(seen,sim.boss.pos,sim.abs_min,kind == "smoke" or tone == "pressure")
	var reports := 0
	var speakers := 0
	var note := str(data.report).format({"item":item.memory,"tone":how.memory})
	for id: String in seen:
		var e: Employee = sim.by_id[id]
		var listener := profile(e)
		var result := reaction(kind,tone,zone,period,listener,repeat)
		_spoken(result, kind, tone, listener)
		for key: String in result.effects:
			e.add(key, result.effects[key])
		if tone == "pressure" and not result.complaint and not e.talking:
			e.acelera_ate = maxf(e.acelera_ate, sim.abs_min + (15.0 if result.upset else 45.0))
		if result.complaint:
			reports += 1
			e.queixas += 1
			sim.report.queixas += 1
			sim.estilo = maxf(-100, sim.estilo - 1.5)
		e.mente.break_memory = {"id":_serial,"day":sim.day,"tone":tone,"kind":kind,"answer":result.line + " " + result.context, "resolved":false}
		e.lembrar(sim.day,note)
		NpcMind.remember(e,sim.day,sim.abs_min,"break_" + kind,-0.45 if result.upset else 0.15,0.75,seen.size() > 1)
		if speakers < 2 and not e.talking and not e.ocupado_chefe and e.fala == "":
			sim._say(e, result.line)
			speakers += 1
		if tone == "gossip":
			_pass_rumor(e,seen)
	last = {"name":item.name,"kind":kind,"tone":tone,"people":seen.size(),"reports":reports,"period":period,"room":zone}
	sim._feed(str(data.feedback).format(last) if not seen.is_empty() else data.alone,"ruim" if reports else "info")


func _pass_rumor(e: Employee, present: Dictionary) -> void:
	var best: Employee
	var score := 10.0
	if e.t("sociabilidade") < 0.48:
		return
	for other: Employee in sim.staff:
		if other.id in present or not other.present() or other.mente.get("break_memory",{}).get("id") == _serial:
			continue
		var affinity := float(e.relacoes.get(other.id,{}).get("amizade",0))
		if affinity > score:
			best = other
			score = affinity
	if best != null:
		best.mente.break_memory = {"id":_serial, "day":sim.day, "tone":"gossip", "kind":"rumor", "answer":data.rumor,"resolved":false}
		best.add("estresse",3)
		best.lembrar(sim.day,data.rumor)


func recent(e: Employee) -> bool:
	return sim.day - int(e.mente.get("break_memory",{}).get("day",-10)) <= 1


func answer(e: Employee, text: String) -> Dictionary:
	var chat: Dictionary = data.chat
	var ask: bool = text in chat.ask
	var deny: bool = text in chat.correct
	var sorry: bool = text in chat.apology
	if not ask and not deny and not sorry and text not in chat.dismiss:
		return {}
	var row: Dictionary = e.mente.get("break_memory",{})
	if not recent(e):
		return {"intent":"pausa","reply":chat.none}
	if row.resolved:
		return {"intent":"pausa","reply":row.answer}
	if ask:
		var choices := [chat.sorry,chat.ignore]
		if row.tone == "gossip":
			choices.push_front(chat.deny)
		return {"intent":"pausa","reply":row.answer,"choices":choices}
	if deny and row.tone != "gossip":
		return {"intent":"pausa","reply":chat.no_rumor}
	if deny:
		for o: Employee in sim.staff:
			var other: Dictionary = o.mente.get("break_memory",{})
			if not o.gone() and other.get("id") == row.id and not other.resolved:
				other.resolved = true
				other.answer = chat.fixed
				o.add("estresse",-3)
	else:
		row.resolved = true
		row.answer = chat.accepted if sorry else chat.shrug
		e.add("simpatia",2 if sorry else -3)
		e.add("estresse",-2 if sorry else 4)
	NpcMind.remember(e,sim.day,sim.abs_min,"break_reply",0.15 if sorry or deny else -0.4)
	e.lembrar(sim.day,row.answer)
	return {"intent":"pausa","reply":row.answer,"effect":chat.effect}
