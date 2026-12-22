extends Node
## Prédios de serviço no mapa grande: escolhe pelo CivicPlan quais prédios são escola, posto,
## hospital, delegacia, quartel, hotel, mercado... e confere que
##  - toda cidade grande tem o básico (posto, hospital, UPA, bombeiros, delegacia, escola, mercado);
##  - os nomes não se repetem na mesma cidade;
##  - a escolha é sempre a mesma (duas rodadas iguais);
##  - uma amostra de cada uso vira interior de verdade com o spec do streamer (planta, nome, letreiro);
##  - o uso funciona: atendimento no hospital, quarto de hotel com chave, caixa do mercado,
##    ocorrência na delegacia e o caminho de quem apaga ou é preso no mapa (CivicService).
## Uso: godot --headless --path . -- --tool=civic_map_test [--v] [--amostra=2]

var fails: Array = []
var toasts: Array = []


class FakeHud:
	extends RefCounted
	var log: Array
	func toast(t: String, _k := "") -> void:
		log.append(t)


class FakeGame:
	extends RefCounted
	var hud: FakeHud
	var crime = null


class FakePlayer:
	extends Node
	var health := 55.0
	var bag: Array = []
	var game: FakeGame
	func _worker_at(_o: Dictionary) -> bool:
		return true
	func has_key_for(b: Node, unit: String) -> bool:
		return CivicService.has_key(b as Building, unit)


