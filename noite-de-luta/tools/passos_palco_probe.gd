extends SceneTree
## godot --headless --path . --script res://tools/passos_palco_probe.gd
## --referencia registra também uma revisão sem os novos gestos.
## Usa o plano de jogo e as bases que alimentam o esqueleto, sem GPU.
var _failed := 0
var _reference := false
var _csv: FileAccess
var _world := GameWorld.new()
var _a: Fighter
var _b: Fighter


func _check(ok: bool, note: String) -> void:
	if not ok:
		_failed += 1
		push_error(note)


func _run(hz: int, side: int) -> Vector3:
	var dt := 1.0 / hz
	var rng := RandomNumberGenerator.new()
	rng.seed = 410
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e._pilot._decide[1 - side] = 50.0
	e._pilot._read_at = 50.0
	e._pilot._goal = 1
	var st := FightStage2D.new()
	st.setup(_world, _a, _b)
	st.intro = false
	st.size = Vector2(900, 500)
	st.set_spatial_view(true)
	root.add_child(st)
	st.set_process(false)
	var r: Rig2D = st.rigs[side]
	var speed := 0.0
	var last_turn := 0.0
	var peak_acc := 0.0
	var err := 0.0
	var count := 0
	var braking := INF
	var reverse_body := INF
	var still := INF
	var axial_error := 0.0
	var axial_n := 0
	var high := 0.0
	var low := 0.0
	var low_signal := 0.0
	var low_neutral := 0.0
	var min_span := INF
	var max_span := 0.0
	var defense := Vector2.ZERO
	var cover_min := 1.0
	var legs_up := 0
	var foot_prev := {}
	var slip := 0.0
	var planted := 0
	var last_floor := Vector2.ZERO
	var steps := 0
	var was_up := false
	var travel := 0.0
	var restore := 0.0
	var old_mark := Vector2.ZERO
	var first_mark := Vector2.ZERO
	var any_bad := false
	# Dê partida parado, circule, inverta, pare, entre e recue. A defesa
	# alta passa para as costelas sem soltar a tecla por um quadro.
	for n in 11 * hz:
		var t := float(n) / hz
		var axis := Vector2.ZERO
		var command := ""
		if t >= 1.0 and t < 2.7:
			axis = Vector2.DOWN
		elif t >= 2.7 and t < 4.0:
			axis = Vector2.UP
		elif t >= 5.0 and t < 5.7:
			axis = Vector2.RIGHT
		elif t >= 5.7 and t < 6.6:
			axis = Vector2.LEFT
		elif t >= 7.0 and t < 7.6:
			command = "guarda"
		elif t >= 7.6 and t < 8.3:
			command = "guarda_baixa"
		elif n == 9 * hz or n == 10 * hz:
			command = "esquiva"
			axis = Vector2.DOWN if n == 9 * hz else Vector2.UP
		e.direct_step(dt, axis, command)
		var state := e.direct_state()
		st.set_direct_state(state)
		st._process(dt)
		var line := st.footwork_line()
		var turn: Vector2 = st.venue_turn()
		for leg: String in ["nl", "fl"]:
			var point := Vector3(r.feet[leg], 0.0, r.feet_depth[leg])
			if r._fstep[leg].is_empty() and float(r.feet_up[leg]) + float(r.feet_tap[leg]) < 0.005:
				if foot_prev.has(leg) and t >= 1.0 and t < 4.0:
					var same := FightStage2D.on_mat(foot_prev[leg], last_floor, turn)
					slip += point.distance_to(same)
					planted += 1
				foot_prev[leg] = point
			else:
				foot_prev.erase(leg)
		last_floor = turn
		var omega := angle_difference(last_turn, turn.x) / dt
		var c := cos(turn.x)
		var s := sin(turn.x)
		var bone := Vector2(r.px, float(r.pose.orbit) + turn.y)
		var mark := Vector2(c * bone.x + s * bone.y, -s * bone.x + c * bone.y)
		if n == hz - 1:
			first_mark = mark
		if t >= 1.0 and t < 4.0:
			# Voltar do quadro da câmera à lona. O eixo visto na tela
			# e o ângulo do piso precisam somar o mesmo giro do motor.
			var delta := angle_difference(float(state.floor_turn.x), line.angle() - turn.x)
			err += delta * delta
			count += 1
			peak_acc = maxf(peak_acc, absf(omega - speed) / dt)
			var width := (float(r.feet_depth.nl) - float(r.feet_depth.fl)) / r.height_k
			min_span = minf(min_span, width)
			max_span = maxf(max_span, width)
			var up := maxf(float(r.feet_up.nl), float(r.feet_up.fl)) > 0.03
			steps += int(up and not was_up)
			was_up = up
			legs_up += int(minf(float(r.feet_up.nl), float(r.feet_up.fl)) > 0.03)
			if t >= 1.7 and t < 2.7:
				travel += mark.distance_to(old_mark)
			if t >= 2.7 and is_inf(braking) and omega < -0.04:
				braking = t - 2.7
			if t >= 2.7 and is_inf(reverse_body) and e._edge(side, (mark - old_mark).rotated(turn.x).y) / dt < -0.10:
				reverse_body = t - 2.7
			if t < 1.2:
				restore = maxf(restore, first_mark.distance_to(mark))
		if n == 5 * hz - 1:
			still = absf(line.y)
		if t >= 5.0 and t < 7.0:
			var span := float(_a.reach_cm + _b.reach_cm) * 0.5
			var reach := e.direct_range
			var aim := lerpf(st._idle_gap(floori(reach)), st._idle_gap(ceili(reach)), reach - floorf(reach))
			aim += clampf((span - 181.0) * 0.016, -0.33, 0.40)
			axial_error += absf(line.length() - aim)
			axial_n += 1
		if n == roundi(7.6 * hz) - 1:
			high = (float(r.pose.na_s) + float(r.pose.fa_s)) * 0.5
		if t >= 7.6 and t < 8.0:
			var cue := st.motion_cue()
			cover_min = minf(cover_min, float(cue.protect.x) + float(cue.get("low_guard", 0.0)))
		if n == 9 * hz - 1:
			low_neutral = (float(r.pose.na_s) + float(r.pose.fa_s)) * 0.5
		if n == roundi(9.2 * hz) or n == roundi(10.2 * hz):
			var i := int(t > 10.0)
			var cue := st.motion_cue()
			defense[i] = e._edge(side, float(cue.get("slip_side", 0.0)) * cue.protect.y)
		if n == roundi(8.3 * hz) - 1:
			low = (float(r.pose.na_s) + float(r.pose.fa_s)) * 0.5
			low_signal = float(st.motion_cue().get("low_guard", 0.0))
		if not line.is_finite() or line.length() < 3.0 or not mark.is_finite():
			any_bad = true
		if _csv:
			_csv.store_csv_line(PackedStringArray([side,hz,t,state.space, state.range, st._cx,r.px,line.length(),st._stride_speed[0],st._stride_speed[1],turn.x, line.y, r.feet_depth.nl, r.feet_depth.fl, r.feet_up.nl, r.feet_up.fl]))
		speed = omega
		last_turn = turn.x
		old_mark = mark
	var rms := rad_to_deg(sqrt(err / maxf(count, 1)))
	var axial := axial_error / maxf(axial_n, 1)
	print("%d Hz canto %d | erro RMS eixo %.2f graus | pico aceleração piso %.2f rad/s² | reversão corpo %.3f s / piso %.3f s | residual lateral %.3f U | erro de distância %.3f U | passos %d | duplo voo %d | primeiros 200 ms %.3f U | arco 1s %.3f U | alta - baixa %.2f graus | sinal %.2f" % [hz, side, rms, peak_acc, reverse_body, braking, still, axial, steps, legs_up, restore, travel, high - low, low_signal])
	print("Derrapagem média da base | %.4f U/s | %d amostras" % [slip * hz / maxf(planted, 1), planted])
	_check(not any_bad and legs_up == 0, "Sem sobreposição nem voo")
	print("Abertura em U ajustada pela estatura %.2f..%.2f | guarda baixa vs repouso %.2f graus | cobertura mín. %.2f | esquivas " % [min_span, max_span, low_neutral - low, cover_min], defense)
	if not _reference:
		_check(rms < 2.0 and peak_acc < 9.0, "Sem contar duas vezes o giro do piso")
		_check(still < 0.08 and axial < 0.145, "Frear a órbita e preservar o alcance")
		_check(planted > hz and slip * hz / planted < 0.04, "Apoio firme na lona")
		_check(min_span > 0.05 and max_span < 3.8, "Sem cruzar ou abrir demais a base")
		_check(steps >= 7 and steps <= 19 and restore > 0.16 and travel > 2.0, "Movimento e ritmo ativos")
		_check(reverse_body < 0.34 and braking < 0.5, "Frear com a perna antes da câmera")
		_check(high - low > 32.0 and low_neutral - low > 6.0, "Guarda de costela distinta da postura neutra")
		_check(low_signal > 0.96 and cover_min > 0.94, "Cotovelos migram sem perder a guarda")
		_check(defense.x > 0.96 and defense.y < -0.96, "A cabeça segue as duas saídas")
	st.free()
	return Vector3(rms, axial, restore)


func _initialize() -> void:
	_reference = "--referencia" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):
			_csv = FileAccess.open(arg.get_slice("=", 1), FileAccess.WRITE)
			_csv.store_line("canto,hz,t,space,range,centro,base,gap,v0,v1,angulo,linha,zn,zf,hn,hf")
	AppSettings.reduce_motion = false
	_world.rng.seed = 18
	_a = FighterGenerator.make(_world, "M77", 74.0, 25, false, "BRA", "boxe")
	_b = FighterGenerator.make(_world, "M77", 74.0, 25, false, "USA", "wrestling")
	for side in 2:
		var low := _run(30, side)
		var high := _run(60, side)
		var difference := (low - high).abs()
		print("Canto ", side, " diferença absoluta 30/60 Hz ", difference)
		if not _reference:
			_check(difference.x < 0.6 and difference.y < 0.06 and difference.z < 0.10, "Coerência entre frequências")
	if _csv:
		_csv.close()
	print("Passos no palco | falhas ", _failed)
	quit(int(_failed > 0))
