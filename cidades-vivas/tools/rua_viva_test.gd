extends Node
## godot --headless --path . -- --tool=rua_viva_test [--partida]
## Exercita o diretor com os mesmos dados das praças e uma venda por E.

class Coast:
	extends CostaVerde
	func bed_height(_x: float, _z: float) -> float:
		return 1.5

class TestPanel:
	extends Node
	func toast(_text: String, _type: String) -> void:
		pass

class Place:
	extends Node
	var player := Player.new()
	var life := LifeSystem.new()
	var camera := CameraRig.new()
	var npcs := NpcManager.new()
	var coast := Coast.new()
	var costa: CostaVerde
	var daily := preload("res://scripts/play/daily_life.gd").new()
	var director := preload("res://scripts/world/city_director.gd").new()
	var region: RegionSim
	var built := true
	var hud := TestPanel.new()

	func start() -> void:
		for component in [player, life, camera, npcs, coast, daily, director, hud]:
			component.process_mode = PROCESS_MODE_DISABLED
			add_child(component)
		costa = coast
		costa.data.meta = DB._read("world/mundo.json", {})
		costa.data._index_areas()
		daily.setup(self)
		director.setup(self)
		daily.market = director.market
		var start := Vector3(380.5, 1.5, -540.0)
		costa.cells[CostaVerde.cell_of(start)] = CostaVerde.Cell.new()
		player.global_position = start

var game: Node
var failures := 0
var count := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FALHA · ", label)


func _run() -> void:
	if "--partida" in OS.get_cmdline_user_args():
		game = load("res://scripts/game_root.gd").new()
		add_child(game)
		Weather.current.force_stable("sol")
	else:
		game = Place.new()
		add_child(game)
		game.start()
	var at: Vector3 = game.player.global_position
	Clock.minutes = 420.0
	var director = game.director
	var plaza = director.plaza
	director._process(0.4)
	_check(plaza.roosting(), "bando inicial em Porto Aurora")
	_check(plaza._parts.size() == 6, "malhas compartilhadas")
	Bus.noise.emit(at + Vector3.RIGHT * 180.0, 28.0, "buzina", null)
	_check(plaza.roosting(), "buzina distante")
	Bus.noise.emit(at, 28.0, "buzina", null)
	_check(plaza.flight == 0.0, "buzina na praça")
	for i in 24:
		plaza.step(0.10, at, Vector2.ZERO)
	if not plaza._parts.is_empty():
		var first: Vector3 = plaza.bird_positions[0]
		_check(first.y > 2.0, "decolagem")
	for i in 177:
		plaza.step(0.1, at, Vector2.ZERO)
	_check(plaza.roosting(), "pouso do bando")
	game.player.global_position = plaza.flock_center
	director._process(0.4)
	_check(plaza.takeoffs == 2, "susto pelos passos")
	game.player.global_position = at
	plaza.refresh(12.0, 0.7, 5.0, 0.8)
	_check(not plaza._parts[0].visible, "chuva forte")
	plaza.refresh(20.0, 0.0, 2.0, 0.65)
	plaza.step(0.1, at, Vector2.ZERO)
	_check(plaza._motes and plaza._motes.visible and plaza._motes.multimesh.visible_instance_count != 0, "vagalumes depois da chuva")
	plaza.refresh(20.0, 0.0, 8.0, 0.65)
	_check(not plaza._motes.visible, "vagalumes ao vento")
	game.camera.indoor = true
	director._process(0.4)
	_check(not plaza.visible, "sem animais dentro de prédios")
	game.camera.indoor = false
	director._process(0.4)
	var f := Vector3(342.9, 0, -658.5)
	var area: Dictionary = director._nearest(f)
	_check(not area.is_empty(), "chafariz da praça vizinha")
	if not area.is_empty():
		plaza.settle(game.costa, area)
		plaza.refresh(12.0, 0.0, 2.0, 0.0)
		plaza.step(0.1, at, Vector2(1, 1))
		_check(plaza._water.visible, "chafariz em funcionamento")
		plaza.refresh(12.0, 0.5, 18.0, 1.0)
		_check(not plaza._water.visible, "vento forte corta a bomba")
		plaza.refresh(0.0, 0.0, 0.0, 0.0)
		_check(not plaza._water.visible, "chafariz de madrugada")
	for i in 3:
		var clip: AudioStreamWAV = plaza.sound(i)
		_check(clip.data.size() > 0 and clip.get_length() > 0, "sons de proximidade")
	_sales(at)
	print("Rua viva · %d verificações, %d falhas" % [count, failures])
	get_tree().quit(int(failures > 0))


func _actor(id: int, at: Vector3, kind: String) -> Person:
	var body := NpcBody.new()
	body.process_mode = PROCESS_MODE_DISABLED
	var p := Person.new()
	p.id = id
	p.pos = at
	p.on_screen = true
	p.state = Person.ACT
	p.goal = {"act": "lugar", "faz": kind}
	body.person = p
	game.npcs.add_child(body)
	body.global_position = at
	game.npcs.bodies[id] = body
	return p


func _sales(at: Vector3) -> void:
	var market = game.director.market
	for profile in market.cfg.bancas:
		_check(market._make_tray(profile).get_surface_count() == 1, "tabuleiro em uma chamada")
	var seller := _actor(91008923, at + Vector3.RIGHT, "vender")
	market.update(0.0)
	_check(market.near == seller and not game.daily.prompt().is_empty(), "venda disponível a pé")
	Game.money = 0
	game.daily.interact()
	_check(seller.money == 0 and market.sales == 0, "sem saldo")
	Game.money = 350
	game.daily.interact()
	_check(seller.money > 0 and Game.money + seller.money == 350 and game.daily.metabolism.body.kcal > 0, "preço e consumo")
	game.daily.interact()
	_check(market.sales == 1, "sem compra repetida")
	Clock.advance(10.0)
	var client := _actor(91008924, at + Vector3.BACK, "praca")
	client.money = 40
	client.needs.fome = 0.1
	seller.line_t = 0.0
	market.update(0.0)
	_check(market.sales == 2 and client.money < 40 and client.needs.fome > 0.1, "morador compra lanche")
	_check(not client.memory.is_empty() and not seller.memory.is_empty(), "memória do encontro")
	market.update(0.8)
	_check(game.daily.prompt() == "" and market._set.is_empty(), "fecha na chuva")
	market.update(0.0)
	seller.state = Person.FLEE
	_check(game.daily.prompt() == "", "não vende em fuga")
