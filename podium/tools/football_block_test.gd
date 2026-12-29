extends Node
## Contatos em coordenadas relativas. O mesmo lance deve chegar ao mesmo
## ponto de contato em diferentes frequências de simulação e de desenho.
const Block := preload("res://scripts/sports/football_block.gd")
const Read := preload("res://scripts/sports/football_read.gd")
var checks := 0
var errors := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func _ready() -> void:
	for hz: int in [20, 30, 60, 120, 240]:
		_crossing(hz)
	var ball := Vector3(0.0, 1.2, 0.31)
	var away := Vector3(0, 0, 0.45)
	_check(not Block.sweep(ball, away, 1.8, 0.0, 0.11, 0.0).is_finite(), "bola afastando-se")
	_check(not Block.sweep(Vector3(0.0, 2.07, 0.3), -away, 1.8, 0.0, 0.11, 1.0).is_finite(), "acima da cabeça")
	_check(Block.sweep(Vector3(0.0, 1.78, 0.3), -away, 1.8, 0.0, 0.11, 1.0).is_finite(), "desvio de cabeça")
	ball = Vector3(0.35, 0.19, 0.30)
	_check(Block.sweep(ball, -away, 1.8, 0.0, 0.11, 1.0).is_finite(), "passagem rente à chuteira")
	_check(not Block.sweep(ball, -away, 1.8, 0.0, 0.11, 0.0).is_finite(), "sem preparo não estende o pé")
	_check(not Block.sweep(ball, -away, 1.8, PI / 2, 0.11, 1.0).is_finite(), "postura de lado")
	var shot := Vector3(8, -1, -24)
	var dry := Block.rebound(shot, Vector3.ZERO, Vector3.BACK, 0.85, 0.0)
	var wet := Block.rebound(shot, Vector3.ZERO, Vector3.BACK, 0.85, 1.0)
	_check(dry.z > 0.0 and dry.length() < shot.length(), "rebote dissipa energia")
	_check(wet.x > dry.x and wet.z == dry.z, "deslize na chuva")
	_check(dry.z < Block.rebound(shot, Vector3.ZERO, Vector3.BACK, 0.0, 0.0).z, "bloqueio preparado amortece")
	_read()
	var turf := preload("res://scripts/venue/turf_scars.gd").new()
	var slot := -1
	for i in turf.LIMIT + 1:
		slot = turf.begin(Vector3(i, 0, 0), 6.0, 0.4)
	_check(slot == 0 and turf.multimesh.visible_instance_count == turf.LIMIT, "carrinhos reaproveitam um único lote")
	turf.extend_mark(slot, Vector3(turf.LIMIT, 0, 2))
	_check(turf.starts[slot].x == float(turf.LIMIT), "a marca mais antiga cede lugar à nova")
	turf.reset()
	_check(turf.cursor == 0 and turf.multimesh.visible_instance_count == 0, "sem marcas no confronto seguinte")
	turf.free()
	print("Bloqueios e rebotes · %d verificações · %d falhas" % [checks, errors])
	get_tree().quit(int(errors != 0))


func _crossing(hz: int) -> void:
	var step := Vector3(0, 0, -32.0 / hz)
	var p := Vector3(0, 1.18, 1.01)
	var times := 0
	for i in ceili(hz * 0.09):
		var hit := Block.sweep(p, step, 1.8, 0.0, 0.11, 0.0)
		if hit.is_finite():
			times += 1
			_check(absf(p.z + step.z * hit.w - 0.28) < 0.0001, "ponto a %d Hz" % hz)
			_check(hit.z > 0.999 and hit.w >= 0.0 and hit.w <= 1.0, "normal a %d Hz" % hz)
			break
		p += step
	_check(times == 1, "contato a %d Hz" % hz)


func _read() -> void:
	var game := TeamSport.new()
	game.ev = {"p": {"modalidade": "campo"}}
	game._rules()
	var gk := Mover.new(Athlete.new(), Vector3.ZERO)
	var attacker := Mover.new(Athlete.new(), Vector3(-2.5, 0, -2.7))
	gk.data = {"s": 0, "gk": true}
	attacker.data = {"s": 1, "gk": false, "i": 2}
	game.M = [[gk], [attacker]]
	_check(Read.parry_side(game, gk, -0.05) > 0, "espalma para o lado livre")
	attacker.p.x *= -1.0
	_check(Read.parry_side(game, gk, 0.05) < 0, "inverte com o atacante")
	game.pairs[gk] = attacker
	attacker.data["fora"] = true
	attacker.p = Vector3(0, 0, -0.35)
	_check(Read.parry_side(game, gk, 0.0) == 0.0, "ignora expulso no rebote")
	_check(game._mark(gk) == null and game._pressure(gk) == 0.0, "expulso não marca nem pressiona")
	_check(game._lane(gk, Vector3.FORWARD * 4.0) > 4.0, "expulso não corta o passe")
	_check(game._nearest(1, Vector3.ZERO) == null, "nenhum jogador elegível")
	attacker.data.erase("fora")
	attacker.data["stun"] = 0.0
	attacker.data["deslize"] = {"age": 0.25}
	game.last = gk
	game.bp = Vector3(0.0, 1.2, -0.65)
	game.bv = Vector3.FORWARD * 32.0
	_check(not Block.intercept(game, Vector3(0.0, 1.2, 0.2), 0.026), "carrinho não forma barreira em pé")
	game.HL = 52.5
	game.M[1].push_front(gk)
	gk.p.z = -51.0
	gk.freeze = true
	game.bp = Vector3(0, 1.1, -47)
	game._read_deflection(1, {"read":{"moving":true}, "t":0.42, "to":Vector3(1, 1, -52.5)}, attacker)
	_check(game.shot.has("read") and game.shot.read.moving and game.shot.t == 0.42, "preserva o tempo da defesa após o desvio")
	_check(game.shot.get("scorer") == attacker, "desvio de chute no alvo preserva o autor")
	game._read_deflection(1, {"read":{"moving":true}, "t":0.42, "to":Vector3(6, 1, -52.5)}, attacker)
	_check(not game.shot.has("scorer"), "chute para fora desviado para o gol é contra")
	gk.a.free()
	attacker.a.free()
	game.free()
