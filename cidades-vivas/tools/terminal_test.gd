extends Node
## Rodoviária e aeroporto por dentro (CivicGen._rodoviaria/_aeroporto + TerminalService). Confere que
##  - o terminal do mapa vira rodoviária ou aeroporto pelo tamanho, com o nome da cidade;
##  - a planta tem o que um terminal precisa: guichês com o nome da viação, sala de embarque com
##    portões; no aeroporto, check-in, raio-x, restituição de bagagem, lojas e o andar de cima;
##  - o uso funciona: sem passagem o portão não deixa passar; a passagem cobra e marca a saída;
##    no aeroporto o raio-x apreende a arma e chama a polícia, e só depois dele o portão abre;
##    o ônibus leva até outra cidade do mapa e a viagem para fora passa os dias e volta.
## Uso: godot --headless --path . -- --tool=terminal_test [--v]

var fails: Array = []
var toasts: Array = []
var verbose := false


class FakeHud:
	extends RefCounted
	var log: Array
	func toast(t: String, _k := "") -> void:
		log.append(t)


class FakeHousehold:
	extends RefCounted
	var finance := {}
	func move(amount: int, _d: String) -> bool:
		if Game.money + amount < 0:
			return false
		Game.add_money(amount)
		return true


class FakeCrime:
	extends RefCounted
	var stars := 0
	func reported(_p: Vector3, s := 1) -> void:
		stars = maxi(stars, s)


class FakeGame:
	extends RefCounted
	var hud: FakeHud
	var household: FakeHousehold
	var crime: FakeCrime
	var costa: Object = null
	var landed := Vector2.INF
	func teleport_player(xz: Vector2) -> Vector3:
		landed = xz
		return Vector3(xz.x, 0, xz.y)


class FakeWeapon:
	extends RefCounted
	var def := {"legal": "civil"}
	var fire := false
	func is_firearm() -> bool:
		return fire
	func is_throw() -> bool:
		return false


class FakePlayer:
	extends Node3D
	var game: FakeGame
	var weapons: Array = []
	var arsenal := {}
	var velocity := Vector3.ZERO
	func confiscate_weapons() -> void:
		for wid: String in weapons.duplicate():
			if (arsenal[wid] as FakeWeapon).fire:
				weapons.erase(wid)
				arsenal.erase(wid)


