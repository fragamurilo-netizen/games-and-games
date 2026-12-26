extends "res://tools/event_catalog_volume2_test.gd"
## Reusa os cenários de teste dos outros volumes, sem revelar as escolhas no log.
## godot --headless --path work-day -- --tool=event_catalog_volume3_test
var _gestures := {}
var _responses := {}


func _ready() -> void:
	var before := JSON.stringify(NpcStore.load_all())
	var events: Array = DB.events.values().filter(func(e: Dictionary) -> bool: return str(e.id).begins_with("wdx_v3_"))
	_check(DB.events.size() == 162 and events.size() == 30, "catálogo v3")
	var branches := 0
	var filtered := 0
	for cid: String in COMPANIES:
		var valid := 0
		var sim := OfficeSim.new()
		sim.setup(cid, "m", 6352)
		for ev: Dictionary in events:
			var scope: Array = ev.get("empresa", [])
			var applies := scope.is_empty() or cid in scope
			_fixture(sim, ev)
			_check(sim._event_eligible(ev, sim.global_vars()) == applies, "escopo " + cid + "/" + ev.id)
			if not applies:
				filtered += 1
				continue
			valid += 1
			for option in 3:
				_trial(cid, ev, option)
				branches += 1
		_check(valid == 14, "exclusivos e comuns " + cid)
		_present(sim, events.filter(func(ev: Dictionary) -> bool: return not ev.has("empresa")).front())
	_check(branches == 126 and filtered == 48, "cobertura por empresa")
	for kind: String in ["idea", "weigh", "stop", "hesitate"]:
		_check(_gestures.has(kind) and _responses.has(kind), "iniciativa e resposta " + kind)
	_check(DB.errors.is_empty() and before == JSON.stringify(NpcStore.load_all()), "base e gravações intactas")
	print("EVENT_VOLUME3_REPORT ", JSON.stringify({"events": events.size(), "branches": branches,
		"excluded": filtered, "gestures": _gestures.size(), "responses": _responses.size(), "checks": passes, "failed": fails}))
	get_tree().quit(0 if fails == 0 else 1)


func _present(sim: OfficeSim, ev: Dictionary) -> void:
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.event_choice.connect(sim.choose)
	_fixture(sim, ev)
	var roles := sim._bind_roles(ev, sim.global_vars())
	for has_budget: bool in [true, false]:
		sim.money = 16000.0 if has_budget else 0.0
		sim._trigger(ev, roles)
		var buttons := hud._modal_box.find_children("*", "Button", true, false)
		_check(hud.modal_open() and buttons.size() == (3 if has_budget else 2), "alternativas na janela")
		if buttons.is_empty():
			break
		var last: Dictionary = sim.pending_event.escolhas.back()
		_check(buttons.back().text == last.texto, "último botão corresponde à escolha")
		buttons.back().pressed.emit()
		_check(not hud.modal_open() and sim.pending_event.is_empty(), "janela encerrada pelo botão")
		_check(roles.a.memoria[0].texto == last.resultado, "opção escolhida após filtrar o custo")
	hud.free()


func _trial(cid: String, ev: Dictionary, option: int) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m" if option == 0 else "f", 7130 + option)
	_fixture(sim, ev)
	var roles := sim._bind_roles(ev, sim.global_vars())
	_check(roles.size() == 2 and roles.a != roles.b, "dupla " + ev.id)
	if roles.size() != 2:
		return
	sim._fire_event(ev, roles)
	var pending := sim.pending_event
	_check(not sim._event_eligible(ev, sim.global_vars()), "intervalo entre ocorrências")
	_check(pending.get("escolhas", []).size() == 3 and pending.get("cue") == ev.cue, "entrega ao jogo")
	if pending.get("escolhas", []).size() != 3:
		return
	if option == 0 and (not _gestures.has(ev.cue.kind) or not _responses.has(ev.cue.reply)):
		_pair(sim, roles, ev.cue)
	var original := _state(sim)
	var choice: Dictionary = pending.escolhas[option]
	var cost := 0.0
	for effect: Dictionary in choice.efeitos:
		cost += float(effect.get("dinheiro", 0))
	var result := sim.choose(option)
	_check(not result.is_empty() and not "{" in result + choice.texto + pending.texto, "marcadores " + ev.id)
	_check(original != _state(sim) and sim.pending_event.is_empty(), "consequência " + ev.id)
	_check(is_equal_approx(sim.money - float(original.money), cost), "dinheiro " + ev.id)
	for e: Employee in roles.values():
		_check(not e.memoria.is_empty() and e.memoria[0].texto == result and e.memoria[0].dia == sim.day, "lembrança " + ev.id)
	if cost < 0.0:
		_check("R$" in choice.texto, "custo visível " + ev.id)
		sim.money = 0.0
		sim._trigger(ev, roles)
		_check(sim.pending_event.escolhas.size() == 2 and sim.pending_event.escolhas[0].texto != choice.texto, "alternativas sem caixa")
		sim.choose(0)


