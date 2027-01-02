extends "res://tools/direct_striking_probe.gd"
## godot --headless --script res://tools/boxe_jogo_probe.gd
## O boxe da luta jogada: o soco no analógico direito, os traços no toque, a cabeça que segue o
## polegar, o empurrão que abre espaço e a mão carregada pela esquiva. Nos dois cantos e nas duas bases.
const Console := preload("res://scripts/ui/components/play_pad.gd")
const Panel2 := preload("res://scripts/ui/components/fight_pad.gd")
const Steps := preload("res://scripts/systems/direct_footwork.gd")
const DT := 1.0 / 30.0
## Ângulo na tela, a partir do alto: mão e linha.
const COMPASS := [[-30.0, 0, "reto"], [30.0, 1, "reto"], [-90.0, 0, "arco"], [90.0, 1, "arco"], [-150.0, 0, "sobe"], [150.0, 1, "sobe"],
	[-58.0, 0, "reto"], [66.0, 1, "arco"], [-114.0, 0, "arco"], [122.0, 1, "sobe"]]


func _stand(number: int, side: int, apart := 1.30) -> FightEngine:
	var e := _fight(number, side)
	e.play_rules = true
	e._pilot.distance = apart
	e.dist = roundi(apart)
	e._pilot._decide[1 - side] = 30.0
	return e


func _console(e: FightEngine) -> Console:
	var pad := Console.new()
	root.add_child(pad)
	pad.set_process(false)
	pad.setup(e, true)
	pad.sync(e, "4:59", true, false, 0.0)
	return pad