func _ready() -> void:
	verbose = "--v" in OS.get_cmdline_user_args()
	var cv := CostaVerde.new()
	var have_map := cv.data.load_all()
	var specs: Array = []
	if have_map:
		specs = _map_specs(cv)
	if specs.is_empty():
		print("terminal_test: mapa sem terminal; usando plantas de exemplo")
	# os dois tamanhos sempre entram, mesmo que o mapa atual não tenha aeroporto
	var kinds := {}
	for s: Dictionary in specs:
		kinds[String(s["uso"])] = true
	if not kinds.has("aeroporto"):
		specs.append({"semente": 77, "id": "aeroporto_teste", "w": 323, "d": 63, "andares": 3, "uso": "aeroporto", "nome": "Aeroporto de Teste",
			"classe": "B", "regiao": "litoral", "clima": "quente", "quintal": false})
	if not kinds.has("rodoviaria"):
		specs.append({"semente": 78, "id": "rodoviaria_teste", "w": 89, "d": 37, "andares": 2, "uso": "rodoviaria", "nome": "Terminal Rodoviário de Teste",
			"classe": "B", "regiao": "litoral", "clima": "quente", "quintal": false})
	var defs := {}
	for spec: Dictionary in specs:
		var t0 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		var ms := Time.get_ticks_msec() - t0
		if def.is_empty():
			fails.append("%s não gerou planta" % spec.get("nome", spec["id"]))
			continue
		_check_plan(def, String(spec["uso"]))
		if verbose:
			print("  %s (%s) %dx%d, %d andares, %d cômodos, %d móveis, %d ms" % [def.get("nome", ""), spec["uso"], spec["w"], spec["d"],
				(def["andares"] as Array).size(), (def["comodos"] as Dictionary).size(), (def.get("mobilia_extra", []) as Array).size(), ms])
		if not defs.has(spec["uso"]):
			defs[spec["uso"]] = def
	_check_use(defs, cv if have_map else null)
	cv.free()
	if fails.is_empty():
		print("terminal_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("terminal_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _map_specs(cv: CostaVerde) -> Array:
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	var out: Array = []
	var seen := {}
	var n: int = cv.data._pred_n
	var arr: PackedInt32Array = cv.data._pred.slice(8, 8 + n * 24).to_int32_array()
	for id in n:
		if (arr[id * 6 + 3] >> 24) & 0xff != WorldCell.K_TERMINAL:
			continue
		var bd: Dictionary = cv.data.building(id)
		var spec := st.spec_for(bd)
		var uso := String(spec["uso"])
		if not uso in ["rodoviaria", "aeroporto"]:
			fails.append("terminal %d virou %s" % [id, uso])
			continue
		var want := "aeroporto" if maxf(float(bd["w"]), float(bd["d"])) >= 150.0 else "rodoviaria"
		if uso != want:
			fails.append("terminal %d (%.0fx%.0f) virou %s" % [id, bd["w"], bd["d"], uso])
		if not st.supported(bd) and not cv.in_handmade_slice(Vector3(bd["x"], 0, bd["z"])):
			fails.append("terminal %d (%.0fx%.0f, %d andares) sem interior" % [id, bd["w"], bd["d"], bd["floors"]])
		if not String(spec.get("nome", "")).contains(String(cv.data.district_info(float(bd["x"]), float(bd["z"])).get("cidade", "?"))):
			fails.append("terminal %d sem o nome da cidade (%s)" % [id, spec.get("nome", "")])
		# um de cada tamanho basta para a planta
		if not seen.has(uso):
			seen[uso] = true
			out.append(spec)
	print("terminais no mapa: %s" % [seen.keys()])
	st.free()
	return out


func _check_plan(def: Dictionary, uso: String) -> void:
	var nm := String(def.get("nome", uso))
	var rooms := {}
	var named_guiche := 0
	var shops := 0
	for ch: String in def["comodos"]:
		var rd: Dictionary = def["comodos"][ch]
		var tp := String(rd.get("tipo", ""))
		rooms[tp] = int(rooms.get(tp, 0)) + 1
		if tp in ["guiche_viacao"] and String(rd.get("empresa", "")) != "":
			named_guiche += 1
		if rd.has("loja"):
			shops += 1
	var objs := {}
	var objs_floor := {}
	for x: Dictionary in def.get("mobilia_extra", []):
		objs[String(x["obj"])] = int(objs.get(String(x["obj"]), 0)) + 1
		objs_floor[int(x.get("andar", 0))] = true
	var want_rooms: Array
	var want_objs: Array
	if uso == "rodoviaria":
		want_rooms = ["saguao_rodoviaria", "guiche_viacao", "sala_embarque_rodoviaria", "banheiro_publico"]
		want_objs = ["balcao_passagens", "portao_embarque", "painel_horarios_onibus", "longarina_aeroporto"]
		if named_guiche < 2:
			fails.append("%s: só %d guichês com nome de viação" % [nm, named_guiche])
	else:
		want_rooms = ["checkin", "inspecao_seguranca", "sala_embarque_aeroporto", "restituicao_bagagem", "sala_vip", "mirante", "centro_operacoes", "policia_federal"]
		want_objs = ["balcao_checkin", "esteira_raio_x", "portao_embarque", "esteira_bagagem", "painel_voos", "carrinho_bagagem"]
	for r: String in want_rooms:
		if not rooms.has(r):
			fails.append("%s: falta %s (tem %s)" % [nm, r, rooms.keys()])
	for o: String in want_objs:
		if not objs.has(o):
			fails.append("%s: falta o móvel %s" % [nm, o])
	if shops < 3:
		fails.append("%s: só %d lojas" % [nm, shops])
	if objs_floor.size() < (def["andares"] as Array).size():
		fails.append("%s: andar sem móvel" % nm)
	if verbose:
		print("    cômodos: %s" % [rooms])
		print("    lojas: %d; portões: %d; check-in: %d" % [shops, objs.get("portao_embarque", 0), objs.get("balcao_checkin", 0)])


func _find(b: Building, idx: WorldIndex, tag: String) -> Dictionary:
	for o: Dictionary in idx.objects:
		if int(o.get("building", -1)) == b.bid and tag in (o.get("tags", []) as Array):
			return o
	return {}


func _check_use(defs: Dictionary, cv: CostaVerde) -> void:
	var idx := WorldIndex.new()
	var hud := FakeHud.new()
	hud.log = toasts
	var g := FakeGame.new()
	g.hud = hud
	g.household = FakeHousehold.new()
	g.crime = FakeCrime.new()
	g.costa = cv
	var pl := FakePlayer.new()
	pl.game = g
	add_child(pl)
	Game.money = 50000
	var built := {}
	for uso: String in defs:
		var bid := idx.buildings.size()
		idx.buildings.append(null)
		var b := BuildingBuilder.build(defs[uso], {"pos": [bid * 500.0, 0.0, 0.0], "rot": 0.0}, bid, idx)
		idx.buildings[bid] = b
		add_child(b)
		built[uso] = b
	for uso: String in built:
		var b: Building = built[uso]
		if TerminalService.mode_of(b) != uso:
			fails.append("%s: o serviço não reconhece o terminal (%s)" % [uso, TerminalService.mode_of(b)])
			continue
		var gate := _find(b, idx, "portao_embarque")
		var desk := _find(b, idx, "guiche_passagem" if uso == "rodoviaria" else "checkin")
		if gate.is_empty() or desk.is_empty():
			fails.append("%s: sem portão ou guichê no índice" % uso)
			continue
		if pl.has_meta(TerminalService.META):
			pl.remove_meta(TerminalService.META)
		var pr := TerminalService.prompt(pl, gate, idx)
		if pr.is_empty() or (pr[1] as Callable).is_valid():
			fails.append("%s: portão deixa embarcar sem passagem (%s)" % [uso, pr])
		pr = TerminalService.prompt(pl, desk, idx)
		if pr.is_empty() or not String(pr[0]).begins_with("E  "):
			fails.append("%s: guichê sem opção (%s)" % [uso, pr])
		var dests := TerminalService.destinations(pl, b)
		if dests.is_empty():
			fails.append("%s: sem destino" % uso)
			continue
		var inmap: Array = dests.filter(func(d: Dictionary) -> bool: return not bool(d.get("fora", false)))
		if verbose:
			print("  %s: %d destinos (%d no mapa)" % [uso, dests.size(), inmap.size()])
		if uso == "aeroporto":
			_check_flight(pl, b, idx, dests[0], g)
		else:
			if cv != null and inmap.is_empty() and TerminalService.map_cities(pl).size() > 1:
				fails.append("rodoviária: nenhuma outra cidade do mapa no guichê")
			_check_bus(pl, b, idx, inmap[0] if not inmap.is_empty() else dests[0], g)
	pl.queue_free()


func _check_bus(pl: FakePlayer, b: Building, idx: WorldIndex, d: Dictionary, g: FakeGame) -> void:
	var m0 := Game.money
	var t := TerminalService.buy(pl, b, "Viação Costa Verde", d, TerminalService.next_departure("rodoviaria", Clock.minutes))
	if t.is_empty() or Game.money >= m0:
		fails.append("rodoviária: a passagem não cobrou (%s)" % [t])
		return
	var gate := _find(b, idx, "portao_embarque")
	var pr := TerminalService.prompt(pl, gate, idx)
	if pr.is_empty() or not (pr[1] as Callable).is_valid():
		fails.append("rodoviária: com passagem o portão não abre (%s)" % [pr])
		return
	var c0 := Clock.minutes
	(pr[1] as Callable).call()
	if Clock.minutes < float(t["saida"]):
		fails.append("rodoviária: embarcou antes da hora")
	if Clock.minutes - c0 < float(t["minutos"]):
		fails.append("rodoviária: a viagem não levou tempo")
	if not bool(t["fora"]) and g.landed == Vector2.INF:
		fails.append("rodoviária: o ônibus não levou a lugar nenhum")
	if bool(t["fora"]) and Clock.minutes - c0 < float(t["dias"]) * 1440.0:
		fails.append("rodoviária: a viagem para fora não passou os dias")
	if pl.has_meta(TerminalService.META):
		fails.append("rodoviária: a passagem continua valendo depois do embarque")


func _check_flight(pl: FakePlayer, b: Building, idx: WorldIndex, d: Dictionary, g: FakeGame) -> void:
	var m0 := Game.money
	var t := TerminalService.buy(pl, b, "Atlântica Linhas Aéreas", d, TerminalService.next_departure("aeroporto", Clock.minutes))
	if t.is_empty() or Game.money >= m0:
		fails.append("aeroporto: o check-in não cobrou")
		return
	var gate := _find(b, idx, "portao_embarque")
	var pr := TerminalService.prompt(pl, gate, idx)
	if pr.is_empty() or (pr[1] as Callable).is_valid():
		fails.append("aeroporto: o portão abre sem raio-x (%s)" % [pr])
	var xray := _find(b, idx, "raio_x")
	if xray.is_empty():
		fails.append("aeroporto: sem raio-x no índice")
		return
	var gun := FakeWeapon.new()
	gun.fire = true
	pl.weapons = ["pistola", "faca"]
	pl.arsenal = {"pistola": gun, "faca": FakeWeapon.new()}
	pr = TerminalService.prompt(pl, xray, idx)
	if pr.is_empty() or not (pr[1] as Callable).is_valid():
		fails.append("aeroporto: raio-x sem opção")
		return
	(pr[1] as Callable).call()
	if "pistola" in pl.weapons:
		fails.append("aeroporto: o raio-x deixou passar a pistola")
	if g.crime.stars < 1:
		fails.append("aeroporto: a arma no raio-x não virou ocorrência")
	if bool(TerminalService.ticket(pl).get("raio_x", false)):
		fails.append("aeroporto: passou no raio-x com a arma")
	(TerminalService.prompt(pl, xray, idx)[1] as Callable).call()
	if not bool(TerminalService.ticket(pl).get("raio_x", false)):
		fails.append("aeroporto: sem arma o raio-x não libera")
	pr = TerminalService.prompt(pl, gate, idx)
	if pr.is_empty() or not (pr[1] as Callable).is_valid():
		fails.append("aeroporto: depois do raio-x o portão não abre (%s)" % [pr])
		return
	var c0 := Clock.minutes
	(pr[1] as Callable).call()
	if Clock.minutes - c0 < float(t["dias"]) * 1440.0:
		fails.append("aeroporto: a viagem não passou os dias")
	if toasts.is_empty() or not String(toasts[-1]).contains(String(t["destino"])):
		fails.append("aeroporto: a volta não avisou (%s)" % [toasts.slice(-1)])
