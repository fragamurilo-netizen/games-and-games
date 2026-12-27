extends Node

var _global_flip := false
## Exercita as três empresas, todos os papéis e todas as escolhas do lote social.
## Não revela títulos, falas, decisões ou resultados no log.
## godot --headless --path work-day -- --tool=event_catalog_test

const COMPANIES := ["agencia", "advocacia", "atendimento"]
const CUES := ["atento", "apreensivo", "aliviado", "discorda", "surpreso", "explica"]
var failed := 0
var passed := 0

func _check(ok: bool, code: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(code)

func _ready() -> void:
	var social: Array = DB.events.values().filter(func(e: Dictionary) -> bool: return e.get("lote", "") == "social_v1")
	var extras: Array = social.filter(func(e: Dictionary) -> bool: return not str(e["id"]).begins_with("wdx_v2_") and not str(e["id"]).begins_with("wdx_v3_"))
	_check(extras.size() == 48, "primeiro volume intacto")
	_check(DB.events.size() - social.size() == 24, "24 originais carregados")
	var stats := {}
	for cid: String in COMPANIES:
		var reachable := 0
		var paths := 0
		for ev: Dictionary in extras:
			var id := str(ev["id"])
			var cue: Dictionary = ev.get("cue", {})
			var roles_spec: Dictionary = ev.get("papeis", {})
			var actor := str(cue.get("actor", ""))
			var toward := str(cue.get("toward", ""))
			_check(cue.get("kind") in CUES and (actor == "chefe" or roles_spec.has(actor)), "cue " + id)
			_check(toward.is_empty() or toward == "chefe" or roles_spec.has(toward), "direção " + id)
			_check(ev["escolhas"].size() == 2 and ev["chance"] > 0.0 and ev["cooldown"] >= 14, "catálogo " + id)
			for option in 2:
				var sim := OfficeSim.new()
				sim.setup(cid, "f" if option == 0 else "m", 6624)
				_fixture(sim, ev)
				var roles := sim._bind_roles(ev, sim.global_vars())
				var allowed := sim.formula(str(ev["condicao"]), sim.global_vars()) > 0.5 and roles.size() == roles_spec.size()
				_check(allowed, "alcance em fixture " + cid + "/" + id)
				if not allowed:
					continue
				if option == 0:
					reachable += 1
				if roles.size() == 2:
					_check(roles["a"].id != roles["b"].id, "atores distintos " + id)
				sim._trigger(ev, roles)
				var pending := sim.pending_event
				_check(pending.get("cue") == cue, "cue integrado ao evento")
				_check(pending.get("id") == id and pending.get("escolhas", []).size() == 2, "duas escolhas " + id)
				if pending.get("escolhas", []).size() != 2:
					continue
				var before := _snapshot(sim, roles)
				var choice: Dictionary = pending["escolhas"][option]
				var result := sim.choose(option)
				var after := _snapshot(sim, roles)
				_check(not result.is_empty() and not "{" in result and not "{" in str(pending["texto"]), "substituição " + id)
				_check(sim.pending_event.is_empty(), "janela fechou " + id)
				_check(before != after, "efeito observável " + id)
				var delta := 0.0
				for f: Dictionary in choice["efeitos"]:
					delta += float(f.get("dinheiro", 0.0))
				_check(is_equal_approx(sim.money - float(before["money"]), delta), "caixa " + id)
				paths += 1
		stats[cid] = {"reachable_fixture": reachable, "branches_tested": paths}
		if "--natural" in OS.get_cmdline_user_args():
			var seed1 := _natural(cid, 70171)
			var seed2 := _natural(cid, 70171)
			_check(seed1 == seed2, "sequência de eventos com seed em " + cid)
			stats[cid]["natural_sample"] = {"days": 6, "new_modals": seed1["new"], "legacy_modals": seed1["legacy"],
				"max_new_per_day": seed1["peak"]}
			_check(int(seed1["new"]) > 0, "lote novo aparece em simulação natural " + cid)
			_check(int(seed1["peak"]) <= 1, "orçamento de modal/dia " + cid)
	_check(DB.errors.is_empty(), "conteúdo carregado sem DB errors")
	print("EVENT_CATALOG_REPORT ", JSON.stringify({"new_events": extras.size(), "passed": passed, "failed": failed, "companies": stats}))
	get_tree().quit(0 if failed == 0 else 1)

func _fixture(sim: OfficeSim, ev: Dictionary) -> void:
	# Estados plausíveis, mas controlados: os gates naturais são medidos separadamente.
	sim.day = 6
	var hours: Array = ev["horario"]
	sim.hour = (float(hours[0]) + float(hours[1])) * 0.5
	sim.abs_min = sim.day * 1440 + sim.hour * 60
	sim.money = 16000.0
	sim.reputacao = 68.0
	sim.projects = [
		{"nome": "A", "cliente": "A", "pontos": 99999.0, "feito": 400.0, "prazo_dia": 5, "valor": 18000.0},
		{"nome": "B", "cliente": "B", "pontos": 99999.0, "feito": 320.0, "prazo_dia": 8, "valor": 18000.0},
	]
	for i in sim.staff.size():
		var e: Employee = sim.staff[i]
		e.status = "presente"
		e.recusou = i % 5 == 0
		e.habilidade = 0.43 if i % 3 == 0 else 0.77
		e.estado["estresse"] = 45.0
		e.estado["energia"] = 55.0
		e.estado["medo"] = 54.0
		e.estado["satisfacao"] = 53.0
		e.estado["humor"] = 57.0
		for t: String in DB.traits:
			e.tracos[t] = 0.37 if (i + t.length()) % 4 == 0 else 0.72

func _snapshot(sim: OfficeSim, bound: Dictionary) -> Dictionary:
	var people := []
	for e: Employee in sim.staff:
		people.append([e.id, e.estado.duplicate(true), e.relacoes.duplicate(true), e.salario, e.status, e.sai_cedo])
	return {"money": sim.money, "reputacao": sim.reputacao, "estilo": sim.estilo,
		"projects": sim.projects.duplicate(true), "staff": people, "bound_roles": bound.size()}

func _natural(cid: String, seed_value: int) -> Dictionary:
	seed(seed_value * (2 if _global_flip else 1))
	_global_flip = not _global_flip
	var sim := OfficeSim.new()
	sim.setup(cid, "m", seed_value)
	var new_count := 0
	var old_count := 0
	var peak := 0
	var order := []
	for i in 6:
		var today := 0
		# At most 24 simulated hours in 5-minute steps. Stop once shift closes.
		for t in 288:
			if sim.day_over:
				break
			sim.tick(5.0)
			if sim.pending_event.is_empty():
				continue
			var id := str(sim.pending_event["id"])
			order.append(id)
			if id.begins_with("wdx_"):
				new_count += 1
				today += 1
			else:
				old_count += 1
			sim.choose(0 if i % 2 == 0 else (sim.pending_event["escolhas"] as Array).size() - 1)
		peak = maxi(peak, today)
		sim.next_day()
	return {"new": new_count, "legacy": old_count, "peak": peak, "order": order}
