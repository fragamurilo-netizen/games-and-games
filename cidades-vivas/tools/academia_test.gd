extends Node3D
## godot --headless --path . -- --tool=academia_test [--todas]
## Testa uma semana de dieta, treinos, aparelho, passe e entrada de cada cidade.

const Actions := preload("res://scripts/play/furnishing_actions.gd")
var costa := CostaVerde.new()
var interiors := InteriorStreamer.new()
var player := Player.new()
var daily := preload("res://scripts/play/daily_life.gd").new()
var household := preload("res://scripts/play/household.gd").new()
var hud: Node
var region: RegionSim
var waypoint := Vector3.INF
var last := ""
var checks := 0
var failures := 0
var city := {"index": WorldIndex.new()}


func toast(message: String, _tag: String) -> void:
	last = message


func set_waypoint(v: Vector3) -> void:
	waypoint = v


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha · ", message)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	hud = self
	Clock.paused = true
	Clock.minutes = 420
	player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	player.game = self
	player.looks = DB.characters.protagonista.aparencia.duplicate(true)
	daily.setup(self)
	if costa.data.load_all():
		interiors.costa = costa
		interiors.civic = CivicPlan.of(costa.data, InteriorStreamer.REGIONS)
		_buildings()
		_station()
	else:
		_check(false, "mapa ausente")
	_progression()
	player.free()
	daily.free()
	household.free()
	interiors.free()
	costa.free()
	print("Academias · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _buildings() -> void:
	var cities := {}
	var all := "--todas" in OS.get_cmdline_user_args()
	var first := true
	var n := 0
	var samples := 0
	var count := {}
	for id: int in interiors.civic.by_id:
		var e: Dictionary = interiors.civic.by_id[id]
		if e.uso != "academia":
			continue
		n += 1
		var bd := costa.data.building(id)
		var door := CivicService._door(costa.data, bd)
		_check(interiors.supported(bd) and not costa.data.is_water(door.x, door.z), "acesso de %s" % id)
		if cities.has(e.cidade) and not all:
			continue
		cities[e.cidade] = true
		var plan := InteriorGen.generate(interiors.spec_for(bd))
		var present := {}
		for entry: Dictionary in plan.mobilia_extra:
			present[entry.obj] = true
		_check("academia" in plan.tags and plan.horario == DB.interiors.programas.academia.horario, "expediente")
		_check(present.has("saco_treino") and (present.has("supino") or present.has("rack_agachamento")), "luta e pesos em %s" % id)
		_check(present.has("bebedouro") and present.has("espelho_parede") and present.has("esteira"), "hidratação e cardio em %s" % id)
		for key in present:
			count[key] = int(count.get(key, 0)) + 1
		samples += 1
		if first:
			first = false
			player.global_position = door
			var details: String = daily.text_for("academia")
			_check(details.contains(e.nome) and not daily.action_for("academia").is_empty(), "nome e destino no celular")
			daily.perform("academia")
			_check(waypoint.is_equal_approx(door), "GPS na calçada")
			_enter(plan)
	for region: Dictionary in costa.data.meta.cidades:
		if not region.get("vila", false):
			_check(cities.has(region.nome), "academia em " + region.nome)
	print("Mapa · %d endereços, %d localidades, %d plantas · %s" % [n, cities.size(), samples, count])


func _enter(plan: Dictionary) -> void:
	var idx: WorldIndex = city.index
	var b := BuildingBuilder.build(plan, {"rot": 90, "pos": [5, 2, 4]}, 0, idx)
	add_child(b)
	idx.buildings = [b]
	var bag := {}
	var bench := {}
	for obj: Dictionary in idx.objects:
		if obj.def == "saco_treino":
			bag = obj
		elif obj.def == "supino":
			bench = obj
	_check(not bag.is_empty() and not bench.is_empty(), "montagem do saco e do banco")
	if not bag.is_empty() and not bench.is_empty():
		var body: Dictionary = daily.metabolism.body
		player.global_position = bag.pos + bag.xf.basis.z * 0.96
		var use := CivicService.prompt(player, bag, idx)
		_check(not use.is_empty() and use[1].is_valid(), "alcance do saco")
		if not use.is_empty() and use[1].is_valid():
			Game.money = 0
			var t := Clock.minutes
			use[1].call()
			_check(Clock.minutes == t and player.fighter.practice.is_empty(), "sem cobrança ou treino sem saldo")
			Game.money = 90
			use[1].call()
			_check(Game.money == 90 - int(daily.cfg.academia.diaria) and body.treino > 0, "passe de treino")
			_check(player.fighter.level() > 1 and Clock.minutes > t, "técnica de luta")
			var calories := float(body.treino)
			use[1].call()
			_check(body.treino == calories, "intervalo obrigatório")
			var balance := Game.money
			player.global_position = bench.pos + bench.xf.basis.x * 0.9
			var second := CivicService.prompt(player, bench, idx)
			_check(not second.is_empty() and second[1].is_valid(), "alcance do banco")
			if not second.is_empty() and second[1].is_valid():
				second[1].call()
				_check(Game.money == balance and body.treino > calories, "passe cobre outro exercício")
	b.free()
	city.index = WorldIndex.new()


func _station() -> void:
	var tile := CostaVerde.Cell.new()
	player.global_position = Vector3(12, 0, 11)
	tile.outdoor_gym.append({"def": "ati_remada", "pos": Vector3(12, 0, 12)})
	costa.cells[Vector2i.ZERO] = tile
	Game.money = 0
	daily.restore({})
	_check(daily.prompt().contains("Livre"), "academia pública")
	daily.interact()
	_check(Game.money == 0 and daily.metabolism.body.treino > 0, "sem cobrança na praça")
	player.global_position += Vector3.RIGHT * 5.0
	_check(daily.prompt() == "", "distância ao equipamento")
	costa.cells.clear()


func _advance(minutes: float, sleep: bool = false) -> void:
	player.mode = Player.SLEEP if sleep else Player.FOOT
	Clock.advance(minutes)
	daily.metabolism.update(minutes)


func _progression() -> void:
	Clock.minutes = 21 * 60.0
	daily.restore({})
	var m = daily.metabolism
	var lk := player.looks.duplicate(true)
	var original := Anatomy.derive(lk)
	var strength := float(m.body.forca)
	var weight := float(m.body.peso)
	var routine: Dictionary = DB._read("life/uso_mobilia.json", {}).acoes
	for id: String in ["supino", "pesos", "puxar", "lutar"]:
		Actions._workout(player, routine[id], 90.0)
	for i in 3:
		m.eat("marmita")
	_check(m.body.forca == strength and m.body.proteina > 0, "estímulo aguarda sono")
	_advance(200, true)
	var stored: Dictionary = daily.snapshot()
	_check(m.body.forca == strength and m.body.folego > 0.35 and m.run_factor() > 1.0, "treino aeróbico")
	_check(m.body.peso > weight and player.looks.peso > original.corpo.gordura, "superávit aumenta o peso e a gordura")
	daily.restore(JSON.parse_string(JSON.stringify(stored)))
	_advance(210, true)
	_check(m.body.forca > strength and m.body.grupos.bracos > m.body.grupos.gluteos, "ganho por grupo no sono salvo")
	_check(stored.corpo.forca == strength, "cópia independente")
	_check(player.looks.corpo.m_bracos > original.corpo.m_bracos and player.looks.musculo > strength, "forma muscular HM08")
	var trained := float(m.body.forca)
	var high := float(m.body.peso)
	var fat := float(player.looks.peso)
	_advance(7 * 1440)
	_check(m.body.peso < high and high - m.body.peso <= 1.001 and player.looks.peso < fat, "queda gradual")
	_check(m.body.forca == trained, "descanso de uma semana")
	_advance(30 * 1440)
	_check(m.body.forca < trained and m.body.historico.size() == 30, "perda por inatividade e histórico")
	_check(daily.text_for("academia").contains("de força"), "histórico no celular")
	_check(player.looks.rosto == original.rosto and player.looks.get("blusa") == lk.get("blusa"), "rosto e vestuário")
	var shape := HumanBuilder.build_arrays(player.looks)
	_check(shape.j.mu == player.looks.musculo and shape.j.wt == player.looks.peso, "malha e composição")
	print("Massa %.2f kg → %.2f kg → %.2f kg · força %.3f → %.3f → %.3f" % [weight, high, m.body.peso, strength, trained, m.body.forca])