func _actor(sim: OfficeSim, employee: Employee, pose: String) -> Worker:
	var w := Worker.new()
	add_child(w)
	w.sim = sim
	w.emp = employee
	w.emp.moving = false
	w.position = employee.pos
	var j := HumanBuilder.proportions({"altura": 1.76, "sexo": employee.sexo, "idade": 35})
	var sk := HumanBuilder.make_skeleton(j)
	w.add_child(sk)
	w.anim = HumanAnimator.new()
	w.anim.setup(sk, j, 487)
	w.anim.snap_pose(pose)
	return w


func _pair(sim: OfficeSim, roles: Dictionary, cue: Dictionary) -> void:
	var actor := _actor(sim, roles[cue.actor], "digitar")
	var peer := _actor(sim, roles[cue.toward], "em_pe")
	var third: Employee
	for e: Employee in sim.staff:
		if e not in roles.values():
			third = e
			break
	var other := _actor(sim, third, "em_pe")
	var cast := [actor, peer, other]
	var pending := sim.pending_event
	var first := {}
	var head := HumanBuilder.CABECA
	var elbow := HumanBuilder.ANTEBRACO_E
	var rest := actor.anim.sk.get_bone_pose_rotation(elbow)
	var hip := actor.anim.sk.get_bone_pose_position(HumanBuilder.RAIZ)
	var face := actor.expr.params.duplicate()
	for frame in 120:
		if frame == 72:
			sim.pending_event = {}
		for w: Worker in cast:
			w.anim.emo = w.expr.params
			w._office_visual.update(w, w._state(), 1.0 / 60.0)
			w.anim.update(0.0) # tempo de jogo congelado, gesto em tempo real
			if frame == 12:
				_check((w.anim.social_cue == cue.kind) if w == actor else w.anim.social_cue.is_empty(), "atraso da reação")
			if frame == 42:
				first[w] = w.anim.sk.get_bone_pose_rotation(head)
				var kind: String = cue.kind if w == actor else (cue.reply if w == peer else "")
				_check(w.anim.social_cue == kind, "gesto do papel correto")
				if w == actor:
					_check(w.anim.emo != face and w.expr.params == face, "expressão temporária sem alterar os atributos")
					_check(not w.anim.sk.get_bone_pose_rotation(elbow).is_equal_approx(rest), "cotovelo ativo " + kind)
					_check(w.anim.sk.get_bone_pose_position(HumanBuilder.RAIZ).is_equal_approx(hip), "mantém o assento")
			if frame == 67 and w != other:
				var q := w.anim.sk.get_bone_pose_rotation(head)
				var chest := w.anim.sk.get_bone_pose_rotation(HumanBuilder.PEITO)
				_check(q.is_finite() and chest.is_finite() and q.is_normalized() and chest.is_normalized(), "esqueleto íntegro")
				if w == actor:
					_check(not q.is_equal_approx(first[w]), "cabeça se move com o jogo em pausa " + cue.kind)
	sim.pending_event = pending
	_check(actor.anim.emo == face and actor.anim.sk.get_bone_pose_rotation(elbow).is_equal_approx(rest), "rosto e braço voltaram à base")
	for w: Worker in cast:
		_check(w.anim.social_cue.is_empty() and w.position == w.emp.pos, "retorno sem deslocamento")
		w.free()
	_gestures[cue.kind] = true
	_responses[cue.reply] = true
