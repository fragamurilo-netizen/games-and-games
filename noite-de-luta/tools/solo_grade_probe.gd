extends SceneTree
## godot --headless --path . --script res://tools/solo_grade_probe.gd
## Os dois cantos, entradas de jogo e o mesmo sorteio na ação de saída.
var fighters: Array[Fighter] = []
var errors := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		if errors < 5:
			push_error(label)
		errors += 1


func _bout(side: int, number: int, where: String) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(fighters[0], fighters[1], 1, false, rng, {"capture":true})
	e.begin_round()
	e.play_rules = true
	e.set_control(side)
	e.pos = "chao"
	e.gpos = where
	e.top = 1 - side
	e.space = e._edge(e.top, 0.92)
	e.cage = true
	e._balance_ground(0.0)
	e._pilot._decide[1 - side] = 20.0
	return e


func _sequence(side: int) -> bool:
	var success := [0, 0]
	for trial in 64:
		for prepared in 2:
			var e := _bout(side, 630 + trial, "meia")
			var move := PadMoves.grapple(e, "cima", true, false)
			_check(move == "ponte" and move in e.direct_actions(), "Ponte pelo controle")
			e.direct_step(0.10, Vector2.ZERO, move)
			_check(e.pos == "chao" and e.cage and e.top == 1-side, "Apoiar não levanta sozinho")
			_check(e.beats.back().get("wall", false) and e.direct_opening("levantar") > 0.0, "Preparou as costas na tela")
			e.direct_step(0.93, Vector2.ZERO)
			if prepared == 0:
				e._pilot._grapple.reset()
			e.direct_step(0.10, Vector2.ZERO, PadMoves.left_click(e))
			success[prepared] += int(e.pos != "chao")
			_check(e.direct_opening("levantar") == 0.0, "Tentativa gastou o apoio")
	print("Canto %d · levantou na grade com apoio %d/64, sem apoio %d/64" % [side,success[1],success[0]])
	_check(success[1] > success[0] and success[1] < 64, "Base melhora chance e admite defesa")
	var middle := _bout(side, 359, "guarda")
	middle.cage = false
	middle.space = 0.0
	middle.direct_step(0.10, Vector2.ZERO, "ponte")
	_check(middle.beats.back().get("attempt") == "ponte" and not middle.cage, "Centro sem apoio de grade")
	var wrong := _bout(side, 359, "guarda")
	wrong.space *= -1.0
	wrong.direct_step(0.10, Vector2.ZERO, "ponte")
	_check(not wrong.beats.back().has("wall"), "Não atravessa o rival para sentar na grade")
	var top := _bout(side, 370, "lateral")
	top.set_control(top.top)
	_check("martelo" in top.direct_actions(true), "Braço solto")
	top.direct_step(0.10, Vector2.ZERO, "dominar")
	_check("martelo" not in top.direct_actions(true) and "postura" in top.direct_actions(), "Peito colado exige levantar para martelar")
	_check(PadMoves.button(top, PadMoves.HAND_RIGHT, Vector2.RIGHT, false, false, false) == "soco", "O controle encontra o soco curto")
	var tie := _bout(side, 128, "guarda")
	tie.top = -1
	tie.gpos = ""
	tie._enter_clinch(side)
	tie.space = tie._edge(side, 0.92)
	tie._pilot._grapple.give(tie, side, "esgrima")
	tie.direct_step(0.10, Vector2.ZERO, "dominar")
	_check(tie.beats.back().get("head_inside", false) and tie.direct_opening("corpo") > 0.0, "Braço por dentro e testa preparam queda")
	_check(tie.s[side].total.td == 0, "Apoio da cabeça não pontua")
	var duel := SubDuel.new()
	duel.setup(side, 0.0, 0.5, 0.5, top.rng)
	duel.may_switch = true
	duel.change_hold()
	_check(duel.switches == 0, "Troca exige janela")
	duel.switch_left = 0.95
	duel.change_hold()
	_check(duel.switches == 1 and duel.spent[0] > 0.0 and not duel.can_switch(), "Segunda chave gasta pegada")
	return true


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 157
	for school in ["wrestling", "bjj"]:
		fighters.append(FighterGenerator.make(world, "M77", 72.0, 28, false, "BRA", school))
	for side in 2:
		_check(_sequence(side), "Sequência completa")
	print("Solo e grade · %d falhas" % errors)
	quit(int(errors > 0))
