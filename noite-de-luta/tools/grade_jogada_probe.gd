extends SceneTree
## A briga na grade da luta jogada (`cage_work.gd`): parado não resolve, o braço por dentro e o passo de lado tiram dali,
## quem acompanha segura, e a queda sai quando o quadril está na frente.

const DT := 1.0 / 30.0
const PAIRS := 16
const LIMIT := 20.0

var _fighters: Array[Fighter] = []
var _checks := 0
var _fails := 0


func _check(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error(text)


func _bout(number: int, side: int, boss: int, level: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.play_rules = true
	e.setup(Fighter.from_dict(_fighters[0].to_dict()), Fighter.from_dict(_fighters[1].to_dict()), 3, false, rng)
	e.set_level(level)
	e.begin_round()
	e.set_control(side)
	e.direct_step(DT, Vector2.ZERO, "")
	e.pos = "solto"
	e.space = 0.95 if boss == 0 else -0.95
	e.cage = true
	e._enter_clinch(boss)
	e._pilot.reset_position(e)
	e.tie_owner = boss
	return e


## Joga a grade de um jeito até alguém resolver. `held` é quem joga preso. Devolve o fim e quanto durou.
func _play(number: int, side: int, held: bool, level: int, how: String) -> Dictionary:
	var e := _bout(number, side, 1 - side if held else side, level)
	var start := e.t
	var way := 1.0 if number % 2 == 0 else -1.0
	var past: Array[float] = []
	var now := 0.0
	while e.t - start < LIMIT and e.round_live:
		now += DT
		var w: RefCounted = e._pilot._wall
		_check(absf(w.slide) <= 1.15 and w.press >= 0.0 and w.press <= 1.0 and absf(w.arms) <= 1.0, "Grade fora da escala")
		var axis := Vector2.ZERO
		var act := ""
		past.append(w.slide)
		if held:
			axis.x = 0.3 if how != "parado" else 0.0
			if how == "braco_e_passo":
				axis.y = way * (1.0 if fmod(now, 2.2) < 0.55 else -1.0)
			if e.direct_ready() <= 0.0 and how != "parado" and w.on:
				if how == "forca":
					act = "soltar"
				elif w.margin(e, side) > w.LEAVE + 0.03:
					act = "soltar"
				elif w.arms > -0.7:
					act = "esgrima"
		elif how != "parado":
			# Acompanha com o atraso de uma pessoa.
			axis = Vector2(1.0, (1.0 if side == 0 else -1.0) * clampf(past[maxi(0, past.size() - 9)] * 3.0, -1.0, 1.0))
			if e.direct_ready() <= 0.0 and w.on and w.arms < 0.3:
				act = "esgrima"
		e.direct_step(DT, axis, act)
		if e.pos == "chao":
			return {"end": "queda" if e.top != side else "derrubou", "t": e.t - start}
		if e.pos == "solto":
			return {"end": "solta", "t": e.t - start}
		if e.tie_owner == (side if held else 1 - side):
			return {"end": "inverte", "t": e.t - start}
	return {"end": "ficou", "t": LIMIT}


func _many(held: bool, level: int, how: String) -> Dictionary:
	var out := {"queda": 0, "derrubou": 0, "solta": 0, "inverte": 0, "ficou": 0, "t": 0.0}
	for n in PAIRS:
		var r := _play(500 + n, n / 2 % 2, held, level, how)
		out[r.end] += 1
		out.t += float(r.t) / PAIRS
	print("nível %d · %s · %-13s · saiu %d · inverteu %d · caiu %d · ficou %d · %.1f s" % [level, "preso   " if held else "prendendo", how, out.solta, out.inverte, out.queda, out.ficou, out.t])
	return out


func _shots() -> void:
	var hits := {"cedo": 0, "de_lado": 0, "na_hora": 0}
	for when: String in hits:
		for n in 80:
			var side := n % 2
			var e := _bout(900 + n, side, side, 2)
			var w: RefCounted = e._pilot._wall
			w._begin(e)
			match when:
				"cedo":
					w.press = 0.35
				"de_lado":
					w.press = 0.5
					w.slide = 0.8
				"na_hora":
					w.press = 0.9
					w.arms = 0.6
			e._takedown(side, true, 0, false, "corpo")
			hits[when] += int(e.pos == "chao" and e.top == side)
	print("Queda na grade de 80: cedo %d, com ele saindo de lado %d, na hora %d" % [hits.cedo, hits.de_lado, hits.na_hora])
	_check(hits.na_hora >= hits.cedo + 10 and hits.cedo > hits.de_lado, "A queda sai quando o quadril está na frente")
	_check(hits.de_lado > 0 and hits.na_hora < 72, "Nenhuma queda é garantida nem impossível")


## O mesmo analógico dá o mesmo caminho a 30 e a 120 quadros.
func _rates() -> void:
	for side in 2:
		var ends: Array[Vector2] = []
		for fps in [30, 120]:
			var e := _bout(77, side, 1 - side, 3)
			for k in fps:
				e.direct_step(1.0 / fps, Vector2(0.2, 1.0))
			ends.append(Vector2(e._pilot._wall.slide, e._pilot._wall.press))
		_check(ends[0].distance_to(ends[1]) < 0.03, "Grade igual a 30 e 120 quadros: %s" % [ends])


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 41
	_fighters.append(FighterGenerator.make(w, "M77", 74.0, 26, false, "BRA", "mma"))
	_fighters.append(FighterGenerator.make(w, "M77", 74.0, 26, false, "BRA", "mma"))
	_fighters[1].id = _fighters[0].id + 1
	var idle := {}
	for level in [0, 2, 4]:
		var still := _many(true, level, "parado")
		var push := _many(true, level, "forca")
		var arm := _many(true, level, "braco")
		var both := _many(true, level, "braco_e_passo")
		_check(still.solta + still.inverte == 0, "Parado ninguém sai da grade")
		_check(push.solta + push.inverte <= PAIRS / 4, "Apertar soltar sem preparo não basta")
		_check(arm.solta + arm.inverte > push.solta + push.inverte, "O braço por dentro abre a saída")
		_check(both.solta + both.inverte >= PAIRS / 2 and both.t <= arm.t, "Braço e passo juntos saem antes")
		idle[level] = _many(false, level, "parado")
		var follow := _many(false, level, "acompanha")
		_check(follow.ficou + follow.derrubou >= PAIRS / 2, "Quem acompanha segura")
		_check(idle[level].solta + idle[level].inverte >= PAIRS * 3 / 4, "Encostar e descansar perde a posição")
	_check(idle[4].t < idle[0].t, "Rival de nível alto percebe antes que você descansou")
	_shots()
	_rates()
	var far := _bout(5, 0, 0, 2)
	far.space = 0.0
	far.cage = false
	far.direct_step(0.1, Vector2.ZERO, "")
	_check(not far._pilot._wall.on and not far.direct_state().has("wall"), "Longe da tela vale o clinch de sempre")
	print("Luta na grade · %d verificações · %d falhas" % [_checks, _fails])
	quit(int(_fails > 0))