func _axis(pad: Control, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	pad.handle(ev)


func _stick(pad: Control, right: bool, v: Vector2) -> void:
	# Os dois eixos chegam em eventos separados. Solta antes, como o polegar.
	var x := JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X
	var y := JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y
	pad._sticks[1 if right else 0] = Vector2(v.x, pad._sticks[1 if right else 0].y)
	_axis(pad, x, v.x)
	_axis(pad, y, v.y)


func _button(pad: Control, button: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = down
	pad.handle(ev)


## Um risco do polegar direito: vai à borda no ângulo pedido e volta.
func _cut(pad: Control, degrees: float) -> String:
	var v := Vector2.UP.rotated(deg_to_rad(degrees))
	pad._sticks[1] = v
	pad._read(0.0)
	var action: String = pad.take_action()
	pad._sticks[1] = Vector2.ZERO
	pad._read(0.05)
	return action


func _hand_of(kind: String, stance: int) -> int:
	return 0 if (FightEngine.Pilot.Striking.family(kind) in PadMoves.FRONT or kind in PadMoves.FRONT) == (stance == 0) else 1


func _line_of(kind: String) -> String:
	var base: String = FightEngine.Pilot.Striking.family(kind)
	for k: String in [kind, base]:
		if k.begins_with("jab") or k.begins_with("direto"):
			return "reto"
		if k.begins_with("uppercut") or k in ["soco_bolo", "soco_cintura", "gancho_interno"]:
			return "sobe"
		if k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand"):
			return "arco"
	return ""


func _angles() -> void:
	var seen := {}
	for side in 2:
		for stance in 2:
			for apart: float in [0.4, 1.1, 1.9]:
				var e := _stand(700 + side, side, apart)
				e.plans[side].base = stance + 1
				var pad := _console(e)
				_expect(pad.boxing(), "Em pé, o analógico direito soca")
				for row: Array in COMPASS:
					pad._hand_time = 0.0
					var kind := _cut(pad, row[0])
					seen[kind] = true
					_expect(e.STRIKES.has(FightEngine.Pilot.Striking.family(kind)), "Soco conhecido: " + kind)
					_expect(_hand_of(kind, stance) == row[1], "Mão do ângulo %d na base %d: %s" % [row[0], stance, kind])
					_expect(_line_of(kind) == row[2], "Linha do ângulo %d: %s" % [row[0], kind])
				# Reto para cima, a da frente abre e as mãos se alternam.
				pad._hand_time = 0.0
				var last := -1
				for n in 4:
					var kind := _cut(pad, 0.0)
					var hand := _hand_of(kind, stance)
					_expect(hand == (0 if stance == 0 else 1) if n == 0 else hand != last, "Um, dois, três: %s" % kind)
					last = hand
				# Corpo, força e passo mudam o soco sem mudar a mão.
				for mode: String in ["l2", "l1", "passo"]:
					for row: Array in COMPASS.slice(0, 6):
						pad._hand_time = 0.0
						pad._down.clear()
						pad._stepping = 0.0
						if mode == "passo":
							pad._stepping = 0.4
						else:
							pad._down[mode] = true
						var kind := _cut(pad, row[0])
						seen[kind] = true
						_expect(_hand_of(kind, stance) == row[1], "%s mantém a mão: %s" % [mode, kind])
						if mode == "l2":
							_expect(String(e.STRIKES[FightEngine.Pilot.Striking.family(kind)].zone) == "body", "L2 mira o corpo: " + kind)
				pad._down.clear()
				pad.free()
	_expect(seen.size() >= 24, "Repertório de boxe no analógico: %d" % seen.size())
	print("Analógico direito · %d socos diferentes por ângulo, distância, passo e alvo" % seen.size())


## Os quatro botões ficam com o resto da luta em pé.
func _grips() -> void:
	for side in 2:
		var e := _stand(720, side)
		var pad := _console(e)
		for row: Array in [[JOY_BUTTON_X, [], "clinch"], [JOY_BUTTON_X, ["l1"], "empurrar"], [JOY_BUTTON_Y, [], "queda"], [JOY_BUTTON_A, ["r2"], "checar"],
				[JOY_BUTTON_B, ["r1"], "agarrar"], [JOY_BUTTON_Y, ["r1", "r2"], "finta_queda"], [JOY_BUTTON_X, ["r1", "r2"], "finta"]]:
			pad._down.clear()
			for held: String in row[1]:
				pad._down[held] = true
			_button(pad, row[0], true)
			_expect(pad.take_action() == row[2], "Botão %s com %s" % [row[0], row[1]])
			_button(pad, row[0], false)
		pad._down.clear()
		e._pilot._preparing = "queda"
		e._pilot._winds = 0.3
		_button(pad, JOY_BUTTON_Y, true)
		_expect(pad.take_action() == "sprawl", "Com o rival nas pernas, o botão da queda defende")
		_button(pad, JOY_BUTTON_Y, false)
		e._pilot._preparing = ""
		for leg: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B]:
			_button(pad, leg, true)
			_expect(pad.take_action().begins_with("chute") or e._pilot.distance > 1.6, "As pernas continuam chutando")
			_button(pad, leg, false)
		pad._down = {"l2": true, "r2": true}
		_expect(pad.anchored(), "L2 e R2 trancam a base")
		pad._down.clear()
		# No clinch e no chão o analógico direito volta a agarrar, sem trocar opção nenhuma.
		e._enter_clinch(side)
		pad.sync(e, "4:58", true, false, 0.0)
		_expect(not pad.boxing(), "Agarrado, o analógico direito disputa a pegada")
		pad._sticks[1] = Vector2(1.0 if side == 0 else -1.0, 0.0)
		pad._read(0.0)
		_expect(pad.take_action() in ["queda", "dominar"], "Frente no clinch")
		pad.free()
		AppSettings.pad_right = "agarrar"
		e = _stand(721, side)
		pad = _console(e)
		pad._sticks[1] = Vector2(1.0 if side == 0 else -1.0, 0.0)
		pad._read(0.0)
		_expect(pad.take_action() == "clinch", "Com a opção Agarrar nada muda")
		pad._sticks[1] = Vector2.ZERO
		pad._read(0.05)
		pad._down["l1"] = true
		pad._sticks[1] = Vector2(1.0 if side == 0 else -1.0, 0.0)
		pad._read(0.0)
		_expect(pad.take_action() == "empurrar", "L1 e o analógico para a frente empurram")
		pad.free()
		AppSettings.pad_right = "socar"


## Leva o dedo por cada trecho, em fração do raio do alvo, e devolve os socos pedidos no caminho.
func _draw_strokes(pad: Control, from: Vector2, r: float, legs: Array) -> Array[String]:
	var got: Array[String] = []
	var at := from
	for leg: Vector2 in legs:
		for step in 8:
			at += leg * r / 8.0
			var drag := InputEventScreenDrag.new()
			drag.index = 3
			drag.position = pad.get_global_transform_with_canvas() * at
			pad.handle(drag)
			var action: String = pad.take_action()
			if not action.is_empty():
				got.append(action)
	return got


## Traços no vidro: cada virada do dedo é outro soco, sem levantar.
func _strokes() -> void:
	for side in 2:
		for size: Vector2 in [Vector2(2400, 1080), Vector2(1280, 720), Vector2(720, 1600)]:
			var e := _stand(730, side)
			var pad := _console(e)
			pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
			pad.size = size
			pad._device = Console.Device.TOUCH
			pad._layout()
			pad.sync(e, "4:59", true, false, 0.0)
			var spots: Dictionary = pad._spots
			for a: String in spots:
				_expect(Rect2(Vector2.ZERO, size).grow(1.0).encloses(Rect2(Vector2(spots[a].at) - Vector2.ONE * float(spots[a].r), Vector2.ONE * 2.0 * float(spots[a].r))), "%s cabe em %s" % [a, size])
				for b: String in spots:
					if a < b:
						_expect(Vector2(spots[a].at).distance_to(spots[b].at) >= float(spots[a].r) + float(spots[b].r) - 1.0, "%s e %s não se sobrepõem em %s" % [a, b, size])
			var home: Vector2 = Vector2(spots.ld.at) + Vector2(10, 24)
			var r := float(spots.ld.r)
			var touch := InputEventScreenTouch.new()
			touch.index = 3
			touch.pressed = true
			touch.position = pad.get_global_transform_with_canvas() * home
			pad.handle(touch)
			_expect(pad.take_action().is_empty(), "Encostar o dedo não solta soco")
			var got := _draw_strokes(pad, home, r, [Vector2(-0.30, -0.52)])
			_expect(got.size() == 1 and _hand_of(got[0], e.direct_stance()) == 0 and _line_of(got[0]) == "reto", "Um traço, um soco: %s" % [got])
			got = _draw_strokes(pad, home + Vector2(-0.30, -0.52) * r, r, [Vector2(0.30, 0.52)])
			_expect(got.is_empty(), "Recolher o dedo até onde começou não solta nada: %s" % [got])
			# Vira à direita no ponto mais alto, cruza de volta para a esquerda e vira para baixo à direita.
			got = _draw_strokes(pad, home, r, [Vector2(-0.30, -0.52), Vector2(0.54, 0.02), Vector2(-1.05, 0.0), Vector2(0.26, 0.52)])
			_expect(got.size() == 4, "Quatro traços, quatro socos em %s: %s" % [size, got])
			if got.size() == 4:
				var stance := e.direct_stance()
				_expect(_hand_of(got[0], stance) == 0 and _line_of(got[0]) == "reto", "Traço 1: " + got[0])
				_expect(_hand_of(got[1], stance) == 1 and _line_of(got[1]) == "arco", "Traço 2: " + got[1])
				_expect(_hand_of(got[2], stance) == 0 and _line_of(got[2]) == "arco", "Traço 3: " + got[2])
				_expect(_hand_of(got[3], stance) == 1 and _line_of(got[3]) == "sobe", "Traço 4: " + got[3])
			touch.pressed = false
			pad.handle(touch)
			pad.free()


## Para baixo na tela é para baixo na tela, nos dois cantos e nos dois esquemas de comando.
func _screen_axes() -> void:
	for scheme in 2:
		for side in 2:
			for way: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				var e := _stand(740, side, 0.9)
				e._pilot._step.reset_step()
				var pad: Control = _console(e) if scheme == 0 else Panel2.new()
				if scheme == 1:
					root.add_child(pad)
					pad.set_process(false)
					pad.size = Vector2(1180, 660)
					pad.setup(e, true)
				for k: int in {Vector2.DOWN: [KEY_S], Vector2.UP: [KEY_W], Vector2.LEFT: [KEY_A], Vector2.RIGHT: [KEY_D]}[way]:
					var ev := InputEventKey.new()
					ev.keycode = k
					ev.pressed = true
					pad.handle(ev)
				e.direct_step(DT, Vector2.ZERO)
				var from: Vector2 = e._pilot._step.athlete[side]
				var to := from
				for n in 24:
					e.direct_step(DT, pad.direction())
				to = e._pilot._step.athlete[side]
				var went := (to - from).dot(way)
				_expect(went > 0.12, "%s, canto %d: %s anda %.2f" % [["Jogo", "Painel"][scheme], side, way, went])
				pad.free()


## Segurar a cabeça fora da linha vale, mas cada vez menos, e cobra fôlego.
func _lean_time() -> void:
	for side in 2:
		var e := _stand(750, side)
		var pad := _console(e)
		pad._down = {"r1": true, "r2": true}
		var step := e._pilot._step
		var was: Vector2 = Vector2.ZERO
		var gas := float(e.s[side].st)
		var early := 0.0
		for n in 66:
			pad._sticks[0] = Vector2(0, 1)
			pad._read(DT)
			_expect(pad.direction() == Vector2.ZERO or n == 0, "Pés plantados enquanto o tronco inclina")
			e.direct_lean(pad.lean())
			e.direct_step(DT, pad.direction(), pad.take_action())
			if n == 13:
				was = step.athlete[side]
				early = -step.accuracy(e, "direto", "head")
				_expect(e.direct_guard == "esquiva" and step.held > 0.0, "Cabeça segurada")
				_expect(absf(Vector2(e.direct_state().lean).y) > 0.4, "A tela recebe a inclinação")
		var late := -step.accuracy(e, "direto", "head")
		_expect(e.direct_guard == "esquiva", "Segura enquanto o polegar segura")
		_expect(step.athlete[side].distance_to(was) < 0.10, "Não desliza: %.2f" % step.athlete[side].distance_to(was))
		_expect(early > late + 0.05 and late > 0.05, "A cabeça parada é achada: %.2f → %.2f" % [early, late])
		_expect(gas - float(e.s[side].st) > 0.004, "Ficar inclinado custa fôlego")
		e.direct_lean(Vector2.ZERO)
		for n in 14:
			e.direct_step(DT, Vector2.ZERO)
		_expect(e.direct_guard != "esquiva" and Vector2(e.direct_state().lean) == Vector2.ZERO, "Soltar devolve a postura")
		pad.free()


## Girar o polegar com a guarda alta emenda uma esquiva na outra. Sem giro é uma só.
func _roll() -> void:
	for side in 2:
		var counts := []
		for turning: bool in [false, true]:
			var e := _stand(760, side)
			var pad := _console(e)
			pad._down = {"r1": true}
			var moves := 0
			var start := -1.0
			for n in 90:
				var angle := n * 0.19 if turning else 0.0
				pad._sticks[0] = Vector2.UP.rotated(angle)
				pad._read(DT)
				e.direct_lean(pad.lean())
				e.direct_step(DT, pad.direction(), pad.take_action())
				if e._pilot._step._start != start and e._pilot._step.path != Vector2.ZERO and e.direct_guard == "esquiva":
					moves += 1
					start = e._pilot._step._start
			counts.append(moves)
			pad.free()
		_expect(counts[0] == 1, "Um empurrão, uma esquiva: %d" % counts[0])
		_expect(counts[1] >= 5 and counts[1] <= 12, "Três segundos de giro emendam esquivas: %d" % counts[1])


## Balançar sem parar não pode ser de graça nem impedir tudo.
func _endless() -> void:
	var still := 0
	var rolling := 0
	var spent := 0.0
	for n in 40:
		for moving: bool in [false, true]:
			var e := _stand(7700 + n, n % 2, 1.0)
			e._pilot._decide[1 - n % 2] = 0.2
			var gas := float(e.s[n % 2].st)
			for k in 300:
				if moving:
					e.direct_lean(Vector2.RIGHT.rotated(k * 0.17))
				e.direct_step(DT, Vector2.ZERO)
				if e.pos != "solto" or not e.round_live:
					break
			var landed := int(e.s[1 - n % 2].total.sig_land)
			if moving:
				rolling += landed
				spent += gas - float(e.s[n % 2].st)
			else:
				still += landed
	_expect(rolling < still, "Balançar evita golpes: %d → %d" % [still, rolling])
	_expect(rolling > still * 0.25, "Balançar sem parar não é escudo: %d de %d" % [rolling, still])
	_expect(spent / 40.0 > 0.02, "Dez segundos balançando custam fôlego: %.3f" % (spent / 40.0))
	print("Dez segundos · parado leva %d, balançando leva %d · fôlego gasto %.1f%%" % [still, rolling, spent / 0.4])


func _push() -> void:
	for side in 2:
		for fence: bool in [false, true]:
			var gained := 0.0
			var loose := 0.0
			for n in 40:
				var e := _stand(780 + n, side, 1.9)
				if fence:
					e.space = e._edge(side, 0.95)
					e.cage = true
				var d := 1 - side
				var apart: float = e._pilot.distance
				var base := float(e._unstable[d])
				e._pilot._preparing = "gancho"
				e._pilot._winds = 0.5
				e.direct_step(DT, Vector2.ZERO, "empurrar")
				for k in 3:
					e.direct_step(DT, Vector2.ZERO)
				gained += apart - e._pilot.distance
				loose += float(e._unstable[d]) - base
				var shown := e.beats.filter(func(b: Dictionary) -> bool: return String(b.type) == "solta" and bool(b.get("push", false)))
				_expect(shown.size() == 1 and int(shown[0].side) == side, "Um empurrão, um gesto na tela")
				_expect(int(e.s[side].total.sig_att) == 0, "Empurrar não conta golpe")
			print("Empurrão canto %d%s · abre %.2f · desmonta %.2f" % [side, " na grade" if fence else "", gained / 40.0, loose / 40.0])
			_expect(gained / 40.0 > (0.12 if fence else 0.6), "Abre espaço")
			_expect(loose / 40.0 > 0.15, "Desmonta a base")
			if fence:
				_expect(gained / 40.0 < 0.5, "A grade segura quem está atrás")
		var far := _stand(790, side, 0.4)
		far.direct_step(DT, Vector2.ZERO, "empurrar")
		_expect(far._pilot.distance <= 0.45 and far.beats.filter(func(b: Dictionary) -> bool: return bool(b.get("push", false))).is_empty(), "De longe não empurra ninguém")


## Esquivar para um lado carrega a mão daquele lado.
func _loaded() -> void:
	for side in 2:
		for stance in 2:
			for way: float in [-1.0, 1.0]:
				var e := _stand(800, side)
				e.plans[side].base = stance + 1
				var hands := e._pilot._striking
				var plain := {}
				for kind: String in ["gancho", "gancho_tras"]:
					plain[kind] = hands.transfer(e, side, kind, "head")
				e._pilot._step.begin(e, Vector2(0, way))
				# y positivo é a própria direita.
				var own_left := way < 0.0
				for kind: String in ["gancho", "gancho_tras"]:
					var left := (kind == "gancho") == (stance == 0)
					var ratio: float = hands.transfer(e, side, kind, "head") / float(plain[kind])
					_expect((ratio > 1.04) == (left == own_left) and absf(ratio - 1.0) > 0.03, "Canto %d base %d esquiva %.0f %s ×%.2f" % [side, stance, way, kind, ratio])


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	_a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	var right := AppSettings.pad_right
	AppSettings.pad_right = "socar"
	_angles()
	_grips()
	_strokes()
	_screen_axes()
	_lean_time()
	_roll()
	_endless()
	_push()
	_loaded()
	AppSettings.pad_right = right
	print("Boxe no modo Jogo · %d verificações · %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