func _ready() -> void:
	var verbose := "--v" in OS.get_cmdline_user_args()
	var amostra := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--amostra="):
			amostra = int(a.substr(10))
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		print("civic_map_test: sem mapa (rode tools/world/bake_world.py); nada a conferir")
		cv.free()
		get_tree().quit(0)
		return
	var plan := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	print("plano: %d prédios de serviço em %d ms" % [plan.by_id.size(), plan.ms])
	print("  ", plan.count)
	var again := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	if JSON.stringify(again.by_id) != JSON.stringify(plan.by_id):
		fails.append("duas rodadas deram planos diferentes")
	# por cidade
	var per_city := {}
	var names := {}
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var cn := String(e["cidade"])
		if not per_city.has(cn):
			per_city[cn] = {}
		per_city[cn][e["uso"]] = int(per_city[cn].get(e["uso"], 0)) + 1
		var nk := "%s|%s" % [cn, e["nome"]]
		if names.has(nk):
			fails.append("nome repetido em %s: %s" % [cn, e["nome"]])
		names[nk] = true
	var must := ["posto_saude", "hospital", "upa", "bombeiros", "delegacia", "escola", "supermercado"]
	for cn in per_city:
		if verbose:
			print("  %s: %s" % [cn, per_city[cn]])
		if cn in ["Porto Aurora", "Nova Paulânia", "Ribeira do Norte", "Planalto Central"]:
			for u in must:
				if not per_city[cn].has(u):
					fails.append("%s sem %s" % [cn, u])
	# amostra: vira interior com o spec do streamer
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = plan
	var seen := {}
	var t0 := Time.get_ticks_msec()
	var built := 0
	var use_defs := {}
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var u := String(e["uso"])
		if int(seen.get(u, 0)) >= amostra:
			continue
		var bd := cv.data.building(int(id))
		if not st.supported(bd):
			continue
		seen[u] = int(seen.get(u, 0)) + 1
		var spec := st.spec_for(bd)
		var t1 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		if not use_defs.has(u):
			use_defs[u] = def
		built += 1
		var ms := Time.get_ticks_msec() - t1
		if def.is_empty() or (def.get("andares", []) as Array).is_empty():
			fails.append("%s (%s) não gerou planta" % [e["nome"], u])
			continue
		if String(def.get("nome", "")) != String(e["nome"]):
			fails.append("%s: o interior ficou com outro nome (%s)" % [e["nome"], def.get("nome", "")])
		if String(def.get("fachada", {}).get("letreiro", "")) == "":
			fails.append("%s: sem letreiro" % e["nome"])
		if String(def["gerado"].get("predio", "")) != u:
			fails.append("%s: gerou %s em vez de %s" % [e["nome"], def["gerado"].get("predio", ""), u])
		if verbose:
			print("  %s · %s, %s (%s) %dx%d x%d: %d ms, %d cômodos" % [e["nome"], e["bairro"], e["cidade"], u, spec["w"], spec["d"], spec["andares"], ms, def["comodos"].size()])
	print("amostra: %d interiores em %d ms" % [built, Time.get_ticks_msec() - t0])
	for u in ["posto_saude", "hospital", "escola", "delegacia", "supermercado", "hotel"]:
		if not seen.has(u):
			fails.append("nenhum %s montável no mapa (tamanho ou andares fora do limite)" % u)
	_check_use(use_defs, cv, plan)
	st.free()
	cv.free()
	if fails.is_empty():
		print("civic_map_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("civic_map_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _first(b: Building, idx: WorldIndex, tag: String) -> Dictionary:
	for o: Dictionary in idx.objects:
		if int(o.get("building", -1)) == b.bid and tag in (o.get("tags", []) as Array):
			return o
	return {}


func _check_use(defs: Dictionary, cv: CostaVerde, plan: CivicPlan) -> void:
	var idx := WorldIndex.new()
	var hud := FakeHud.new()
	hud.log = toasts
	var g := FakeGame.new()
	g.hud = hud
	var pl := FakePlayer.new()
	pl.game = g
	add_child(pl)
	Game.money = 5000
	var made := {}
	for u in ["hotel", "hospital", "upa", "supermercado", "atacarejo", "delegacia"]:
		if not defs.has(u):
			continue
		var bid := idx.buildings.size()
		idx.buildings.append(null)
		var b := BuildingBuilder.build(defs[u], {"pos": [bid * 200.0, 0.0, 0.0], "rot": 0.0}, bid, idx)
		idx.buildings[bid] = b
		add_child(b)
		made[u] = b
	# hotel: quartos trancados, aluguel abre só o quarto alugado
	if made.has("hotel"):
		var b: Building = made["hotel"]
		CivicService.on_built(b)
		# A fechadura fica entre o corredor e a suíte. As portas da sala
		# e do banheiro já estão atrás dessa única barreira.
		var qdoors: Array = b.doors.filter(func(d: Door) -> bool: return d.lockable and d.unit.begins_with("quarto_"))
		var protected := {}
		for d: Door in qdoors:
			protected[d.unit] = true
		for u: String in b.units:
			if u.begins_with("quarto_") and not protected.has(u):
				fails.append("hotel: sem fechadura para %s" % u)
		if qdoors.is_empty() or not qdoors.all(func(d: Door) -> bool: return d.locked):
			fails.append("hotel: quartos sem porta trancada (%d portas de quarto)" % qdoors.size())
		var rec := _first(b, idx, "recepcao_hotel")
		var pr := CivicService.prompt(pl, rec, idx) if not rec.is_empty() else []
		if pr.is_empty() or not String(pr[0]).contains("Alugar"):
			fails.append("hotel: recepção sem opção de alugar (%s)" % [pr])
		else:
			var m0 := Game.money
			(pr[1] as Callable).call()
			var r: Dictionary = CivicService.rentals.get(String(b.def["id"]), {})
			if r.is_empty() or Game.money >= m0:
				fails.append("hotel: aluguel não cobrou ou não guardou o quarto")
			else:
				var mine := 0
				var other := 0
				for d: Door in qdoors:
					if d.allowed(pl):
						mine += 1 if d.unit == String(r["unit"]) else 0
						other += 0 if d.unit == String(r["unit"]) else 1
				if mine == 0 or other > 0:
					fails.append("hotel: chave abre %d portas do quarto alugado e %d de outros" % [mine, other])
	# saúde: atendimento cura e passa o tempo
	for u in ["hospital", "upa"]:
		if not made.has(u):
			continue
		var b: Building = made[u]
		var rec := _first(b, idx, "atendimento_saude")
		pl.health = 40.0
		var pr := CivicService.prompt(pl, rec, idx) if not rec.is_empty() else []
		if pr.is_empty() or not String(pr[0]).contains("atendimento"):
			fails.append("%s: recepção sem atendimento (%s)" % [u, pr])
			continue
		var t0 := Clock.minutes
		(pr[1] as Callable).call()
		if pl.health < 99.0 or Clock.minutes <= t0:
			fails.append("%s: atendimento não curou ou não passou o tempo" % u)
	# mercado: caixa e autoatendimento vendem
	for u in ["supermercado", "atacarejo"]:
		if not made.has(u):
			continue
		var b: Building = made[u]
		var cx := _first(b, idx, "caixa")
		Clock.advance(fposmod(10.0 * 60.0 - fposmod(Clock.minutes, 1440.0), 1440.0))  # 10h, aberto
		var pr := CivicService.prompt(pl, cx, idx) if not cx.is_empty() else []
		if pr.is_empty() or not String(pr[0]).contains("Pagar"):
			fails.append("%s: caixa sem venda (%s)" % [u, pr])
			continue
		var n := pl.bag.size()
		(pr[1] as Callable).call()
		if pl.bag.size() != n + 1:
			fails.append("%s: a compra não foi para a sacola" % u)
	if made.has("delegacia"):
		var b: Building = made["delegacia"]
		var bal := _first(b, idx, "atendimento_policia")
		var pr := CivicService.prompt(pl, bal, idx) if not bal.is_empty() else []
		if pr.is_empty() or not String(pr[0]).contains("ocorrência"):
			fails.append("delegacia: balcão sem ocorrência (%s)" % [pr])
		else:
			(pr[1] as Callable).call()
	# quem apaga no mapa vai para o hospital mais perto; preso, para a delegacia
	var p := Vector3(cv.data.pa_rect.end.x + 3000.0, 0, cv.data.pa_rect.position.y)
	var h := CivicService.nearest(cv.data, plan, p, ["hospital", "upa"])
	var d := CivicService.nearest(cv.data, plan, p, ["delegacia", "batalhao"])
	if h.is_empty() or d.is_empty():
		fails.append("sem hospital ou delegacia mais perto")
	print("uso: %d prédios montados; %s" % [made.size(), " | ".join(toasts)])
	if not h.is_empty():
		print("  apagou em %s -> %s; preso -> %s" % [p, h["nome"], d.get("nome", "?")])
	for b: Building in made.values():
		b.free()
	pl.free()
