extends Node
## Suíte sem spoilers: contagem e asserts numéricos, nunca o texto de uma cena.
## Godot --headless --path work-day -- --tool=event_catalog_volume2_test [--natural]

const COMPANIES := ["agencia", "advocacia", "atendimento"]
const CUES := ["atento", "apreensivo", "aliviado", "discorda", "surpreso", "explica"]
const DAYS := 8
var passes := 0
var fails := 0


func _check(ok: bool, code: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		push_error(code)


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--presentation="):
			_presentation.call_deferred(arg.substr(15))
			return
	var saves_before := JSON.stringify(NpcStore.load_all())
	var v1 := 0
	var original := 0
	var v2: Array[Dictionary] = []
	for e: Dictionary in DB.events.values():
		if str(e["id"]).begins_with("wdx_v3_"):
			continue
		if str(e["id"]).begins_with("wdx_v2_"):
			v2.append(e)
		elif e.get("lote", "") == "social_v1":
			v1 += 1
		else:
			original += 1
	_check(v1 == 48 and original == 24 and v2.size() == 60, "132 entradas: 24 + 48 + 60")
	var reports := {}
	var natural_unique := {}
	for cid: String in COMPANIES:
		var ok := 0
		var filtered := 0
		var branches := 0
		var choices_covered: Dictionary = {}
		for index in v2.size():
			var ev := v2[index]
			var scope: Array = ev.get("empresa", [])
			var legal := scope.is_empty() or cid in scope
			var cue: Dictionary = ev.get("cue", {})
			var roles_spec: Dictionary = ev.get("papeis", {})
			var actor := str(cue.get("actor", ""))
			var toward := str(cue.get("toward", ""))
			var key := "%s/%d" % [cid, index]
			_check(ev.get("lote") == "social_v1" and int(ev.get("cooldown", 0)) >= 14 and float(ev.get("chance", 0.0)) > 0.0, "cota/cooldown " + key)
			_check(cue.get("kind") in CUES and (actor == "chefe" or roles_spec.has(actor)), "cue " + key)
			_check(toward.is_empty() or toward == "chefe" or roles_spec.has(toward), "alvo " + key)
			for opt in (2 if legal else 1):
				var sim := OfficeSim.new()
				sim.setup(cid, "m" if opt == 0 else "f", 35071)
				_fixture(sim, ev)
				var g := sim.global_vars()
				_check(sim.formula(str(ev["condicao"]), g) > 0.5, "fixture da fórmula " + key)
				if not legal:
					_check(not sim._event_eligible(ev, g), "outra empresa excluída " + key)
					filtered += 1
					continue
				var roles := sim._bind_roles(ev, g)
				var right_time := sim.hour
				sim.hour = 8.0
				_check(not sim._event_eligible(ev, sim.global_vars()), "fora da janela " + key)
				sim.hour = right_time
				var eligible := sim._event_eligible(ev, g) and roles.size() == roles_spec.size()
				_check(eligible, "elegível no período " + key)
				if not eligible:
					continue
				if opt == 0:
					ok += 1
				if roles.size() == 2:
					_check(roles["a"].id != roles["b"].id, "papéis distintos " + key)
				sim._fire_event(ev, roles)
				var id := str(ev["id"])
				_check(int(sim.ev_cool.get(id, 0)) == sim.day + int(ev["cooldown"]), "prazo de repetição gravado " + key)
				_check(not sim._event_eligible(ev, g), "sem repetição " + key)
				var pending: Dictionary = sim.pending_event
				_check(pending.get("id") == id and pending.get("cue") == cue, "cue entregue à apresentação " + key)
				_check(pending.get("escolhas", []).size() == 2, "dois caminhos " + key)
				if pending.get("escolhas", []).size() != 2:
					continue
				var before := _state(sim)
				var resolved: Dictionary = pending["escolhas"][opt]
				var result := sim.choose(opt)
				var after := _state(sim)
				_check(before != after and sim.pending_event.is_empty(), "efeito e modal fechado " + key)
				_check(not result.is_empty() and not "{" in result and not "{" in str(pending["texto"]), "renderização textual " + key)
				var cash := 0.0
				for fx: Dictionary in resolved["efeitos"]:
					cash += float(fx.get("dinheiro", 0.0))
				_check(is_equal_approx(sim.money - float(before["money"]), cash), "efeito financeiro " + key)
				branches += 1
				choices_covered[index] = int(choices_covered.get(index, 0)) + 1
				if opt == 0 and (ev["escolhas"][0] as Dictionary).has("requer"):
					sim.money = 0.0
					sim._trigger(ev, roles)
					_check(sim.pending_event.get("escolhas", []).size() == 1, "opção paga tem alternativa " + key)
					sim.choose(0)
		_check(ok == 44 and filtered == 16 and branches == 88, "cobertura por empresa " + cid)
		for c: int in choices_covered.values():
			_check(c == 2, "todos os caminhos observáveis " + cid)
		reports[cid] = {"eligible_scenes": ok, "excluded_by_company": filtered, "branches": branches}
		if "--natural" in OS.get_cmdline_user_args():
			var first := _natural(cid, 82037, 101)
			var second := _natural(cid, 82037, 303)
			_check(first == second, "seed estável apesar de RNG global " + cid)
			_check(first["peak"] <= 1, "cota compartilhada entre volumes " + cid)
			_check(first["volume2"] > 0, "volume II aparece naturalmente " + cid)
			_check(first["invalid_company"] == 0 and first["repeat_within_window"] == 0, "filtro e repetição em curso natural " + cid)
			var ids: Array = first["ids2"]
			for id: String in ids:
				natural_unique[id] = true
			reports[cid]["natural"] = {"days": DAYS, "volume1": first["volume1"], "volume2": first["volume2"], "volume3": first["volume3"],
				"legacy": first["legacy"], "peak_combined": first["peak"]}
	_check(DB.errors.is_empty() and JSON.stringify(NpcStore.load_all()) == saves_before, "sem DB errors e sem alterar save")
	print("EVENT_VOLUME2_REPORT ", JSON.stringify({"new_events": v2.size(), "new_choices": v2.size() * 2,
		"checks": passes, "failed": fails, "natural_distinct": natural_unique.size(), "companies": reports}))
	get_tree().quit(0 if fails == 0 else 1)


func _presentation(cid: String) -> void:
	_check(cid in COMPANIES, "empresa correta na apresentação")
	var game: Node = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(cid)
	game.hud.set_speed(0)
	var sim: OfficeSim = game.sim
	var seen := {}
	for ev: Dictionary in DB.events.values():
		if not str(ev["id"]).begins_with("wdx_v2_"):
			continue
		var scope: Array = ev.get("empresa", [])
		if not scope.is_empty() and not cid in scope:
			continue
		var cue: Dictionary = ev["cue"]
		var kind := str(cue["kind"])
		if seen.has(kind):
			continue
		_fixture(sim, ev)
		var roles := sim._bind_roles(ev, sim.global_vars())
		var actor := str(cue["actor"])
		var emp: Employee = roles.get(actor)
		if emp == null and actor != "chefe":
			continue
		for e: Employee in sim.staff:
			e.moving = false
		var w: Worker = game.boss_w if actor == "chefe" else game.workers[emp.id]
		var until := Time.get_ticks_msec() + 9000
		while not w.ready_body() and Time.get_ticks_msec() < until:
			game._process(1.0 / 60.0)
			await get_tree().create_timer(0.01).timeout
		_check(w.ready_body(), "malha real pronta " + kind)
		if not w.ready_body():
			continue
		var old: Vector3 = w.global_position
		sim._trigger(ev, roles)
		for i in 32:
			game._process(1.0 / 60.0)
		_check(game.hud.modal_open() and w.anim.social_cue == kind and w.anim.social_cue_weight > 0.90, "cue real em modal " + kind)
		_check(old.distance_to(w.global_position) < 0.15, "cue não desloca ator " + kind)
		var other: Worker = game.boss_w if actor != "chefe" else game.workers[sim.staff[0].id]
		_check(other.anim == null or other.anim.social_cue != kind or other.anim.social_cue_weight < 0.003,
			"cue não afeta papel fora da cena " + kind)
		sim.choose(1)
		for i in 48:
			game._process(1.0 / 60.0)
		_check(w.anim.social_cue.is_empty() and w.anim.social_cue_weight < 0.003, "retoma pose " + kind)
		seen[kind] = true
	_check(seen.size() == CUES.size(), "seis tipos de reação")
	game.queue_free()
	await get_tree().process_frame
	print("EVENT_VOLUME2_PRESENTATION ", JSON.stringify({"company": cid, "kinds": seen.size(), "checks": passes, "failed": fails,
		"display": DisplayServer.get_name()}))
	get_tree().quit(0 if fails == 0 else 1)


func _fixture(sim: OfficeSim, ev: Dictionary) -> void:
	sim.day = 6
	var window: Array = ev["horario"]
	sim.hour = (float(window[0]) + float(window[1])) * 0.5
	if "hora >= 18" in str(ev["condicao"]):
		sim.hour = 18.25
	sim.abs_min = sim.day * 1440 + sim.hour * 60
	sim.money = 16000.0
	sim.reputacao = 68.0
	sim.projects = [
		{"nome": "Q1", "cliente": "QA", "pontos": 99999.0, "feito": 400.0, "prazo_dia": 5, "valor": 18000.0},
		{"nome": "Q2", "cliente": "QA", "pontos": 99999.0, "feito": 320.0, "prazo_dia": 8, "valor": 18000.0},
	]
	for i in sim.staff.size():
		var e: Employee = sim.staff[i]
		e.status = "presente"
		e.recusou = i % 5 == 0
		e.queixas = 1 if i % 7 == 0 else 0
		e.habilidade = 0.43 if i % 3 == 0 else 0.77
		e.hora_extra = i % 6 == 0
		e.estado["estresse"] = 45.0
		e.estado["energia"] = 48.0 if i % 3 == 0 else 67.0
		e.estado["medo"] = 54.0
		e.estado["satisfacao"] = 53.0
		e.estado["humor"] = 57.0
		e.estado["fome"] = 46.0
		for t: String in DB.traits:
			e.tracos[t] = 0.37 if (i + t.length()) % 4 == 0 else 0.72


func _state(sim: OfficeSim) -> Dictionary:
	var staff: Array = []
	for e: Employee in sim.staff:
		staff.append([e.estado.duplicate(true), e.relacoes.duplicate(true), e.salario, e.status, e.sai_cedo])
	return {"money": sim.money, "reputacao": sim.reputacao, "estilo": sim.estilo, "staff": staff,
		"projects": sim.projects.duplicate(true)}


func _natural(cid: String, event_seed: int, global_noise: int) -> Dictionary:
	seed(global_noise)
	var sim := OfficeSim.new()
	sim.setup(cid, "m", event_seed)
	var r := {"volume1": 0, "volume2": 0, "volume3": 0, "legacy": 0, "peak": 0, "invalid_company": 0, "repeat_within_window": 0,
		"ids2": [], "order": []}
	var when: Dictionary = {}
	for day_idx in DAYS:
		var today := 0
		for _tick in 288:
			if sim.day_over:
				break
			sim.tick(5.0)
			if sim.pending_event.is_empty():
				continue
			var id := str(sim.pending_event["id"])
			r["order"].append(id)
			var ev: Dictionary = DB.events.get(id, {})
			if ev.get("lote") == "social_v1":
				var scope: Array = ev.get("empresa", [])
				if not scope.is_empty() and not cid in scope:
					r["invalid_company"] += 1
				if when.has(id) and sim.day - int(when[id]) < int(ev.get("cooldown", 0)):
					r["repeat_within_window"] += 1
				when[id] = sim.day
				if id.begins_with("wdx_v2_"):
					r["volume2"] += 1
					r["ids2"].append(id)
				elif id.begins_with("wdx_v3_"):
					r["volume3"] += 1
				else:
					r["volume1"] += 1
				today += 1
			else:
				r["legacy"] += 1
			sim.choose(0 if day_idx % 2 == 0 else sim.pending_event["escolhas"].size() - 1)
		r["peak"] = maxi(int(r["peak"]), today)
		sim.next_day()
	return r
