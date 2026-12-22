extends Node
## Autódromo, zoológico e hangar (VenuePlan + CivicGen + VenueService). Confere que
##  - o VenuePlan acha o prédio de cada ponto da lista "predios" de uma área e o streamer dá a ele
##    o uso, o nome do lugar e o interior (com um lugar de teste posto no mapa carregado);
##  - cada uso gera planta com o que precisa: boxes com o elevador de carro e o painel de cada
##    equipe, torre com a direção de prova no último andar, arquibancada com lanchonetes embaixo e
##    camarotes em cima, centro médico, bilheteria com guichê e catraca, hospital veterinário com
##    cirurgia, quarentena e cozinha dos animais, hangar com plataforma de manutenção;
##  - o uso funciona: o zoológico fecha às segundas e vende o ingresso; o autódromo vende
##    arquibancada e camarote; o dia de pista só abre de terça a sexta e marca o jogador; o
##    calendário mostra as corridas do fim de semana.
## Uso: godot --headless --path . -- --tool=venue_test [--v]

var fails: Array = []
var toasts: Array = []
var verbose := false

const SPECS := [
	["boxes", 182, 18, 2, "autodromo", ["box_equipe", "sala_telemetria", "hospitalidade", "sala_imprensa"], ["elevador_automotivo", "painel_equipe", "aquecedor_pneus", "monitor_telemetria"]],
	["torre_controle", 16, 16, 5, "autodromo", ["direcao_prova", "sala_cronometragem", "recepcao"], ["mesa_direcao_prova", "painel_cronometragem"]],
	["torre_controle", 16, 16, 6, "aeroporto", ["cabine_controle_aereo", "controle_aproximacao", "sala_meteorologia"], ["monitor_telemetria"]],
	["arquibancada", 242, 26, 3, "autodromo", ["camarote", "enfermaria", "loja"], ["assento_camarote"]],
	["centro_medico", 32, 18, 1, "autodromo", ["sala_emergencia", "raio_x", "recepcao_saude"], []],
	["bilheteria", 26, 14, 1, "zoologico", ["bilheteria", "loja_lembrancas"], ["guiche_ingresso", "catraca", "expositor_lembrancas"]],
	["bilheteria", 26, 14, 1, "autodromo", ["bilheteria"], ["guiche_ingresso"]],
	["veterinaria", 42, 22, 2, "zoologico", ["consultorio_veterinario", "centro_cirurgico_veterinario", "quarentena", "cozinha_animais"], ["mesa_exame_veterinaria", "baia_recuperacao", "bancada_preparo_racao"]],
	["recepcao_camping", 14, 10, 1, "camping", ["recepcao_camping"], ["guiche_ingresso", "mapa_parque"]],
	["banheiros_camping", 16, 10, 1, "camping", ["vestiario"], ["chuveiro_box"]],
	["hangar", 72, 52, 1, "aeroporto", ["hangar_manutencao", "oficina_componentes"], ["plataforma_manutencao"]],
]


class FakeHud:
	extends RefCounted
	var log: Array
	var root: Node = null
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


class FakeGame:
	extends RefCounted
	var hud: FakeHud
	var household: FakeHousehold


class FakePlayer:
	extends Node3D
	var game: FakeGame
	var velocity := Vector3.ZERO


