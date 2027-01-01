extends SceneTree
## godot --headless --path . --script res://tools/angulos_luta_probe.gd
## Mesmo direto em três defesas. Preparação armada a 200 ms do toque,
## controle do defensor via direct_step. Nenhum resultado é injetado.
const Pad := preload("res://scripts/ui/components/play_pad.gd")
var _a: Fighter
var _b: Fighter
var _checks := 0
var _bad := 0


func _check(ok: bool, why: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		push_error(why)


func _fight(seed_v: int, side: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e._pilot._decide[1 - side] = 20.0
	e._pilot._read_at = 20.0
	return e


func _straight(seed_v: int, side: int, action: String, hz: int) -> Dictionary:
	var e := _fight(seed_v, side)
	var p := e._pilot
	p._preparing = "direto"
	p._winds = 0.20
	for n in roundi(0.30 * hz):
		var away := action == "esquiva" and n < hz / 10
		e.direct_step(1.0 / hz, Vector2.DOWN if away else Vector2.ZERO, action if n == 0 or action == "guarda" else "")
	var beat: Dictionary = e.beats.back()
	_check(beat.get("k") == "direto" and e.s[1 - side].total.sig_att == 1, "Direto único")
	return {"hit": beat.get("hit", false), "def": beat.get("def", ""), "impact": beat.get("impact_kind", ""),
		"cool": p._cool[1 - side], "yaw": absf(p._step.floor_turn.x), "gas": e.s[1 - side].st}


func _paired(side: int) -> void:
	var hits := 0
	var slips := 0
	var blocks := 0
	var first := -1
	for n in range(801, 865):
		var a := _straight(n, side, "", 30)
		var b := _straight(n, side, "esquiva", 30)
		var c := _straight(n, side, "guarda", 30)
		hits += int(a.hit)
		slips += int(b.def == "slip" and b.impact == "miss")
		blocks += int(c.def == "block" and c.impact == "block")
		if first < 0 and a.hit and b.def == "slip" and c.def == "block":
			first = n
			_check(b.cool > a.cool and b.gas < a.gas, "Errar deixa a mão ocupada e cobra fôlego")
			_check(b.yaw > 0.15 and is_zero_approx(a.yaw), "A esquiva saiu do eixo")
			_check(a == _straight(n, side, "", 60) and b == _straight(n, side, "esquiva", 60)
					and c == _straight(n, side, "guarda", 60), "Mesmos resultados a 30/60 Hz")
	_check(first > 0 and slips > hits and blocks >= 20, "O mesmo direto acerta, erra por ângulo e para no bloqueio")
	print("Canto ", side, " | 64 trios | acertos sem defesa ", hits, " | desvios ", slips, " | bloqueios ", blocks, " | primeira semente dos três resultados ", first)


func _pressure(side: int, close_route: bool) -> FightEngine:
	var e := _fight(39, side)
	e.space = e._edge(side, 0.95)
	e.cage = true
	e._pilot._pivot_goal = e._edge(side, 0.64)
	e._pilot._goal = 1
	for tick in 26:
		e.direct_step(1.0 / 30.0, Vector2(1.0, 0.68) if close_route else Vector2.RIGHT)
		var state := e.direct_state()
		for at: Vector2 in [state.floor_a, state.floor_b]:
			_check(at.is_finite() and maxf(maxf(absf(at.x), absf(at.y)), (absf(at.x) + absf(at.y)) / sqrt(2.0)) <= 3.5501, "Atleta dentro dos oito painéis")
	return e


func _buttons(side: int) -> void:
	for hz in [30, 60]:
		var e := _fight(61, side)
		var pad := Pad.new()
		pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
		pad.size = Vector2(720, 1560)
		pad.setup(e, true)
		pad._device = Pad.Device.TOUCH
		for shape: Vector2 in [Vector2(720, 1560), Vector2(1280, 720)]:
			pad.size = shape
			for scale in 3:
				for height in 3:
					AppSettings.pad_size = scale
					AppSettings.pad_position = height
					pad._layout()
					var centers: Array = []
					var valid := true
					for spot: Dictionary in pad._spots.values():
						var center: Vector2 = spot.at
						var r: float = spot.r
						valid = valid and center.x >= r and center.y >= r and center.x + r <= shape.x and center.y + r <= shape.y
						for other: Dictionary in centers:
							valid = valid and center.distance_to(other.at) >= r + float(other.r)
						centers.append(spot)
					_check(valid, "Alvos de toque sem sobreposição %s / %d / %d" % [shape, scale, height])
		pad._touch(1, pad._spots.le.at + Vector2.RIGHT * 31.0, true)
		pad._touch(2, pad._spots.r1.at, true)
		_check(pad.take_action() == "guarda" and pad.direction().length() > 0.0, "Andar protegido com dois dedos")
		pad._drag(2, pad._spots.norte.at)
		var a := pad.take_action()
		_check(e.STRIKES.has(a) and pad.take_action().is_empty(), "Deslizar da defesa dispara um só golpe")
		pad._touch(1, Vector2.ZERO, false)
		pad._touch(2, Vector2.ZERO, false)
		var frames := 0
		while frames < 5 and e.s[side].total.sig_att == 0:
			e.direct_step(1.0 / hz, pad.direction(), a if frames == 0 else "")
			if frames == 0:
				_check(e.direct_command == a, "O sinal de aceite fica visível no primeiro quadro")
			frames += 1
		_check(frames == hz / 30, "Resposta no primeiro passo fixo")
		print("Canto ", side, " | ", hz, " Hz | comando até o lance: ", frames, " quadro(s)")
		e.direct_step(e.direct_ready() - 0.14, Vector2.ZERO)
		e.direct_step(1.0 / hz, Vector2.ZERO, "jab")
		_check(e._pilot._queued == "jab", "Um toque na recuperação fica na fila")
		pad.clear_input()
		_check(e._pilot._queued == "" and e.direct_command.is_empty(), "A pausa cancela comandos em espera")
		e.direct_step(1.0 / hz, Vector2.ZERO, "jab")
		e._pilot.reset_position(e)
		_check(e._pilot._queued == "", "A transição cancela o toque")
		pad.free()


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 18
	_a = FighterGenerator.make(world, "M77", 74.0, 25, false, "BRA", "boxe")
	_b = FighterGenerator.make(world, "M77", 74.0, 25, false, "USA", "wrestling")
	for side in 2:
		_paired(side)
		var line := _pressure(side, false)
		var cut := _pressure(side, true)
		_check(cut._pilot._step.cut[side] > 0.5, "Passo diagonal ocupou o corredor")
		_check(absf(cut.space) > absf(line.space), "O corte manteve mais pressão que o avanço em linha")
		_check(cut._pilot._striking.angle_bonus(cut, side, "gancho") > cut._pilot._striking.angle_bonus(cut, side, "direto"), "Gancho fecha melhor a saída")
		print("Grade | linha %.3f | corte %.3f" % [absf(line.space), absf(cut.space)])
		var plane: Vector2 = cut.direct_state().floor_turn
		cut.set_control(1 - side)
		_check(plane == cut.direct_state().floor_turn, "Trocar o controle preserva o piso")
		var mid := _fight(440, side)
		mid.direct_step(1.0 / 30.0, Vector2.ZERO)
		mid.lane = mid._edge(side, 1.0)
		mid.direct_step(1.0 / 30.0, Vector2.DOWN, "esquiva")
		_check(mid._pilot._step.path == Vector2.DOWN, "Um giro ao centro não encontra grade fictícia")
		_buttons(side)
	print("Ângulos, apoio e toque | ", _checks, " verificações | falhas ", _bad)
	quit(1 if _bad else 0)
