extends Node3D
## godot --headless --path . -- --tool=ambientes_test
## Portas em ambas as alas do hotel, expediente noturno e interações com móveis.

class Visitor extends CharacterBody3D:
	var game: Dictionary
	func has_key_for(b: Building, u: String) -> bool:
		return CivicService.has_key(b, u)
	func toast(_text: String, _kind: String) -> void:
		pass

var checks := 0
var failures := 0
var idx := WorldIndex.new()
var visitor := Visitor.new()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha: ", message)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	add_child(visitor)
	Clock.paused = true
	Clock.minutes = 7 * 60
	var metabolism = preload("res://scripts/play/metabolism.gd").new()
	metabolism.cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/cotidiano.json"))
	metabolism.body = {"peso": 70.0, "kcal": 0, "energia": 0.75, "saciedade": 0.7, "hidratacao": 0.4, "gasto": 1.0, "treino": 0.0}
	var house := preload("res://scripts/play/household.gd").new()
	visitor.game = {"daily": {"metabolism": metabolism}, "hud": visitor, "household": house}
	for kind in ["hotel", "pousada"]:
		var def := InteriorGen.generate({"uso": kind, "w": 28, "d": 18, "andares": 3, "semente": 447})
		var b := BuildingBuilder.build(def, {"rot": 90, "pos": [20, 3, 10]}, 0, idx)
		add_child(b)
		idx.buildings = [b]
		_hotel(b)
		if kind == "hotel":
			_actions(b)
		b.free()
		idx = WorldIndex.new()
	house.free()
	visitor.free()
	print("ambientes_test: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _hotel(b: Building) -> void:
	CivicService.on_built(b)
	var secured := {}
	var signs := {}
	for door: Door in b.doors:
		if not door.unit.begins_with("quarto_"):
			continue
		if not door.lockable:
			_check(not door.locked, "banheiro livre")
			continue
		var side := door.swing_sign
		signs[side] = true
		secured[door.unit] = true
		var outer := door.to_global(Vector3(0, 0, -side * 0.82))
		var inner := door.to_global(Vector3(0, 0, side * 0.82))
		_check(door.locked and b.locate(inner).unit == door.unit, "tranca no quarto %s" % door.unit)
		_check(door._leaf_pivot.has_node("numero_quarto"), "identificação no corredor")
		visitor.global_position = outer
		_check(not door.allowed(visitor), "corredor sem chave")
		CivicService.rentals[b.def.id] = {"unit": door.unit, "ate": Clock.minutes + 1.0}
		_check(door.allowed(visitor), "hóspede com chave")
		CivicService.rentals[b.def.id].ate = Clock.minutes - 1
		visitor.global_position = inner
		door._on_enter(visitor)
		_check(visitor.get_collision_exceptions().has(door._blocker), "saída com diária vencida")
		door._on_exit(visitor)
		visitor.global_position = outer
		_check(not door.allowed(visitor) and not visitor.get_collision_exceptions().has(door._blocker), "sem retorno após vencimento")
	for room: Dictionary in b.def.comodos.values():
		var unit := String(room.get("unidade", ""))
		if unit.begins_with("quarto_"):
			_check(secured.has(unit), "acesso protegido em %s" % unit)
	_check(signs.size() == 2, "duas alas")


func _actions(b: Building) -> void:
	visitor.global_position = b.entrance_inside
	var at := b.locate(visitor.global_position)
	_check(at.inside, "entrada do hotel")
	var body: Dictionary = visitor.game.daily.metabolism.body
	for id in ["filtro_barro", "esteira", "cafeteira", "buffet_cafe", "livro_aberto"]:
		var n := idx.add_object(id, visitor.global_transform, b, at.unit, at.room, at.floor, 0, null)
		var obj: Dictionary = idx.objects[n]
		var prompt := CivicService.prompt(visitor, obj, idx)
		_check(not prompt.is_empty() and prompt[1].is_valid(), "ação em %s" % id)
		if prompt.is_empty() or not prompt[1].is_valid():
			continue
		Game.money = 100
		var time := Clock.minutes
		body.energia = 0.65
		var before := body.duplicate()
		visitor.global_position = b.entrance_world
		prompt[1].call()
		_check(Game.money == 100 and time == Clock.minutes, "ação antiga fora do prédio")
		visitor.global_position = b.entrance_inside
		if not obj.slots.is_empty():
			for slot: Dictionary in obj.slots:
				slot.user = 12
			prompt[1].call()
			_check(Clock.minutes == time, "equipamento em uso")
			for slot: Dictionary in obj.slots:
				slot.user = -1
		if id == "cafeteira":
			Game.money = 0
			prompt[1].call()
			_check(Clock.minutes == time and body.kcal == before.kcal, "sem saldo")
			Game.money = 100
		prompt[1].call()
		_check(Clock.minutes > time, "duração de %s" % id)
		match id:
			"filtro_barro":
				_check(body.hidratacao > before.hidratacao, "hidratação")
			"esteira":
				_check(body.treino > 0 and body.energia < before.energia, "gasto do treino")
			"cafeteira", "buffet_cafe":
				_check(body.kcal > before.kcal and Game.money < 100, "consumo e extrato")
			"livro_aberto":
				_check(body.energia > before.energia, "pausa para leitura")
	b.hours = [18, 2]
	b.days = [6]
	_check(b.is_open_at(1, 0) and not b.is_open_at(1, 6) and not b.is_open_at(2, 0), "virada de sábado para domingo")