func _ready() -> void:
	verbose = "--v" in OS.get_cmdline_user_args()
	var cv := CostaVerde.new()
	if cv.data.load_all():
		_check_plan(cv)
	else:
		print("venue_test: sem mapa; só as plantas e o uso")
	var defs: Array = []
	for s: Array in SPECS:
		var spec := {"semente": 91 + defs.size(), "id": "lugar_%s" % s[0], "w": s[1], "d": s[2], "andares": s[3], "uso": s[0],
			"nome": "%s de teste" % s[0], "lugar": s[4], "lugar_nome": "Lugar de Teste", "classe": "B", "regiao": "litoral", "clima": "quente", "quintal": false}
		var t0 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		var ms := Time.get_ticks_msec() - t0
		if def.is_empty():
			fails.append("%s não gerou planta" % s[0])
			continue
		_check_rooms(def, s)
		# o runner do CI é ~1,6x mais lento que a máquina de desenvolvimento
		if ms > 10000:
			fails.append("%s levou %d ms para gerar" % [s[0], ms])
		if verbose:
			print("  %s (%s) %dx%d, %d andares: %d cômodos, %d móveis, %d ms" % [s[0], s[4], s[1], s[2], s[3],
				(def["comodos"] as Dictionary).size(), (def.get("mobilia_extra", []) as Array).size(), ms])
		defs.append([def, s])
	_check_use(defs)
	cv.free()
	if fails.is_empty():
		print("venue_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("venue_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _check_plan(cv: CostaVerde) -> void:
	## Põe um autódromo de teste em volta de três prédios de uma célula com prédios e confere a
	## ligação ponto -> prédio, o nome e o spec do streamer.
	var real: Array = []
	for a: Dictionary in cv.data.meta.get("areas", []):
		if String(a.get("tipo", "")) in VenuePlan.TIPOS:
			real.append(a)
	# lugares de verdade do mapa: todo ponto acha prédio e todo prédio ganha interior
	var rp := VenuePlan.build(cv.data)
	if not real.is_empty():
		for m: Dictionary in rp.missing:
			fails.append("%s: %s em %s sem prédio a menos de %d m" % [m["lugar"], m["uso"], m["c"], int(VenuePlan.REACH)])
		var st0 := InteriorStreamer.new()
		st0.costa = cv
		st0.civic = CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
		st0.commerce = CommercePlan.build(cv.data, st0.civic)
		st0.venues = rp
		for id: int in rp.by_id:
			var e: Dictionary = rp.by_id[id]
			var bd: Dictionary = cv.data.building(id)
			var spec := st0.spec_for(bd)
			var ok := st0.supported(bd)
			if not ok:
				fails.append("%s · %s (%.0fx%.0f, %d andares, tipo %d) sem interior" % [e["lugar_nome"], e["uso"], bd["w"], bd["d"], bd["floors"], bd["kind"]])
			if verbose:
				print("  %s · %s -> prédio %d %.0fx%.0f, %d andares: uso %s%s" % [e["lugar_nome"], e["uso"], id, bd["w"], bd["d"], bd["floors"], spec["uso"],
					(" (%s)" % spec["loja"]) if spec.has("loja") else ""])
		st0.free()
	var picks: Array = []
	for cz in range(-4, 4):
		for cx in range(-4, 4):
			if picks.size() >= 3:
				break
			for b: Dictionary in cv.data.buildings_in_cell(cx, cz):
				if not cv.in_handmade_slice(Vector3(b["x"], 0, b["z"])) and float(b["w"]) < 60.0 and float(b["d"]) < 60.0:
					picks.append(b)
					if picks.size() >= 3:
						break
	if picks.size() < 3:
		print("venue_test: poucos prédios para o lugar de teste")
		return
	var usos := ["boxes", "torre_controle", "bilheteria"]
	var lst: Array = []
	for i in 3:
		lst.append({"uso": usos[i], "c": [float(picks[i]["x"]) + 1.5, float(picks[i]["z"]) - 1.0]})
	lst.append({"uso": "arquibancada", "c": [99999.0, 99999.0]})
	var fake := {"tipo": "autodromo", "c": [float(picks[0]["x"]), float(picks[0]["z"])], "w": 400.0, "d": 300.0, "rot": 0.0, "predios": lst}
	var areas: Array = cv.data.meta.get("areas", [])
	areas.append(fake)
	var plan := VenuePlan.build(cv.data)
	areas.pop_back()
	print("lugares do mapa: %d (de teste: 1); %d prédios ligados, %d pontos sem prédio, %d ms" % [real.size(), plan.by_id.size(), plan.missing.size(), plan.ms])
	for i in 3:
		var id := int(picks[i]["id"])
		var e := plan.info(id)
		if e.is_empty() or String(e["uso"]) != usos[i]:
			fails.append("ponto de %s não achou o prédio %d (%s)" % [usos[i], id, e])
			continue
		if not String(e["nome"]).contains(String(e["lugar_nome"])):
			fails.append("%s sem o nome do lugar (%s)" % [usos[i], e["nome"]])
	if plan.missing.size() != 1:
		fails.append("ponto longe de tudo devia ficar sem prédio (%s)" % [plan.missing])
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	st.venues = plan
	for i in 3:
		var bd: Dictionary = cv.data.building(int(picks[i]["id"]))
		if not st.supported(bd):
			fails.append("%s do lugar de teste sem interior (tipo %d, %d andares)" % [usos[i], bd["kind"], bd["floors"]])
		var spec := st.spec_for(bd)
		if String(spec["uso"]) != usos[i] or String(spec.get("lugar", "")) != "autodromo":
			fails.append("streamer deu uso %s / lugar %s para %s" % [spec["uso"], spec.get("lugar", ""), usos[i]])
	st.free()


func _check_rooms(def: Dictionary, s: Array) -> void:
	var rooms := {}
	var teams := {}
	for ch: String in def["comodos"]:
		var rd: Dictionary = def["comodos"][ch]
		rooms[String(rd.get("tipo", ""))] = true
		if String(rd.get("setor", "")) == "equipe":
			teams[String(rd.get("empresa", ""))] = true
	var objs := {}
	var top := {}
	var nfl: int = (def["andares"] as Array).size()
	for x: Dictionary in def.get("mobilia_extra", []):
		objs[String(x["obj"])] = true
		if int(x.get("andar", 0)) == nfl - 1:
			top[String(x["obj"])] = true
	for r: String in s[5]:
		if not rooms.has(r):
			fails.append("%s (%s): falta %s (tem %s)" % [s[0], s[4], r, rooms.keys()])
	for o: String in s[6]:
		if not objs.has(o):
			fails.append("%s (%s): falta o móvel %s" % [s[0], s[4], o])
	if s[0] == "boxes" and teams.size() < 8:
		fails.append("boxes: só %d equipes" % teams.size())
	if s[0] == "torre_controle" and s[4] == "autodromo" and not top.has("mesa_direcao_prova"):
		fails.append("torre: a direção de prova não está no último andar")
	if verbose:
		print("    %s" % [rooms.keys()])


func _find(b: Building, idx: WorldIndex, tag: String) -> Dictionary:
	for o: Dictionary in idx.objects:
		if int(o.get("building", -1)) == b.bid and tag in (o.get("tags", []) as Array):
			return o
	return {}


func _at(wd: int, h: float) -> void:
	## Avança o relógio até o dia da semana e a hora pedidos.
	for _i in 8 * 24:
		if Clock.weekday() == wd and Clock.hour() == int(h):
			return
		Clock.advance(60.0)


func _check_use(defs: Array) -> void:
	var idx := WorldIndex.new()
	var hud := FakeHud.new()
	hud.log = toasts
	var g := FakeGame.new()
	g.hud = hud
	g.household = FakeHousehold.new()
	var pl := FakePlayer.new()
	pl.game = g
	add_child(pl)
	Game.money = 50000
	var by := {}
	for d: Array in defs:
		var bid := idx.buildings.size()
		idx.buildings.append(null)
		var b := BuildingBuilder.build(d[0], {"pos": [bid * 400.0, 0.0, 0.0], "rot": 0.0}, bid, idx)
		idx.buildings[bid] = b
		add_child(b)
		by["%s|%s" % [d[1][0], d[1][4]]] = b
	# zoológico: fecha segunda, abre terça de manhã
	var zb: Building = by.get("bilheteria|zoologico")
	if zb:
		var gq := _find(zb, idx, "bilheteria")
		if gq.is_empty():
			fails.append("zoológico: guichê fora do índice")
		else:
			_at(1, 11)
			var pr := VenueService.prompt(pl, gq, idx)
			if pr.is_empty() or (pr[1] as Callable).is_valid():
				fails.append("zoológico abre na segunda (%s)" % [pr])
			_at(2, 11)
			pr = VenueService.prompt(pl, gq, idx)
			if pr.is_empty() or not (pr[1] as Callable).is_valid():
				fails.append("zoológico não vende na terça (%s)" % [pr])
			else:
				var m0 := Game.money
				(pr[1] as Callable).call()
				if Game.money >= m0 or not VenueService.has_ticket(pl, "zoologico"):
					fails.append("zoológico: o ingresso não cobrou ou não ficou com o jogador")
		var mp := _find(zb, idx, "mapa_parque")
		if not mp.is_empty():
			(VenueService.prompt(pl, mp, idx)[1] as Callable).call()
			if not String(toasts[-1]).contains("Onças"):
				fails.append("mapa do parque sem a alimentação (%s)" % toasts[-1])
	# autódromo: ingresso de sábado com a corrida do dia
	var ab: Building = by.get("bilheteria|autodromo")
	if ab:
		var gq2 := _find(ab, idx, "bilheteria")
		_at(6, 10)
		var pr2 := VenueService.prompt(pl, gq2, idx)
		if pr2.is_empty() or not String(pr2[0]).contains("autódromo"):
			fails.append("autódromo: bilheteria sem opção (%s)" % [pr2])
		if not VenueService.buy_ticket(pl, "autodromo", "camarote") or not String(toasts[-1]).contains("Turismo"):
			fails.append("autódromo: camarote de sábado sem a corrida (%s)" % toasts.slice(-1))
	# dia de pista: sábado fechado, quarta aberto
	var bx: Building = by.get("boxes|autodromo")
	if bx:
		var pe := _find(bx, idx, "dia_de_pista")
		if pe.is_empty():
			fails.append("boxes: painel da equipe fora do índice")
		else:
			_at(6, 11)
			var p3 := VenueService.prompt(pl, pe, idx)
			if p3.is_empty() or (p3[1] as Callable).is_valid():
				fails.append("dia de pista abre no sábado (%s)" % [p3])
			_at(3, 10)
			p3 = VenueService.prompt(pl, pe, idx)
			if p3.is_empty() or not (p3[1] as Callable).is_valid():
				fails.append("dia de pista fechado na quarta (%s)" % [p3])
			else:
				(p3[1] as Callable).call()
				if not VenueService.has_track_day(pl):
					fails.append("dia de pista não marcou o jogador")
				if not String(p3[0]).contains(String(bx.def["comodos"][String(pe["room"])].get("empresa", "?"))):
					fails.append("painel do box sem o nome da equipe (%s)" % p3[0])
				Clock.advance(24 * 60.0)
				if VenueService.has_track_day(pl):
					fails.append("dia de pista vale no dia seguinte")
	var tw: Building = by.get("torre_controle|autodromo")
	if tw:
		var md := _find(tw, idx, "direcao_prova")
		if md.is_empty():
			fails.append("torre: mesa da direção de prova fora do índice")
		else:
			(VenueService.prompt(pl, md, idx)[1] as Callable).call()
			if String(toasts[-1]).count("\n") < 3:
				fails.append("calendário curto demais: %s" % toasts[-1])
			elif verbose:
				print(toasts[-1])
	var cb: Building = by.get("recepcao_camping|camping")
	if cb:
		var gc := _find(cb, idx, "bilheteria")
		_at(4, 9)
		var pc := VenueService.prompt(pl, gc, idx) if not gc.is_empty() else []
		if pc.is_empty() or not (pc[1] as Callable).is_valid() or not String(pc[0]).contains("camping"):
			fails.append("camping: a recepção não vende a diária (%s)" % [pc])
		else:
			(pc[1] as Callable).call()
			if not VenueService.has_ticket(pl, "camping"):
				fails.append("camping: diária não ficou com o jogador")
		var mt := _find(cb, idx, "mapa_parque")
		if not mt.is_empty():
			(VenueService.prompt(pl, mt, idx)[1] as Callable).call()
			if not String(toasts[-1]).contains("Trilha"):
				fails.append("camping: mapa sem as trilhas (%s)" % toasts[-1])
	pl.queue_free()
